#!/usr/bin/env bash
set -euo pipefail
app=com.mkolonias.snooker.hosttest
log="$RUNNER_TEMP/host.log"
adb install "$RUNNER_TEMP/host/launcher/build/outputs/apk/debug/launcher-debug.apk"
app_uid="$(adb shell cmd package list packages -U "$app" | tr -d '\r' | awk -v p="package:$app" '$1==p {sub(/^uid:/,"",$2); print $2}')"
[[ "$app_uid" =~ ^[0-9]+$ ]] || { echo "Test package UID missing" >&2; exit 1; }
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb logcat -c
# Capture both Android processes continuously. Repeated snapshots of the system
# buffer can lose startup failures and the result if a busy emulator wraps it.
adb logcat -v threadtime --uid="$app_uid" > "$log" &
reader=$!
trap 'kill "$reader" 2>/dev/null || true' EXIT
adb shell am start -W -n "$app/com.mkolonias.snooker.CareerActivity"
for tick in {1..150}; do
  if grep -qE 'TABLE_CHECK_FAILED|FATAL EXCEPTION|Fatal signal' "$log"; then break; fi
  if grep -q 'TABLE_HOST_VERIFIED' "$log"; then
    grep -E 'TABLE_CHECK_STEP|TABLE_HOST_VERIFIED' "$log"
    exit 0
  fi
  kill -0 "$reader" 2>/dev/null || { echo 'Test log stream ended early.' >&2; break; }
  sleep 1
done
tail -120 "$log"
adb shell dumpsys activity activities | grep -Ei 'mResumedActivity|topResumedActivity|com.mkolonias.snooker' | tail -15 || true
exit 1
