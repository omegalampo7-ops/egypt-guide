#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook 2.9.4: new blue/violet theme + the CC0 background track. Photograph it and prove audio is playing.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 60 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
focus(){ echo "LB-FOCUS $1 $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3; }

cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/LampBook-2.9.4-release.apk"
echo "LB-APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell dumpsys package $PKG | grep -m2 -E 'versionName|versionCode' >&3
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 12; focus 12s; shot lb27-01-12s.png
sleep 18; focus 30s; shot lb27-02-30s.png
sleep 20; focus 50s; shot lb27-03-50s.png
echo "LB-AUDIO $(tadb shell dumpsys audio 2>/dev/null | grep -iE 'omegasong|player piid|state:started' | head -12 | tr '\n' ';')" >&3
# the sizes tab and the sims tab, so the new palette shows on more than one screen
tadb shell input tap 900 120 >/dev/null 2>&1; sleep 6; shot lb27-04-tabs.png
echo "LB-CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
echo "LB-MEDIA-ERR $(tadb logcat -d 2>/dev/null | grep -icE 'MediaPlayer.*error|NotSupportedError|Failed to load resource')" >&3
tadb logcat -d > "$OUT/lb27-logcat.txt" 2>/dev/null
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb27-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb27-* . 2>/dev/null
git add -A; git commit -qm lb26 >/dev/null 2>&1; git push -f origin lb27-out > "$OUT/push-lb27.log" 2>&1
echo "LB27-PUSH $?" >&3; tail -2 "$OUT/push-lb27.log" >&3
