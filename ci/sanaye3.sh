#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Launch check for صنايع: does the published file install, open, and what does it show with the network off.
# The file is installed from ci/fixtures/: the same APK itch serves to anyone who presses download, kept in
# the repo so the run needs no secret and no workflow change.
set +e
PKG=com.omegalampo.sanaye3
OUT=/tmp/s3; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/s3.log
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
dumpf() { $ADB shell uiautomator dump /sdcard/s3.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s3.xml > /tmp/s3.xml 2>&1; }
# every text on screen, one per line: the honest record of what a person sees
texts() { dumpf; python3 - <<'PY'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/s3.xml').getroot()
except Exception: print('unreadable'); raise SystemExit
out=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if t: out.append(t)
print(' | '.join(out)[:500] or 'EMPTY SCREEN')
PY
}
taptext() { # the centre of the first node whose text or desc contains this, if any
  local c
  dumpf
  c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/s3.xml').getroot()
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
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }

# --- the file itself ---------------------------------------------------------
FIX=ci/fixtures/sanaye3-1.1.4-test.apk
cp "$FIX" /tmp/s3.apk 2>/dev/null
say "APK bytes=$(stat -c%s /tmp/s3.apk 2>/dev/null) sha256=$(sha256sum /tmp/s3.apk 2>/dev/null | cut -c1-16)"
$ADB shell pm uninstall $PKG >/dev/null 2>&1
$ADB install -r /tmp/s3.apk >> $LOG 2>&1; say "INSTALL exit=$?"
say "VERSION $($ADB shell dumpsys package $PKG 2>/dev/null | grep -m1 versionName | tr -d '\r')"
$ADB shell cmd package resolve-activity --brief $PKG 2>/dev/null | tail -1 | tr -d '\r' | sed 's/^/ACTIVITY /' >> $LOG
# granted up front, the way the Egypt Guide clip does it: the notification window in front of the app is
# a system step, not the app's first screen (measured 2026-12-10: two Allow taps did nothing).
$ADB root >/dev/null 2>&1; sleep 3; $ADB wait-for-device
for perm in android.permission.POST_NOTIFICATIONS; do
  if $ADB shell pm grant $PKG $perm >/dev/null 2>&1; then say "GRANT ok $perm"; else say "GRANT skip $perm"; fi
done

# --- with the network on ----------------------------------------------------
$ADB shell am start -n $PKG/.Main >/dev/null 2>&1; sleep 10
waitapp || true
taptext "السماح"; taptext "Allow"   # a permission window is a step, not the end
sleep 8
shot s3-online.png
say "ONLINE texts: $(texts)"

# --- with the network off ---------------------------------------------------
$ADB shell svc wifi disable >/dev/null 2>&1
$ADB shell svc data disable >/dev/null 2>&1
$ADB shell settings put global airplane_mode_on 1 >/dev/null 2>&1
$ADB shell am broadcast -a android.intent.action.AIRPLANE_MODE --ez state true >/dev/null 2>&1
sleep 6
say "NET ping: $($ADB shell ping -c1 -W2 8.8.8.8 2>&1 | tail -2 | tr '\n' ' ')"
$ADB shell am force-stop $PKG; sleep 3
$ADB shell am start -n $PKG/.Main >/dev/null 2>&1; sleep 12
waitapp || true
taptext "السماح"; taptext "Allow"
sleep 10
shot s3-offline.png
say "OFFLINE texts: $(texts)"
say "OFFLINE focus: $(focus)"

# one step deeper with the network still off: the first screen working means little if the next one dies
taptext "أنا زبون"; taptext "I am a customer"
sleep 8
shot s3-offline-2.png
say "OFFLINE2 texts: $(texts)"
say "OFFLINE2 focus: $(focus)"

# --- the frames leave the runner on their own branch ------------------------
git checkout -q -B s3-out
cp $OUT/s3-online.png ./s3-online.png 2>/dev/null
cp $OUT/s3-offline.png ./s3-offline.png 2>/dev/null
cp $OUT/s3-offline-2.png ./s3-offline-2.png 2>/dev/null
cp /tmp/s3.xml ./s3-screen.xml 2>/dev/null
cp $LOG ./s3.log 2>/dev/null
git add -A; git -c user.name=ci -c user.email=ci@local commit -qm s3
git push -f origin s3-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
