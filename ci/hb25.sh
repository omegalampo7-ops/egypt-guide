#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# HuntBot v2.5 proof: build the DEBUG APK (debug is the only variant with x86_64), install it on the
# emulator, enable the accessibility service over adb, learn a template from the screen in front of
# it, turn DRY off, press START, and record the detection pass with the app's own log lines.
# Panel taps are verified against the app log after every tap instead of being assumed.
set +e
PKG=com.omega.huntbot
OUT=${OUT:-/tmp/hb25out}; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
exec 3>&1
exec > $OUT/hb25.log 2>&1
say() { echo "$@" >&3; echo "$@"; }

cd "$(dirname "$0")/huntbot25" || exit 1
chmod +x gradlew
./gradlew assembleDebug --no-daemon > $OUT/build.log 2>&1
say "BUILD EXIT $?"
APK=app/build/outputs/apk/debug/app-debug.apk
ls -l "$APK" >> $OUT/build.log 2>&1
say "APK $(stat -c%s "$APK" 2>/dev/null) bytes"

$ADB shell rm -f /sdcard/hb25.mp4 >/dev/null 2>&1
$ADB shell screenrecord --bit-rate 4000000 --time-limit 240 /sdcard/hb25.mp4 > $OUT/rec.log 2>&1 &

$ADB install -r "$APK" > $OUT/install.txt 2>&1
say "INSTALL $? $(tail -2 $OUT/install.txt | tr '\n' ' ')"
$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell settings put secure enabled_accessibility_services $PKG/$PKG.BotService
$ADB shell settings put secure accessibility_enabled 1
sleep 5
$ADB shell dumpsys accessibility | grep -iE "Bound services|Enabled services" | head -2 > $OUT/a11y.txt 2>&1
say "A11Y $(head -1 $OUT/a11y.txt)"
$ADB logcat -c >/dev/null 2>&1

applog() { $ADB shell cat /sdcard/Android/data/$PKG/files/log.txt 2>/dev/null; }
shot() { $ADB exec-out screencap -p > "$OUT/$1"; }
dumpx() { $ADB shell uiautomator dump /sdcard/h.xml >/dev/null 2>&1; $ADB shell cat /sdcard/h.xml > /tmp/h.xml 2>&1; }
tap_text() {
  dumpx
  local c; c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1].lower()
try: root=ET.parse('/tmp/h.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  [ -z "$c" ] && { say "MISS $1"; return 1; }
  say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 3
}

$ADB shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 6
shot 01-app-screen.png
dumpx; $ADB shell cat /sdcard/h.xml > $OUT/01-app-screen.xml 2>&1
$ADB shell input keyevent KEYCODE_HOME; sleep 3
shot 02-panel.png
sleep 2

learned=0
for xy in "230 543" "300 543" "160 543" "86 543" "230 560" "300 560"; do
  $ADB shell input tap $xy; sleep 5
  if applog | grep -q "تعلّم «"; then learned=1; say "LEARN via $xy"; break; fi
  say "no learn after $xy: $(applog | tail -1)"
done
shot 03-learn-overlay.png
dumpx; $ADB shell cat /sdcard/h.xml > $OUT/03-learn-overlay.xml 2>&1
tap_text "تمام" || tap_text "تاني" || true
sleep 3
applog | tail -6 > $OUT/04-after-learn.txt
say "AFTER LEARN: $(tail -2 $OUT/04-after-learn.txt | tr '\n' ' ')"
shot 04-after-learn.png

dryoff=0
for xy in "160 417" "200 417" "230 417" "120 417"; do
  $ADB shell input tap $xy; sleep 4
  if applog | grep -q "dry run = false"; then dryoff=1; say "DRY OFF via $xy"; break; fi
  say "no dry toggle after $xy: $(applog | tail -1)"
done
say "DRYOFF=$dryoff"

started=0
for xy in "86 417" "60 417" "40 417"; do
  $ADB shell input tap $xy; sleep 6
  if applog | grep -q "التشغيل بدأ"; then started=1; say "START via $xy"; break; fi
  say "no start after $xy: $(applog | tail -1)"
done
say "STARTED=$started"

sleep 25
shot 05-running.png
$ADB shell dumpsys window | grep mCurrentFocus | head -2 > $OUT/06-focus.txt 2>&1
applog > $OUT/07-applog.txt
$ADB logcat -d > $OUT/08-logcat.txt 2>&1
grep -iE "huntbot" $OUT/08-logcat.txt | tail -30 > $OUT/09-logcat-matched.txt 2>&1
say "MATCH LINES: $(grep -c "تطابق" $OUT/07-applog.txt)"
grep "تطابق" $OUT/07-applog.txt | tail -10 >&3
say "APP LOG TAIL:"; tail -15 $OUT/07-applog.txt >&3

$ADB shell am force-stop $PKG >/dev/null 2>&1
$ADB shell pkill -INT screenrecord >/dev/null 2>&1
sleep 3
$ADB pull /sdcard/hb25.mp4 $OUT/hb25.mp4 > $OUT/pull-mp4.txt 2>&1
say "RECORDING $(stat -c%s $OUT/hb25.mp4 2>/dev/null) bytes"
if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  ( cd $GITHUB_WORKSPACE
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb25
    cp $OUT/*.png $OUT/*.txt $OUT/*.xml $OUT/hb25.log $OUT/hb25.mp4 hb25/ 2>/dev/null
    git add -A hb25 >/dev/null 2>&1
    git commit -qm "huntbot v2.5 proof" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot25 > $OUT/push.log 2>&1
    echo "PROOF PUSH EXIT $?" >&3 )
fi
say "HB25 DONE"
