#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Qest 1.1.0: the home-screen widget and the PDF export, exercised on a real emulator.
set +e
PKG=com.omegasong.qest
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "Q11 SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
ui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml > "$OUT/ui.xml" 2>/dev/null; }
cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/Qest-1.1.1-release.apk"
BT=$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
echo "Q11 APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
echo "Q11 PERMS $($ANDROID_HOME/build-tools/$BT/aapt2 dump permissions "$APK" | tr '\n' ';')" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell dumpsys package $PKG | grep -m2 -E 'versionName|versionCode' >&3
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 7; shot q11-01-app.png

# --- widget: the same call the page's button makes ---
tadb shell am start -n $PKG/.Main --es qest_test widget >/dev/null 2>&1
sleep 5; shot q11-02-pin-dialog.png
ui
COORD=$(python3 ci/uipick.py "$OUT/ui.xml" "Add automatically" "إضافة" "Add" 2>>$OUT/ui.log)
echo "Q11 PINCOORD [$COORD]" >&3
if [ -n "$COORD" ]; then tadb shell input tap $COORD >/dev/null 2>&1; fi
sleep 5
tadb shell input keyevent KEYCODE_HOME >/dev/null 2>&1; sleep 2
tadb shell input keyevent KEYCODE_HOME >/dev/null 2>&1; sleep 2
tadb shell input swipe 300 1200 950 1200 300 >/dev/null 2>&1
sleep 3; shot q11-03-home-widget.png
INST=$(tadb shell dumpsys appwidget 2>/dev/null | grep -c 'provider=ProviderId.*omegasong.qest')
echo "Q11 INSTANCES-AFTER-PIN $INST" >&3
# The launcher on this image may not support requestPinAppWidget; place it by hand instead.
if [ "$INST" = "0" ]; then
  tadb shell input swipe 540 1200 540 1200 1000 >/dev/null 2>&1; sleep 2
  ui; C=$(python3 ci/uipick.py "$OUT/ui.xml" "Widgets" 2>>$OUT/ui.log)
  echo "Q11 WIDGETS-BTN [$C]" >&3
  if [ -n "$C" ]; then
    tadb shell input tap $C >/dev/null 2>&1; sleep 3
    for k in 1 2 3 4 5 6 7; do
      ui; C=$(python3 ci/uipick.py "$OUT/ui.xml" "قسطك" 2>>$OUT/ui.log)
      [ -n "$C" ] && break
      tadb shell input swipe 540 1800 540 900 300 >/dev/null 2>&1; sleep 1
    done
    echo "Q11 WIDGET-ITEM [$C]" >&3
    if [ -n "$C" ]; then
      tadb shell input draganddrop $C 540 900 1600 >/dev/null 2>&1
      sleep 3; shot q11-03b-widget-placed.png
    fi
  fi
fi
echo "Q11 INSTANCES-AFTER-PLACE $(tadb shell dumpsys appwidget 2>/dev/null | grep -c 'provider=ProviderId.*omegasong.qest')" >&3
tadb shell dumpsys appwidget > $OUT/appwidget.txt 2>/dev/null

# --- widget keeps up with the numbers: change the amount, go home ---
tadb shell am start -n $PKG/.Main >/dev/null 2>&1
sleep 4
tadb shell input tap 540 480 >/dev/null 2>&1; sleep 1
tadb shell input keyevent 123 >/dev/null 2>&1
for i in 1 2 3 4 5 6 7 8; do tadb shell input keyevent 67 >/dev/null 2>&1; done
tadb shell input text "250000" >/dev/null 2>&1; sleep 1
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3
shot q11-04-app-250k.png
tadb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 4; shot q11-05-widget-250k.png

# --- PDF export ---
tadb shell am force-stop $PKG >/dev/null 2>&1
tadb shell am start -n $PKG/.Main --es qest_test pdf >/dev/null 2>&1
sleep 12; shot q11-06-pdf-export.png
tadb shell ls -l /sdcard/Download/ > $OUT/downloads.txt 2>&1
cat $OUT/downloads.txt >&3
PDFNAME=$(tadb shell ls /sdcard/Download/ 2>/dev/null | tr -d '\r' | grep -i '\.pdf' | head -1)
echo "Q11 PDFNAME [$PDFNAME]" >&3
if [ -n "$PDFNAME" ]; then
  tadb shell "cp '/sdcard/Download/$PDFNAME' /sdcard/qest.pdf" >/dev/null 2>&1
  tadb pull /sdcard/qest.pdf "$OUT/qest-schedule.pdf" >&3 2>&1 | tail -1
  echo "Q11 PDFBYTES $(stat -c%s "$OUT/qest-schedule.pdf" 2>/dev/null||echo 0) HEAD $(head -c 5 "$OUT/qest-schedule.pdf" 2>/dev/null)" >&3
fi
echo "Q11 CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
tadb logcat -d -b crash > $OUT/crash.txt 2>/dev/null; head -60 $OUT/crash.txt >&3
tadb logcat -d -s QEST:* > $OUT/qest-tags.txt 2>/dev/null; tail -20 $OUT/qest-tags.txt >&3
tadb logcat -d > "$OUT/qest11-logcat.txt" 2>/dev/null

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan qest11-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/q11-* . 2>/dev/null
cp "$OUT"/qest-schedule.pdf . 2>/dev/null
cp "$OUT"/appwidget.txt "$OUT"/downloads.txt "$OUT"/ui.xml "$OUT"/ui.log "$OUT"/crash.txt "$OUT"/qest-tags.txt "$OUT"/qest11-logcat.txt . 2>/dev/null
git add -A; git commit -qm "qest 1.1.0 widget + pdf" >/dev/null 2>&1
git push -f origin qest11-out > "$OUT/push.log" 2>&1
echo "Q11 PUSH $?" >&3
