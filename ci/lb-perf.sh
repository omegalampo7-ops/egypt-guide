#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook repair proof: bundled thumbnails, single open button, poster player, plus the
# lighting modes (basic / ambient) to find why the bodies render black.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/LampBook-perf.apk"
echo "FX APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 10
tadb shell input tap 540 1461 >/dev/null 2>&1
sleep 25
tadb exec-out screencap -p > "$OUT/pf-01-home.png" 2>/dev/null
echo "FX 01 $(stat -c%s "$OUT/pf-01-home.png" 2>/dev/null||echo 0)" >&3
# orbit: a real recorded swipe on the scene (not a function call)
tadb shell input swipe 700 1200 300 1200 400 >/dev/null 2>&1
sleep 3
tadb exec-out screencap -p > "$OUT/pf-02-orbit.png" 2>/dev/null
echo "PF 02 $(stat -c%s "$OUT/pf-02-orbit.png" 2>/dev/null||echo 0)" >&3
# channel card, bottom-right
tadb shell input tap 950 2330 >/dev/null 2>&1
sleep 6
tadb exec-out screencap -p > "$OUT/pf-02-channel.png" 2>/dev/null
echo "FX 02 $(stat -c%s "$OUT/pf-02-channel.png" 2>/dev/null||echo 0)" >&3
# first card in the grid
tadb shell input tap 260 1560 >/dev/null 2>&1
sleep 5
tadb exec-out screencap -p > "$OUT/pf-03-player.png" 2>/dev/null
echo "FX 03 $(stat -c%s "$OUT/pf-03-player.png" 2>/dev/null||echo 0)" >&3
tadb shell input keyevent 4 >/dev/null 2>&1
sleep 3
tadb exec-out screencap -p > "$OUT/pf-04-back.png" 2>/dev/null
# lighting modes
tadb shell am force-stop $PKG >/dev/null 2>&1
sleep 2
tadb shell am start -n $PKG/.Main --es lb_mode basic >/dev/null 2>&1
sleep 25
tadb exec-out screencap -p > "$OUT/pf-05-basic.png" 2>/dev/null
echo "FX 05 $(stat -c%s "$OUT/pf-05-basic.png" 2>/dev/null||echo 0)" >&3
tadb shell am force-stop $PKG >/dev/null 2>&1
sleep 2
tadb shell am start -n $PKG/.Main --es lb_mode ambient >/dev/null 2>&1
sleep 25
tadb exec-out screencap -p > "$OUT/pf-06-ambient.png" 2>/dev/null
echo "FX 06 $(stat -c%s "$OUT/pf-06-ambient.png" 2>/dev/null||echo 0)" >&3
tadb logcat -d > "$OUT/pf-logcat.txt" 2>/dev/null
grep -a "LBCON" "$OUT/pf-logcat.txt" | sed 's/.*LBCON *: //' > "$OUT/pf-probe.txt"
grep -a "MODE" "$OUT/pf-logcat.txt" | tail -5 >&3
grep -a "FPS" "$OUT/pf-probe.txt" | tail -6 >&3
echo "FX CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan pf-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/pf-* . 2>/dev/null
git add -A; git commit -qm "lampbook repair proof" >/dev/null 2>&1
git push -f origin pf-out > "$OUT/push.log" 2>&1
echo "FX PUSH $?" >&3
