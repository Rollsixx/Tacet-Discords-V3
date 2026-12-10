#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/flutter_app"
TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT
# Generate only missing platform runners using the pinned SDK; never overwrite
# authored application files or existing native platform customizations.
if [[ ! -d "$APP/android" ]]; then
  flutter create --platforms=android --org com.rollsixx --project-name tacet_discords_dev --no-pub "$TEMP/tacet_discords_dev"
  cp -a "$TEMP/tacet_discords_dev/android" "$APP/android"
fi
# Install Phase 09 source-controlled development branding and scanner host.
python3 - "$APP" <<'PY'
from pathlib import Path
import sys
import shutil
import xml.etree.ElementTree as ET
app = Path(sys.argv[1])
manifest = app / 'android/app/src/main/AndroidManifest.xml'
text = manifest.read_text()
text = text.replace('android:label="tacet_discords_dev"', 'android:label="Tacet Discords Dev"')
text = text.replace('android:icon="@mipmap/ic_launcher"', 'android:icon="@drawable/tacet_launcher"')
manifest.write_text(text)
# HTTP loopback/LAN is deliberately available only to debug development runners.
debug = app / 'android/app/src/debug/AndroidManifest.xml'
text = debug.read_text()
if 'android:usesCleartextTraffic' not in text:
    text = text.replace('</manifest>', '    <application android:usesCleartextTraffic="true" />\n</manifest>')
debug.write_text(text)
# Install source-controlled native scanner host into the generated Android runner.
main = app / 'android/app/src/main'
activities = list(main.glob('kotlin/**/MainActivity.kt'))
assert len(activities) == 1, 'Expected one generated Kotlin activity'
shutil.copyfile(app / 'native/MainActivity.kt', activities[0])
res = main / 'res'
logo = app / 'assets/branding/tacet-logo.png'
drawable = res / 'drawable-nodpi'
drawable.mkdir(parents=True, exist_ok=True)
shutil.copyfile(logo, drawable / 'tacet_logo.png')
shutil.copyfile(logo, drawable / 'tacet_launcher.png')
# A layer-list's drawable attribute requires a resource reference, not a
# literal hex color. Share the same named color across all launch themes.
colors = res / 'values' / 'tacet_launch_colors.xml'
colors.parent.mkdir(parents=True, exist_ok=True)
colors.write_text('<?xml version="1.0" encoding="utf-8"?>\n<resources><color name="tacet_launch_background">#090b0f</color></resources>\n')
for folder in ['drawable','drawable-v21']:
    dest = res / folder
    dest.mkdir(parents=True, exist_ok=True)
    (dest / 'launch_background.xml').write_text('''<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/tacet_launch_background"/>
    <item android:width="120dp" android:height="120dp" android:gravity="center" android:drawable="@drawable/tacet_logo"/>
</layer-list>
''')
for folder in ['values','values-night']:
    source = res / folder / 'styles.xml'
    styles = ET.parse(source)
    for style in styles.getroot().findall('style'):
        for item in style.findall('item'):
            if item.attrib.get('name') == 'android:windowBackground':
                item.text = '@drawable/launch_background' if style.attrib.get('name') == 'LaunchTheme' else '@color/tacet_launch_background'
    styles.write(source, encoding='utf-8', xml_declaration=True)
    launch = styles.getroot().find("style[@name='LaunchTheme']")
    assert launch is not None
    for name,value in [('android:windowSplashScreenBackground','@color/tacet_launch_background'),('android:windowSplashScreenAnimatedIcon','@drawable/tacet_launcher'),('android:windowSplashScreenIconBackgroundColor','@color/tacet_launch_background')]:
        ET.SubElement(launch,'item',{'name':name}).text=value
    target = res / (folder+'-v31')
    target.mkdir(parents=True,exist_ok=True)
    styles.write(target/'styles.xml', encoding='utf-8', xml_declaration=True)
# Validate the generated launch resources before handing them to Gradle.
assert ET.parse(colors).getroot().find("color[@name='tacet_launch_background']").text == '#090b0f'
android_drawable = '{http://schemas.android.com/apk/res/android}drawable'
for folder in ['drawable', 'drawable-v21']:
    layers = ET.parse(res / folder / 'launch_background.xml').getroot().findall('item')
    assert [item.get(android_drawable) for item in layers] == ['@color/tacet_launch_background', '@drawable/tacet_logo']
for folder in ['values-v31', 'values-night-v31']:
    theme = ET.parse(res / folder / 'styles.xml').getroot().find("style[@name='LaunchTheme']")
    assert theme.find("item[@name='android:windowSplashScreenBackground']").text == '@color/tacet_launch_background'
    assert theme.find("item[@name='android:windowSplashScreenAnimatedIcon']").text == '@drawable/tacet_launcher'
    assert theme.find("item[@name='android:windowSplashScreenIconBackgroundColor']").text == '@color/tacet_launch_background'
PY
