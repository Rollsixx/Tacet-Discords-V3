#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
export JAVA_HOME="$JAVA_HOME_17_X64"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
mkdir -p flutter-stage-diagnostics
LOG="$ROOT/flutter-stage-diagnostics"
# Both avdmanager and emulator must read the same explicit configuration root.
# Do not rely on HOME, preexisting AVDs or runner-specific SDK user settings.
export ANDROID_USER_HOME="$RUNNER_TEMP/tacet-android-user"
export ANDROID_EMULATOR_HOME="$ANDROID_USER_HOME"
export ANDROID_AVD_HOME="$ANDROID_USER_HOME/avd"
unset ANDROID_SDK_HOME
mkdir -p "$ANDROID_AVD_HOME"
AVD=tacet-scanner-qa
export ANDROID_SERIAL=emulator-5554
EMULATOR_PID=''
bounded_adb(){ timeout -k 5s 25s adb "$@"; }
cleanup(){
  local result=$?
  trap - EXIT
  set +e
  bounded_adb devices -l >"$LOG/android-devices.txt" 2>&1
  timeout -k 5s 15s adb -s "$ANDROID_SERIAL" logcat -d -t 2500 >"$LOG/android-logcat.txt" 2>&1
  timeout -k 5s 10s adb -s "$ANDROID_SERIAL" emu kill >/dev/null 2>&1
  if [[ -n "$EMULATOR_PID" ]]; then
    kill "$EMULATOR_PID" 2>/dev/null
    sleep 1
    kill -KILL "$EMULATOR_PID" 2>/dev/null
  fi
  if [[ "$result" != 0 ]]; then tail -n 100 "$LOG/android-emulator.log" 2>/dev/null; fi
  exit "$result"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
test -e /dev/kvm
sudo chmod a+rw /dev/kvm
echo "Installing API 35 emulator and system image"
timeout -k 10s 300s sdkmanager --install "emulator" "system-images;android-35;google_apis;x86_64"
timeout -k 5s 30s emulator -accel-check
echo "Creating AVD in $ANDROID_AVD_HOME"
printf 'no\n' | timeout -k 5s 90s avdmanager create avd --force --name "$AVD" --package "system-images;android-35;google_apis;x86_64" --path "$ANDROID_AVD_HOME/$AVD.avd"
test -s "$ANDROID_AVD_HOME/$AVD.ini"
test -s "$ANDROID_AVD_HOME/$AVD.avd/config.ini"
grep -Fx "path=$ANDROID_AVD_HOME/$AVD.avd" "$ANDROID_AVD_HOME/$AVD.ini"
timeout -k 5s 20s emulator -list-avds | tee "$LOG/android-avds.txt"
grep -Fx "$AVD" "$LOG/android-avds.txt"
bounded_adb start-server
echo "Starting validated AVD $AVD"
emulator -avd "$AVD" -port 5554 -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -no-metrics >"$LOG/android-emulator.log" 2>&1 &
EMULATOR_PID=$!
ready=0
deadline=$((SECONDS+360))
while (( SECONDS < deadline )); do
  if ! kill -0 "$EMULATOR_PID" 2>/dev/null; then
    echo "Emulator exited before boot" >&2
    exit 1
  fi
  state="$(timeout -k 2s 5s adb -s "$ANDROID_SERIAL" get-state 2>/dev/null || true)"
  if [[ "$state" == device ]]; then
    boot="$(timeout -k 2s 8s adb -s "$ANDROID_SERIAL" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
    if [[ "$boot" == 1 ]]; then ready=1; break; fi
  fi
  sleep 3
done
test "$ready" = 1 || { echo "Emulator boot deadline exceeded" >&2; exit 1; }
echo "Android emulator booted"
bounded_adb shell input keyevent 82
bounded_adb shell settings put global window_animation_scale 0
bounded_adb shell settings put global transition_animation_scale 0
bounded_adb shell settings put global animator_duration_scale 0
timeout -k 5s 120s adb install -r flutter_app/build/app/outputs/flutter-apk/app-debug.apk
bounded_adb shell cmd connectivity airplane-mode enable
bounded_adb shell svc wifi disable
bounded_adb shell svc data disable
test "$(bounded_adb shell settings get global airplane_mode_on | tr -d '\r')" = "1"
echo "APK installed; airplane mode enabled, starting actual WebView tests"
timeout -k 10s 900s node tests/flutter-stage/android-scanner.mjs
