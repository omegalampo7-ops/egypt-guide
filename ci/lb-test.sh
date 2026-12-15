#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook test matrix run: installs the APK, drives the in-app #test driver, and captures one
# screenshot per named state. The driver logs "LBTEST READY <i> <name>" and this script snaps
# when it sees a new one, so a screenshot always matches a named state.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"; rm -f "$OUT"/t-*.png
tadb(){ timeout 60 "$ADB" "$@"; }
snap(){  # $1 = file
  tadb exec-out screencap -p > "$1" 2>/dev/null
  if [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ]; then
    sleep 1; tadb exec-out screencap -p > "$1" 2>/dev/null
  fi
  echo "SNAP $1 bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)" >&3
}
cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/LampBook-perf.apk"
echo "TEST APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK" | cut -c1-16)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb logcat -c >/dev/null 2>&1
# DPR 3: the same run used to sit at 2.625, and testing at desktop density is what hid empty tiles.
# Density only — the pixel size stays 1080x2400, so screenshots stay comparable.
tadb shell wm density 480 >/dev/null 2>&1
sleep 2
echo "DENSITY $(tadb shell wm density 2>/dev/null | tr -d '\r')" >&3
tadb shell am start -n $PKG/.Main --es lb_mode test >&3 2>&1 | tail -1

# ---- 1. boot: loading screen, first frame ----
sleep 2;  snap "$OUT/t-00-boot-2s.png"
sleep 3;  snap "$OUT/t-00-boot-5s.png"
sleep 4;  snap "$OUT/t-00-boot-9s.png"
sleep 6;  snap "$OUT/t-00-boot-15s.png"

# ---- states: snap each named READY as it appears ----
LAST=""
for i in $(seq 1 420); do
  LINE=$(tadb logcat -d -s LBCON:I 2>/dev/null | grep -a "LBTEST READY" | tail -1)
  if [ -n "$LINE" ] && [ "$LINE" != "$LAST" ]; then
    LAST="$LINE"
    IDX=$(echo "$LINE" | sed -n 's/.*LBTEST READY \([0-9]*\) .*/\1/p')
    NAME=$(echo "$LINE" | sed -n 's/.*LBTEST READY [0-9]* \([a-z0-9-]*\) .*/\1/p')
    echo "STATE $IDX $NAME" >&3
    # الإيميوليتور بيعيد الرسم بعد الحالة بتأخير: من غير المهلة دي اللقطة بتطلع للحالة اللي قبلها
    sleep 2
    snap "$OUT/t-$(printf %02d "$IDX")-$NAME.png"
  fi
  if tadb logcat -d -s LBCON:I 2>/dev/null | grep -qa "LBTEST FINISH"; then
    echo "FINISH SEEN" >&3; break
  fi
  sleep 1
done
sleep 3
snap "$OUT/t-99-final.png"
tadb logcat -d > "$OUT/t-logcat.txt" 2>/dev/null
grep -a "LBTEST" "$OUT/t-logcat.txt" | sed 's/.*LBCON *: //' | sed 's/ @[0-9]* .*//' > "$OUT/t-log.txt"
grep -a "LBCON" "$OUT/t-logcat.txt" | grep -av "LBTEST" | sed 's/.*LBCON *: //' | sed 's/ @[0-9]* .*//' | tail -200 > "$OUT/t-console.txt"

# ---- 14. التدوير ----
tadb shell settings put system accelerometer_rotation 0 >/dev/null 2>&1
tadb shell settings put system user_rotation 1 >/dev/null 2>&1
sleep 5; snap "$OUT/t-90-rotated-landscape.png"
tadb shell settings put system user_rotation 0 >/dev/null 2>&1
sleep 4; snap "$OUT/t-91-rotated-back.png"
echo "TEST ROTCRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3

# ---- 15. أوفلاين ----
tadb shell cmd connectivity airplane-mode enable >/dev/null 2>&1
sleep 2
tadb shell am force-stop $PKG >/dev/null 2>&1
sleep 1
tadb logcat -c >/dev/null 2>&1
tadb shell am start -n $PKG/.Main --es lb_mode offline >/dev/null 2>&1
sleep 30; snap "$OUT/t-92-offline-boot.png"
echo "TEST OFFLINECRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
tadb shell cmd connectivity airplane-mode disable >/dev/null 2>&1

# ---- 13b. زرار الرجوع الحقيقي على وضع مخصوص (بيفتح الخزانة ويستنى) ----
tadb shell am force-stop $PKG >/dev/null 2>&1
sleep 1
tadb shell am start -n $PKG/.Main --es lb_mode test-back >/dev/null 2>&1
sleep 22; snap "$OUT/t-93-backtest-open.png"
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3
snap "$OUT/t-94-backtest-after1.png"
echo "TEST BACKFOCUS-1 $(tadb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)" >&3
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3
snap "$OUT/t-95-backtest-after2.png"
echo "TEST BACKFOCUS-2 $(tadb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)" >&3
echo "TEST BACKCRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
echo "TEST CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
echo "TEST LOGLINES $(wc -l < "$OUT/t-log.txt")" >&3
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan t-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/t-* . 2>/dev/null
git add -A; git commit -qm "lampbook test matrix" >/dev/null 2>&1
git push -f origin t-out > "$OUT/push.log" 2>&1
echo "TEST PUSH $?" >&3
