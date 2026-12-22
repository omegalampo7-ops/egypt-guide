#!/usr/bin/env bash
set -uo pipefail
OUT=/tmp/eglaunch; mkdir -p "$OUT"
say(){ echo "$*"; }
shot(){ adb exec-out screencap -p > "$OUT/$1.png"; say "SHOT $1 ($(wc -c < "$OUT/$1.png") bytes)"; }
adb shell settings put global sysui_demo_allowed 1
adb shell am broadcast -a com.android.systemui.demo -e command enter >/dev/null 2>&1
adb shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 1200 >/dev/null 2>&1
adb shell am broadcast -a com.android.systemui.demo -e command battery -e level 100 -e plugged false >/dev/null 2>&1
adb shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false >/dev/null 2>&1
sleep 2
say "=== install the universal build ==="
adb install -r egypt-guide-universal-debug.apk 2>&1 | tail -3 | tee "$OUT/install.txt"
adb shell pm list packages | grep -i egypt | tee "$OUT/pkgs.txt"
adb shell cmd package resolve-activity --brief com.egyptguide.app 2>/dev/null | tail -1 | tee "$OUT/activity.txt"
adb logcat -c
ACT=$(cat "$OUT/activity.txt")
say "=== start $ACT ==="
adb shell am start -W -n "$ACT" 2>&1 | tee "$OUT/start.txt"
sleep 18; shot eg1-open
sleep 6; shot eg2-open
adb shell dumpsys window 2>/dev/null | grep mCurrentFocus | head -1 | tee "$OUT/focus.txt"
say "=== tap the middle and screenshot again ==="
adb shell input tap 540 1100; sleep 4; shot eg3-after-tap
adb logcat -d -v time > "$OUT/logcat.txt" 2>&1 || true
grep -aE "AndroidRuntime|FATAL|egyptguide" "$OUT/logcat.txt" | head -40 | tee "$OUT/errors.txt"
adb logcat -b crash -d > "$OUT/crash.txt" 2>&1 || true
say "=== crash ==="; cat "$OUT/crash.txt"
ls -la "$OUT"
