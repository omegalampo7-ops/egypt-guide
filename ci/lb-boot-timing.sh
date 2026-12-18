#!/usr/bin/env bash
set -uo pipefail
OUT="${OUT:-/tmp/lbboot}"; mkdir -p "$OUT"
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
say(){ echo "$*" | tee -a "$OUT/lb-boot.log"; }
shot(){ $ADB exec-out screencap -p > "$OUT/$1"; say "SHOT $1 bytes=$(stat -c%s "$OUT/$1")"; }
say "APK bytes=$(stat -c%s LampBook-2.9.9-boot.apk) sha256=$(sha256sum LampBook-2.9.9-boot.apk | cut -c1-64)"
$ADB install -r -t LampBook-2.9.9-boot.apk 2>&1 | tail -2 | tee -a "$OUT/lb-boot.log"
$ADB shell am force-stop $PKG; sleep 2
$ADB logcat -c 2>/dev/null || true
$ADB shell am start -n $PKG/.Main >/dev/null 2>&1
sleep 4;  shot boot-04s.png
sleep 6;  shot boot-10s.png
sleep 10; shot boot-20s.png
sleep 10; shot boot-30s.png
