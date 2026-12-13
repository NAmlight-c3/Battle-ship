import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'updater.dart';

/// Player data (localStorage, IndexedDB) belongs to this address.
/// NEVER change it, or every player loses their data on update.
const gameOrigin = 'https://appassets.androidplatform.net/';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const MaterialApp(
    title: 'ศึกเรือรบ',
    debugShowCheckedModeBanner: false,
    home: GamePage(),
  ));
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> with WidgetsBindingObserver {
  final WebViewController _web = WebViewController();
  final FlutterTts _tts = FlutterTts();
  final Map<int, ({String name, BytesBuilder bytes})> _saves = {};
  int _ttsId = 0;
  bool _ready = false; // the game has finished loading, the black curtain may fade away
  bool _curtainGone = false;
  bool _updateChecked = false;
  Timer? _curtainTimeout;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tts.setCompletionHandler(_ttsDone);
    _tts.setErrorHandler((_) => _ttsDone());
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _curtainTimeout?.cancel();
    _tts.stop();
    super.dispose();
  }

  Future<void> _start() async {
    await _web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _web.setBackgroundColor(Colors.black);
    await _web.enableZoom(false);
    await _web.addJavaScriptChannel('BattleApp', onMessageReceived: _onMessage);
    await _web.setNavigationDelegate(NavigationDelegate(
      onNavigationRequest: (request) {
        if (request.url.startsWith(gameOrigin)) return NavigationDecision.navigate;
        launchUrl(Uri.parse(request.url), mode: LaunchMode.externalApplication);
        return NavigationDecision.prevent;
      },
    ));

    final platform = _web.platform;
    if (platform is AndroidWebViewController) {
      await platform.setMediaPlaybackRequiresUserGesture(false);
      await platform.setTextZoom(100);
      await platform.setOnShowFileSelector(_pickFiles);
    }

    await _loadGame();
  }

  void _reveal() {
    _curtainTimeout?.cancel();
    if (!mounted || _ready) return;
    setState(() => _ready = true);
    // ask about updates only once the game is visible
    if (!_updateChecked) {
      _updateChecked = true;
      unawaited(_checkUpdate());
    }
  }

  Future<void> _loadGame() async {
    setState(() {
      _ready = false;
      _curtainGone = false;
    });
    // never stay black for ever, even if the game fails to report
    _curtainTimeout?.cancel();
    _curtainTimeout = Timer(const Duration(seconds: 25), _reveal);

    final game = await rootBundle.loadString('assets/game/index.html');
    final bridge = await rootBundle.loadString('assets/game/app_bridge.js');
    const marker = '<meta charset="utf-8">';
    final script = '<script>$bridge</script>';
    final html = (game.contains(marker)
            ? game.replaceFirst(marker, '$marker$script')
            : game.replaceFirst('<head>', '<head>$script'))
        .replaceAll('location.reload()', 'window.__appReload()');
    await _web.loadHtmlString(html, baseUrl: gameOrigin);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    final List<PlatformFile> files;
    if (params.mode == FileSelectorMode.openMultiple) {
      files = await FilePicker.pickFiles();
    } else {
      final one = await FilePicker.pickFile();
      files = one == null ? [] : [one];
    }
    return [
      for (final f in files)
        f.path != null ? Uri.file(f.path!).toString() : f.uri.toString(),
    ];
  }

  Future<void> _onMessage(JavaScriptMessage message) async {
    final m = jsonDecode(message.message) as Map<String, dynamic>;
    switch (m['type']) {
      case 'ready':
        _reveal();
      case 'tts':
        await _speak(m);
      case 'ttsStop':
        await _tts.stop();
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m['text'] as String));
      case 'saveStart':
        _saves[m['id'] as int] = (name: m['name'] as String, bytes: BytesBuilder());
      case 'saveChunk':
        _saves[m['id'] as int]?.bytes.add(base64Decode(m['data'] as String));
      case 'saveEnd':
        await _finishSave(m['id'] as int);
      case 'saveError':
        _toast('บันทึกไฟล์ไม่สำเร็จ');
      case 'reload':
        await _loadGame();
    }
  }

  Future<void> _speak(Map<String, dynamic> m) async {
    await _tts.stop();
    _ttsId = m['id'] as int;
    await _tts.setLanguage(m['lang'] as String);
    // flutter_tts uses 0.5 as normal speed, the web uses 1.0
    await _tts.setSpeechRate((m['rate'] as num).toDouble() * 0.5);
    await _tts.setPitch((m['pitch'] as num).toDouble());
    await _tts.speak(m['text'] as String);
  }

  void _ttsDone() {
    _web.runJavaScript('window.__ttsDone && window.__ttsDone($_ttsId)');
  }

  Future<void> _finishSave(int id) async {
    final save = _saves.remove(id);
    if (save == null) return;
    try {
      final saved = await FilePicker.saveFile(
        fileName: save.name,
        bytes: save.bytes.takeBytes(),
      );
      if (saved != null) _toast('บันทึกไฟล์แล้ว');
    } catch (_) {
      _toast('บันทึกไฟล์ไม่สำเร็จ');
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _checkUpdate() async {
    final update = await checkForUpdate();
    if (update == null || !mounted) return;
    final accept = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('มีเวอร์ชันใหม่ ${update.version}'),
        content: const Text('ดาวน์โหลดแล้วเปิดไฟล์เพื่อติดตั้งทับได้เลย ข้อมูลผู้เล่นยังอยู่'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ไว้ก่อน')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('ดาวน์โหลด')),
        ],
      ),
    );
    if (accept == true) {
      await launchUrl(update.url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _confirmExit() async {
    final exit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ออกจากเกม?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('เล่นต่อ')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('ออก')),
        ],
      ),
    );
    if (exit == true) await SystemNavigator.pop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final away = state != AppLifecycleState.resumed && state != AppLifecycleState.inactive;
    if (away) _tts.stop();
    _web.runJavaScript('window.__appAway && window.__appAway($away)');
    if (state == AppLifecycleState.resumed) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            WebViewWidget(controller: _web),
            if (!_curtainGone)
              AnimatedOpacity(
                opacity: _ready ? 0 : 1,
                duration: const Duration(milliseconds: 450),
                onEnd: () {
                  if (_ready) setState(() => _curtainGone = true);
                },
                child: const ColoredBox(color: Colors.black),
              ),
          ],
        ),
      ),
    );
  }
}
