import 'dart:convert';
import 'dart:io';

const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.0.0');
const _latest = 'https://api.github.com/repos/NAmlight-c3/Battle-ship/releases/latest';

class Update {
  const Update(this.version, this.url);
  final String version;
  final Uri url;
}

/// Returns the newer release, or null when up to date or offline.
Future<Update?> checkForUpdate() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(Uri.parse(_latest));
    request.headers.set(HttpHeaders.userAgentHeader, 'battle-ship-app');
    request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    final response = await request.close();
    if (response.statusCode != 200) return null;
    final release = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
    final version = (release['tag_name'] as String).replaceFirst('v', '');
    if (!isNewer(version, appVersion)) return null;
    for (final asset in release['assets'] as List<dynamic>) {
      final a = asset as Map<String, dynamic>;
      if ((a['name'] as String).endsWith('.apk')) {
        return Update(version, Uri.parse(a['browser_download_url'] as String));
      }
    }
    return null;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

bool isNewer(String a, String b) {
  List<int> parts(String v) => v.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final x = parts(a), y = parts(b);
  for (var i = 0; i < 3; i++) {
    final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
    if (p != q) return p > q;
  }
  return false;
}
