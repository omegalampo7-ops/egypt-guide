#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# HuntBot v2.9 proof, take 2: the victory frame from his phone, one template learned on the
# «تأكيد» button, START, and one tap compared against the button's own pixels.
#
# What the failed take (hb29g) taught, all of it fixed here:
#  * the app log survives across runs, so "saved" checks matched old lines and the confirm sweep
#    stopped after one tap. Every wait now counts NEW lines only.
#  * force-stop + relaunch left the accessibility service OFF (the app screen said "Service: OFF"),
#    so the panel was gone and every later tap hit the app's main screen. Nothing here restarts the
#    app after the service is bound.
#  * the calibration overlay's map was measured, not assumed: a tap at screen y=1000 is stored as
#    atY 921, and the earlier run's tap at 1584 was stored as 1538. Those two points give
#    atY = (screenY - 128) * 2400 / 2272, so the frame pixel 1591 (the button centre) needs screen
#    y = 1634. That is the tap this run uses.
set +e
PKG=com.omega.huntbot
OUT=${OUT:-/tmp/hb29hout}; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
exec 3>&1
exec > $OUT/hb29h.log 2>&1
say() { echo "$@" >&3; echo "$@"; }
applog() { $ADB shell cat /sdcard/Android/data/$PKG/files/log.txt 2>/dev/null; }
base=0
logmark() { base=$(applog | wc -l); }
newlines() { applog | tail -n +$((base + 1)); }
waitfor() {  # $1 = pattern, $2 = seconds
  local i=0
  while [ $i -lt $2 ]; do
    if newlines | grep -q "$1"; then return 0; fi
    sleep 2; i=$((i + 2))
  done
  return 1
}
shot() {
  $ADB shell "screencap -p /data/local/tmp/s.png 2>&1" > $OUT/shot-$1.txt 2>&1
  $ADB pull /data/local/tmp/s.png "$OUT/$1" >> $OUT/shot-$1.txt 2>&1
  say "SHOT $1 $(stat -c%s "$OUT/$1" 2>/dev/null) bytes"
}
tapxy() { say "TAP $1 $2"; $ADB shell input tap $1 $2; }
pushstage() {
  [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ] || return 0
  ( cd "$GITHUB_WORKSPACE"
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb29h
    cp $OUT/hb29h.log hb29h/hb29h.log 2>/dev/null
    cp $OUT/*.txt $OUT/*.xml $OUT/*.png $OUT/*.json hb29h/ 2>/dev/null
    git add -A hb29h >/dev/null 2>&1
    git commit -qm "huntbot v2.9h stage" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot29h >/dev/null 2>&1 )
  say "STAGE pushed"
}

cd "$(dirname "$0")/huntbot29" || exit 1
chmod +x gradlew
say "SOURCE $(grep -m1 versionName app/build.gradle | tr -d ' ') in $(pwd)"
timeout 1200 ./gradlew assembleDebug --no-daemon > $OUT/build.log 2>&1
say "BUILD EXIT $?"
APK=app/build/outputs/apk/debug/app-debug.apk
say "APK $(stat -c%s "$APK" 2>/dev/null) bytes"

$ADB shell rm -f /sdcard/hb29h.mp4 >/dev/null 2>&1
$ADB shell screenrecord --bit-rate 4000000 --time-limit 300 /sdcard/hb29h.mp4 > $OUT/rec.log 2>&1 &

timeout 300 $ADB install -r "$APK" > $OUT/install.txt 2>&1
say "INSTALL $? $(tail -2 $OUT/install.txt | tr '\n' ' ')"

$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1

# DRY off before the app has ever read its settings. The app never restarts after this: in the
# failed take a force-stop left the accessibility service OFF and every tap went to the main screen.
printf "%s\n" "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" "<map>" "    <boolean name=\"dryRun\" value=\"false\" />" "</map>" > $OUT/cfg.xml
$ADB push $OUT/cfg.xml /data/local/tmp/cfg.xml > $OUT/prefs.txt 2>&1
$ADB shell "run-as $PKG mkdir -p /data/data/$PKG/shared_prefs" >> $OUT/prefs.txt 2>&1
$ADB shell "run-as $PKG cp /data/local/tmp/cfg.xml /data/data/$PKG/shared_prefs/cfg.xml" >> $OUT/prefs.txt 2>&1
say "PREFS READBACK: $($ADB shell "run-as $PKG cat /data/data/$PKG/shared_prefs/cfg.xml" 2>/dev/null | tr '\n' ' ')"

$ADB shell settings put secure enabled_accessibility_services $PKG/$PKG.BotService
$ADB shell settings put secure accessibility_enabled 1
$ADB shell am start -n $PKG/.MainActivity >/dev/null 2>&1
sleep 10
say "A11Y $($ADB shell dumpsys accessibility | grep -i 'Bound services' | head -1)"
say "SELFTEST $(applog | grep -i 'OpenCV' | tail -1)"
say "SCREENLINE $(applog | grep 'الشاشة' | tail -1)"
say "READY LINE: $(applog | grep 'الخدمة جاهزة' | tail -1)"
$ADB logcat -c >/dev/null 2>&1
shot 01-app.png
pushstage

# --- his victory frame, opened in the photo viewer ------------------------
curl -sL -m 90 -o $OUT/frame.png "https://drive.google.com/uc?export=download&id=1vuVzidY66sJ07uh7YOnjvP4Noeuw6HO-" >> $OUT/frame.txt 2>&1
if [ "$(file -b $OUT/frame.png 2>/dev/null | cut -c1-3)" != "PNG" ]; then
  say "FRAME fetch failed, retrying the alternate host"
  curl -sL -m 90 -o $OUT/frame.png "https://drive.usercontent.google.com/download?id=1vuVzidY66sJ07uh7YOnjvP4Noeuw6HO-&export=download&confirm=t" >> $OUT/frame.txt 2>&1
fi
say "FRAME $(stat -c%s $OUT/frame.png 2>/dev/null) bytes $(file -b $OUT/frame.png 2>/dev/null)"
$ADB push $OUT/frame.png /sdcard/Pictures/gameframe.png > $OUT/push-frame.txt 2>&1
$ADB shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/gameframe.png > $OUT/scan.txt 2>&1
sleep 2
MID=$(timeout 120 $ADB shell content query --uri content://media/external/images/media --projection _id:_display_name 2>/dev/null | grep "gameframe.png" | sed -n 's/.*_id=\([0-9]*\).*/\1/p' | head -1)
say "MEDIAID $MID"
$ADB shell am start -a android.intent.action.VIEW -d "content://media/external/images/media/$MID" -t image/png > $OUT/open.txt 2>&1
sleep 7
$ADB shell dumpsys window | grep mCurrentFocus | head -1 > $OUT/02-focus.txt 2>&1
say "OPEN FOCUS $(cat $OUT/02-focus.txt)"
shot 02-game-frame.png
pushstage

# --- one calibration, on the button --------------------------------------
BTN_BMP_X=539; BTN_BMP_Y=1591; BTN_SCREEN_Y=1634
logmark
tapxy 230 543; sleep 5
if ! waitfor "معايرة «" 4; then
  for xy in "300 543" "160 543" "230 560" "86 543" "230 520" "230 580"; do
    tapxy $xy; sleep 4
    waitfor "معايرة «" 3 && { say "CALIB PANEL HIT at $xy"; break; }
  done
fi
say "CALIB LINE: $(newlines | grep 'معايرة «' | tail -1)"
logmark
tapxy $BTN_BMP_X $BTN_SCREEN_Y; sleep 4
shot 03-pick.png
for cy in 1300 1400 1500 1550 1600 1650 1700 1450 1350 1750; do
  logmark; tapxy 540 $cy; sleep 3
  if waitfor "اتحفظ قالب «" 1; then say "SAVED via 540 $cy"; break; fi
  say "no save after 540 $cy"
done
$ADB shell "run-as $PKG ls -l files/templates" > $OUT/templates.txt 2>&1
$ADB shell "run-as $PKG cat files/templates/meta.json" >> $OUT/templates.txt 2>&1
$ADB shell "run-as $PKG cat files/templates/entry.png" > $OUT/entry.png 2>&1
say "ENTRYPNG $(stat -c%s $OUT/entry.png 2>/dev/null) bytes $(file -b $OUT/entry.png 2>/dev/null)"
say "META $(grep -o '\"entry\":{[^}]*}' $OUT/templates.txt | head -1)"
say "BUTTON CENTRE on the 1080x2400 frame: $BTN_BMP_X,$BTN_BMP_Y (his frame x 200..375, y 826..871 of 576x1280)"
shot 04-learned.png
pushstage

# --- START and watch one pass -------------------------------------------
logmark
for xy in "86 417" "60 417" "40 417" "86 440" "100 417"; do
  tapxy $xy; sleep 5
  if waitfor "بدأ التشغيل" 1; then say "START via $xy"; break; fi
done
say "START LINE: $(applog | grep 'بدأ التشغيل' | tail -1)"
sleep 10
shot 07-running.png
$ADB shell dumpsys window | grep mCurrentFocus | head -1 > $OUT/08-focus1.txt 2>&1
say "FOCUS1 $(cat $OUT/08-focus1.txt)"
sleep 12
shot 09-running2.png
$ADB shell dumpsys window | grep mCurrentFocus | head -1 > $OUT/10-focus2.txt 2>&1
say "FOCUS2 $(cat $OUT/10-focus2.txt)"
applog > $OUT/11-applog.txt
$ADB logcat -d > $OUT/12-logcat.txt 2>&1
say "MATCH LINES: $(grep -c 'تطابق' $OUT/11-applog.txt)"
say "WINDOW HITS: $(grep -c 'في النافذة' $OUT/11-applog.txt)  FULLSCREEN FALLBACKS: $(grep -c 'بعد بحث الشاشة كلها' $OUT/11-applog.txt)"
say "DRY LINES (must be 0): $(grep -c 'تجربة بدون لمس' $OUT/11-applog.txt)  REAL TAPS: $(grep -c 'دوس ' $OUT/11-applog.txt)"
say "REPEAT SKIPS: $(grep -c 'مش هدوس تاني' $OUT/11-applog.txt)"
say "STOP LINE: $(grep 'STOP:' $OUT/11-applog.txt | tail -1)"
say "TAP POINTS: $(grep -o 'دوس دخول عند [0-9]*,[0-9]*' $OUT/11-applog.txt | sort -u | tr '\n' ' ')"
say "FRAMELINE: $(grep 'اللقطة اللي البوت بيقرا منها' $OUT/11-applog.txt | head -1)"
say "APP LOG TAIL:"; tail -16 $OUT/11-applog.txt >&3
pushstage

$ADB shell am force-stop $PKG >/dev/null 2>&1
$ADB shell pkill -INT screenrecord >/dev/null 2>&1
sleep 4
$ADB pull /sdcard/hb29h.mp4 $OUT/hb29h.mp4 > $OUT/pull-mp4.txt 2>&1
say "RECORDING $(stat -c%s $OUT/hb29h.mp4 2>/dev/null) bytes"

if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  ( cd $GITHUB_WORKSPACE
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb29h
    cp -r $OUT/*.png $OUT/*.txt $OUT/*.xml $OUT/*.json $OUT/hb29h.log $OUT/hb29h.mp4 hb29h/ 2>/dev/null
    git add -A hb29h >/dev/null 2>&1
    git commit -qm "huntbot v2.9 proof take 2" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot29h > $OUT/push.log 2>&1
    echo "PROOF PUSH EXIT $?" >&3 )
fi
say "HB29H DONE"
