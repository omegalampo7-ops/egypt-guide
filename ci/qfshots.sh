#!/bin/bash
# قسّم الفاتورة: يثبّت الـAPK الموقّع المنشور ويصوّر أول شاشاته على إميوليتر الـCI.
# الغرض إثبات إن التطبيق بيفتح وبيشتغل قبل ما أي لينك يتبعت لحد.
set +e
PKG=com.qassem.fatoura
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/qf.log
say() { echo "$@" >> $N; echo "$@" >&3; }
adb_() { timeout 60 $ADB "$@" </dev/null; }
shot() { adb_ exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
pushout() {
  cd "$GITHUB_WORKSPACE" || return 0
  git config user.name ci; git config user.email ci@example.com
  git checkout --orphan qf-shots >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/qf-*.png $OUT/qf.log . 2>/dev/null
  git add -A; git commit -qm qf-shots >/dev/null 2>&1; git push -f origin qf-shots > $OUT/push.log 2>&1
  say "PUSH exit=$?"
}
trap pushout EXIT

curl -sSL -H "Accept: application/vnd.github.raw" \
  "https://api.github.com/repos/omegalampo7-ops/egypt-guide/contents/qassem-fatoura.apk?ref=qf-signed" -o /tmp/qf.apk
if [ "$(stat -c%s /tmp/qf.apk 2>/dev/null || echo 0)" -lt 1000000 ]; then say "DOWNLOAD failed, $(stat -c%s /tmp/qf.apk) bytes"; exit 1; fi
say "APK bytes=$(stat -c%s /tmp/qf.apk 2>/dev/null) sha=$(sha256sum /tmp/qf.apk | cut -d' ' -f1)"
adb_ shell pm uninstall $PKG >/dev/null 2>&1
adb_ install -r /tmp/qf.apk >> $N 2>&1
say "INSTALL exit=$?"
say "VERSION $(adb_ shell dumpsys package $PKG | grep -m1 versionName)"
if ! adb_ shell dumpsys package $PKG | grep -q "versionName=1.0.3"; then say "WRONG BUILD, refusing to shoot"; exit 1; fi
adb_ shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >> $N 2>&1
sleep 10
shot qf-01-launch.png
adb_ shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; adb_ shell cat /sdcard/v.xml > /tmp/v.xml 2>&1
python3 - >> $N <<'PY'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print('no ui dump'); raise SystemExit
for n in root.iter('node'):
    t=(n.get('text') or '').strip(); d=(n.get('content-desc') or '').strip()
    if t or d: print('UI:', t or d, n.get('class'), n.get('bounds'))
PY
# دوس على أول ٣ عناصر قابلة للضغط وشوف كل شاشة
for i in 1 2 3; do
  C=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: raise SystemExit
for n in root.iter('node'):
    if n.get('clickable')=='true' and (n.get('text') or n.get('content-desc')):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2, (b[1]+b[3])//2); break
PY
)
  [ -z "$C" ] && break
  adb_ shell input tap $C
  sleep 4
  shot qf-0$((i+1))-tap$i.png
  adb_ shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; adb_ shell cat /sdcard/v.xml > /tmp/v.xml 2>&1
done

# Real bill: 300 total, 4 people, 12% tip. The keyboard is closed with ESC, not BACK: BACK leaves the app
# and the next taps land on whatever is behind it, which is what put Egypt Guide's consent screen in the
# last run's frames.
adb_ shell am force-stop $PKG; sleep 1
adb_ shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >> $N 2>&1; sleep 9
dumpui() { adb_ shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; adb_ shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; python3 - >> $N <<'PY2'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print('no ui dump'); raise SystemExit
for n in root.iter('node'):
    t=(n.get('text') or '').strip()
    if t: print('BILL:', t, n.get('class'), n.get('bounds'))
PY2
}
tapfind() {
  dumpui
  C=$(python3 - "$1" "$2" <<'PY3'
import sys, re, xml.etree.ElementTree as ET
needle, mode = sys.argv[1], sys.argv[2]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    if mode=='class':
        if needle in (n.get('class') or ''):
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
        continue
    v=(n.get('text') or '')
    if needle in v:
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PY3
)
  if [ -z "$C" ]; then say "MISS $1"; return 1; fi
  adb_ shell input tap $C; say "TAP $1 at $C"; sleep 2
}
tapfind "EditText" class || say "no edit field"
adb_ shell input keyevent 123; sleep 1
for d in 1 2 3 4 5 6 7 8; do adb_ shell input keyevent 67; done
sleep 1
adb_ shell input text 300; sleep 1
# BACK closes the keyboard when it is up; it only leaves the app when nothing is focused. Check which
# happened before trusting the frame.
adb_ shell input keyevent 4; sleep 2
if ! adb_ shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1 || ! adb_ shell cat /sdcard/v.xml | grep -q "نصيب كل واحد"; then
  say "KEYBOARD BACK LEFT THE APP - relaunching"
  adb_ shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >> $N 2>&1; sleep 8
  tapfind "EditText" class || true
  adb_ shell input text 300; sleep 1
  adb_ shell input keyevent 4; sleep 2
fi
shot qf-10-typed.png
tapfind "+" || true
tapfind "+" || true
tapfind "١٢" || true
sleep 2
# The summary card sits under the keyboard; scroll the content up so the totals are on screen.
adb_ shell input swipe 540 1500 540 950 400; sleep 2
shot qf-11-bill.png
dumpui
say DONE
