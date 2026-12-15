#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# HuntBot v2.6 proof: build the DEBUG APK (the only variant with x86_64), install it on the emulator,
# enable the accessibility service over adb, learn one template from the live screen, turn DRY off,
# press START, and record a real detection pass with the app's own log lines and match scores.
#
# What the earlier runs taught:
#  * the panel is FLAG_SECURE: uiautomator and screencap cannot see it, so every panel tap is a
#    coordinate probe checked against the app log afterwards, never assumed. From the recording the
#    panel occupies x 0..838, y 320..1101, which is why the calibration pick has to be below y 1101.
#  * the panel is re-attached on top of the calibration overlay after each capture, so the point
#    tapped to pick the template must sit outside the panel rectangle (the launcher icons do).
#  * screencap through exec-out, and to /sdcard, both came out empty on the runner, so the visual
#    evidence is also rebuilt from the recording with ffmpeg, plus whatever the app saved itself.
set +e
PKG=com.omega.huntbot
OUT=${OUT:-/tmp/hb28gout}; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
exec 3>&1
exec > $OUT/hb28g.log 2>&1
say() { echo "$@" >&3; echo "$@"; }
applog() { $ADB shell cat /sdcard/Android/data/$PKG/files/log.txt 2>/dev/null; }
shot() {
  $ADB shell "screencap -p /data/local/tmp/s.png 2>&1; ls -l /data/local/tmp/s.png 2>&1" > $OUT/shot-$1.txt 2>&1
  $ADB pull /data/local/tmp/s.png "$OUT/$1" >> $OUT/shot-$1.txt 2>&1
  say "SHOT $1 $(stat -c%s "$OUT/$1" 2>/dev/null) bytes  $(tail -2 $OUT/shot-$1.txt | tr '\n' ' ')"
}
dumpx() { $ADB shell uiautomator dump /sdcard/h.xml >/dev/null 2>&1; $ADB shell cat /sdcard/h.xml > /tmp/h.xml 2>&1; }
tapxy() { say "TAP $1 $2"; $ADB shell input tap $1 $2; }
# Push whatever evidence exists so far to the proof branch. If a later step hangs, the log still lands.
pushstage() {
  [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ] || return 0
  ( cd "$GITHUB_WORKSPACE"
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb28g
    cp $OUT/hb28g.log hb28g/hb28g.log 2>/dev/null
    cp $OUT/*.txt $OUT/*.xml $OUT/*.png hb28g/ 2>/dev/null
    git add -A hb28g >/dev/null 2>&1
    git commit -qm "huntbot v2.8g stage" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot28g >/dev/null 2>&1 )
  say "STAGE pushed"
}

cd "$(dirname "$0")/huntbot28" || exit 1
chmod +x gradlew
say "SOURCE $(grep -m1 versionName app/build.gradle | tr -d ' ') in $(pwd)"
grep -q "versionName '2.8'" app/build.gradle || say "WRONG SOURCE: not v2.8"
timeout 1200 ./gradlew assembleDebug --no-daemon > $OUT/build.log 2>&1
say "BUILD EXIT $?"
APK=app/build/outputs/apk/debug/app-debug.apk
unzip -l "$APK" | grep "lib/" > $OUT/apk-libs.txt 2>&1
say "APK $(stat -c%s "$APK" 2>/dev/null) bytes  libs: $(grep -c 'libopencv_java4.so' $OUT/apk-libs.txt) opencv, $(grep -c 'x86_64' $OUT/apk-libs.txt) x86_64 entries"

$ADB shell rm -f /sdcard/hb28g.mp4 >/dev/null 2>&1
$ADB shell screenrecord --bit-rate 4000000 --time-limit 300 /sdcard/hb28g.mp4 > $OUT/rec.log 2>&1 &

timeout 300 $ADB install -r "$APK" > $OUT/install.txt 2>&1
say "INSTALL $? $(tail -2 $OUT/install.txt | tr '\n' ' ')"

# DRY off before the app ever starts. The panel's DRY button cannot be located (FLAG_SECURE), so the
# app's own setting is written through run-as; the proof that it took is the run log showing real taps
# ("دوس ... عند") and no dry-run lines at all.
printf "%s\n" "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" "<map>" "    <boolean name=\"dryRun\" value=\"false\" />" "</map>" > $OUT/cfg.xml
$ADB push $OUT/cfg.xml /data/local/tmp/cfg.xml > $OUT/prefs.txt 2>&1
$ADB shell "run-as $PKG mkdir -p /data/data/$PKG/shared_prefs" >> $OUT/prefs.txt 2>&1
$ADB shell "run-as $PKG cp /data/local/tmp/cfg.xml /data/data/$PKG/shared_prefs/cfg.xml" >> $OUT/prefs.txt 2>&1
$ADB shell "run-as $PKG cat /data/data/$PKG/shared_prefs/cfg.xml" >> $OUT/prefs.txt 2>&1
say "PREFS $(grep -c 'dryRun" value="false' $OUT/prefs.txt) dryRun=false written"
pushstage

$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell settings put secure enabled_accessibility_services $PKG/$PKG.BotService
$ADB shell settings put secure accessibility_enabled 1
sleep 6
$ADB shell dumpsys accessibility | grep -iE "Bound services" | head -2 > $OUT/a11y.txt 2>&1
say "A11Y $(head -1 $OUT/a11y.txt)"
say "SELFTEST $(applog | grep -i "OpenCV" | head -2 | tr '\n' ' ')"
say "SCREENLINE $(applog | grep "الشاشة" | head -1)"
$ADB logcat -c >/dev/null 2>&1


$ADB shell "wm size; wm density; dumpsys display | grep -m3 -E 'real|DisplayDeviceInfo'" > $OUT/00-display.txt 2>&1
say "DISPLAY $(tr '\n' ' ' < $OUT/00-display.txt)"
$ADB shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 7
shot 01-app-screen.png
$ADB shell dumpsys window windows | grep -iE "huntbot|mCurrentFocus" | head -8 > $OUT/01-windows.txt 2>&1

# Real game pixels: a frame from his own game video, fetched at run time so it never enters this repo.
curl -sL -m 90 -o $OUT/frame.png "https://drive.google.com/uc?export=download&id=1A220kzZdiGWQAr8wgaAYG62OiU5DBBzf" >> $OUT/frame.txt 2>&1
if [ "$(file -b $OUT/frame.png 2>/dev/null | cut -c1-3)" != "PNG" ]; then
  say "FRAME fetch 1 failed, retrying the alternate host"
  curl -sL -m 90 -o $OUT/frame.png "https://drive.usercontent.google.com/download?id=1A220kzZdiGWQAr8wgaAYG62OiU5DBBzf&export=download&confirm=t" >> $OUT/frame.txt 2>&1
fi
say "FRAME $(stat -c%s $OUT/frame.png 2>/dev/null) bytes $(file -b $OUT/frame.png 2>/dev/null)"
$ADB push $OUT/frame.png /sdcard/Pictures/gameframe.png > $OUT/push-frame.txt 2>&1
$ADB shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/gameframe.png > $OUT/scan.txt 2>&1
sleep 2
MID=$(timeout 120 $ADB shell content query --uri content://media/external/images/media --projection _id:_display_name 2>/dev/null | grep "gameframe.png" | sed -n 's/.*_id=\([0-9]*\).*/\1/p' | head -1)
say "MEDIAID $MID"
if [ -n "$MID" ]; then
  $ADB shell am start -a android.intent.action.VIEW -d "content://media/external/images/media/$MID" -t image/png > $OUT/open.txt 2>&1
else
  $ADB shell am start -a android.intent.action.VIEW -d "file:///sdcard/Pictures/gameframe.png" -t image/png > $OUT/open.txt 2>&1
fi
sleep 7
shot 02-game-frame.png
$ADB shell dumpsys window | grep mCurrentFocus | head -1 > $OUT/02-focus.txt 2>&1
say "OPEN FOCUS $(cat $OUT/02-focus.txt)"
pushstage
dumpx; $ADB shell cat /sdcard/h.xml > $OUT/02-frame.xml 2>&1

# The confirm button of the victory screen sits at 286,845 inside a 576x1280 frame; map it into the
# rectangle the viewer draws the frame in, so the tap lands on the button itself.
TARGET=$(python3 - <<'PY2'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/h.xml').getroot()
except Exception: print(''); raise SystemExit
best=None
for n in root.iter('node'):
    b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    if len(b)<4: continue
    w=b[2]-b[0]; h=b[3]-b[1]
    if w<300 or h<300: continue
    if 'Image' in n.get('class','') or 'Photo' in n.get('class','') or 'View' in n.get('class',''):
        if best is None or w*h > best[0]: best=(w*h,b)
if not best: print(''); raise SystemExit
b=best[1]
print(int(b[0]+(b[2]-b[0])*286/576), int(b[1]+(b[3]-b[1])*845/1280))
PY2
)
say "FRAME RECT [$(grep -o "bounds=\"[^\"]*\"" /tmp/h.xml 2>/dev/null | sort | uniq -c | sort -rn | head -3 | tr '\n' ' ')]"
say "FRAME TARGET [$TARGET]"
[ -z "$TARGET" ] && TARGET="288 1440"

