#!/bin/bash
# Store screenshots for OPPO: five screens, Arabic, captured at exactly 1080x1920 so they can go up
# without cropping or letterboxing. Same release variant as the store APK (test ad units, CI key).
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/counter.log
say() { echo "$@" >> $N; echo "$@" >&3; }
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findtext() {
  python3 - "$1" <<'PYF'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    if needle in (n.get('text') or '') or needle in (n.get('content-desc') or ''):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PYF
}
tap() {
  local i c
  for i in 1 2 3; do
    dumpf; c=$(findtext "$1")
    if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 3; return 0; fi
    sleep 3
  done
  say "MISS $1"; return 1
}
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 $(stat -c%s $OUT/$1 2>/dev/null) bytes"; }
texts() { dumpf; say "TEXTS:"; grep -o 'text="[^"]*"' /tmp/v.xml | sed 's/text=//' | head -30 >> $N; }
close_ad() { tap "إغلاق" || tap "Close" || true; }
accept_gate() {  # the consent card covers the whole first screen: three boxes, then the button
  dumpf
  local coords
  coords=$(python3 - <<'PYG'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: raise SystemExit
out=[]
for n in root.iter('node'):
    cls=(n.get('class') or ''); chk=(n.get('checkable') or '')
    if ('CheckBox' in cls or chk=='true') and (n.get('checked') or 'false')!='true':
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        out.append((b[1], (b[0]+b[2])//2, (b[1]+b[3])//2))
out.sort()
print(' '.join('%d,%d' % (x,y) for _,x,y in out))
PYG
)
  say "UNCHECKED BOXES: ${coords:-none}"
  for c in $coords; do
    $ADB shell input tap ${c/,/ }; sleep 2
  done
  tap "موافق، يلا نبدأ" || say "MISS the consent button"
  sleep 4
}
setlang() {
  cat > /tmp/eg.xml <<XML
<?xml version='1.0' encoding='utf-8' standalone='yes' ?>
<map>
    <string name="lang">$1</string>
    <boolean name="lp" value="true" />
    <string name="tkey">CITESTTOURISTKEY1234</string>
    <string name="consent">gate-1.0</string>
</map>
XML
  $ADB push /tmp/eg.xml /data/local/tmp/eg.xml >/dev/null 2>&1
  $ADB shell "mkdir -p /data/data/$PKG/shared_prefs" >/dev/null 2>&1
  $ADB shell "cp /data/local/tmp/eg.xml /data/data/$PKG/shared_prefs/eg.xml" >/dev/null 2>&1
  local U; U=$($ADB shell stat -c %u /data/data/$PKG 2>/dev/null | tr -d '\r')
  $ADB shell "chown $U:$U /data/data/$PKG/shared_prefs/eg.xml" >/dev/null 2>&1
  $ADB shell "chmod 660 /data/data/$PKG/shared_prefs/eg.xml" >/dev/null 2>&1
  say "PREFS $1 uid=$U -> $($ADB shell cat /data/data/$PKG/shared_prefs/eg.xml 2>/dev/null | tr -d '\r' | grep -c 'name=\"lang\"')"
}

BANNER_UNIT=ca-app-pub-3940256099942544/6300978111 INTERSTITIAL_UNIT=ca-app-pub-3940256099942544/1033173712 REWARDED_UNIT=ca-app-pub-3940256099942544/5224354917 ABI_ALL=1 ./gradlew assembleRelease --console=plain \
  -Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore \
  -Pandroid.injected.signing.store.password=android \
  -Pandroid.injected.signing.key.alias=androiddebugkey \
  -Pandroid.injected.signing.key.password=android > $OUT/counter-build.log 2>&1
say "BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/release/*.apk 2>/dev/null | head -1)
say "APK $APK"
$ADB root >/dev/null 2>&1; sleep 4; $ADB wait-for-device
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r $APK >> $N 2>&1
$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell pm grant $PKG android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1
$ADB shell am force-stop $PKG >/dev/null 2>&1

$ADB shell wm size 1080x1920 >/dev/null 2>&1
say "WM SIZE $($ADB shell wm size | tr -d '\r')"

setlang ar
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
sleep 16
tap "السماح" || true
close_ad
accept_gate
sleep 3
shot store-01-guides.png
tap "الخريطة" || say "MISS the map tab"; sleep 22; close_ad; sleep 3
shot store-02-map.png
tap "المجتمع" || say "MISS community"; sleep 8; close_ad; sleep 2
shot store-03-community.png
tap "رحلاتي" || say "MISS trips"; sleep 8; close_ad; sleep 2
shot store-04-trips.png
tap "أنا مرشد" || say "MISS i-am-a-guide"; sleep 8; close_ad; sleep 2
shot store-05-guide.png
texts
say "STORE FRAMES DONE"
