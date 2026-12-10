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
# The terms gate is skipped by seeding the preference the app itself writes when a person accepts
# (measured 2026-12-10: tapping the three consent boxes, by their label, by the square and by their
# checkable nodes, never ticked them). The emulator's shell is root, so the file can be written for a
# release build too, and the clip opens on the app rather than on a legal screen.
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
# The app owns the window, or nothing below means anything: a dump of the launcher is not a screen of
# the app, and the first run of this script read one as "the gate is still up" (2026-12-10).
focusnow() { $ADB shell dumpsys window 2>/dev/null | grep -m1 -E 'mCurrentFocus' | tr -d '\r'; }
# A system permission window sits in front of the app: it is a step to clear, not the end of the run
# (measured 2026-12-10: every frame was the location permission dialog, so the tab tap and the search
# never reached the app at all).
cleardialogs() {
  local i f t
  for i in 1 2 3 4 5 6; do
    f=$(focusnow)
    case "$f" in
      *permissioncontroller*|*GrantPermissions*|*permission.ui*)
        say "DIALOG $f"
        for t in "أثناء استخدام التطبيق" "السماح فقط" "السماح" "Allow" "While using the app"; do
          if tapw "$t"; then break; fi
        done
        sleep 3 ;;
      *) return 0 ;;
    esac
  done
}
# granted up front so the dialog never appears; a permission the app does not declare is just skipped
grantperms() {
  local p
  for p in android.permission.ACCESS_FINE_LOCATION android.permission.ACCESS_COARSE_LOCATION \
           android.permission.POST_NOTIFICATIONS android.permission.READ_PHONE_STATE; do
    if $ADB shell pm grant $PKG $p >/dev/null 2>&1; then say "GRANT ok $p"; else say "GRANT skip $p"; fi
  done
}
waitapp() {
  local i p
  for i in $(seq 1 20); do
    p=$($ADB shell dumpsys window 2>/dev/null | grep -m1 -E 'mCurrentFocus' | tr -d '\r')
    case "$p" in *$PKG*) say "FOREGROUND ok: $p"; return 0;; esac
    sleep 3
  done
  say "FOREGROUND never the app, last: $p"; return 1
}
tapw() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 2; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
fieldtext() { dumpf; python3 - <<'PYX'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/r.xml').getroot()
except Exception: print('unreadable'); raise SystemExit
for n in root.iter('node'):
    if 'EditText' in (n.get('class') or ''):
        print(repr(n.get('text') or '')); raise SystemExit
print('no field')
PYX
}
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
$ADB root >/dev/null 2>&1; sleep 3; $ADB wait-for-device
grantperms

# --- skip the terms gate, the way the app's own acceptance writes it --------
$ADB root >/dev/null 2>&1; sleep 4; $ADB wait-for-device
cat > /tmp/eg.xml <<XML
<?xml version='1.0' encoding='utf-8' standalone='yes' ?>
<map>
    <string name="lang">ar</string>
    <boolean name="lp" value="true" />
    <string name="consent">2026-12-09-legal-v1.1</string>
</map>
XML
$ADB push /tmp/eg.xml /data/local/tmp/eg.xml >/dev/null 2>&1
$ADB shell "mkdir -p /data/data/$PKG/shared_prefs" >/dev/null 2>&1
$ADB shell "cp /data/local/tmp/eg.xml /data/data/$PKG/shared_prefs/eg.xml" >/dev/null 2>&1
UID_APP=$($ADB shell stat -c %u /data/data/$PKG 2>/dev/null | tr -d '\r')
$ADB shell "chown $UID_APP:$UID_APP /data/data/$PKG/shared_prefs/eg.xml" >/dev/null 2>&1
$ADB shell "chmod 660 /data/data/$PKG/shared_prefs/eg.xml" >/dev/null 2>&1
say "PREFS uid=$UID_APP consent=$($ADB shell cat /data/data/$PKG/shared_prefs/eg.xml 2>/dev/null | grep -c 'legal-v1.1')"

$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 10
cleardialogs
waitapp || true
shot after-launch.png
for i in 1 2 3 4 5 6; do dumpf; grep -q "المرشدين" /tmp/r.xml && break; sleep 3; done
if grep -q "المرشدين" /tmp/r.xml; then say "GATE passed"; else say "GATE still on the consent screen"; fi

