#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# The audit again, in Arabic and with the city list actually open: every tab, then the three controls
# that were reported (city, languages, price) and the review button refusing with a reason.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/audit2.log
say() { echo "$@" >> $N; echo "$@" >&3; }
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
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
tapw() { local i c; for i in 1 2 3 4 5; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
tapclass() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" class); if [ -n "$c" ]; then $ADB shell input tap $c; sleep 2; return 0; fi; sleep 2; done; say "MISS class $1"; return 1; }
waitfor() { local i; for i in $(seq 1 $2); do dumpf; grep -q "$1" /tmp/v.xml && return 0; sleep 2; done; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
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
settle() {
  tapw "Don't allow" >/dev/null 2>&1; sleep 2
  tapw "Allow" >/dev/null 2>&1; sleep 2
  tapw "OK" >/dev/null 2>&1; sleep 3
  tapw "OK" >/dev/null 2>&1; sleep 2
}

$ADB shell pm uninstall $PKG >/dev/null 2>&1
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
$ADB install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
waitfor "Before you use the app" 30 || say "gate not seen"
tapclass "CheckBox"; sleep 1
tapw "I agree"; sleep 12
settle

# Arabic: the app people actually use it in.
tapw "EN"; sleep 3
tapw "العربية"; sleep 3
tapw "OK"; sleep 6
settle
inventory home-ar; shot audit2-01-guides-ar.png

tapw "الخريطة"; sleep 14; inventory map-ar; shot audit2-02-map-ar.png
tapw "المجتمع"; sleep 8; inventory community-ar; shot audit2-03-community-ar.png
tapw "رحلاتي"; sleep 8; inventory trips-ar; shot audit2-04-trips-ar.png
tapw "أنا مرشد"; sleep 8; inventory register-ar; shot audit2-05-register-ar.png

# The city list, opened by tapping the value inside the field rather than its label.
tapw "القاهرة"; sleep 4; inventory city-dialog; shot audit2-06-city-list.png
$ADB shell input keyevent 4; sleep 2

# A language on, a price typed, and the review button saying what is missing.
tapw "ألماني"; sleep 2; inventory langs; shot audit2-07-lang-on.png
tapw "السعر في اليوم (جنيه)"; sleep 2
$ADB shell input text "450"; sleep 2
$ADB shell input keyevent 4; sleep 2
inventory price; shot audit2-08-price-typed.png
$ADB shell input swipe 540 1500 540 800 300; sleep 2
tapw "ابعت للمراجعة"; sleep 3; inventory submit; shot audit2-09-submit-refused.png
say DONE
