#!/bin/bash
# First launch on a phone that never opened the app: the terms gate, the refusal, the agreement, and
# the deletion request that follows it. Every frame is taken from the installed build.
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
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findtext() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    if needle in (n.get('text') or '') or needle in (n.get('content-desc') or ''):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
}
tap() {
  local i c
  for i in 1 2 3; do
    dumpf; c=$(findtext "$1")
    if [ -n "$c" ]; then echo "TAP $1 -> $c (try $i)" >> $N; $ADB shell input tap $c; sleep 3; return 0; fi
    sleep 3
  done
  echo "MISS $1" >> $N; return 1
}
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 taken"; }
open_app() { $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep ${1:-14}; }

NO_ADS=1 ABI_ALL=1 ./gradlew :app:assembleDebug --console=plain > $OUT/consent-build.log 2>&1
say "BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r $APK >> $N 2>&1
$ADB shell pm grant $PKG android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1
$ADB shell am force-stop $PKG >/dev/null 2>&1
say "PREFS before first launch: $($ADB shell run-as $PKG ls shared_prefs 2>&1 | tr '\n' ' ')"

open_app 18
tap "السماح" || tap "Allow" || true
sleep 2
# the gate is the first thing on a phone that never agreed
dumpf
grep -q "قبل ما تستخدم التطبيق" /tmp/v.xml && say "STEP gate is the first screen" || say "STEP gate NOT first: $(grep -o 'text="[^"]*"' /tmp/v.xml | head -6 | tr '\n' ' ')"
tap "العربية" || true
sleep 2
shot consent-01-gate.png
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -22 >> $N

# the terms themselves, in the app, with the line that says they wait for a lawyer
tap "شروط الاستخدام" || say "MISS the terms link"
sleep 3
shot consent-01b-terms.png
dumpf
grep -q "مراجعة محامي" /tmp/v.xml && say "STEP the terms carry the lawyer line" || say "STEP the lawyer line is NOT on the terms screen"
grep -q "omegaemrat" /tmp/v.xml && say "STEP the support email is omegaemrat" || say "STEP the support email is not on the terms screen"
tap "رجوع" || true
sleep 2

# refusing closes the app
tap "مش موافق" || say "MISS refuse"
sleep 3
shot consent-02-refused.png
sleep 3
PID=$($ADB shell pidof $PKG | tr -d '\r')
say "STEP after refusal the app process is: '${PID}' (empty means closed)"
$ADB shell dumpsys activity activities 2>/dev/null | grep -c "com.egyptguide.app" >> $N

# opening it again asks again
open_app 16
dumpf
grep -q "قبل ما تستخدم التطبيق" /tmp/v.xml && say "STEP gate shows again after a refusal" || say "STEP gate did not come back"
tap "أقرأت شروط الاستخدام" || say "MISS the checkbox"
sleep 2
shot consent-03-ticked.png
tap "موافق" || say "MISS agree"
sleep 6
shot consent-04-agreed.png
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -12 >> $N
IID=$($ADB shell run-as $PKG cat shared_prefs/eg.xml 2>/dev/null | grep -o '<string name="iid">[^<]*' | sed 's/.*>//')
say "INSTALL ID $IID"

# the deletion path sits in the help card
$ADB shell input swipe 540 1600 540 900 500; sleep 2
tap "حذف بياناتي" || say "MISS delete my data"
sleep 3
shot consent-05-delete.png
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -16 >> $N
tap "ابعت طلب الحذف" || say "MISS send deletion request"
sleep 5
shot consent-06-delete-sent.png

# and it reaches the owner's panel
$ADB shell am force-stop $PKG; sleep 2
open_app 16
$ADB shell input swipe 540 145 540 145 1200; sleep 4
dumpf
if grep -q "مفتاح الإدارة" /tmp/v.xml; then
  KEYFIELD=$(findtext "مفتاح الإدارة")
  if [ -n "$KEYFIELD" ]; then
    $ADB shell input tap $KEYFIELD; sleep 2
    $ADB shell input text "$ADMIN_KEY"; sleep 2
    $ADB shell input keyevent 4; sleep 2
    tap "فتح" || say "MISS open panel"
    sleep 8
    tap "حذف بيانات" || say "MISS deletion tab"
    sleep 5
    shot consent-07-admin.png
    dumpf
    grep -o 'text="[^"]*"' /tmp/v.xml | head -20 >> $N
  fi
else
  say "PANEL did not open"
fi
say "DONE"
