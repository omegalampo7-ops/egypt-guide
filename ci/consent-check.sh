#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# First launch on a phone that never opened the app: the terms gate, the refusal that closes the app,
# the agreement, the deletion request, and that request in the owner's panel. Frames from the build.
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
if out: print(*out[0])
else: print('')
PY
}

# The language dialog and the system notification prompt sit on top of the app right after the gate,
# so every tap after that lands on a dialog. Clear them before touching anything.
settle() {
  tapw "Don't allow" >/dev/null 2>&1; sleep 2
  tapw "Allow" >/dev/null 2>&1; sleep 2
  tapw "OK" >/dev/null 2>&1; sleep 3
  tapw "OK" >/dev/null 2>&1; sleep 2
}
tapw() { local i c; for i in 1 2 3 4 5; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
tapclass() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" class); if [ -n "$c" ]; then say "TAPCLASS $1 -> $c"; $ADB shell input tap $c; sleep 2; return 0; fi; sleep 2; done; say "MISS class $1"; return 1; }
longpress() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then say "LONGPRESS $1 -> $c"; $ADB shell input swipe $c $c 900; sleep 3; return 0; fi; sleep 2; done; say "MISS longpress $1"; return 1; }
waitfor() { local i; for i in $(seq 1 $2); do dumpf; grep -q "$1" /tmp/v.xml && { say "STEP on screen: $1"; return 0; }; sleep 2; done; say "STEP never appeared: $1"; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; if [ "$(stat -c%s $OUT/$1 2>/dev/null || echo 0)" -lt 20000 ]; then $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png $OUT/$1 >/dev/null 2>&1; fi; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
open_app() { $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; }
dismiss_system() { local i; for i in 1 2; do dumpf; if grep -q "Allow\|السماح" /tmp/v.xml; then tapw "Allow" || tapw "السماح"; fi; sleep 1; done; }

NO_ADS=1 ABI_ALL=1 ./gradlew :app:assembleDebug --console=plain > $OUT/consent-build.log 2>&1
say "BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
$ADB shell pm uninstall $PKG >> $N 2>&1
$ADB install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"
say "PREFS before first launch: $($ADB shell run-as $PKG ls shared_prefs 2>&1 | tr '\n' ' ')"

open_app; waitfor "Before you use the app" 25
dismiss_system
shot consent-01-gate.png
tapw "Terms of use"; sleep 3; shot consent-01b-terms.png
$ADB shell input keyevent 4; sleep 3
waitfor "Before you use the app" 10

tapw "I do not agree"; sleep 3; shot consent-02-refused.png
dumpf; grep -o 'text="[^"]*"' /tmp/v.xml | grep -v 'text=""' | head -8 >> $N
tapw "Close the app" || say "no Close button: the app closed itself on refusal"; sleep 5
say "STEP after closing, process is '$($ADB shell pidof $PKG | tr -d '\r')' (empty means closed)"
shot consent-02b-closed.png

open_app; waitfor "Before you use the app" 25
dismiss_system
tapclass "CheckBox"; sleep 1; shot consent-03-ticked.png
tapw "I agree"; sleep 9
settle
shot consent-04-agreed.png
dumpf; grep -o 'text="[^"]*"' /tmp/v.xml | grep -v 'text=""' | head -10 >> $N
IID=$($ADB shell run-as $PKG cat shared_prefs/eg.xml 2>/dev/null | grep -o '<string name="iid">[^<]*' | sed 's/.*>//')
say "INSTALL ID $IID"

$ADB shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 300; sleep 2
$ADB shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 300; sleep 2
tapw "Delete my data"; sleep 3; shot consent-05-delete.png
dumpf; grep -o 'text="[^"]*"' /tmp/v.xml | grep -v 'text=""' | head -8 >> $N
tapw "Send the deletion request"; sleep 8; shot consent-06-delete-sent.png
dumpf; grep -o 'text="[^"]*"' /tmp/v.xml | grep -v 'text=""' | head -8 >> $N

$ADB shell am force-stop $PKG; sleep 2
open_app; sleep 12; dismiss_system; settle
longpress "Egypt Guide"; sleep 3
waitfor "Owner only" 8 || say "PANEL did not open"
tapclass "EditText"
$ADB shell input text "$ADMIN_KEY"; sleep 2
$ADB shell input keyevent 4; sleep 1
tapw "Open"; sleep 10
tapw "Delete data"; sleep 6
shot consent-07-admin.png
dumpf; grep -o 'text="[^"]*"' /tmp/v.xml | grep -v 'text=""' | head -20 >> $N
say DONE