# --- the Arabic keyboard for the search line -------------------------------
curl -sL -o /tmp/ADBKeyboard.apk https://github.com/senzhk/ADBKeyBoard/raw/master/ADBKeyboard.apk
say "IME APK bytes=$(stat -c%s /tmp/ADBKeyboard.apk 2>/dev/null)"
$ADB install -r /tmp/ADBKeyboard.apk >> $LOG 2>&1; say "IME INSTALL exit=$?"
IME=$($ADB shell ime list -a 2>/dev/null | tr -d '\r' | grep -i 'adbkeyboard' | head -1)
say "IME PACKAGES $($ADB shell pm list packages 2>/dev/null | grep -ci adbkeyboard)"
say "IME COMPONENT [$IME]"
[ -n "$IME" ] && $ADB shell ime enable "$IME" >> $LOG 2>&1 && $ADB shell ime set "$IME" >> $LOG 2>&1
say "IME NOW $($ADB shell settings get secure default_input_method | tr -d '\r')"

# --- the clip ---------------------------------------------------------------
$ADB shell am force-stop $PKG; sleep 3
$ADB shell rm -f /sdcard/rec.mp4 >/dev/null 2>&1
$ADB shell screenrecord --size 1080x1920 --bit-rate 8000000 --time-limit 60 /sdcard/rec.mp4 >/dev/null 2>&1 &
sleep 1
say "REC START"
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
sleep 8
cleardialogs
waitapp || true
sleep 3
# the tab is at these bounds on this 1080x1920 display (measured from a dump of this screen); the text
# lookup is tried first because it survives a layout change, the coordinates are the fallback
tapw "الخريطة" || { say "MAP TAB by coords"; $ADB shell input tap 756 1799; }
sleep 5
say "ZOOM BEFORE $(zoomnow)"
shot rec-map.png

# the search line, then the name, typed in three pieces so the field fills on camera
dumpf; FIELD=$(findnode "EditText" class); say "FIELD $FIELD"
[ -n "$FIELD" ] && $ADB shell input tap $FIELD
sleep 2
say "FIELD BEFORE $(fieldtext)"
for chunk in "معبد" " حتشب" "سوت"; do
  B64=$(printf '%s' "$chunk" | base64 -w0)
  $ADB shell am broadcast -a ADB_INPUT_B64 --es msg "$B64" >> $LOG 2>&1
  sleep 0.7
done
sleep 2
T2=$(fieldtext); say "FIELD AFTER IME $T2"
# The IME did not register on API 34 (ime list -a came back empty for it), so the same words are tried
# through the plain input command, and a Latin spelling is the last resort because the search matches
# names in both scripts. Which one worked is written to the log; nothing is assumed.
case "$T2" in
  *حتشبسوت*) say "TYPING via IME ok" ;;
  *)
    $ADB shell input text "معبد حتشبسوت" >/dev/null 2>&1; sleep 2
    T3=$(fieldtext); say "FIELD AFTER INPUT $T3"
    case "$T3" in
      *حتشبسوت*) say "TYPING via input text ok" ;;
      *)
        $ADB shell input text "hatshepsut" >/dev/null 2>&1; sleep 2
        say "FIELD AFTER LATIN $(fieldtext)"; say "TYPING fell back to Latin" ;;
    esac ;;
esac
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
ZBEFORE=$(zoomnow)
if [ -n "$DEV" ]; then pinch 540 700 120 380; else say "PINCH skipped: no touch device"; fi
sleep 4
ZAFTER=$(zoomnow); say "ZOOM AFTER $ZAFTER"
if [ "$ZAFTER" = "$ZBEFORE" ]; then
  # the map takes a double tap to zoom too; if the multi-touch write was ignored, this still shows a zoom
  $ADB shell input tap 540 700; sleep 0.25; $ADB shell input tap 540 700; sleep 5
  say "ZOOM AFTER DOUBLE TAP $(zoomnow)"
fi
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

# --- the preference is read on a cold start, not only on the first launch ---
# The gate is only really skipped if the app remembers it: close it, open it again, and the legal screen
# must not come back. If the consent button is on screen here, the seeded file was not read and the clip
# above is not valid, whatever it looks like.
$ADB shell am force-stop $PKG; sleep 4
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 14
shot reopen.png
dumpf
say "REOPEN consent_button=$(grep -c 'أوافق وأبدأ' /tmp/r.xml) guides=$(grep -c 'المرشدين' /tmp/r.xml)"
$ADB shell am force-stop $PKG; sleep 2
tail -6 $LOG

# --- the frames and the clip leave the runner on their own branch -----------
git checkout -q -B record-out
cp $OUT/rec.mp4 ./record-map-1080x1920.mp4 2>/dev/null
for f in rec-map rec-typed rec-results rec-place rec-pinch reopen; do cp $OUT/$f.png ./record-frame-$f.png 2>/dev/null; done
cp /tmp/r.xml ./record-screen.xml 2>/dev/null
cp $OUT/record.log ./record.log 2>/dev/null
git add -A
git -c user.name=ci -c user.email=ci@local commit -qm record
git push -f origin record-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