calib=0
for xy in "230 543" "300 543" "160 543" "86 543" "230 560"; do
  tapxy $xy; sleep 5
  if applog | grep -q "معايرة «"; then calib=1; say "CALIB via $xy"; break; fi
  say "no calib after $xy: $(applog | tail -1)"
done
say "CALIB=$calib"
pushstage
shot 03-learn-overlay.png

pick=0
if [ "$calib" = "1" ]; then
  tapxy $TARGET; sleep 4
  shot 04-confirm.png
  for y in 1300 1350 1400 1450 1500 1550 1600 1650; do
    tapxy 540 $y; sleep 3
    if applog | grep -q "اتحفظ قالب «"; then pick=1; say "SAVED via 540 $y"; break; fi
    say "no save after 540 $y: $(applog | tail -1)"
  done
else
  say "SKIP pick: calibration never started"
fi
say "PICK=$pick"
pushstage
$ADB shell "run-as $PKG ls -l files/templates" > $OUT/templates.txt 2>&1
$ADB shell "run-as $PKG cat files/templates/meta.json" >> $OUT/templates.txt 2>&1
$ADB shell "run-as $PKG cat files/templates/entry.png" > $OUT/entry.png 2>&1
say "ENTRYPNG $(stat -c%s $OUT/entry.png 2>/dev/null) bytes $(file -b $OUT/entry.png 2>/dev/null)"
say "META $(grep -o '"entry":{[^}]*}' $OUT/templates.txt | head -1)"
applog | tail -8 > $OUT/05-after-learn.txt
say "AFTER LEARN: $(tail -3 $OUT/05-after-learn.txt | tr '\n' ' ')"
shot 06-after-learn.png

