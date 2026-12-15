#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook 2.9.8: the daily notification. Prove three things on a real emulator, not from the code:
#  1. with no baseline the check stores one and posts NOTHING,
#  2. with an older baseline it posts exactly ONE notification carrying the real newest video title,
#  3. the app declares INTERNET and nothing else.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 60 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "NB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
cd $GITHUB_WORKSPACE
# root on the emulator image: the receiver is android:exported="false", so a shell broadcast is
# refused; as root the intent reaches it the same way the app's own alarm would.
tadb root >/dev/null 2>&1; sleep 3; tadb wait-for-device >/dev/null 2>&1
APK="$GITHUB_WORKSPACE/LampBook-2.9.8-notif.apk"
echo "NB-APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
echo "NB-PERMS $(/opt/hostedtoolcache 2>/dev/null; $ANDROID_HOME/build-tools/$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)/aapt2 dump permissions "$APK" | tr '\n' ';')" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell dumpsys package $PKG | grep -m2 -E 'versionName|versionCode' >&3
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
echo "NB-GRANT $(tadb shell dumpsys package $PKG | grep -m1 POST_NOTIFICATIONS | tr -d '\r')" >&3
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 10; shot nb-01-open.png
echo "NB-FOCUS $(tadb shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r')" >&3

# --- 1: no baseline yet -> baseline stored, zero notifications
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 2
tadb shell am broadcast -n $PKG/.NotifReceiver >/dev/null 2>&1
sleep 8
echo "NB-COUNT-AFTER-FIRST $(tadb shell dumpsys notification --noredact | grep -c "pkg=$PKG")" >&3
echo "NB-PREF-A $(tadb shell "run-as $PKG cat /data/data/$PKG/shared_prefs/lampbook.xml" 2>&1 | tr -d '\r' | tr '\n' ' ')" >&3

# --- 2: pretend the last seen video was an old id, then run the check again
printf '%s\n' '<?xml version="1.0" encoding="utf-8" standalone="yes" ?>' '<map>' '    <string name="lastVid">AAAAAAAAAAA</string>' '</map>' > $OUT/lampbook.xml
tadb push $OUT/lampbook.xml /data/local/tmp/lampbook.xml >/dev/null 2>&1
tadb shell "run-as $PKG mkdir -p /data/data/$PKG/shared_prefs" >/dev/null 2>&1
tadb shell "run-as $PKG cp /data/local/tmp/lampbook.xml /data/data/$PKG/shared_prefs/lampbook.xml" >/dev/null 2>&1
echo "NB-PREF-B $(tadb shell "run-as $PKG cat /data/data/$PKG/shared_prefs/lampbook.xml" 2>&1 | tr -d '\r' | tr '\n' ' ')" >&3
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 2
tadb shell am broadcast -n $PKG/.NotifReceiver >/dev/null 2>&1
sleep 10
echo "NB-COUNT-AFTER-SECOND $(tadb shell dumpsys notification --noredact | grep -c "pkg=$PKG")" >&3
echo "NB-NOTIF $(tadb shell dumpsys notification --noredact | grep -A8 "pkg=$PKG" | tr -d '\r' | tr '\n' ';')" >&3
echo "NB-PREF-C $(tadb shell "run-as $PKG cat /data/data/$PKG/shared_prefs/lampbook.xml" 2>&1 | tr -d '\r' | tr '\n' ' ')" >&3
tadb shell cmd statusbar expand-notifications >/dev/null 2>&1
sleep 4; shot nb-02-notification.png
# --- 3: no internet at all -> silent, no crash, app still opens
tadb shell svc wifi disable >/dev/null 2>&1
tadb shell svc data disable >/dev/null 2>&1
tadb shell cmd connectivity airplane-mode enable >/dev/null 2>&1
sleep 4
printf '%s\n' '<?xml version="1.0" encoding="utf-8" standalone="yes" ?>' '<map>' '    <string name="lastVid">AAAAAAAAAAA</string>' '</map>' > $OUT/lampbook.xml
tadb push $OUT/lampbook.xml /data/local/tmp/lampbook.xml >/dev/null 2>&1
tadb shell "run-as $PKG cp /data/local/tmp/lampbook.xml /data/data/$PKG/shared_prefs/lampbook.xml" >/dev/null 2>&1
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 2
tadb shell am broadcast -n $PKG/.NotifReceiver >/dev/null 2>&1
sleep 12
echo "NB-OFFLINE-COUNT $(tadb shell dumpsys notification --noredact | grep -c "pkg=$PKG")" >&3
tadb shell cmd statusbar collapse >/dev/null 2>&1; sleep 2
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 8; shot nb-04-offline-runs.png
echo "NB-FOCUS-OFFLINE $(tadb shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r')" >&3
echo "NB-CRASH-OFFLINE $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
tadb shell cmd connectivity airplane-mode disable >/dev/null 2>&1
tadb shell svc wifi enable >/dev/null 2>&1

# --- 4: the user denies notifications -> nothing posted, app keeps working, no crash
tadb shell pm revoke $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
printf '%s\n' '<?xml version="1.0" encoding="utf-8" standalone="yes" ?>' '<map>' '    <string name="lastVid">AAAAAAAAAAA</string>' '</map>' > $OUT/lampbook.xml
tadb push $OUT/lampbook.xml /data/local/tmp/lampbook.xml >/dev/null 2>&1
tadb shell "run-as $PKG cp /data/local/tmp/lampbook.xml /data/data/$PKG/shared_prefs/lampbook.xml" >/dev/null 2>&1
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 2
tadb shell am broadcast -n $PKG/.NotifReceiver >/dev/null 2>&1
sleep 8
echo "NB-COUNT-DENIED $(tadb shell dumpsys notification --noredact | grep -c "pkg=$PKG")" >&3
tadb shell cmd statusbar collapse >/dev/null 2>&1; sleep 2
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 6; shot nb-03-denied-still-runs.png
echo "NB-FOCUS-DENIED $(tadb shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r')" >&3
echo "NB-CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
tadb logcat -d > "$OUT/nb-logcat.txt" 2>/dev/null
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan nb3-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/nb-* . 2>/dev/null
git add -A; git commit -qm "lampbook 2.9.8 notification proof" >/dev/null 2>&1
git push -f origin nb3-out > "$OUT/push-nb.log" 2>&1
echo "NB-PUSH $?" >&3; tail -2 "$OUT/push-nb.log" >&3
