#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Qest 1.0.0 first look: install, launch, photograph the default state, and read the numbers off the screen.
set +e
PKG=com.omegasong.qest
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 60 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "Q-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/Qest-1.0.0-release.apk"
echo "Q-APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
echo "Q-PERMS $($ANDROID_HOME/build-tools/$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)/aapt2 dump permissions "$APK" | tr '\n' ';')" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell dumpsys package $PKG | grep -m2 -E 'versionName|versionCode' >&3
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 8; shot qest-01-default.png
echo "Q-FOCUS $(tadb shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r')" >&3
echo "Q-CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
# a second case typed in: 250000 at 18% over 5 years
tadb shell input tap 540 480 >/dev/null 2>&1; sleep 1
tadb shell input keyevent 123 >/dev/null 2>&1
for i in 1 2 3 4 5 6 7 8; do tadb shell input keyevent 67 >/dev/null 2>&1; done
tadb shell input text "250000" >/dev/null 2>&1; sleep 1
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 2
shot qest-02-typed.png
tadb logcat -d > "$OUT/qest-logcat.txt" 2>/dev/null
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan qest-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/qest-* . 2>/dev/null
git add -A; git commit -qm "qest 1.0.0 first look" >/dev/null 2>&1
git push -f origin qest-out > "$OUT/push-q.log" 2>&1
echo "Q-PUSH $?" >&3
