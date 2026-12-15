#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook perf phases: one launch, five quality steps, FPS logged per step.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/LampBook-perf.apk"
echo "P2 APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 10
tadb shell input tap 540 1461 >/dev/null 2>&1
sleep 22
tadb exec-out screencap -p > "$OUT/p2-1-base.png" 2>/dev/null
echo "P2 1 $(stat -c%s "$OUT/p2-1-base.png" 2>/dev/null||echo 0)" >&3
sleep 20
tadb exec-out screencap -p > "$OUT/p2-2-pr075.png" 2>/dev/null
echo "P2 2 $(stat -c%s "$OUT/p2-2-pr075.png" 2>/dev/null||echo 0)" >&3
sleep 20
tadb exec-out screencap -p > "$OUT/p2-3-pr050.png" 2>/dev/null
echo "P2 3 $(stat -c%s "$OUT/p2-3-pr050.png" 2>/dev/null||echo 0)" >&3
sleep 20
tadb exec-out screencap -p > "$OUT/p2-4-noglow.png" 2>/dev/null
echo "P2 4 $(stat -c%s "$OUT/p2-4-noglow.png" 2>/dev/null||echo 0)" >&3
sleep 20
tadb exec-out screencap -p > "$OUT/p2-5-nostars.png" 2>/dev/null
echo "P2 5 $(stat -c%s "$OUT/p2-5-nostars.png" 2>/dev/null||echo 0)" >&3
sleep 20
tadb exec-out screencap -p > "$OUT/p2-6-norender.png" 2>/dev/null
echo "P2 6 $(stat -c%s "$OUT/p2-6-norender.png" 2>/dev/null||echo 0)" >&3
tadb logcat -d > "$OUT/p2-logcat.txt" 2>/dev/null
grep -a "LBCON PHASE" "$OUT/p2-logcat.txt" | sed 's/.*LBCON *: //' > "$OUT/p2-phases.txt"
grep -a "PROBE" "$OUT/p2-logcat.txt" | sed 's/.*\[PROBE\] //' > "$OUT/p2-probe.txt"
echo "--- PHASES" >&3; cat "$OUT/p2-phases.txt" >&3
echo "--- FPS" >&3; grep -a "LBCON FPS" "$OUT/p2-logcat.txt" | sed "s/.*LBCON *: //" >&3; grep -a "LBCON FPS" "$OUT/p2-logcat.txt" | tail -12 >&3
echo "P2 CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan p2-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/p2-* . 2>/dev/null
git add -A; git commit -qm "lampbook perf phases" >/dev/null 2>&1
git push -f origin p2-out > "$OUT/push.log" 2>&1
echo "P2 PUSH $?" >&3
