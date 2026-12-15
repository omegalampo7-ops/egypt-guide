#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# صنايع: build the app from sanaye3/ and prove the whole path on a real screen.
# Anonymous sign-in (no email, no code), a customer sends a request, and the same device then acts as a
# craftsman in that trade and must see the request. Nothing here is reported as working unless the
# frames show it.
set +e
PKG=com.omegalampo.sanaye3
OUT=/tmp/s3app; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/s3app.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }
focus() { $ADB shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' | tr -d '\r'; }
dumpf() { $ADB shell uiautomator dump /sdcard/s3app.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s3app.xml > /tmp/s3app.xml 2>&1; }
texts() { dumpf; python3 - <<'PY'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/s3app.xml').getroot()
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
try: root=ET.parse('/tmp/s3app.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle in v:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  [ -n "$c" ] && { say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 2; return 0; }
  say "TAP MISS $1"; return 1
}
field() {
  local idx=$1 c
  dumpf
  c=$(python3 - "$idx" <<'PY'
import sys, re, xml.etree.ElementTree as ET
idx=int(sys.argv[1])
try: root=ET.parse('/tmp/s3app.xml').getroot()
except Exception: print(''); raise SystemExit
eds=[n for n in root.iter('node') if (n.get('class') or '').endswith('EditText')]
if idx>=len(eds): print(''); raise SystemExit
b=[int(x) for x in re.findall(r'\d+', eds[idx].get('bounds','[0,0][0,0]'))]
print((b[0]+b[2])//2, (b[1]+b[3])//2)
PY
)
  [ -z "$c" ] && { say "FIELD $idx MISS"; return 1; }
  say "FIELD $idx -> $c"; $ADB shell input tap $c; sleep 2; return 0
}
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }

# --- build ------------------------------------------------------------------
cd "$GITHUB_WORKSPACE" 2>/dev/null || true
./gradlew -p sanaye3 assembleDebug --stacktrace > $OUT/build.log 2>&1
say "BUILD exit=$?"
APK=sanaye3/app/build/outputs/apk/debug/app-debug.apk
say "APK bytes=$(stat -c%s $APK 2>/dev/null) sha256=$(sha256sum $APK 2>/dev/null | cut -c1-16)"
if [ ! -s "$APK" ]; then
  say "NO APK, tail of build log: $(tail -c 1200 $OUT/build.log | tr '\n' ' ')"
  cp $OUT/build.log ./s3app-build.log 2>/dev/null
  git checkout -q -B s3app-out
  git add -A; git -c user.name=ci -c user.email=ci@local commit -qm s3app
  git push -f origin s3app-out > $OUT/push.log 2>&1
  say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
  exit 0
fi
VER=$(grep -oE 'versionName[^0-9]*[0-9.]+' sanaye3/app/build.gradle.kts >/dev/null 2>&1; cat sanaye3/app/VERSION | cut -d' ' -f1)
cp "$APK" "$OUT/sanaye3-$VER.apk"

# --- install and drive ------------------------------------------------------
$ADB shell pm uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" >> $LOG 2>&1; say "INSTALL exit=$?"
say "VERSION $($ADB shell dumpsys package $PKG 2>/dev/null | grep -m1 versionName | tr -d '\r')"
say "NET ping: $($ADB shell ping -c1 -W3 8.8.8.8 2>&1 | tail -1 | tr -d '\r')"
$ADB shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 12
say "FOCUS $(focus)"
shot s3app-1-start.png; say "STEP1 $(texts)"

# customer: describe a job and send it
taptext "أنا زبون"; sleep 3
shot s3app-2-customer.png; say "STEP2 $(texts)"
taptext "سباك"; sleep 3
field 0 && { $ADB shell input text "sink%sis%sleaking%sunder%sthe%sbasin"; sleep 2; $ADB shell input keyevent 4; sleep 2; }
field 1 && { $ADB shell input text "street%s5%sbuilding%s12"; sleep 2; $ADB shell input keyevent 4; sleep 2; }
shot s3app-3-filled.png; say "STEP3 $(texts)"
taptext "ابعت الطلب"; sleep 8
shot s3app-4-sent.png; say "STEP4 $(texts)"

# craftsman on the same device: the request must be there in that trade
taptext "رجوع"; sleep 3
taptext "أنا صنايعي"; sleep 3
taptext "سباك"; sleep 8
shot s3app-5-craftsman.png; say "STEP5 $(texts)"
taptext "استلم الطلب"; sleep 6
shot s3app-6-taken.png; say "STEP6 $(texts)"

$ADB logcat -d 2>/dev/null | grep -iE "sanaye3|AndroidRuntime" | tail -12 | tr '\n' ' ' | sed 's/^/LOGCAT /' >> $LOG
echo "" >> $LOG

git checkout -q -B s3app-out
cp $OUT/*.png ./ 2>/dev/null
cp "$OUT/sanaye3-$VER.apk" ./ 2>/dev/null
cp $LOG ./s3app.log 2>/dev/null
cp $OUT/build.log ./s3app-build.log 2>/dev/null
git add -A; git -c user.name=ci -c user.email=ci@local commit -qm s3app
git push -f origin s3app-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
