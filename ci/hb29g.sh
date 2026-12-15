#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# HuntBot v2.9 proof on REAL game pixels: the victory frame from his phone, opened in the emulator's
# photo viewer, the «تأكيد» button learned from that frame, START, and one tap whose point is
# compared against the button's own pixels.
#
# Two things this run does differently from v2.8g:
#  * the frame is the victory screen (ros_102s.png in his folder), not the hunt screen that the
#    earlier file id pointed at.
#  * the calibration overlay does not draw the captured frame across the whole display, so a screen
#    tap is NOT the same y as the frame pixel. Instead of guessing the window inset, the script
#    measures the map: it learns twice at known screen y values, reads the atY the app stored, and
#    solves the line. Then it wipes the templates and calibrates once at the computed point.
set +e
PKG=com.omega.huntbot
OUT=${OUT:-/tmp/hb29gout}; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
exec 3>&1
exec > $OUT/hb29g.log 2>&1
say() { echo "$@" >&3; echo "$@"; }
applog() { $ADB shell cat /sdcard/Android/data/$PKG/files/log.txt 2>/dev/null; }
shot() {
  $ADB shell "screencap -p /data/local/tmp/s.png 2>&1; ls -l /data/local/tmp/s.png 2>&1" > $OUT/shot-$1.txt 2>&1
  $ADB pull /data/local/tmp/s.png "$OUT/$1" >> $OUT/shot-$1.txt 2>&1
  say "SHOT $1 $(stat -c%s "$OUT/$1" 2>/dev/null) bytes"
}
dumpx() { $ADB shell uiautomator dump /sdcard/h.xml >/dev/null 2>&1; $ADB shell cat /sdcard/h.xml > /tmp/h.xml 2>&1; }
tapxy() { say "TAP $1 $2"; $ADB shell input tap $1 $2; }
meta_aty() { $ADB shell "run-as $PKG cat files/templates/meta.json" 2>/dev/null | tr -d '\r' | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin)
except Exception:
    print(''); raise SystemExit
