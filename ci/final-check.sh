#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Two proofs on one emulator: the released APK's English gate and its English privacy policy, then
# Lampo Note carried past its language picker into the app itself.
set +e
OUT=/tmp/shots; mkdir -p $OUT /tmp/apps
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/final.log
say() { echo "$@" >> $N; echo "$@" >&3; }
BT=$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
AAPT=$ANDROID_HOME/build-tools/$BT/aapt2
SIZE=$($ADB shell wm size | tr -d '\r' | sed 's/.*: //'); W=${SIZE%x*}; H=${SIZE#*x}
say "SCREEN $W x $H"
px() { python3 -c "print(int($1*$W), int($2*$H))"; }
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findtext() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle in v:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
}
tap() { local i c; for i in 1 2 3 4; do dumpf; c=$(findtext "$1"); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 4; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; if [ "$(stat -c%s $OUT/$1 2>/dev/null || echo 0)" -lt 20000 ]; then $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png $OUT/$1 >/dev/null 2>&1; fi; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }

# A) the file the release serves
curl -sL -o /tmp/apps/eg-release.apk "https://github.com/omegalampo7-ops/egypt-guide/releases/download/store-apk/egypt-guide-release.apk"
say "APK bytes=$(stat -c%s /tmp/apps/eg-release.apk) SHA256=$(sha256sum /tmp/apps/eg-release.apk | cut -d' ' -f1)"
$ADB shell pm uninstall com.egyptguide.app >> $N 2>&1
$ADB install -r /tmp/apps/eg-release.apk >> $N 2>&1
say "INSTALL exit=$?"
$ADB shell am start -n com.egyptguide.app/com.egyptguide.MainActivity >> $N 2>&1
sleep 18
shot gate-en.png
tap "Privacy policy" || say "MISS privacy link"
sleep 4
shot privacy-en.png
dumpf
if grep -q "Privacy policy" /tmp/v.xml && grep -qi "we collect\|data\|privacy" /tmp/v.xml; then say "STEP privacy text is on screen"; else say "STEP privacy text NOT on screen"; fi
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -12 >> $N
$ADB shell am force-stop com.egyptguide.app >/dev/null 2>&1

# B) lampo note, into the app
curl -sL -o /tmp/apps/lamponote.apk "https://github.com/omegalampo7-ops/lampo-note/releases/download/store-apk/lampo-note-release.apk"
PKG=$($AAPT dump packagename /tmp/apps/lamponote.apk 2>/dev/null | tr -d '\r')
say "LAMPO package=$PKG"
$ADB install -r /tmp/apps/lamponote.apk >> $N 2>&1
say "LAMPO INSTALL exit=$?"
$ADB logcat -c
$ADB shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >> $N 2>&1
sleep 16
tap "Allow" || $ADB shell input tap $(px 0.5 0.542)
sleep 5
for i in 1 2 3; do
  dumpf
  if ! grep -q "Choose your language" /tmp/v.xml; then say "STEP picker gone after $i"; break; fi
  if tap "العربية"; then say "TAPPED the arabic row $i"; else say "STEP no arabic row found $i"; fi
  sleep 5
done
sleep 6
shot lampo-home.png
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -20 >> $N
grep -q "Choose your language" /tmp/v.xml && say "STEP still on the picker" || say "STEP inside the app"
say "LAMPO CRASH fatals=$($ADB logcat -d | grep -c 'FATAL EXCEPTION')"
say DONE
