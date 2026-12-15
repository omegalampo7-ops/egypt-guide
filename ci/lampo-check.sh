#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Lampo Note: download exactly the APK a visitor gets from itch (no cookies, no login), install it, open it,
# and record the first screen. This only looks; it never edits the app or the page.
set +e
OUT=/tmp/shots; mkdir -p $OUT /tmp/apps
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/lampo.log
say() { echo "$@" >> $N; echo "$@" >&3; }
BT=$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
AAPT=$ANDROID_HOME/build-tools/$BT/aapt2
SIZE=$($ADB shell wm size | tr -d '\r' | sed 's/.*: //'); W=${SIZE%x*}; H=${SIZE#*x}
say "SCREEN $W x $H"
px() { python3 -c "print(int($1*$W), int($2*$H))"; }
tapr() { local c; c=$(px "$1" "$2"); $ADB shell input tap $c; say "TAPR $1 $2 -> $c"; sleep 3; }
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
tap() { local i c; for i in 1 2 3; do dumpf; c=$(findtext "$1"); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; if [ "$(stat -c%s $OUT/$1 2>/dev/null || echo 0)" -lt 20000 ]; then $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png $OUT/$1 >/dev/null 2>&1; fi; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }

# --- what a visitor downloads ------------------------------------------------
curl -s -o /tmp/apps/page.html "https://omegalampo.itch.io/lampo-note"
say "PAGE bytes=$(stat -c%s /tmp/apps/page.html 2>/dev/null)"
TOK=$(grep -oE 'name="csrf_token" value="[^"]+"' /tmp/apps/page.html | head -1 | sed 's/.*value="//;s/"$//')
say "CSRF $([ -n "$TOK" ] && echo present || echo missing)"
curl -s -c /tmp/apps/ck -b /tmp/apps/ck -o /tmp/apps/dl.json -X POST --data-urlencode "csrf_token=$TOK" "https://omegalampo.itch.io/lampo-note/file/21279796"
URL=$(python3 -c "import json;print(json.load(open('/tmp/apps/dl.json'))['url'])" 2>/dev/null)
say "DL host=$(echo "$URL" | cut -d/ -f3)"
curl -sL -o /tmp/apps/lamponote.apk "$URL"
B=$(stat -c%s /tmp/apps/lamponote.apk 2>/dev/null)
say "APK bytes=$B sha256=$(sha256sum /tmp/apps/lamponote.apk 2>/dev/null | cut -c1-64) expect_bytes=9275621 match=$([ "$B" = "9275621" ] && echo YES || echo NO)"
PKG=$($AAPT dump packagename /tmp/apps/lamponote.apk 2>/dev/null | tr -d '\r')
say "PACKAGE $PKG"
say "BADGING $($AAPT dump badging /tmp/apps/lamponote.apk 2>/dev/null | grep -E "^package:|application-label" | tr '\n' ' ')"

# --- install and look -------------------------------------------------------
$ADB shell input keyevent 3 >/dev/null 2>&1
$ADB shell am force-stop com.egyptguide.app >/dev/null 2>&1
$ADB install -r /tmp/apps/lamponote.apk >> $N 2>&1
say "INSTALL exit=$?"
$ADB logcat -c
$ADB shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >> $N 2>&1
sleep 14
say "FOCUS $($ADB shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r')"
shot lampo-01-first.png
tap "Allow" || tapr 0.5 0.542
sleep 3
tap "العربية" || tapr 0.5 0.24
sleep 8
say "FOCUS2 $($ADB shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r')"
shot lampo-02-first.png
dumpf; say "FIRST $(grep -o 'text="[^"]*"' /tmp/v.xml | head -30 | tr '\n' ' ')"

# clear the onboarding card so the real home is what the frames show
tap "Skip" || tap "تخطي" || tap "Next" || tapr 0.5 0.60
sleep 2
tap "Next" || true
sleep 4
say "FOCUS3 $($ADB shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r')"
shot lampo-03-home.png
dumpf; say "HOME $(grep -o 'text="[^"]*"' /tmp/v.xml | head -40 | tr '\n' ' ')"
$ADB shell input swipe 540 1600 540 900 300 >/dev/null 2>&1; sleep 3
shot lampo-04-home-scrolled.png
dumpf; say "HOME2 $(grep -o 'text="[^"]*"' /tmp/v.xml | head -40 | tr '\n' ' ')"
say "CRASH fatals=$($ADB logcat -d | grep -c 'FATAL EXCEPTION')"
$ADB logcat -d | grep -A6 "FATAL EXCEPTION" | head -20 >> $N
say DONE
