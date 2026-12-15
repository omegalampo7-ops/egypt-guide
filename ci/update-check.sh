#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# The update bar, proved on a real version step: the same code built as vc 10, while the release
# publishes vc 11. The bar must appear, name 0.2.9, and its button must start a real download.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/update.log
say() { echo "$@" >> $N; echo "$@" >&3; }
SIZE=$($ADB shell wm size | tr -d '\r' | sed 's/.*: //'); W=${SIZE%x*}; H=${SIZE#*x}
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
print(*out[0]) if out else print('')
PY
}
tapw() { local i c; for i in 1 2 3 4 5; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
tapclass() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" class); if [ -n "$c" ]; then say "TAPCLASS $1 -> $c"; $ADB shell input tap $c; sleep 2; return 0; fi; sleep 2; done; say "MISS class $1"; return 1; }
waitfor() { local i; for i in $(seq 1 $2); do dumpf; grep -q "$1" /tmp/v.xml && { say "STEP on screen: $1"; return 0; }; sleep 2; done; say "STEP never appeared: $1"; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; if [ "$(stat -c%s $OUT/$1 2>/dev/null || echo 0)" -lt 20000 ]; then $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png $OUT/$1 >/dev/null 2>&1; fi; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }

VC=10 NO_ADS=1 ./gradlew :app:assembleDebug --console=plain > $OUT/update-build.log 2>&1
say "BUILD EXIT $? (this build is vc 10; the release publishes vc 11)"
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
$ADB shell pm uninstall $PKG >> $N 2>&1
$ADB install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
waitfor "قبل ما تستخدم التطبيق" 25
dumpf; grep -q "Allow\|السماح" /tmp/v.xml && { tapw "Allow" || tapw "السماح"; }
tapclass "CheckBox"; sleep 1
tapw "موافق"; sleep 14
shot update-01-bar.png
dumpf; grep -o 'text="[^"]*"' /tmp/v.xml | grep -v 'text=""' | head -14 >> $N
grep -q "نسخة جديدة" /tmp/v.xml && say "STEP the bar is on screen" || say "STEP NO bar"
tapw "حدّث دلوقتي"; sleep 6
shot update-02-after-tap.png
dumpf; grep -o 'text="[^"]*"' /tmp/v.xml | grep -v 'text=""' | head -10 >> $N
say "STEP installer packages: $($ADB shell pm list packages | grep -c 'packageinstaller\|package_installer')"
say DONE
