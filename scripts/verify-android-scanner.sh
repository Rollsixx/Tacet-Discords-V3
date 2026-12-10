#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
export JAVA_HOME="$JAVA_HOME_17_X64"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
mkdir -p flutter-stage-diagnostics
test -e /dev/kvm
sudo chmod a+rw /dev/kvm
sdkmanager --install "emulator" "system-images;android-35;google_apis;x86_64"
echo no | avdmanager create avd --force --name tacet-scanner-qa --package "system-images;android-35;google_apis;x86_64"
emulator -avd tacet-scanner-qa -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -no-metrics >flutter-stage-diagnostics/android-emulator.log 2>&1 &
EMULATOR_PID=$!
cleanup(){
  adb logcat -d -t 2500 >flutter-stage-diagnostics/android-logcat.txt 2>&1 || true
  adb emu kill >/dev/null 2>&1 || true
  kill "$EMULATOR_PID" 2>/dev/null || true
}
trap cleanup EXIT
timeout 180 adb wait-for-device
for i in $(seq 1 120); do
  if [[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" == "1" ]]; then break; fi
  sleep 3
done
test "$(adb shell getprop sys.boot_completed | tr -d '\r')" = "1"
adb shell input keyevent 82
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
adb install -r flutter_app/build/app/outputs/flutter-apk/app-debug.apk
adb shell cmd connectivity airplane-mode enable
test "$(adb shell settings get global airplane_mode_on | tr -d '\r')" = "1"
node tests/flutter-stage/android-scanner.mjs
