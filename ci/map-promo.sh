#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Promo footage of the map tab and the register tab in one session, so the clock in the status bar is
# the same from the first frame to the last. Read-only: nothing is typed into a field that writes,
# nothing is sent, no key, no database row.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
V=$OUT/video.log
say() { echo "$@" >> $V; echo "$@" >&3; }
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
tap() {
  dumpf
  local c; c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1].lower()
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  [ -z "$c" ] && { echo "MISS $1" >> $V; return 1; }
  echo "TAP $1 -> $c" >> $V; $ADB shell input tap $c; sleep 2
}
mapstat() { dumpf; grep -o 'zoom=[^"]*' /tmp/v.xml | head -1; }
field() { echo "$1" | sed -n "s/.*$2=\([^ ]*\).*/\1/p"; }
look() { sleep ${1:-4}; dumpf; if grep -q 'CITEST\|Test Ad' /tmp/v.xml; then echo "FRAME CHECK $2: TEST ROW OR AD PRESENT" >> $V; else echo "FRAME CHECK $2: clean" >> $V; fi; $ADB exec-out screencap -p > $OUT/v-$2.png; say "FRAME $2 taken"; }

NO_ADS=1 ABI_ALL=1 ./gradlew :app:assembleRelease --console=plain \
  -Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore -Pandroid.injected.signing.store.password=android \
  -Pandroid.injected.signing.key.alias=androiddebugkey -Pandroid.injected.signing.key.password=android > $OUT/promo-build.log 2>&1
say "PROMO BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/release/*.apk | head -1)
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r $APK >> $V 2>&1
$ADB shell pm grant $PKG android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1
$ADB shell settings put system show_touches 0
$ADB shell rm -f /sdcard/promo.mp4

$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 14
tap "العربية" || true; sleep 8
tap "السماح" || tap "أثناء استخدام" || tap "While using" || true; sleep 4

$ADB shell screenrecord --bit-rate 8000000 --time-limit 180 /sdcard/promo.mp4 >/dev/null 2>&1 &
sleep 3

# The bottom bar is tapped by its own position, not by a text lookup: after the language switch the
# first UI dump can be a half-laid-out frame, and a tap on those bounds lands in the middle of a list.
# Every switch is then verified by reading the screen it should have opened, and retried if it did not.
nav() {  # x y map|reg
  local x=$1 y=$2 want=$3 i
  for i in 1 2 3 4; do
    $ADB shell input tap $x $y; sleep 7
    if [ "$want" = map ]; then
      [ -n "$(mapstat)" ] && { say "NAV map ok try $i"; return 0; }
    else
      dumpf
      grep -q 'سجل كمرشد' /tmp/v.xml && { say "NAV reg ok try $i"; return 0; }
    fi
    say "NAV $want retry $i"
  done
  say "NAV $want FAILED"
  return 1
}

# ---- the map tab ----
nav 757 2180 map
sleep 10
say "MAP start $(mapstat)"
# 1. a slow pan with the pins on screen
$ADB shell input swipe 540 1400 540 900 1400; sleep 1
$ADB shell input swipe 540 900 540 1400 1400; sleep 2
look 3 map-01-pan
# 2. one category filter
tap "آثار"; sleep 3
look 3 map-02-filter
say "MAP filtered $(mapstat)"
tap "الكل" || true; sleep 3
# 3. zoom on a city, by pressing the cluster the map says is biggest
for i in 1 2 3 4 5; do
  LINE=$(mapstat); Z=$(field "$LINE" zoom); C0=$(field "$LINE" c0)
  [ -z "$C0" ] && break
  awk -v z="$Z" 'BEGIN{exit !(z+0>=8)}' && break
  say "MAP tap cluster $C0 from zoom=$Z"
  $ADB shell input tap ${C0%,*} ${C0#*,}; sleep 4
done
sleep 1
look 3 map-03-zoom
say "MAP zoomed $(mapstat)"
# 4. a single pin, opened and closed
P1=$(field "$(mapstat)" p1); P1=${P1%%|*}
case "$P1" in
  ""|none) say "MAP no single place on screen for the card beat" ;;
  *)
    say "MAP tap place $P1"
    $ADB shell input tap ${P1%,*} ${P1#*,}; sleep 4
    look 3 map-04-card
    tap "إغلاق" || true; sleep 2 ;;
esac

# ---- the register tab, same session, same app process ----
nav 108 2180 reg
sleep 2
look 3 reg-01-form
tap "المدينة"; sleep 3
look 3 reg-02-city
$ADB shell input swipe 540 1450 540 1050 700; sleep 3
look 3 reg-02b-city-scroll
tap "إلغاء" || true; sleep 3
for i in 1 2 3 4; do
  dumpf
  grep -q 'رقم رخصة المرشد' /tmp/v.xml && break
  $ADB shell input swipe 540 1700 540 900 500; sleep 2
done
sleep 1
look 3 reg-03-licence
sleep 2
$ADB shell pkill -INT screenrecord >/dev/null 2>&1; sleep 6
$ADB pull /sdcard/promo.mp4 $OUT/tour.mp4 >/dev/null 2>&1
say "VIDEO bytes $(stat -c%s $OUT/tour.mp4 2>/dev/null || echo 0)"
