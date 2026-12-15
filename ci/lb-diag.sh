#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook diagnostic build: print the GPU facts, the shader errors and the frame rate from the device.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/LampBook-diag.apk"
echo "DG APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 10
tadb shell input tap 540 1461 >/dev/null 2>&1   # dismiss the notification prompt
sleep 25
tadb exec-out screencap -p > "$OUT/dg-01-home.png" 2>/dev/null
echo "DG SHOT bytes=$(stat -c%s "$OUT/dg-01-home.png" 2>/dev/null||echo 0)" >&3
tadb shell input tap 540 1000 >/dev/null 2>&1    # tap the scene (a body) to trigger the dolly-in
sleep 12
tadb exec-out screencap -p > "$OUT/dg-02-zoom.png" 2>/dev/null
sleep 8
tadb exec-out screencap -p > "$OUT/dg-03-after.png" 2>/dev/null
tadb logcat -d > "$OUT/dg-logcat.txt" 2>/dev/null
grep -a "LBCON" "$OUT/dg-logcat.txt" | sed 's/.*LBCON *: //' > "$OUT/dg-probe.txt"
echo "DG PROBE-LINES $(wc -l < "$OUT/dg-probe.txt")" >&3
head -60 "$OUT/dg-probe.txt" >&3
echo "DG CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan diag-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/dg-* . 2>/dev/null
git add -A; git commit -qm "lampbook diagnostic" >/dev/null 2>&1
git push -f origin diag-out > "$OUT/push.log" 2>&1
echo "DG PUSH $?" >&3
