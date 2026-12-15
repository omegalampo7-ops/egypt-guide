#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook 2.9.8 (the exact file published on itch): open the treasures cabinet and photograph it.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "CH SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
dump(){ tadb shell rm -f /sdcard/ui.xml >/dev/null 2>&1; tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml > "$OUT/$1.xml" 2>&1; echo "CH DUMP $1 bytes=$(stat -c%s "$OUT/$1.xml" 2>/dev/null||echo 0)" >&3; }
cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/LampBook-2.9.8-release.apk"
echo "CH APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell dumpsys package $PKG | grep -m2 -E 'versionName|versionCode' >&3
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
tap_label(){ local pat="$1" st="$2" hit x y
  hit=$(python3 ci/uipick.py "$OUT/$st.xml" "$pat" 2>>$OUT/ui.log)
  [ -z "$hit" ] && { echo "CH-NOTAP $pat" >&3; return 1; }
  x=$(echo "$hit"|awk '{print $1}'); y=$(echo "$hit"|awk '{print $2}')
  echo "CH-TAP [$pat] $x,$y" >&3
  tadb shell input tap "$x" "$y" >/dev/null 2>&1; sleep 5; return 0; }
sleep 12; dump ch-00
tadb shell input tap 540 1461 >/dev/null 2>&1; echo "CH-TAP dontallow" >&3
sleep 40; shot ch-01-home.png; dump ch-01
# The trophy button at the top right opens the achievements cabinet.
tadb shell input tap 983 198 >/dev/null 2>&1; echo "CH-TAP trophy 983,198" >&3
sleep 5; shot ch-02-cabinet.png
tadb shell input swipe 540 1700 540 900 400 >/dev/null 2>&1; sleep 2
tadb shell input swipe 540 1700 540 900 400 >/dev/null 2>&1; sleep 3; shot ch-03-cabinet-scrolled.png
echo "CH CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan chest-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/ch-* . 2>/dev/null; cp "$OUT"/ui.log . 2>/dev/null
git add -A; git commit -qm "lampbook 2.9.8 cabinet" >/dev/null 2>&1
git push -f origin chest-out > "$OUT/push.log" 2>&1
echo "CH PUSH $?" >&3