started=0
for xy in "86 417" "60 417" "40 417" "86 440"; do
  tapxy $xy; sleep 5
  if applog | grep -q "بدأ التشغيل\|التشغيل بدأ"; then started=1; say "START via $xy"; break; fi
  say "no start after $xy: $(applog | tail -1)"
done
say "STARTED=$started"
pushstage

sleep 15
shot 07-running.png
$ADB shell dumpsys window | grep mCurrentFocus | head -2 > $OUT/08-focus1.txt 2>&1
say "FOCUS1 $(cat $OUT/08-focus1.txt | tr '\n' ' ')"
sleep 20
shot 09-running2.png
$ADB shell dumpsys window | grep mCurrentFocus | head -2 > $OUT/10-focus2.txt 2>&1
say "FOCUS2 $(cat $OUT/10-focus2.txt | tr '\n' ' ')"
applog > $OUT/11-applog.txt
$ADB logcat -d > $OUT/12-logcat.txt 2>&1
grep -iE "huntbot|opencv" $OUT/12-logcat.txt | tail -30 > $OUT/13-logcat-matched.txt 2>&1
say "SELFTEST LINE: $(grep -i "OpenCV" $OUT/11-applog.txt | head -1)"
say "MATCH LINES: $(grep -c "تطابق" $OUT/11-applog.txt)"
say "WINDOW HITS: $(grep -c "في النافذة" $OUT/11-applog.txt)  FULLSCREEN FALLBACKS: $(grep -c "بعد بحث الشاشة كلها" $OUT/11-applog.txt)"
say "DRY LINES (should be 0): $(grep -c "تجربة بدون لمس" $OUT/11-applog.txt)  REAL TAPS: $(grep -c "دوس " $OUT/11-applog.txt)"
say "OPENCV ERRORS: $(grep -c "UnsatisfiedLink" $OUT/11-applog.txt $OUT/13-logcat-matched.txt | tr '\n' ' ')"
grep "في النافذة\|بعد بحث الشاشة كلها\|تطابق\|دوس " $OUT/11-applog.txt | tail -20 >&3
say "APP LOG TAIL:"; tail -20 $OUT/11-applog.txt >&3
if grep -q nexuslauncher $OUT/10-focus2.txt; then say "TAP RESULT: screen still the launcher - the tap did not open anything"; else say "TAP RESULT: screen changed - the tap opened something"; fi
say "TAP POINTS: $(grep -o 'دوس دخول عند [0-9]*,[0-9]*' $OUT/11-applog.txt | sort -u | tr '\n' ' ')"
say "FRAMELINE: $(grep "اللقطة اللي البوت بيقرا منها" $OUT/11-applog.txt | head -1)"
say "RESUMED: $($ADB shell dumpsys activity activities | grep -m2 mResumedActivity | tr '\n' ' ')"


