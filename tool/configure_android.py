"""Run after `flutter create`: adds what this app needs to the generated Android project."""
import pathlib
import shutil

root = pathlib.Path(__file__).resolve().parent.parent
manifest = root / "android/app/src/main/AndroidManifest.xml"
text = manifest.read_text(encoding="utf-8")


def replace(old, new):
    global text
    if old not in text:
        raise SystemExit(f"AndroidManifest.xml: '{old}' not found, the Flutter template changed")
    text = text.replace(old, new, 1)


replace("<application",
        '<uses-permission android:name="android.permission.INTERNET"/>\n'
        '    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>\n'
        "    <application")
replace('android:label="battle_ship"', 'android:label="ศึกเรือรบ"')
tts = '<intent><action android:name="android.intent.action.TTS_SERVICE"/></intent>'
if "<queries>" in text:
    replace("<queries>", f"<queries>\n        {tts}")
else:
    replace("</manifest>", f"    <queries>{tts}</queries>\n</manifest>")
manifest.write_text(text, encoding="utf-8")

shutil.copytree(root / "tool/res", root / "android/app/src/main/res", dirs_exist_ok=True)
