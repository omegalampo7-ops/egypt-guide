#!/bin/bash
# One short clip for the store page, from the real release build: the app closed, opened, the map tab,
# a name typed into the map's search, the place opened from the result, and a two-finger pinch.
#
# Why the release APK and not the debug build: the store APK is what a person downloads, ads are off by
# default in it (NO_ADS defaults to 1), and installing it proves that exact file runs.
#
# The emulator the screenshot pass boots is 1080x2400; a phone-shaped 1080x1920 clip needs the display
# itself that size, because screenrecord scales the whole framebuffer into --size and would squash it.
# So this restarts the emulator once with a 1080x1920 skin.
#
# Typing Arabic: `adb shell input text` sends key events and drops every non-ASCII character, so the
# search would stay empty. ADBKeyboard is a small open-source input method that takes text over a
# broadcast; its manifest asks for no permissions at all, so it cannot reach the network. It is
# installed on this emulator only, never in the app.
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
# The lowest node carrying this text: the search field holds the same words as the result row under it,
# and the row is the one further down the screen.
lowest() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/r.xml').getroot()
except Exception: print(''); raise SystemExit
hits=[]
for n in root.iter('node'):
    t=(n.get('text') or '')+' '+(n.get('content-desc') or '')
    if needle in t:
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        hits.append(((b[0]+b[2])//2,(b[1]+b[3])//2))
hits.sort(key=lambda c: c[1])
print('%d %d'%hits[-1] if hits else '')
PY
}
tapw() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 2; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
zoomnow() { dumpf; python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/r.xml').getroot()
except Exception: print('unknown'); raise SystemExit
for n in root.iter('node'):
    m=re.search(r'zoom=([0-9.]+)', n.get('content-desc') or '')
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
# The consent rows: tapping the sentence does not tick the box (measured on the emulator: three taps on
# the three labels left every box empty and the button disabled), so the boxes themselves are ticked,
# through their own checkable nodes, and the screen is re-read until all three are on.
tick_all() {
  local i todo p
  for i in 1 2 3 4 5; do
    dumpf
    todo=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/r.xml').getroot()
except Exception: raise SystemExit
c=[]
for n in root.iter('node'):
    if n.get('checkable')=='true' and n.get('checked')!='true':
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        # the square sits at the start of the row, not at its centre: a tap on the centre lands on the
        # sentence, which does not toggle it (measured twice on the emulator)
        c.append((b[0]+34,(b[1]+b[3])//2))
print(' '.join('%d,%d'%q for q in c))
PY
)
    if [ -z "$todo" ]; then say "CONSENT boxes on"; return 0; fi
    for p in $todo; do $ADB shell input tap $p; say "BOX tap $p"; sleep 1; done
    sleep 2
  done
  say "CONSENT boxes still off"
  return 1
}
# If tapping the boxes did not take, use the focus ring instead of the coordinates: TAB moves the
# selection from one control to the next, SPACE ticks the one it is on, and ENTER presses the button.
# Focus does not care where the square is drawn, which is why it is the fallback.
kbd_tick() {
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do
    $ADB shell input keyevent KEYCODE_TAB; sleep 0.6
    $ADB shell input keyevent KEYCODE_SPACE; sleep 0.6
  done
  dumpf
  python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/r.xml').getroot()
except Exception: raise SystemExit
on=off=0
for n in root.iter('node'):
    if n.get('checkable')=='true':
        if n.get('checked')=='true': on+=1
        else: off+=1
print('BOXES on=%d off=%d'%(on,off))
PY
}
if tick_all; then say "CONSENT by tap"; else say "CONSENT tap failed, trying the keyboard"; kbd_tick; sleep 2; fi
tapw "أوافق وأبدأ" || true; sleep 8
tapw "Allow" || tapw "السماح" || true; sleep 3
tapw "OK" || true; sleep 2
shot after-consent.png
for i in 1 2 3 4 5 6; do dumpf; grep -q "المرشدين" /tmp/r.xml && break; sleep 3; done
if grep -q "المرشدين" /tmp/r.xml; then say "GATE passed"; else say "GATE still on the consent screen"; fi

# --- the Arabic keyboard for the search line -------------------------------
curl -sL -o /tmp/ADBKeyboard.apk https://github.com/senzhk/ADBKeyBoard/raw/master/ADBKeyboard.apk
say "IME APK bytes=$(stat -c%s /tmp/ADBKeyboard.apk 2>/dev/null)"
$ADB install -r /tmp/ADBKeyboard.apk >> $LOG 2>&1; say "IME INSTALL exit=$?"
$ADB shell ime enable com.android.adbkeyboard/.AdbIME >> $LOG 2>&1
$ADB shell ime set com.android.adbkeyboard/.AdbIME >> $LOG 2>&1
say "IME NOW $($ADB shell settings get secure default_input_method | tr -d '\r')"

# --- the clip ---------------------------------------------------------------
$ADB shell am force-stop $PKG; sleep 3
$ADB shell rm -f /sdcard/rec.mp4 >/dev/null 2>&1
$ADB shell screenrecord --size 1080x1920 --bit-rate 8000000 --time-limit 60 /sdcard/rec.mp4 >/dev/null 2>&1 &
sleep 1
say "REC START"
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
sleep 5
tapw "الخريطة" || true
sleep 4
say "ZOOM BEFORE $(zoomnow)"
shot rec-map.png

# the search line, then the name, typed in three pieces so the field fills on camera
dumpf; FIELD=$(findnode "EditText" class); say "FIELD $FIELD"
[ -n "$FIELD" ] && $ADB shell input tap $FIELD
sleep 2
for chunk in "معبد" " حتشب" "سوت"; do
  B64=$(printf '%s' "$chunk" | base64 -w0)
  $ADB shell am broadcast -a ADB_INPUT_B64 --es msg "$B64" >> $LOG 2>&1
  sleep 0.7
done
sleep 2
shot rec-typed.png
$ADB shell input keyevent 4; sleep 2   # the keyboard goes away, the results stay
shot rec-results.png
say "RESULTS $(dumpf; python3 - <<'PY'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/r.xml').getroot()
except Exception: print('unreadable'); raise SystemExit
print(' | '.join((n.get('text') or '') for n in root.iter('node') if 'حتشبسوت' in (n.get('text') or '')))
PY
)"

# the first result: the row carrying the name, lowest on the screen
dumpf; ROW=$(lowest "حتشبسوت"); say "RESULT ROW $ROW"
[ -n "$ROW" ] && $ADB shell input tap $ROW
sleep 4
shot rec-place.png
say "CARD $(dumpf; python3 - <<'PY'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/r.xml').getroot()
except Exception: print('unreadable'); raise SystemExit
t=[(n.get('text') or '') for n in root.iter('node')]
print(' | '.join(x for x in t if x)[:400])
PY
)"

# a real two-finger pinch. `adb shell input` has one pointer, so the fingers are written straight to the
# touchscreen's event device, protocol B: two slots, tracking ids, ABS_MT_POSITION_X moving apart, then
# both slots lifted. The map's contentDescription carries the camera zoom, so before/after is the proof.
DEV=$($ADB shell getevent -pl 2>/dev/null | awk '/add device/{d=$NF} /ABS_MT_POSITION_X/{print d; exit}' | tr -d '\r')
say "TOUCH DEV $DEV"
pinch() {
  local cx=$1 cy=$2 g0=$3 g1=$4 d=$DEV i g
  $ADB shell "sendevent $d 3 47 0; sendevent $d 3 57 900; sendevent $d 3 53 $((cx-g0)); sendevent $d 3 54 $cy; sendevent $d 3 47 1; sendevent $d 3 57 901; sendevent $d 3 53 $((cx+g0)); sendevent $d 3 54 $cy; sendevent $d 1 330 1; sendevent $d 0 0 0"
  for i in 1 2 3 4 5 6 7 8 9 10; do
    g=$(( g0 + (g1-g0)*i/10 ))
    $ADB shell "sendevent $d 3 47 0; sendevent $d 3 53 $((cx-g)); sendevent $d 3 47 1; sendevent $d 3 53 $((cx+g)); sendevent $d 0 0 0"
    sleep 0.08
  done
  $ADB shell "sendevent $d 3 47 0; sendevent $d 3 57 -1; sendevent $d 3 47 1; sendevent $d 3 57 -1; sendevent $d 1 330 0; sendevent $d 0 0 0"
}
if [ -n "$DEV" ]; then pinch 540 700 120 380; else say "PINCH skipped: no touch device"; fi
sleep 3
say "ZOOM AFTER $(zoomnow)"
shot rec-pinch.png
sleep 2
# close the app, which is the last frame the clip needs
$ADB shell am force-stop $PKG; sleep 2
$ADB shell pkill -INT screenrecord >/dev/null 2>&1; sleep 6
$ADB pull /sdcard/rec.mp4 $OUT/rec.mp4 >> $LOG 2>&1
say "VIDEO bytes=$(stat -c%s $OUT/rec.mp4 2>/dev/null)"
python3 - <<'PY' >> $LOG 2>&1
import struct
p='/tmp/record/rec.mp4'
try:
    d=open(p,'rb').read(300000)
    i=d.find(b'avc1')
    if i<0: i=d.find(b'hvc1')
    w,h=struct.unpack('>HH', d[i+24:i+28]) if i>0 else (0,0)
    print('VIDEO SIZE %sx%s'%(w,h))
except Exception as e:
    print('VIDEO SIZE unread', e)
PY
$ADB shell ime reset >> $LOG 2>&1
tail -4 $LOG

# --- the frames and the clip leave the runner on their own branch -----------
git checkout -q -B record-out
cp $OUT/rec.mp4 ./record-map-1080x1920.mp4 2>/dev/null
for f in rec-map rec-typed rec-results rec-place rec-pinch; do cp $OUT/$f.png ./record-frame-$f.png 2>/dev/null; done
cp $OUT/record.log ./record.log 2>/dev/null
git add -A
git -c user.name=ci -c user.email=ci@local commit -qm record
git push -f origin record-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
