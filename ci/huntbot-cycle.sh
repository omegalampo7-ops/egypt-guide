#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# HuntBot v2.3: a real capture, match and tap cycle, driven from adb.
# The panel is FLAG_SECURE, so it cannot be read by uiautomator and does not appear in a capture.
# Its bounds are known from the previous recording, so it is driven by coordinates, and every step
# is checked against the app's own log file instead of against a screenshot.
set +e
PKG=com.omega.huntbot
OUT=${OUT:-/tmp/hb2}; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
exec 3>&1
exec > $OUT/cycle.log 2>&1
say() { echo "$@" >&3; echo "$@"; }

APK=/tmp/HuntBot-v2.3.apk
curl -sSL -o "$APK" 'https://drive.usercontent.google.com/download?id=1EfBd3G2TRwHRB5iV2CX4QPzt9SLrnetZ&export=download&confirm=t'
SHA=$(sha256sum "$APK" | cut -c1-64); say "APK $SHA"
case "$SHA" in 1c8bc471*) : ;; *) say "HASH MISMATCH"; exit 1 ;; esac

# record the whole cycle
$ADB shell rm -f /sdcard/hb2.mp4 >/dev/null 2>&1
$ADB shell screenrecord --bit-rate 4000000 --time-limit 240 /sdcard/hb2.mp4 > $OUT/rec.log 2>&1 &

$ADB install -r "$APK" > $OUT/install.txt 2>&1; say "INSTALL $?"
$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell settings put secure enabled_accessibility_services $PKG/$PKG.BotService
$ADB shell settings put secure accessibility_enabled 1
sleep 4
$ADB shell dumpsys accessibility | grep -i "Bound services\|Enabled services" > $OUT/a11y.txt 2>&1
say "A11Y: $(head -2 $OUT/a11y.txt | tr '\n' ' ')"
$ADB logcat -c >/dev/null 2>&1

applog() { $ADB shell cat /sdcard/Android/data/$PKG/files/log.txt 2>/dev/null | tail -25; }

# target screen for the cycle: a plain app screen with real buttons on it
$ADB shell am start -n com.android.settings/.Settings >/dev/null 2>&1; sleep 6
$ADB exec-out screencap -p > $OUT/30-target.png
$ADB shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 3
$ADB shell input keyevent KEYCODE_BACK; sleep 3
$ADB exec-out screencap -p > $OUT/31-panel-over-target.png

top() { $ADB shell dumpsys activity activities | grep -m1 "topResumedActivity" ; }

# 1) open calibration: probe the second panel row, left to right, until CalibrationActivity is on top
cal=0
$ADB shell am start -n $PKG/.CalibrationActivity >/dev/null 2>&1; sleep 3
if top | grep -qi Calibration; then cal=1; say "CALIBRATION OPEN directly"; fi
for xy in "86 543" "160 543" "240 543" "86 560" "160 560"; do
  [ "$cal" = "1" ] && break
  $ADB shell input tap $xy; sleep 4
  if top | grep -qi Calibration; then cal=1; say "CALIBRATION OPEN via $xy"; break; fi
  say "no calibration after $xy ($(top))"
done
$ADB exec-out screencap -p > $OUT/32-calibration.png
dump() { $ADB shell uiautomator dump /sdcard/c.xml >/dev/null 2>&1; $ADB shell cat /sdcard/c.xml > "$OUT/$1" 2>&1; }
tap_text() {
  $ADB shell uiautomator dump /sdcard/c.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/c.xml > /tmp/c.xml 2>&1
  local c; c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1].lower()
try: root=ET.parse('/tmp/c.xml').getroot()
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

if [ "$cal" = "1" ]; then
  dump 33-calibration.xml
  tap_text "التقط الشاشة دلوقتي" || true
  sleep 3
  $ADB exec-out screencap -p > $OUT/34-calibration-shot.png
  dump 35-after-grab.xml
  # tap a real button on the captured image: the middle of the image area
  $ADB shell input tap 540 1300; sleep 3
  tap_text "تمام" || tap_text "احفظ" || tap_text "حفظ" || true
  sleep 3
  $ADB exec-out screencap -p > $OUT/36-after-save.png
  dump 37-after-save.xml
  say "TEMPLATES: $(applog | grep -i قالب | tail -3 | tr '\n' ' ')"
  $ADB shell input keyevent KEYCODE_BACK; sleep 3
fi

# 2) START: probe the first panel row
$ADB shell am start -n com.android.settings/.Settings >/dev/null 2>&1; sleep 5
started=0
for xy in "86 417" "160 417" "240 417" "86 430" "160 430"; do
  $ADB shell input tap $xy; sleep 6
  if applog | grep -q "التشغيل بدأ"; then started=1; say "START via $xy"; break; fi
  say "no start after $xy: $(applog | tail -2 | tr '\n' ' ')"
done
sleep 12
$ADB exec-out screencap -p > $OUT/38-running.png
$ADB shell dumpsys window | grep -E "mCurrentFocus" | head -2 > $OUT/39-focus.txt 2>&1
applog > $OUT/40-applog.txt
$ADB logcat -d > $OUT/41-logcat.txt 2>&1
grep -iE "huntbot|BotService|AccessibilityNode" $OUT/41-logcat.txt | tail -40 > $OUT/42-logcat-matched.txt 2>&1
say "STARTED=$started TEMPLATES=$(applog | grep -ci قالب)"
say "APP LOG:"; applog >&3

# 3) stop it so the run ends clean, then publish everything
$ADB shell am broadcast -a $PKG.STOP >/dev/null 2>&1
$ADB shell pkill -INT screenrecord >/dev/null 2>&1
sleep 2
$ADB pull /sdcard/hb2.mp4 $OUT/hb2.mp4 > $OUT/pull-mp4.txt 2>&1
say "RECORDING $(stat -c%s $OUT/hb2.mp4 2>/dev/null) bytes"
if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  ( cd $GITHUB_WORKSPACE
    git config user.name ci; git config user.email ci@example.com
    mkdir -p hb2
    cp $OUT/*.png $OUT/*.txt $OUT/*.xml $OUT/cycle.log $OUT/hb2.mp4 hb2/ 2>/dev/null
    git add -A hb2 >/dev/null 2>&1
    git commit -qm "huntbot cycle" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/huntbot-cycle > $OUT/push.log 2>&1
    echo "PROOF PUSH EXIT $?" >&3 )
fi
say "CYCLE DONE"
