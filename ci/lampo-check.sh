#!/bin/bash
# Lampo Note: get past the notification prompt and the language picker, then take a frame from inside.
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

curl -sL -o /tmp/apps/lamponote.apk "https://github.com/omegalampo7-ops/lampo-note/releases/download/store-apk/lampo-note-release.apk"
PKG=$($AAPT dump packagename /tmp/apps/lamponote.apk 2>/dev/null | tr -d '\r')
say "APP lamponote package=$PKG bytes=$(stat -c%s /tmp/apps/lamponote.apk)"
$ADB shell input keyevent 3 >/dev/null 2>&1
$ADB shell am force-stop com.egyptguide.app >/dev/null 2>&1
$ADB install -r /tmp/apps/lamponote.apk >> $N 2>&1
say "INSTALL exit=$?"
$ADB logcat -c
$ADB shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >> $N 2>&1
sleep 14
tap "Allow" || tapr 0.5 0.542
sleep 3
tap "العربية" || tapr 0.5 0.24
sleep 8
shot lampo-01-home.png
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -25 >> $N
$ADB shell input tap $(px 0.5 0.75) >/dev/null 2>&1
sleep 4
shot lampo-02-after-tap.png
say "CRASH fatals=$($ADB logcat -d | grep -c 'FATAL EXCEPTION')"
$ADB logcat -d | grep -A6 "FATAL EXCEPTION" | head -20 >> $N
say DONE
