#!/bin/bash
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

$ADB shell screenrecord --bit-rate 8000000 --time-limit 220 /sdcard/promo.mp4 >/dev/null 2>&1 &
sleep 3

tap "الخريطة" || say "MISS the map tab"
sleep 16
say "MAP start $(mapstat)"
$ADB shell input swipe 540 1300 540 800 1200; sleep 1
$ADB shell input swipe 540 800 540 1300 1200; sleep 3
look 3 map-01-pan
tap "آثار"; sleep 4
look 3 map-02-filter
say "MAP filtered $(mapstat)"
tap "الكل" || true; sleep 3
for i in 1 2 3 4 5; do
  LINE=$(mapstat); Z=$(field "$LINE" zoom); C0=$(field "$LINE" c0)
  [ -z "$C0" ] && break
  awk -v z="$Z" 'BEGIN{exit !(z+0>=8)}' && break
  say "MAP tap cluster $C0 from zoom=$Z"
  $ADB shell input tap ${C0%,*} ${C0#*,}; sleep 5
done
sleep 2
look 3 map-03-zoom
say "MAP zoomed $(mapstat)"
P1=$(field "$(mapstat)" p1); P1=${P1%%|*}
if [ -n "$P1" ]; then
  say "MAP tap place $P1"
  $ADB shell input tap ${P1%,*} ${P1#*,}; sleep 4
  look 3 map-04-card
  tap "إغلاق" || true; sleep 3
else
  say "MAP no single place on screen for the card beat"
fi

tap "أنا مرشد" || say "MISS the register tab"; sleep 8
look 4 reg-01-form
tap "المدينة"; sleep 3
look 3 reg-02-city
$ADB shell input swipe 540 1500 540 1100 700; sleep 3
look 3 reg-02b-city-scroll
tap "إلغاء" || true; sleep 3
for i in 1 2 3 4; do
  dumpf
  grep -q 'رقم رخصة المرشد' /tmp/v.xml && break
  $ADB shell input swipe 540 1700 540 900 500; sleep 2
done
sleep 2
look 3 reg-03-licence
sleep 2
$ADB shell pkill -INT screenrecord >/dev/null 2>&1; sleep 6
$ADB pull /sdcard/promo.mp4 $OUT/tour.mp4 >/dev/null 2>&1
say "VIDEO bytes $(stat -c%s $OUT/tour.mp4 2>/dev/null || echo 0)"
