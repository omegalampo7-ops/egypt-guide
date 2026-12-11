#!/bin/bash
# صنايع 2.0.2 — capture the real first-run flow on the emulator.
# Reached through ci/RUN_SANA from ci/shots.sh, the same way the gate shot is reached.
# What the app actually does (read from sanaye3/app/src/main/java/com/omegalampo/sanaye3/MainActivity.java):
#   launch -> anonymous Supabase session -> "اختار إنت مين" -> customer -> trade -> description -> address -> "ابعت الطلب"
# There is no email, no code and no password in 2.0.2; sign-in is an anonymous Supabase session.
set +e
PKG=com.omegalampo.sanaye3
OUT=/tmp/sana; mkdir -p "$OUT"
ADB=${ADB:-adb}
export ANDROID_SDK_ROOT=${ANDROID_HOME:-/usr/local/lib/android/sdk}
[ -x "$ANDROID_SDK_ROOT/platform-tools/adb" ] && ADB="$ANDROID_SDK_ROOT/platform-tools/adb"
exec 3>&1
exec >> "$OUT/script.log" 2>&1
say() { echo "$@" >&3; }
shot() { "$ADB" exec-out screencap -p > "$OUT/$1.png" 2>/dev/null; echo "SHOT $1 bytes=$(stat -c%s "$OUT/$1.png" 2>/dev/null)" >&3; }
dumpf() { "$ADB" shell uiautomator dump /sdcard/s.xml >/dev/null 2>&1; "$ADB" shell cat /sdcard/s.xml > "$OUT/s.xml" 2>/dev/null; }
texts() {
  dumpf
  python3 - "$OUT/s.xml" <<'PY'
import sys, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: print('UNREADABLE'); raise SystemExit
out=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if t: out.append(t)
print(' | '.join(out)[:600] or 'EMPTY SCREEN')
PY
}
# centre of the first node whose text or content-desc contains the needle
coords() {
  dumpf
  python3 - "$OUT/s.xml" "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[2]
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or ''):
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PY
}
taptext() { # $1 needle, $2 wait seconds, $3 label
  local c; c=$(coords "$1")
  if [ -z "$c" ]; then say "MISS '$1' (not on screen)"; return 1; fi
  say "TAP '$1' -> $c"
  "$ADB" shell input tap $c
  sleep "${2:-4}"
}
# first EditText centre
tapfield() {
  dumpf
  local c
  c=$(python3 - "$OUT/s.xml" <<'PY'
import sys, re, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    if 'EditText' in (n.get('class') or ''):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  [ -z "$c" ] && { say "MISS EditText"; return 1; }
  say "TAP field -> $c"; "$ADB" shell input tap $c; sleep 2
}

cd "$GITHUB_WORKSPACE" || exit 1
say "=== build sanaye3 ==="
chmod +x ./gradlew 2>/dev/null
./gradlew -p sanaye3 assembleDebug -q --console=plain > "$OUT/build.log" 2>&1
say "BUILD EXIT $?"
APK=$(ls sanaye3/app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
[ -s "$APK" ] || { say "NO APK - tail of build log:"; tail -25 "$OUT/build.log" >&3; exit 1; }
say "APK $APK $(stat -c%s "$APK") bytes"

"$ADB" install -r "$APK" 2>&1 | tail -2 | tee -a "$OUT/install.txt" >&3
# adb `input text` cannot type Arabic. ADBKeyboard (17 kB, open source) accepts a broadcast with any
# Unicode text, so the request in the screenshots is real Arabic rather than Latin filler.
if [ -f ci/sana/ADBKeyboard.apk ]; then
  "$ADB" install -r ci/sana/ADBKeyboard.apk >/dev/null 2>&1
  "$ADB" shell ime enable com.android.adbkeyboard/.AdbIME >/dev/null 2>&1
  "$ADB" shell ime set com.android.adbkeyboard/.AdbIME >/dev/null 2>&1
  say "IME now: $("$ADB" shell settings get secure default_input_method | tr -d '\r')"
fi
"$ADB" shell pm clear $PKG >/dev/null 2>&1
"$ADB" shell am start -n $PKG/.MainActivity >/dev/null 2>&1
sleep 12
for i in $(seq 1 20); do
  f=$("$ADB" shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')
  case "$f" in *$PKG*) say "FOREGROUND ok: $f"; break;; esac
  sleep 3
done
say "TEXTS 01: $(texts)"
shot 01-launch

taptext "أنا زبون" 5
say "TEXTS 02: $(texts)"
shot 02-customer

taptext "سباك" 4
say "TEXTS 03: $(texts)"
shot 03-trade

type_arabic() { # $1 text
  "$ADB" shell am broadcast -a ADB_INPUT_TEXT --es msg "$1" >/dev/null 2>&1
  sleep 2
}
tapfield && type_arabic "حنفية في الحمام بتنقط من امبارح"
say "TEXTS 04: $(texts)"
shot 04-description

# second EditText is the address
dumpf
addr=$(python3 - "$OUT/s.xml" <<'PY'
import sys, re, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: print(''); raise SystemExit
seen=[]
for n in root.iter('node'):
    if 'EditText' in (n.get('class') or ''):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        seen.append(((b[0]+b[2])//2, (b[1]+b[3])//2))
if len(seen)>1: print(seen[1][0], seen[1][1])
else: print('')
PY
)
if [ -n "$addr" ]; then
  say "TAP address field -> $addr"; "$ADB" shell input tap $addr; sleep 2
  type_arabic "شارع الجمهورية، المحلة الكبرى"
fi
say "TEXTS 05: $(texts)"
shot 05-address

"$ADB" shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 1
taptext "ابعت الطلب" 12
say "TEXTS 06: $(texts)"
shot 06-sent
sleep 8
say "TEXTS 07: $(texts)"
shot 07-after

# The form is cleared on success by design (MainActivity.send), so the confirmation frame shows empty
# fields. Prove the request really carries the description and the address by opening the craftsman
# side, which lists requests for the same trade.
taptext "رجوع" 4
taptext "أنا صنايعي" 6
say "TEXTS 08: $(texts)"
shot 08-craftsman-role
taptext "سباك" 8
say "TEXTS 09: $(texts)"
shot 09-craftsman-requests
sleep 8
say "TEXTS 10: $(texts)"
shot 10-requests-settled

"$ADB" logcat -d -v brief | grep -iE "sanaye3|supabase|AndroidRuntime|FATAL" | tail -60 > "$OUT/logcat.txt"
ls -l "$OUT"/*.png >&3
# The workflow uploads no artifact, so publish the frames on a branch, like the gate shot does.
cd "$GITHUB_WORKSPACE" || exit 0
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan sana-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/*.png "$OUT"/script.log "$OUT"/logcat.txt . 2>/dev/null
git add -A; git commit -qm "sanaye3 flow"; git push -f origin sana-out > "$OUT/push.log" 2>&1
echo "PUSH SANA exit=$?" >&3
