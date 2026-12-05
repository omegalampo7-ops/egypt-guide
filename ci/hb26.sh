#!/bin/bash
# HuntBot v2.6 proof: build the DEBUG APK (the only variant with x86_64), install it on the emulator,
# enable the accessibility service over adb, learn one template from the live screen, turn DRY off,
# press START, and record a real detection pass with the app's own log lines and match scores.
#
# Two things this script learned the hard way in the v2.5 run:
#  * the panel is FLAG_SECURE, so neither uiautomator nor a screenshot can see it; every panel tap is
#    a coordinate probe that is checked against the app log afterwards, never assumed.
#  * the panel window is put back on top of the calibration overlay after each capture, so the point
#    tapped to pick the template has to sit outside the panel rectangle (the launcher icons do).
#  * screencap through exec-out came out empty on the runner, so shots go to /sdcard and are pulled.
set +e
PKG=com.omega.huntbot
OUT=${OUT:-/tmp/hb26out}; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
exec 3>&1
exec > $OUT/hb26.log 2>&1
say() { echo "$@" >&3; echo "$@"; }

cd "$(dirname "$0")/huntbot26" || exit 1
chmod +x gradlew
./gradlew assembleDebug --no-daemon > $OUT/build.log 2>&1
say "BUILD EXIT $?"
APK=app/build/outputs/apk/debug/app-debug.apk
ls -l "$APK" >> $OUT/build.log 2>&1
say "APK $(stat -c%s "$APK" 2>/dev/null) bytes"

$ADB shell rm -f /sdcard/hb26.mp4 >/dev/null 2>&1
$ADB shell screenrecord --bit-rate 4000000 --time-limit 300 /sdcard/hb26.mp4 > $OUT/rec.log 2>&1 &

$ADB install -r "$APK" > $OUT/install.txt 2>&1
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

$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell settings put secure enabled_accessibility_services $PKG/$PKG.BotService
$ADB shell settings put secure accessibility_enabled 1
sleep 6
$ADB shell dumpsys accessibility | grep -iE "Bound services" | head -2 > $OUT/a11y.txt 2>&1
say "A11Y $(head -1 $OUT/a11y.txt)"
$ADB logcat -c >/dev/null 2>&1

applog() { $ADB shell cat /sdcard/Android/data/$PKG/files/log.txt 2>/dev/null; }
shot() { $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png "$OUT/$1" >/dev/null 2>&1; say "SHOT $1 $(stat -c%s "$OUT/$1" 2>/dev/null) bytes"; }
dumpx() { $ADB shell uiautomator dump /sdcard/h.xml >/dev/null 2>&1; $ADB shell cat /sdcard/h.xml > /tmp/h.xml 2>&1; }
tapxy() { say "TAP $1 $2"; $ADB shell input tap $1 $2; }

$ADB shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 7
shot 01-app-screen.png
$ADB shell dumpsys window windows | grep -iE "huntbot|mCurrentFocus" | head -8 > $OUT/01-windows.txt 2>&1
say "PANELWINDOW $(grep -i huntbot $OUT/01-windows.txt | head -2 | tr '\n' ' ')"

# Learn from the launcher: a real screen, a real button, nothing about the game is faked.
$ADB shell input keyevent KEYCODE_HOME; sleep 4
shot 02-home.png

calib=0
for xy in "230 543" "300 543" "160 543" "86 543" "230 560"; do
  tapxy $xy; sleep 5
  if applog | grep -q "معايرة «"; then calib=1; say "CALIB via $xy"; break; fi
  say "no calib after $xy: $(applog | tail -1)"
done
say "CALIB=$calib"
shot 03-learn-overlay.png

# Pick the target: the Gmail icon on the launcher, well clear of the panel rectangle.
pick=0
if [ "$calib" = "1" ]; then
  tapxy 414 1615; sleep 4
  shot 04-confirm.png
  # The confirm overlay is centred and 55% of the screen tall; its buttons sit at the bottom of that
  # card, "تمام، احفظ" above "أعد التصوير". Sweep upward so the accept button is reached first.
  for y in 1300 1350 1400 1450 1500 1550 1600 1650; do
    tapxy 540 $y; sleep 3
    if applog | grep -q "اتحفظ قالب «"; then pick=1; say "SAVED via 540 $y"; break; fi
    say "no save after 540 $y: $(applog | tail -1)"
  done
else
  say "SKIP pick: calibration never started"
fi
say "PICK=$pick"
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

sleep 20
shot 07-running.png
sleep 12
shot 08-running2.png
$ADB shell dumpsys window | grep mCurrentFocus | head -2 > $OUT/09-focus.txt 2>&1
say "FOCUS $(cat $OUT/09-focus.txt | tr '\n' ' ')"
applog > $OUT/10-applog.txt
$ADB logcat -d > $OUT/11-logcat.txt 2>&1
grep -iE "huntbot" $OUT/11-logcat.txt | tail -30 > $OUT/12-logcat-matched.txt 2>&1
say "MATCH LINES: $(grep -c "تطابق" $OUT/10-applog.txt)"
say "WINDOW HITS: $(grep -c "في النافذة" $OUT/10-applog.txt)  FULLSCREEN FALLBACKS: $(grep -c "بعد بحث الشاشة كلها" $OUT/10-applog.txt)"
say "DRY LINES (should be 0): $(grep -c "تجربة بدون لمس" $OUT/10-applog.txt)  REAL TAPS: $(grep -c "دوس " $OUT/10-applog.txt)"
grep "في النافذة\|بعد بحث الشاشة كلها\|تطابق" $OUT/10-applog.txt | tail -20 >&3
say "APP LOG TAIL:"; tail -20 $OUT/10-applog.txt >&3

$ADB shell am force-stop $PKG >/dev/null 2>&1
$ADB shell pkill -INT screenrecord >/dev/null 2>&1
sleep 4
$ADB pull /sdcard/hb26.mp4 $OUT/hb26.mp4 > $OUT/pull-mp4.txt 2>&1
say "RECORDING $(stat -c%s $OUT/hb26.mp4 2>/dev/null) bytes"
if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  ( cd $GITHUB_WORKSPACE
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb26
    cp $OUT/*.png $OUT/*.txt $OUT/*.xml $OUT/hb26.log $OUT/hb26.mp4 hb26/ 2>/dev/null
    git add -A hb26 >/dev/null 2>&1
    git commit -qm "huntbot v2.6 proof" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot26 > $OUT/push.log 2>&1
    echo "PROOF PUSH EXIT $?" >&3 )
fi
say "HB26 DONE"
