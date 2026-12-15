#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# صنايع registration: does «ابعت الكود» really send a code? The network is on, the address the owner
# allowed is typed into the email field, and the app's own words are recorded. When ci/otp.txt holds the
# code that arrived by email, it is typed into the second field and «تأكيد الكود» is pressed.
set +e
PKG=com.omegalampo.sanaye3
OUT=/tmp/s3c; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/s3code.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }
focus() { $ADB shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' | tr -d '\r'; }
waitapp() {
  local i f
  for i in $(seq 1 20); do
    f=$(focus); case "$f" in *$PKG*) say "FOREGROUND ok: $f"; return 0;; esac
    sleep 3
  done
  say "FOREGROUND never the app, last: $f"; return 1
}
dumpf() { $ADB shell uiautomator dump /sdcard/s3c.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s3c.xml > /tmp/s3c.xml 2>&1; }
texts() { dumpf; python3 - <<'PY'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/s3c.xml').getroot()
except Exception: print('unreadable'); raise SystemExit
out=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if t: out.append(t)
print(' | '.join(out)[:600] or 'EMPTY SCREEN')
PY
}
taptext() {
  local c
  dumpf
  c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/s3c.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle in v:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  [ -n "$c" ] && { say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 2; }
}
field() { # tap the centre of the Nth EditText on screen
  local idx=$1 c
  dumpf
  c=$(python3 - "$idx" <<'PY'
import sys, re, xml.etree.ElementTree as ET
idx=int(sys.argv[1])
try: root=ET.parse('/tmp/s3c.xml').getroot()
except Exception: print(''); raise SystemExit
eds=[n for n in root.iter('node') if (n.get('class') or '').endswith('EditText')]
if idx>=len(eds): print(''); raise SystemExit
b=[int(x) for x in re.findall(r'\d+', eds[idx].get('bounds','[0,0][0,0]'))]
print((b[0]+b[2])//2, (b[1]+b[3])//2)
PY
)
  [ -z "$c" ] && { say "FIELD $idx NOT FOUND"; return 1; }
  say "FIELD $idx -> $c"; $ADB shell input tap $c; sleep 2; return 0
}
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }

cp ci/fixtures/sanaye3-1.1.4-test.apk /tmp/s3c.apk 2>/dev/null
say "APK bytes=$(stat -c%s /tmp/s3c.apk 2>/dev/null) sha256=$(sha256sum /tmp/s3c.apk 2>/dev/null | cut -c1-16)"
$ADB shell pm uninstall $PKG >/dev/null 2>&1
$ADB install -r /tmp/s3c.apk >> $LOG 2>&1; say "INSTALL exit=$?"
say "VERSION $($ADB shell dumpsys package $PKG 2>/dev/null | grep -m1 versionName | tr -d '\r')"
$ADB root >/dev/null 2>&1; sleep 3; $ADB wait-for-device
$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 && say "GRANT ok POST_NOTIFICATIONS"

# the network stays on for this pass: sending a code is a network call
say "NET ping: $($ADB shell ping -c1 -W3 8.8.8.8 2>&1 | tail -2 | tr '\n' ' ')"

$ADB shell am start -n $PKG/.Main >/dev/null 2>&1; sleep 10
waitapp || true
taptext "السماح"; taptext "Allow"
sleep 6
taptext "أنا زبون"; sleep 8
shot s3-code-0.png; say "STEP0 $(texts)"

field 0 && { $ADB shell input text "omegasong9@gmail.com"; sleep 3; $ADB shell input keyevent 4; sleep 2; }
shot s3-code-1.png; say "STEP1 $(texts)"

taptext "ابعت الكود"; sleep 20
shot s3-code-2.png; say "STEP2 $(texts)"
say "STEP2 focus: $(focus)"
$ADB logcat -d 2>/dev/null | grep -i -E "supabase|otp|sanaye3|ktor|okhttp" | tail -12 | tr '\n' ' ' | sed 's/^/LOGCAT /' >> $LOG
echo "" >> $LOG

# the code arrives by email; enter it only when ci/otp.txt actually holds one
if [ -f ci/otp.txt ]; then
  CODE=$(tr -dc '0-9' < ci/otp.txt | head -c 6)
  say "CODE digits=${#CODE}"
  if [ "${#CODE}" = "6" ]; then
    field 0 && { $ADB shell input text "omegasong9@gmail.com"; sleep 2; $ADB shell input keyevent 4; sleep 2; }
    field 1 && { $ADB shell input text "$CODE"; sleep 2; $ADB shell input keyevent 4; sleep 2; }
    shot s3-code-3.png; say "STEP3 $(texts)"
    taptext "تأكيد الكود"; sleep 18
    shot s3-code-4.png; say "STEP4 $(texts)"
    say "STEP4 focus: $(focus)"
    $ADB logcat -d 2>/dev/null | grep -i -E "supabase|otp|sanaye3" | tail -12 | tr '\n' ' ' | sed 's/^/LOGCAT2 /' >> $LOG
    echo "" >> $LOG
  else
    say "OTP FILE WITHOUT SIX DIGITS: skipped the confirm step"
  fi
else
  say "NO OTP FILE: send-only pass"
fi

git checkout -q -B s3c-out
for f in s3-code-0.png s3-code-1.png s3-code-2.png s3-code-3.png s3-code-4.png; do cp $OUT/$f ./$f 2>/dev/null; done
cp /tmp/s3c.xml ./s3c-screen.xml 2>/dev/null
cp $LOG ./s3code.log 2>/dev/null
git add -A; git -c user.name=ci -c user.email=ci@local commit -qm s3code
git push -f origin s3c-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
