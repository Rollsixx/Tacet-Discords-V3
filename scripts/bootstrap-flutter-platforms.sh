#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/flutter_app"
TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT
# Generate only missing platform runners using the pinned SDK; never overwrite
# authored application files or existing native platform customizations.
if [[ ! -d "$APP/android" || ! -d "$APP/web" ]]; then
  flutter create --platforms=android,web --org com.rollsixx --project-name tacet_discords_dev --no-pub "$TEMP/tacet_discords_dev"
  for platform in android web; do
    if [[ ! -d "$APP/$platform" ]]; then
      cp -a "$TEMP/tacet_discords_dev/$platform" "$APP/$platform"
    fi
  done
fi
# Brand development-only runners, never alter a future custom runner's files.
python3 - "$APP" <<'PY'
from pathlib import Path
import sys
app = Path(sys.argv[1])
manifest = app / 'android/app/src/main/AndroidManifest.xml'
text = manifest.read_text()
text = text.replace('android:label="tacet_discords_dev"', 'android:label="Tacet Discords Dev"')
manifest.write_text(text)
# HTTP loopback/LAN is deliberately available only to debug development runners.
debug = app / 'android/app/src/debug/AndroidManifest.xml'
text = debug.read_text()
if 'android:usesCleartextTraffic' not in text:
    text = text.replace('</manifest>', '    <application android:usesCleartextTraffic="true" />\n</manifest>')
debug.write_text(text)
index = app / 'web/index.html'
text = index.read_text().replace('<title>tacet_discords_dev</title>', '<title>Tacet Discords Dev</title>')
index.write_text(text)
PY