k=list(d)
print(d[k[-1]].get('atY','') if k else '')
"; }
pushstage() {
  [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ] || return 0
  ( cd "$GITHUB_WORKSPACE"
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb29g
    cp $OUT/hb29g.log hb29g/hb29g.log 2>/dev/null
    cp $OUT/*.txt $OUT/*.xml $OUT/*.png $OUT/*.json hb29g/ 2>/dev/null
    git add -A hb29g >/dev/null 2>&1
    git commit -qm "huntbot v2.9g stage" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot29g >/dev/null 2>&1 )
  say "STAGE pushed"
}
confirm_sweep() {
  for cy in 1300 1350 1400 1450 1500 1550 1600 1650 1700; do
    tapxy 540 $cy; sleep 3
    if applog | grep -q "اتحفظ قالب «"; then return 0; fi
    say "no save after 540 $cy: $(applog | tail -1)"
  done
  return 1
}

cd "$(dirname "$0")/huntbot29" || exit 1
chmod +x gradlew
say "SOURCE $(grep -m1 versionName app/build.gradle | tr -d ' ') in $(pwd)"
grep -q "versionName '2.9'" app/build.gradle || say "WRONG SOURCE: not v2.9"
timeout 1200 ./gradlew assembleDebug --no-daemon > $OUT/build.log 2>&1
say "BUILD EXIT $?"
APK=app/build/outputs/apk/debug/app-debug.apk
say "APK $(stat -c%s "$APK" 2>/dev/null) bytes"

$ADB shell rm -f /sdcard/hb29g.mp4 >/dev/null 2>&1
$ADB shell screenrecord --bit-rate 4000000 --time-limit 300 /sdcard/hb29g.mp4 > $OUT/rec.log 2>&1 &

timeout 300 $ADB install -r "$APK" > $OUT/install.txt 2>&1
say "INSTALL $? $(tail -2 $OUT/install.txt | tr '\n' ' ')"

printf "%s\n" "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" "<map>" "    <boolean name=\"dryRun\" value=\"false\" />" "</map>" > $OUT/cfg.xml
$ADB push $OUT/cfg.xml /data/local/tmp/cfg.xml > $OUT/prefs.txt 2>&1
$ADB shell "run-as $PKG mkdir -p /data/data/$PKG/shared_prefs" >> $OUT/prefs.txt 2>&1
$ADB shell "run-as $PKG cp /data/local/tmp/cfg.xml /data/data/$PKG/shared_prefs/cfg.xml" >> $OUT/prefs.txt 2>&1
say "PREFS $(grep -c 'dryRun" value="false' $OUT/prefs.txt) dryRun=false written"

$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell settings put secure enabled_accessibility_services $PKG/$PKG.BotService
$ADB shell settings put secure accessibility_enabled 1
sleep 6
say "A11Y $($ADB shell dumpsys accessibility | grep -i 'Bound services' | head -1)"
$ADB shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 7
say "SELFTEST $(applog | grep -i 'OpenCV' | head -1)"
say "SCREENLINE $(applog | grep 'الشاشة' | head -1)"
$ADB logcat -c >/dev/null 2>&1
pushstage

# --- the real game frame -------------------------------------------------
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
if [ -n "$MID" ]; then
  $ADB shell am start -a android.intent.action.VIEW -d "content://media/external/images/media/$MID" -t image/png > $OUT/open.txt 2>&1
else
  $ADB shell am start -a android.intent.action.VIEW -d "file:///sdcard/Pictures/gameframe.png" -t image/png > $OUT/open.txt 2>&1
fi
sleep 7
$ADB shell dumpsys window | grep mCurrentFocus | head -1 > $OUT/02-focus.txt 2>&1
say "OPEN FOCUS $(cat $OUT/02-focus.txt)"
dumpx; $ADB shell cat /sdcard/h.xml > $OUT/02-frame.xml 2>&1
shot 02-game-frame.png
pushstage

# --- measure the calibration overlay's own map, do not assume it ---------
# «تأكيد» in his frame: x 200..375, y 826..871 of 576x1280 -> x 375..703, y 1549..1633 on a
# 1080x2400 display, centre 539,1591. That is where the bot has to tap.
BTN_BMP_X=539; BTN_BMP_Y=1591
probe() {  # $1 = screen y to tap, $2 = the template name this probe should save
  tapxy 230 543; sleep 6
  tapxy 539 $1; sleep 4
  confirm_sweep || { say "PROBE $2: no save"; echo ""; return 1; }
  $ADB shell "run-as $PKG cat files/templates/meta.json" 2>/dev/null | tr -d '\r' > $OUT/meta-$2.json
  python3 -c "import json;d=json.load(open('$OUT/meta-$2.json'));print(d.get('$2',{}).get('atY',''))" 2>/dev/null
}
A=$(probe 1000 entry); say "PROBE A: screen y=1000 -> stored atY=[$A]"
B=$(probe 1800 challenge); say "PROBE B: screen y=1800 -> stored atY=[$B]"
TARGETY=$(python3 - "$A" "$B" "$BTN_BMP_Y" <<'PY2'
import sys
a,b,t=sys.argv[1],sys.argv[2],float(sys.argv[3])
try:
    a=float(a); b=float(b)
except Exception:
    print(1634); raise SystemExit          # analytic fallback: 128 px status bar, 2272 tall view
slope=(b-a)/800.0
if abs(slope)<0.2:
    print(1634); raise SystemExit
inter=a-slope*1000.0
print(int(round((t-inter)/slope)))
PY2
)
say "MEASURED slope/intercept -> target screen y for bitmap $BTN_BMP_Y = $TARGETY"
pushstage

# --- wipe the probes, then calibrate once on the button ------------------
$ADB shell "run-as $PKG rm -f files/templates/meta.json files/templates/entry.png files/templates/challenge.png" > $OUT/wipe.txt 2>&1
$ADB shell am force-stop $PKG
sleep 2
$ADB shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 8
$ADB shell "run-as $PKG ls -l files/templates" > $OUT/templates-after-wipe.txt 2>&1
say "AFTER WIPE: $(tr '\n' ' ' < $OUT/templates-after-wipe.txt)"
tapxy 230 543; sleep 6
say "CALIB STARTED: $(applog | grep 'معايرة «' | tail -1)"
tapxy $BTN_BMP_X $TARGETY; sleep 4
confirm_sweep
$ADB shell "run-as $PKG ls -l files/templates" > $OUT/templates.txt 2>&1
$ADB shell "run-as $PKG cat files/templates/meta.json" >> $OUT/templates.txt 2>&1
$ADB shell "run-as $PKG cat files/templates/entry.png" > $OUT/entry.png 2>&1
say "ENTRYPNG $(stat -c%s $OUT/entry.png 2>/dev/null) bytes $(file -b $OUT/entry.png 2>/dev/null)"
say "META $(grep -o '\"entry\":{[^}]*}' $OUT/templates.txt | head -1)"
say "LEARNED atX/atY vs button centre $BTN_BMP_X,$BTN_BMP_Y"
pushstage

# --- START and watch one pass -------------------------------------------
started=0
for xy in "86 417" "60 417" "40 417" "86 440"; do
  tapxy $xy; sleep 5
  if applog | grep -q "بدأ التشغيل"; then started=1; say "START via $xy"; break; fi
  say "no start after $xy: $(applog | tail -1)"
done
say "STARTED=$started"
sleep 12
shot 07-running.png
$ADB shell dumpsys window | grep mCurrentFocus | head -1 > $OUT/08-focus1.txt 2>&1
say "FOCUS1 $(cat $OUT/08-focus1.txt)"
sleep 15
shot 09-running2.png
$ADB shell dumpsys window | grep mCurrentFocus | head -1 > $OUT/10-focus2.txt 2>&1
say "FOCUS2 $(cat $OUT/10-focus2.txt)"
applog > $OUT/11-applog.txt
$ADB logcat -d > $OUT/12-logcat.txt 2>&1
say "SELFTEST LINE: $(grep -i 'OpenCV' $OUT/11-applog.txt | head -1)"
say "MATCH LINES: $(grep -c 'تطابق' $OUT/11-applog.txt)"
say "WINDOW HITS: $(grep -c 'في النافذة' $OUT/11-applog.txt)  FULLSCREEN FALLBACKS: $(grep -c 'بعد بحث الشاشة كلها' $OUT/11-applog.txt)"
say "DRY LINES (should be 0): $(grep -c 'تجربة بدون لمس' $OUT/11-applog.txt)  REAL TAPS: $(grep -c 'دوس ' $OUT/11-applog.txt)"
say "REPEAT SKIPS: $(grep -c 'مش هدوس تاني' $OUT/11-applog.txt)  STOP LINE: $(grep 'STOP:' $OUT/11-applog.txt | tail -1)"
say "TAP POINTS: $(grep -o 'دوس دخول عند [0-9]*,[0-9]*' $OUT/11-applog.txt | sort -u | tr '\n' ' ')"
say "FRAMELINE: $(grep 'اللقطة اللي البوت بيقرا منها' $OUT/11-applog.txt | head -1)"
say "RESUMED: $($ADB shell dumpsys activity activities | grep -m1 mResumedActivity)"
say "APP LOG TAIL:"; tail -14 $OUT/11-applog.txt >&3
pushstage

$ADB shell am force-stop $PKG >/dev/null 2>&1
$ADB shell pkill -INT screenrecord >/dev/null 2>&1
sleep 4
$ADB pull /sdcard/hb29g.mp4 $OUT/hb29g.mp4 > $OUT/pull-mp4.txt 2>&1
say "RECORDING $(stat -c%s $OUT/hb29g.mp4 2>/dev/null) bytes"

if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  ( cd $GITHUB_WORKSPACE
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb29g
    cp -r $OUT/*.png $OUT/*.txt $OUT/*.xml $OUT/*.json $OUT/hb29g.log $OUT/hb29g.mp4 hb29g/ 2>/dev/null
    git add -A hb29g >/dev/null 2>&1
    git commit -qm "huntbot v2.9 proof" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot29g > $OUT/push.log 2>&1
    echo "PROOF PUSH EXIT $?" >&3 )
fi
say "HB29G DONE"
