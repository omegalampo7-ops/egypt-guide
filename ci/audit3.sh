#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# The Arabic audit, with every adb call on a timeout and every step printed to the job log, so a dead
# emulator shows up as a named step instead of eighteen silent minutes. Also prints the launch crash
# lines the release build produced, which the previous run counted but never showed.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/audit3.log
say() { echo "$@" >> $N; echo "$@" >&3; }
adb_() { timeout 40 $ADB "$@" ; }
dumpf() { adb_ shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; adb_ shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findnode() { python3 - "$1" "$2" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]; mode=sys.argv[2]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
exact=[]; part=[]; cls=[]
for n in root.iter('node'):
    b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    c=((b[0]+b[2])//2,(b[1]+b[3])//2)
    if mode=='class':
        if needle in (n.get('class') or ''): cls.append(c)
        continue
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if v == needle: exact.append(c)
        elif needle in v: part.append(c)
out = cls if mode=='class' else (exact or part)
print(*out[0]) if out else print('')
PY
}
tapw() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then adb_ shell input tap $c; sleep 2; say "TAP ok $1"; return 0; fi; sleep 1; done; say "MISS $1"; return 1; }
tapclass() { local i c; for i in 1 2 3; do dumpf; c=$(findnode "$1" class); if [ -n "$c" ]; then adb_ shell input tap $c; sleep 2; say "TAP class $1"; return 0; fi; sleep 1; done; say "MISS class $1"; return 1; }
waitfor() { local i; for i in $(seq 1 $2); do dumpf; grep -q "$1" /tmp/v.xml && return 0; sleep 2; done; return 1; }
shot() { adb_ exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
inventory() { dumpf; python3 - /tmp/v.xml "$1" <<'PY'
import sys, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
texts=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip(); d=(n.get('content-desc') or '').strip(); cls=(n.get('class') or '')
    if t: texts.append('T:'+t)
    elif d: texts.append('D:'+d[:60])
    if 'EditText' in cls: texts.append('FIELD')
print(sys.argv[2]+' :: '+' | '.join(texts[:100]))
PY
}
settle() { tapw "Don't allow" >/dev/null 2>&1; sleep 1; tapw "Allow" >/dev/null 2>&1; sleep 1; tapw "OK" >/dev/null 2>&1; sleep 2; tapw "OK" >/dev/null 2>&1; sleep 1; }
pushout() {
  cd "$GITHUB_WORKSPACE" || return 0
  git config user.name ci; git config user.email ci@example.com
  git checkout --orphan shots-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/audit3-*.png $OUT/audit3.log $OUT/crash.txt . 2>/dev/null
  git add -A; git commit -qm shots >/dev/null 2>&1; git push -f origin shots-out > $OUT/push.log 2>&1
  say "PUSH exit=$?"
}
trap pushout EXIT

say "== crash lines from the release launch =="
sed -n '1,40p' $OUT/crash.txt >> $N 2>/dev/null; cat $OUT/crash.txt >&3 2>/dev/null
say "== end crash lines =="

adb_ shell pm uninstall $PKG >/dev/null 2>&1
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
adb_ install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"
adb_ shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
waitfor "Before you use the app" 20 || say "gate not seen"
tapclass "CheckBox"; sleep 1
tapw "I agree"; sleep 8
settle
say "== past the gate =="
inventory gate-done; shot audit3-00-after-gate.png

tapw "العربية"; sleep 4
tapw "OK"; sleep 4
settle
inventory home-ar; shot audit3-01-guides-ar.png

tapw "الخريطة"; sleep 12; inventory map-ar; shot audit3-02-map-ar.png
tapw "المجتمع"; sleep 6; inventory community-ar; shot audit3-03-community-ar.png
tapw "رحلاتي"; sleep 6; inventory trips-ar; shot audit3-04-trips-ar.png
tapw "أنا مرشد"; sleep 6; inventory register-ar; shot audit3-05-register-ar.png
tapw "القاهرة"; sleep 3; inventory city-dialog; shot audit3-06-city-list.png
adb_ shell input keyevent 4; sleep 2
tapw "ألماني"; sleep 2; inventory langs; shot audit3-07-lang-on.png
tapw "السعر في اليوم (جنيه)"; sleep 1
adb_ shell input text "450"; sleep 1
adb_ shell input keyevent 4; sleep 1
inventory price; shot audit3-08-price-typed.png
adb_ shell input swipe 540 1500 540 800 300; sleep 1
tapw "ابعت للمراجعة"; sleep 2; inventory submit; shot audit3-09-submit-refused.png
say DONE
