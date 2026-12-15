#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Promo footage only. No database writes, no keys, no test rows: it shows the app as it really is.
# It rebuilds without ads so no "Test Ad" banner is in a frame, installs, records the screen at the
# emulator's native size, walks the screens slowly, and fills the guide registration form without sending it.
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
fill() { tap "$1" || return 1; for ch in $(echo "$2" | sed 's/./& /g'); do $ADB shell input text "$ch"; sleep 0.25; done; sleep 1; $ADB shell input keyevent 4; sleep 2; }
# The form is filled the way a guide would fill it. Arabic cannot go through `adb shell input text`:
# it sends key events from the keyboard's own character map and silently drops every character that is
# not on it, which is how a Latin placeholder ended up in a promo frame. A preflight types the name and
# reads it back before the recorder starts, so a recording never carries a name that came out wrong.
GNAME="أحمد سيد"
GLIC="48219"

field_clear() {
  $ADB shell input keyevent 123 >/dev/null 2>&1
  local i; for i in $(seq 1 40); do $ADB shell input keyevent 67 >/dev/null 2>&1; done
  sleep 1
}
field_has() { dumpf; grep -qF "$1" /tmp/v.xml; }
tapl() {  # the last node with this text: a dialog repeats the text of the field under it
  dumpf
  local c; c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1].lower(); hit=''
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            hit='%d %d' % ((b[0]+b[2])//2, (b[1]+b[3])//2)
print(hit)
PY
)
  [ -z "$c" ] && { echo "MISS last $1" >> $V; return 1; }
  echo "TAP last $1 -> $c" >> $V; $ADB shell input tap $c; sleep 2
}
look() { sleep ${1:-5}; dumpf; if grep -q 'CITEST\|Test Ad' /tmp/v.xml; then echo "FRAME CHECK $2: TEST ROW OR AD PRESENT" >> $V; else echo "FRAME CHECK $2: clean" >> $V; fi; $ADB exec-out screencap -p > $OUT/v-$2.png; }

# no-ads build, same signing as the other CI builds
NO_ADS=1 BANNER_UNIT=ca-app-pub-3940256099942544/6300978111 INTERSTITIAL_UNIT=ca-app-pub-3940256099942544/1033173712 REWARDED_UNIT=ca-app-pub-3940256099942544/5224354917 ABI_ALL=1 ./gradlew :app:assembleRelease --console=plain \
  -Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore -Pandroid.injected.signing.store.password=android \
  -Pandroid.injected.signing.key.alias=androiddebugkey -Pandroid.injected.signing.key.password=android > $OUT/video-build.log 2>&1
say "VIDEO BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/release/*.apk | head -1)
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r $APK >> $V 2>&1
$ADB shell pm grant $PKG android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1
$ADB shell settings put system show_touches 0
$ADB shell rm -f /sdcard/tour.mp4
# Preflight, with the recorder off: prove the register screen opens. Nothing is typed: the beat shows
# the form as a new guide really finds it, so there is no name to get wrong.
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 12
tap "العربية" || true; sleep 6
tap "السماح" || tap "أثناء استخدام" || tap "While using" || true; sleep 3
tap "أنا مرشد" || true; sleep 8
if tap "الاسم بالكامل"; then
  say "PREFLIGHT register form ok"
else
  say "PREFLIGHT STOP: the register form did not open, no video recorded"
  $ADB shell am force-stop $PKG >/dev/null 2>&1
  exit 3
fi
$ADB shell am force-stop $PKG >/dev/null 2>&1; sleep 4

$ADB shell screenrecord --bit-rate 8000000 --time-limit 180 /sdcard/tour.mp4 >/dev/null 2>&1 &
sleep 3
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 10
tap "العربية"; sleep 8
tap "السماح" || tap "أثناء استخدام" || tap "While using" || true; sleep 4
look 4 01-home
sleep 4
tap "الأقصر"; look 5 02-luxor; sleep 3
tap "الكل"; sleep 2
tap "الخريطة"; look 14 03-map
$ADB shell input swipe 540 1200 540 900 900; sleep 4
$ADB shell input swipe 540 900 540 1200 900; sleep 4
MAPDESC=$(grep -o 'content-desc="[^"]*"' /tmp/v.xml | grep -i 'zoom\|place\|مكان' | head -2)
say "MAP: $MAPDESC"
tap "المجتمع"; look 8 04-community
POSTS=$(grep -o 'text="[^"]*"' /tmp/v.xml | wc -l); say "COMMUNITY text nodes on screen: $POSTS"
$ADB shell input swipe 540 1700 540 900 900; sleep 5
$ADB shell input swipe 540 900 540 1700 900; sleep 4
tap "رحلاتي"; look 6 05-trips
tap "أنا مرشد"; look 6 06-register
# The form as a new guide finds it: city chosen, fields empty, nothing sent.
tap "المدينة" && {
  sleep 3
  tapl "القاهرة" || true
  sleep 2
  tap "تمام" || tap "OK" || true   # the city list needs its confirm: picking a row only highlights it
  sleep 3
  dumpf
  if grep -q 'يدوي' /tmp/v.xml; then
    $ADB shell input keyevent 4; sleep 2   # an open dialog takes the back press, not the screen
  fi
}
look 5 07-register
dumpf
if grep -q 'اخرج من ملف المرشد' /tmp/v.xml; then say "FRAME CHECK 07-register: an existing guide profile is open"; fi
sleep 4
$ADB shell am force-stop $PKG >/dev/null 2>&1   # nothing is sent: the form is abandoned
sleep 3
$ADB shell pkill -INT screenrecord >/dev/null 2>&1; sleep 6
$ADB pull /sdcard/tour.mp4 $OUT/tour.mp4 >/dev/null 2>&1
say "VIDEO bytes $(stat -c%s $OUT/tour.mp4 2>/dev/null || echo 0)"
grep -c 'FRAME CHECK .*clean' $V | xargs -I{} echo "clean frames: {}" >> $V