# The app saves its own frames on some paths; take them if they exist.
mkdir -p $OUT/appshots
$ADB shell ls /sdcard/Pictures/HuntBot 2>/dev/null | head -10 > $OUT/appshots.txt
for f in $($ADB shell ls /sdcard/Pictures/HuntBot 2>/dev/null | tr -d '\r' | head -8); do
  $ADB pull "/sdcard/Pictures/HuntBot/$f" "$OUT/appshots/$f" >> $OUT/appshots.txt 2>&1
done
say "APPSHOTS $(ls $OUT/appshots | wc -l)"

$ADB shell am force-stop $PKG >/dev/null 2>&1
$ADB shell pkill -INT screenrecord >/dev/null 2>&1
sleep 4
$ADB pull /sdcard/hb28g.mp4 $OUT/hb28g.mp4 > $OUT/pull-mp4.txt 2>&1
say "RECORDING $(stat -c%s $OUT/hb28g.mp4 2>/dev/null) bytes"
# Frames out of the recording, so there is visual evidence even when screencap writes an empty file.
mkdir -p $OUT/frames
ffmpeg -v error -i $OUT/hb28g.mp4 -vf fps=1/5 -q:v 2 $OUT/frames/f%02d.png >> $OUT/ffmpeg.log 2>&1
say "FRAMES $(ls $OUT/frames | wc -l)"

if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  ( cd $GITHUB_WORKSPACE
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb28g
    cp -r $OUT/*.png $OUT/*.txt $OUT/*.xml $OUT/hb28g.log $OUT/hb28g.mp4 hb28g/ 2>/dev/null
    cp -r $OUT/frames hb28g/frames 2>/dev/null
    cp -r $OUT/appshots hb28g/appshots 2>/dev/null
    git add -A hb28g >/dev/null 2>&1
    git commit -qm "huntbot v2.8 proof" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot28g > $OUT/push.log 2>&1
    echo "PROOF PUSH EXIT $?" >&3 )
fi
say "HB26 DONE"
