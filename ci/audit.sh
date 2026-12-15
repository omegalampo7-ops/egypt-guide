#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Every screen, after the fixes: the five tabs, the guide form and the three controls that used to read
# as placeholders. One frame per screen, named in order.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/audit.log

# The first launch stacks three things on top of each other: the language dialog, the system
# notification prompt, and the gate. Clear the two dialogs before touching a tab, or every tap after
# this lands on a dialog and the tour reports a missing label instead of the screen it wanted.
settle() {
  tapw "Don't allow" >/dev/null 2>&1; sleep 2
  tapw "Allow" >/dev/null 2>&1; sleep 2
  tapw "OK" >/dev/null 2>&1; sleep 3
  tapw "OK" >/dev/null 2>&1; sleep 2
  dumpf
}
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
tapw() { local i c; for i in 1 2 3 4 6; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
tapclass() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" class); if [ -n "$c" ]; then $ADB shell input tap $c; sleep 2; return 0; fi; sleep 2; done; say "MISS class $1"; return 1; }
waitfor() { local i; for i in $(seq 1 $2); do dumpf; grep -q "$1" /tmp/v.xml && return 0; sleep 2; done; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
# What the screen actually offers, in the log: every label and every field, so the report can quote it.
inventory() { dumpf; python3 - /tmp/v.xml "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
tag=sys.argv[2]
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
texts=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip()
    d=(n.get('content-desc') or '').strip()
    cls=(n.get('class') or '')
    if t: texts.append('T:'+t)
    if d and not t: texts.append('D:'+d[:60])
    if 'EditText' in cls: texts.append('FIELD')
print(tag+' :: '+' | '.join(texts[:120]))
PY
}

$ADB shell pm uninstall $PKG >/dev/null 2>&1
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
$ADB install -r "$APK" >> $N 2>&1
say "INSTALL exit=$? apk=$APK"
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
waitfor "Before you use the app" 30 || say "gate not seen"
tapclass "CheckBox"; sleep 1
tapw "I agree"; sleep 12
settle

inventory guides; shot audit-01-guides.png
tapw "Map"; sleep 12; inventory map; shot audit-02-map.png
tapw "Community"; sleep 8; inventory community; shot audit-03-community.png
tapw "My trips"; sleep 8; inventory trips; shot audit-04-trips.png
tapw "I am a guide"; sleep 8; inventory register; shot audit-05-register.png

# Scroll to the three controls that were reported: city, languages, price.
$ADB shell input swipe 540 1500 540 700 300; sleep 2
inventory register-scrolled; shot audit-06-register-controls.png
$ADB shell input swipe 540 1500 540 900 300; sleep 2
inventory register-scrolled2; shot audit-07-register-controls2.png

# The city list: searchable, every governorate.
tapw "City"; sleep 3; inventory city-dialog; shot audit-08-city-dialog.png
$ADB shell input keyevent 4; sleep 2

# A language turned on, and the price typed by hand.
tapw "German"; sleep 2; inventory langs-on; shot audit-09-langs.png
shot audit-10-final.png
inventory final
say DONE
