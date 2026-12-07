#!/bin/bash
# First launch on a phone that never opened the app: the terms gate, the refusal, the agreement, the
# deletion request, and that request in the owner's panel. Frames come from the installed build.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/consent.log
say() { echo "$@" >> $N; echo "$@" >&3; }
ADMIN_KEY="${ADMIN_KEY:-}"
if [ -z "$ADMIN_KEY" ] && [ -n "$GITHUB_RUN_ID" ]; then
  ADMIN_KEY=$(printf 'eg-admin-ci:%s:%s' "$GITHUB_REPOSITORY" "$GITHUB_RUN_ID" | sha256sum | cut -d' ' -f1)
fi
SIZE=$($ADB shell wm size | tr -d '\r' | sed 's/.*: //')
W=${SIZE%x*}; H=${SIZE#*x}
say "SCREEN $W x $H"
px() { python3 -c "print(int($1*$W), int($2*$H))"; }
tapr() { local c; c=$(px "$1" "$2"); $ADB shell input tap $c; sleep 3; }
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findtext() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
exact=[]; part=[]
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        if v == needle: exact.append(((b[0]+b[2])//2,(b[1]+b[3])//2))
        elif needle in v: part.append(((b[0]+b[2])//2,(b[1]+b[3])//2))
if exact: print(*exact[0]); raise SystemExit
if part: print(*part[0]); raise SystemExit
print('')
PY
}
tap() {
  local i c
  for i in 1 2 3 4 5; do
    dumpf; c=$(findtext "$1")
    if [ -n "$c" ]; then echo "TAP $1 -> $c (try $i)" >> $N; $ADB shell input tap $c; sleep 3; return 0; fi
    sleep 3
  done
  echo "MISS $1" >> $N; return 1
}
shot() {
  $ADB exec-out screencap -p > $OUT/$1
  if [ "$(stat -c%s $OUT/$1 2>/dev/null || echo 0)" -lt 20000 ]; then
    $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png $OUT/$1 >/dev/null 2>&1
  fi
  say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"
}
open_app() { $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep ${1:-14}; }

NO_ADS=1 ABI_ALL=1 ./gradlew :app:assembleDebug --console=plain > $OUT/consent-build.log 2>&1
say "BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
$ADB shell pm uninstall $PKG >> $N 2>&1
$ADB install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"
$ADB shell pm grant $PKG android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1
$ADB shell am force-stop $PKG >/dev/null 2>&1
say "PREFS before first launch: $($ADB shell run-as $PKG ls shared_prefs 2>&1 | tr '\n' ' ')"

open_app 20
$ADB shell input keyevent 4 >/dev/null 2>&1
sleep 2
dumpf
grep -q "Before you use the app" /tmp/v.xml && say "STEP the gate is the first screen" || say "STEP gate not first"
tapr 0.298 0.101
shot consent-01-gate.png
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -30 >> $N

tap "شروط الاستخدام" || say "MISS terms link"
sleep 2
shot consent-01b-terms.png
dumpf
grep -q "مراجعة محامي" /tmp/v.xml && say "STEP the terms carry the lawyer line" || say "STEP NO lawyer line"
grep -q "omegaemrat" /tmp/v.xml && say "STEP support email is omegaemrat" || say "STEP NO support email"
tap "رجوع" || tapr 0.5 0.93
sleep 3

tap "مش موافق" || tapr 0.5 0.777
sleep 3
shot consent-02-refused.png
sleep 4
PID=$($ADB shell pidof $PKG | tr -d '\r')
say "STEP after refusal the app process is '${PID}' (empty means closed)"

open_app 18
tapr 0.911 0.648
shot consent-03-ticked.png
tap "موافق" || tapr 0.5 0.708
sleep 7
shot consent-04-agreed.png
IID=$($ADB shell run-as $PKG cat shared_prefs/eg.xml 2>/dev/null | grep -o '<string name="iid">[^<]*' | sed 's/.*>//')
say "INSTALL ID $IID"
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -12 >> $N

$ADB shell input swipe 540 1700 540 900 500; sleep 3
tap "حذف بياناتي" || say "MISS delete my data"
sleep 3
shot consent-05-delete.png
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -20 >> $N
tap "ابعت طلب الحذف" || say "MISS send deletion"
sleep 6
shot consent-06-delete-sent.png

$ADB shell am force-stop $PKG; sleep 2
open_app 18
$ADB shell input swipe 540 200 540 200 1200; sleep 4
dumpf
if grep -q "مفتاح الإدارة" /tmp/v.xml; then
  KF=$(findtext "مفتاح الإدارة")
  if [ -n "$KF" ]; then
    $ADB shell input tap $KF; sleep 2
    $ADB shell input text "$ADMIN_KEY"; sleep 2
    $ADB shell input keyevent 4; sleep 2
    tap "فتح" || say "MISS open panel"
    sleep 8
    tap "حذف بيانات" || say "MISS deletion tab"
    sleep 5
    shot consent-07-admin.png
    dumpf
    grep -o 'text="[^"]*"' /tmp/v.xml | head -24 >> $N
  fi
else
  say "PANEL did not open"
fi
say DONE
