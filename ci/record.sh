#!/bin/bash
# One short clip for the store page, from the real release build: the app closed, opened, the map tab,
# and a two-finger pinch on the map. Nothing else runs in this pass.
#
# Why the release APK and not the debug build: the debug build of this app is the same code, but the
# store APK is what a person downloads, and ads are off by default in both (NO_ADS defaults to 1), so
# no test unit can appear in the frame. Installing the release APK also proves that exact file runs.
#
# The emulator the screenshot pass boots is 1080x2400; a phone-shaped 1080x1920 clip needs the display
# itself that size, because screenrecord scales the whole framebuffer into --size and would squash it.
# So this restarts the emulator once with a 1080x1920 skin.
set +e
PKG=com.egyptguide.app
OUT=/tmp/record; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/record.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }

dumpf() { $ADB shell uiautomator dump /sdcard/r.xml >/dev/null 2>&1; $ADB shell cat /sdcard/r.xml > /tmp/r.xml 2>&1; }
findnode() { python3 - "$1" "$2" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]; mode=sys.argv[2]
try: root=ET.parse('/tmp/r.xml').getroot()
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
tapw() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 2; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
zoomnow() { dumpf; python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/r.xml').getroot()
except Exception: print('unknown'); raise SystemExit
for n in root.iter('node'):
    d=n.get('content-desc') or ''
    m=re.search(r'zoom=([0-9.]+)', d)
    if m: print(m.group(1)); raise SystemExit
print('none')
PY
}

# --- a phone-shaped display -------------------------------------------------
$ADB emu kill >/dev/null 2>&1; sleep 5
nohup $ANDROID_HOME/emulator/emulator -avd t -no-window -no-audio -gpu swiftshader_indirect \
  -no-snapshot -no-boot-anim -skin 1080x1920 > $OUT/emu2.log 2>&1 &
sleep 5; timeout 180 $ADB wait-for-device
for i in $(seq 1 60); do [ "$($ADB shell getprop sys.boot_completed | tr -d '\r')" = "1" ] && break; sleep 4; done
sleep 8
say "DISPLAY $($ADB shell wm size | tr -d '\r') density $($ADB shell wm density | tr -d '\r')"

# --- the release APK, exactly the file the store page serves ----------------
curl -sL -o /tmp/eg-release.apk https://github.com/omegalampo7-ops/egypt-guide/releases/download/store-apk/egypt-guide-release.apk
say "APK bytes=$(stat -c%s /tmp/eg-release.apk 2>/dev/null)"
$ADB shell pm uninstall $PKG >/dev/null 2>&1
$ADB install -r /tmp/eg-release.apk >> $LOG 2>&1; say "INSTALL exit=$?"
say "VERSION $($ADB shell dumpsys package $PKG | grep -m1 versionName | tr -d '\r')"

# --- first launch: the terms gate, in Arabic --------------------------------
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 10
tapw "العربية" || true; sleep 2
tapw "أوافق على شروط" || true
tapw "أوافق على سياسة" || true
tapw "أوافق على نقل" || true
shot pre-consent.png
tapw "أوافق وأبدأ" || true; sleep 6
# system dialogs (notifications) sit on top of the app right after the gate
tapw "Allow" || tapw "السماح" || true; sleep 3
tapw "OK" || true; sleep 2
shot after-consent.png
say "GATE $($ADB shell cat /tmp/r.xml 2>/dev/null | grep -o 'المرشدين\|Guides' | head -1)"

# --- the clip ---------------------------------------------------------------
$ADB shell am force-stop $PKG; sleep 3
$ADB shell rm -f /sdcard/rec.mp4 >/dev/null 2>&1
$ADB shell screenrecord --size 1080x1920 --bit-rate 8000000 --time-limit 40 /sdcard/rec.mp4 >/dev/null 2>&1 &
sleep 1
say "REC START"
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
sleep 5
tapw "الخريطة" || true
sleep 3
say "ZOOM BEFORE $(zoomnow)"
shot rec-map.png

# A real two-finger pinch. `adb shell input` has one pointer, so the fingers are written straight to
# the touchscreen's event device, protocol B: two slots, tracking ids, then ABS_MT_POSITION_X moving
# apart, then both slots lifted. The map's own contentDescription carries the camera zoom, so the
# before/after pair is the proof the gesture landed rather than a claim that it did.
DEV=$($ADB shell getevent -pl 2>/dev/null | awk '/add device/{d=$NF} /ABS_MT_POSITION_X/{print d; exit}' | tr -d '\r')
say "TOUCH DEV $DEV"
pinch() {  # $1 cx  $2 cy  $3 start gap  $4 end gap
  local cx=$1 cy=$2 g0=$3 g1=$4 d=$DEV i g
  $ADB shell "sendevent $d 3 47 0; sendevent $d 3 57 900; sendevent $d 3 53 $((cx-g0)); sendevent $d 3 54 $cy; sendevent $d 3 47 1; sendevent $d 3 57 901; sendevent $d 3 53 $((cx+g0)); sendevent $d 3 54 $cy; sendevent $d 1 330 1; sendevent $d 0 0 0"
  for i in 1 2 3 4 5 6 7 8 9 10; do
    g=$(( g0 + (g1-g0)*i/10 ))
    $ADB shell "sendevent $d 3 47 0; sendevent $d 3 53 $((cx-g)); sendevent $d 3 47 1; sendevent $d 3 53 $((cx+g)); sendevent $d 0 0 0"
    sleep 0.08
  done
  $ADB shell "sendevent $d 3 47 0; sendevent $d 3 57 -1; sendevent $d 3 47 1; sendevent $d 3 57 -1; sendevent $d 1 330 0; sendevent $d 0 0 0"
}
if [ -n "$DEV" ]; then pinch 540 1000 120 380; else say "PINCH skipped: no touch device"; fi
sleep 3
say "ZOOM AFTER $(zoomnow)"
shot rec-pinch.png
sleep 2
$ADB shell pkill -INT screenrecord >/dev/null 2>&1; sleep 6
$ADB pull /sdcard/rec.mp4 $OUT/rec.mp4 >> $LOG 2>&1
say "VIDEO bytes=$(stat -c%s $OUT/rec.mp4 2>/dev/null)"
python3 - <<'PY' >> $LOG 2>&1
import struct
p='/tmp/record/rec.mp4'
try:
    d=open(p,'rb').read(200000)
    i=d.find(b'avc1')
    if i<0: i=d.find(b'hvc1')
    w,h=struct.unpack('>HH', d[i+24:i+28]) if i>0 else (0,0)
    print('VIDEO SIZE %sx%s'%(w,h))
except Exception as e:
    print('VIDEO SIZE unread', e)
PY
tail -3 $LOG

# --- the frames and the clip leave the runner on their own branch -----------
git checkout -q -B record-out
cp $OUT/rec.mp4 ./record-map-1080x1920.mp4 2>/dev/null
cp $OUT/rec-map.png ./record-frame-map.png 2>/dev/null
cp $OUT/rec-pinch.png ./record-frame-pinch.png 2>/dev/null
cp $OUT/record.log ./record.log 2>/dev/null
git add -A
git -c user.name=ci -c user.email=ci@local commit -qm record
git push -f origin record-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
