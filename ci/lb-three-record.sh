#!/usr/bin/env bash
set -uo pipefail
OUT="${OUT:-/tmp/rec}"; mkdir -p "$OUT"
ADB="${ADB:-adb}"
say(){ echo "$*" | tee -a "$OUT/rec.log"; }
shot(){ $ADB exec-out screencap -p > "$OUT/$1"; say "SHOT $1 $(stat -c%s "$OUT/$1")"; }

record() { # pkg name [apkdir]
  local pkg="$1" name="$2" dir="${3:-apks}"
  say "== $name ($pkg)"
  $ADB shell pm uninstall "$pkg" >/dev/null 2>&1
  $ADB install -r -t "$dir/$name.apk" 2>&1 | tail -1 | tee -a "$OUT/rec.log"
  $ADB shell am force-stop "$pkg" >/dev/null 2>&1
  $ADB logcat -c >/dev/null 2>&1 || true   # اللوج بتاع التطبيق اللي قبله مايتلوّثش
  # اسم الـActivity من المانيفست نفسه، مش تخمين
  ACT=$($ADB shell cmd package resolve-activity --brief "$pkg" 2>/dev/null | tail -1 | tr -d "\r")
  say "ACT $ACT"
  $ADB shell am start -n "$ACT" >/dev/null 2>&1
  sleep 10
  shot "$name-first.png"
  # هل التطبيق فاتح ولا كراش؟
  $ADB shell dumpsys window 2>/dev/null | grep -m1 "mCurrentFocus" | tee -a "$OUT/rec.log"
  $ADB logcat -d 2>/dev/null | grep -A40 -m1 "FATAL EXCEPTION" > "$OUT/$name-crash.txt"
  $ADB logcat -d 2>/dev/null | grep -E "LBADS" | tail -8 >> "$OUT/$name-crash.txt"
  say "CRASHLOG $name $(wc -l < "$OUT/$name-crash.txt")"
  $ADB shell screenrecord --time-limit 14 --bit-rate 6000000 --size 1080x1920 /sdcard/$name.mp4 >/dev/null 2>&1 &
  sleep 2
  # لمسات عامة: نص الشاشة، وبعدها تحت شوية
  $ADB shell input tap 540 1150 >/dev/null 2>&1; sleep 2
  $ADB shell input tap 540 1150 >/dev/null 2>&1; sleep 2
  $ADB shell input tap 540 1400 >/dev/null 2>&1; sleep 2
  $ADB shell input tap 540 1150 >/dev/null 2>&1; sleep 6
  wait
  $ADB pull /sdcard/$name.mp4 "$OUT/$name.mp4" >/dev/null 2>&1
  say "MP4 $name $(stat -c%s "$OUT/$name.mp4" 2>/dev/null || echo 0)"
  shot "$name-last.png"
}
record com.omegalampo.fakka fakka
record com.omegalampo.makhrag makhrag
record com.omegalampo.hadouta hadouta
record com.omegalampo.fakka fakka-full apks-full

cd $GITHUB_WORKSPACE
git config user.name ci; git config user.email ci@example.com
git checkout --orphan rec-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/*.png "$OUT"/*.mp4 "$OUT"/*.txt "$OUT/rec.log" . 2>/dev/null
git add -A; git commit -qm "three app recordings" >/dev/null 2>&1
git push -f origin rec-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 120 "$OUT/push.log")"
