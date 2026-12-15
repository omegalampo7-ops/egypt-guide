#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# HuntBot v2.3 proof on a real Android emulator: the accessibility permission screen, the floating
# panel after the service is enabled over adb, and one capture+match cycle with its log lines.
# Everything the run produces is published to the huntbot-proof branch: screenshots, the UI dump,
# the logcat, and a short report.
set +e
PKG=com.omega.huntbot
OUT=${OUT:-/tmp/hb}; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
exec 3>&1
exec > $OUT/huntbot.log 2>&1

say() { echo "$@" >&3; echo "$@"; }

APK=/tmp/HuntBot-v2.3.apk
curl -sSL -o "$APK" 'https://drive.usercontent.google.com/download?id=1EfBd3G2TRwHRB5iV2CX4QPzt9SLrnetZ&export=download&confirm=t'
SIZE=$(stat -c%s "$APK" 2>/dev/null)
SHA=$(sha256sum "$APK" 2>/dev/null | cut -c1-64)
say "APK SIZE $SIZE SHA $SHA"
case "$SHA" in
  1c8bc471*) : ;;
  *) say "APK HASH MISMATCH, stopping"; exit 1 ;;
esac

# Record the whole thing: he asked for a video of the bot running, not screenshots.
$ADB shell rm -f /sdcard/hb.mp4 >/dev/null 2>&1
$ADB shell screenrecord --bit-rate 4000000 --time-limit 240 /sdcard/hb.mp4 > $OUT/screenrecord.log 2>&1 &

$ADB install -r "$APK" > $OUT/install.txt 2>&1
say "INSTALL EXIT $? $(tail -2 $OUT/install.txt | tr '\n' ' ')"
$ADB logcat -c >/dev/null 2>&1

shot() { $ADB exec-out screencap -p > "$OUT/$1"; }
dump() { $ADB shell uiautomator dump /sdcard/hb.xml >/dev/null 2>&1; $ADB shell cat /sdcard/hb.xml > "$OUT/$1" 2>&1; }

# 1) the app's own permission screen
$ADB shell am start -W -n $PKG/.MainActivity > $OUT/start.txt 2>&1
say "START EXIT $? $(grep -iE 'Status|Activity' $OUT/start.txt | head -2 | tr '\n' ' ')"
sleep 6
shot 01-permission-screen.png
dump 01-permission-screen.xml

# 2) enable the accessibility service over adb, no touch needed, and confirm it from dumpsys
$ADB shell settings put secure enabled_accessibility_services $PKG/$PKG.BotService
$ADB shell settings put secure accessibility_enabled 1
sleep 5
$ADB shell dumpsys accessibility > $OUT/dumpsys-accessibility.txt 2>&1
grep -i huntbot $OUT/dumpsys-accessibility.txt | head -20 > $OUT/accessibility-proof.txt 2>&1
say "ACCESSIBILITY PROOF LINES $(grep -c . $OUT/accessibility-proof.txt)"
cat $OUT/accessibility-proof.txt >&3

# 3) the panel over the home screen
$ADB shell input keyevent KEYCODE_HOME
sleep 3
shot 02-panel.png
dump 02-panel.xml
grep -o 'text="[^"]*"' $OUT/02-panel.xml | sort -u | head -30 > $OUT/02-panel-texts.txt 2>&1
say "PANEL TEXTS:"; cat $OUT/02-panel-texts.txt >&3

# 4) one capture+match cycle: tap the learn/target control if the panel exposes it, then START
tap_text() {
  local c
  c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1].lower()
try: root = ET.parse('/tmp/hb.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  [ -z "$c" ] && return 1
  say "TAP $1 -> $c"
  $ADB shell input tap $c; sleep 3
}

dump 02b-panel-before-taps.xml
cp /sdcard/hb.xml /tmp/hb.xml 2>/dev/null
$ADB shell cat /sdcard/hb.xml > /tmp/hb.xml 2>&1
for label in "تعلّم" "تعلم" "Learn" "حدد"; do tap_text "$label" && break; done
$ADB shell cat /sdcard/hb.xml > /tmp/hb.xml 2>&1
for label in "START" "ابدأ" "بدء" "تشغيل"; do tap_text "$label" && break; done
sleep 10
shot 03-after-start.png
dump 03-after-start.xml

sleep 10
shot 04-target-app.png
sleep 10
shot 05-after-cycle.png
$ADB logcat -d > $OUT/logcat.txt 2>&1
grep -iE "تطابق|دوس|huntbot|BotService|AccessibilityNode|Exception" $OUT/logcat.txt | tail -60 > $OUT/logcat-matched.txt 2>&1
say "LOG MATCH LINES $(grep -c . $OUT/logcat-matched.txt)"
grep -iE "FATAL EXCEPTION" -A 12 $OUT/logcat.txt | tail -40 > $OUT/crash.txt 2>&1
say "CRASH LINES $(grep -c . $OUT/crash.txt)"; cat $OUT/crash.txt >&3
$ADB shell ls -l /sdcard/Download/HuntBot 2>&1 | head -10 > $OUT/device-output.txt
$ADB pull /sdcard/Download/HuntBot $OUT/device-HuntBot >/dev/null 2>&1

$ADB shell pkill -INT screenrecord >/dev/null 2>&1
sleep 3
$ADB pull /sdcard/hb.mp4 $OUT/hb.mp4 > $OUT/pull-mp4.txt 2>&1
ls -l $OUT/hb.mp4 >> $OUT/pull-mp4.txt 2>&1
say "RECORDING $(stat -c%s $OUT/hb.mp4 2>/dev/null) bytes"

# publish everything, because this run is the only place these files exist
if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  ( cd $GITHUB_WORKSPACE
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb
    cp $OUT/*.png $OUT/*.txt $OUT/*.xml $OUT/huntbot.log $OUT/hb.mp4 hb/ 2>/dev/null
    git add -A hb >/dev/null 2>&1
    git commit -qm "huntbot proof" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot-proof > $OUT/push.log 2>&1
    echo "PROOF PUSH EXIT $?" >&3 )
fi
say "HUNTBOT PROOF DONE"
