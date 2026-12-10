#!/bin/bash
# One recording of the guide app in Arabic. Nothing is recorded until the guide app is proven to be the
# foreground window by package name; if that proof fails twice, six screenshots are taken instead.
set +e
PKG=com.egyptguide.app
ACT=$PKG/com.egyptguide.MainActivity
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/record.log
say() { echo "$@" >> $N; echo "$@" >&3; }

dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; if [ "$(stat -c%s $OUT/$1 2>/dev/null || echo 0)" -lt 20000 ]; then $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png $OUT/$1 >/dev/null 2>&1; fi; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
fgline() { $ADB shell dumpsys window 2>/dev/null | grep -E 'mCurrentFocus' | head -1 | tr -d '\r'; }
fgpkg() { fgline | sed -n 's/.*u0 \([^ /]*\)\/.*/\1/p'; }

tapnode() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle in v:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PY
}
tapw() { local i c; for i in 1 2 3; do dumpf; c=$(tapnode "$1"); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }

APK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
say "APK $APK"
$ADB shell pm uninstall $PKG >> $N 2>&1
$ADB install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"

# Arabic device locale before the first launch, so the app opens in Arabic by itself.
$ADB shell "setprop persist.sys.locale ar-EG; settings put system system_locales ar-EG" >> $N 2>&1
timeout 60 $ADB reboot >> $N 2>&1
timeout 300 $ADB wait-for-device
for i in $(seq 1 60); do [ "$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 4; done
say "LOCALE prop=$($ADB shell getprop persist.sys.locale | tr -d '\r') sys=$($ADB shell settings get system system_locales | tr -d '\r') boot=$($ADB shell getprop sys.boot_completed | tr -d '\r')"
sleep 10

ok=0
for attempt in 1 2; do
  $ADB shell am start -W -n $ACT >> $N 2>&1
  sleep 8
  dumpf
  if grep -q 'Allow' /tmp/v.xml; then tapw "Allow"; sleep 2; fi
  if grep -q 'السماح' /tmp/v.xml; then tapw "السماح"; sleep 2; fi
  for i in $(seq 1 10); do
    p=$(fgpkg)
    say "FOCUS attempt=$attempt poll=$i pkg=${p:-none}"
    if [ "$p" = "$PKG" ]; then ok=1; break; fi
    sleep 3
  done
  [ "$ok" = "1" ] && break
  say "FOREGROUND-CHECK-FAILED attempt=$attempt line=$(fgline)"
  $ADB shell am force-stop $PKG; sleep 3
done

if [ "$ok" != "1" ]; then
  say "NO FOREGROUND AFTER TWO ATTEMPTS - NOT RECORDING, six screenshots instead"
  $ADB shell am start -W -n $ACT >/dev/null 2>&1; sleep 8
  shot rec-fallback-1.png
  tapw "الخريطة"; shot rec-fallback-2.png
  tapw "المجتمع"; shot rec-fallback-3.png
  tapw "رحلاتي"; shot rec-fallback-4.png
  say DONE
  exit 0
fi

# The consent gate is first on a fresh install: tick the three boxes for real, then start.
dumpf
if grep -q 'قبل ما تبدأ' /tmp/v.xml; then
  for round in 1 2 3 4 5; do
    c=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
root=ET.parse('/tmp/v.xml').getroot()
boxes=[n for n in root.iter('node') if n.get('checkable')=='true']
for b in boxes:
    if b.get('checked')!='true':
        bb=[int(x) for x in re.findall(r'\d+', b.get('bounds','[0,0][0,0]'))]
        print((bb[0]+bb[2])//2, (bb[1]+bb[3])//2); break
PY
)
    [ -z "$c" ] && break
    say "TICK $round -> $c"
    $ADB shell input tap $c; sleep 2
    dumpf
  done
  say "GATE-BOXES $(python3 - <<'PY'
import xml.etree.ElementTree as ET
root=ET.parse('/tmp/v.xml').getroot()
boxes=[n for n in root.iter('node') if n.get('checkable')=='true']
print('total', len(boxes), 'ticked', sum(1 for b in boxes if b.get('checked')=='true'))
PY
)"
  tapw "أوافق وأبدأ"; sleep 8
fi

p=$(fgpkg); say "FOCUS-BEFORE-RECORD pkg=${p:-none}"
if [ "$p" != "$PKG" ]; then
  say "FOREGROUND LOST BEFORE RECORD - NOT RECORDING"
  shot rec-lost.png
  say DONE
  exit 0
fi

$ADB shell rm -f /sdcard/rec4.mp4
( $ADB shell screenrecord --time-limit 40 --bit-rate 4000000 --size 720x1560 /sdcard/rec4.mp4 ) >> $N 2>&1 &
RECPID=$!
sleep 46
wait $RECPID 2>/dev/null
p=$(fgpkg); say "FOCUS-AFTER-RECORD pkg=${p:-none}"
$ADB pull /sdcard/rec4.mp4 $OUT/rec4.mp4 >> $N 2>&1
say "MP4 bytes=$(stat -c%s $OUT/rec4.mp4 2>/dev/null || echo 0)"
shot rec-last-frame.png
say DONE

# publish whatever this run produced, so the frames and the clip can be read back
cd $GITHUB_WORKSPACE 2>/dev/null || true
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan rec4-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/rec4.mp4 $OUT/rec-*.png $OUT/record.log . 2>/dev/null
ls -l rec4.mp4 rec-*.png record.log >> $N 2>&1
git add -A; git commit -qm rec4 >> $N 2>&1; git push -f origin rec4-out >> $N 2>&1
echo "REC4 PUSHED"
