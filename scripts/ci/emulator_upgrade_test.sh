#!/usr/bin/env bash
# Runs after the emulator has booted: install the previous signed APK,
# launch it, upgrade in place (adb install -r) with the new APK, launch again.
set -euo pipefail
APK=flutter_app/build/app/outputs/flutter-apk/app-release.apk
PREVIOUS_APK=$(find /tmp/previous-signed-release -type f -name '*.apk' | head -1)
test -s "$APK"
test -n "$PREVIOUS_APK" && test -s "$PREVIOUS_APK"

wait_running() {
  for _ in $(seq 1 30); do
    if adb shell pidof com.sehati.app >/dev/null 2>&1; then return 0; fi
    sleep 2
  done
  echo "::error::com.sehati.app is not running after launch"
  adb logcat -d -t 200 | tail -80 || true
  return 1
}

adb install "$PREVIOUS_APK"
adb shell monkey -p com.sehati.app -c android.intent.category.LAUNCHER 1
wait_running
adb install -r "$APK"
adb shell monkey -p com.sehati.app -c android.intent.category.LAUNCHER 1
wait_running
echo "UPGRADE_INSTALL_AND_LAUNCH=PASS"
