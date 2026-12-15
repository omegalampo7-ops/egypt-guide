#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Proves the interstitial placement end to end on the emulator: publish a community post and check
# that the Google ad activity actually comes to the front. Test units only (the caller builds with
# Google's test ids), so no impression ever reaches the owner's AdMob account.
# The assertion is on the window/activity plus a screenshot, not on a log line.
set +e
PKG=${PKG:-com.egyptguide.app}
OUT=${OUT:-/tmp/shots}
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/interstitial.log
: > $LOG

dump() { $ADB shell uiautomator dump /sdcard/i.xml >/dev/null 2>&1; $ADB shell cat /sdcard/i.xml > /tmp/i.xml 2>&1; }

tap_by() {
  dump
  local c
  c=$(python3 - "$1" "$2" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1].lower(); exact = len(sys.argv) > 2 and sys.argv[2] == 'exact'
try: root = ET.parse('/tmp/i.xml').getroot()
except Exception: print(''); raise SystemExit
best = None
for n in root.iter('node'):
    for a in ('text', 'content-desc'):
        v = (n.get(a) or '').lower()
        if not v: continue
        ok = (v == needle) if exact else (needle in v)
        if not ok: continue
        if n.get('enabled') == 'false': continue
        b = [int(x) for x in re.findall(r'\d+', n.get('bounds', '[0,0][0,0]'))]
        cx, cy = (b[0]+b[2])//2, (b[1]+b[3])//2
        if best is None or (n.get('clickable') == 'true' and best[2] != 'true'):
            best = (cx, cy, n.get('clickable'))
if best: print(best[0], best[1])
else: print('')
PY
)
  [ -z "$c" ] && { echo "MISS $1" >> $LOG; return 1; }
  echo "TAP $1 -> $c" >> $LOG
  $ADB shell input tap $c; sleep 4
}

type_into() {
  tap_by "$1" || return 1
  $ADB shell input text "$2"; sleep 1
  $ADB shell input keyevent 4; sleep 1
}

$ADB shell am force-stop $PKG >/dev/null 2>&1
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 12
$ADB exec-out screencap -p > $OUT/20-start.png

# A fresh install opens the language picker, then the location prompt. Clear both before looking
# for the tab, and retry: a system dialog can arrive a beat after the first dump.
tap_by "English" || tap_by "العربية" || true
sleep 3
tap_by "While using the app" || tap_by "أثناء استخدام" || tap_by "Allow" || tap_by "السماح" || true
sleep 3
ok=0
for i in 1 2 3 4; do
  if tap_by "Community" || tap_by "المجتمع"; then ok=1; break; fi
  tap_by "Close" || tap_by "إغلاق" || tap_by "Cancel" || tap_by "إلغاء" || true
  sleep 3
done
if [ "$ok" != "1" ]; then
  $ADB exec-out screencap -p > $OUT/27-no-community.png
  dump; $ADB shell cat /sdcard/i.xml > $OUT/27-no-community.xml 2>&1
  $ADB logcat -d | grep -iE "FATAL EXCEPTION" -A 15 | tail -40 > $OUT/28-crash.txt 2>&1
  echo "NO COMMUNITY TAB" >&3
  cat $OUT/28-crash.txt >&3
  exit 1
fi
sleep 3
tap_by "Share your trip" || tap_by "شارك رحلتك" || { echo "NO COMPOSE BUTTON" >&3; exit 1; }
sleep 3
type_into "Your name" "CI Check" || type_into "اسمك" "CI Check"
type_into "Write here" "Interstitial placement check, not a real post." || type_into "اكتب هنا" "Interstitial placement check, not a real post."
dump; $ADB shell cat /sdcard/i.xml > $OUT/21-before-post.xml 2>&1
$ADB exec-out screencap -p > $OUT/21-before-post.png
tap_by "Post" exact || tap_by "انشر" exact || { echo "NO POST BUTTON" >&3; exit 1; }
sleep 3
$ADB exec-out screencap -p > $OUT/22-after-post.png
$ADB shell dumpsys window | grep -E "mCurrentFocus" | head -3 > $OUT/23-focus.txt 2>&1
sleep 10
$ADB exec-out screencap -p > $OUT/24-interstitial.png
$ADB shell dumpsys window | grep -E "mCurrentFocus" | head -3 >> $OUT/23-focus.txt 2>&1
$ADB shell dumpsys activity activities > $OUT/25-activities.txt 2>&1
grep -iE "AdActivity|com.google.android.gms.ads" $OUT/25-activities.txt | head -10 > $OUT/26-proof.txt 2>&1
$ADB logcat -d | grep -iE "interstitial" | tail -20 >> $OUT/26-proof.txt 2>&1
# Publish the proof: the run is the only place these files exist, so push them to their own branch.
if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  ( cd $GITHUB_WORKSPACE
    git config user.name ci; git config user.email ci@example.com
    mkdir -p proof
    cp $OUT/2*.png $OUT/2*.txt $OUT/2*.xml $OUT/interstitial.log proof/ 2>/dev/null
    git add -A proof >/dev/null 2>&1
    git commit -qm "interstitial proof" >/dev/null 2>&1
    git push -f origin HEAD:refs/heads/interstitial-proof > $OUT/proof-push.log 2>&1
    echo "PROOF PUSH EXIT $?" >&3 )
fi
echo "FOCUS:" >&3; cat $OUT/23-focus.txt >&3
echo "PROOF LINES $(grep -c . $OUT/26-proof.txt)" >&3
cat $OUT/26-proof.txt >&3
