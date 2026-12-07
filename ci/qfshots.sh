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

curl -sSL -o /tmp/qf.apk https://raw.githubusercontent.com/omegalampo7-ops/egypt-guide/qf-signed/qassem-fatoura.apk
say "APK bytes=$(stat -c%s /tmp/qf.apk 2>/dev/null) sha=$(sha256sum /tmp/qf.apk | cut -d' ' -f1)"
adb_ shell pm uninstall $PKG >/dev/null 2>&1
adb_ install -r /tmp/qf.apk >> $N 2>&1
say "INSTALL exit=$?"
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

# Real bill: 300 total, 4 people, 12% tip. Fresh start, then type, tap, shoot.
adb_ shell am force-stop $PKG; sleep 1
adb_ shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >> $N 2>&1; sleep 8
adb_ shell input tap 540 600; sleep 1
adb_ shell input text 300; sleep 1
adb_ shell input keyevent 4; sleep 2
shot qf-10-typed.png
dumpui() { adb_ shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; adb_ shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; python3 - >> $N <<'PY2'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print('no ui dump'); raise SystemExit
for n in root.iter('node'):
    t=(n.get('text') or '').strip()
    if t: print('BILL:', t, n.get('bounds'))
PY2
}
dumpui
for k in 1 2 3; do adb_ shell input tap 642 936; sleep 1; done
adb_ shell input tap 458 1167; sleep 2
shot qf-11-bill.png
dumpui
say DONE
