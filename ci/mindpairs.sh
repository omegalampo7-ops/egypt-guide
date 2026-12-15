#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Mindustry before/after: the same three screens, once in English from the stock F-Droid build and once in
# Arabic from the ARABIFY copy. One emulator, one run, so the pair is the same device and the same game.
set +e
PKG=io.anuke.mindustry
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/mind.log
say() { echo "$@" >> $N; echo "$@" >&3; }
adb_() { timeout 60 $ADB "$@" </dev/null; }
dumpf() { adb_ shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; adb_ shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
shot() { adb_ exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
# tap the first node whose text or content-desc contains the needle; prints the tap or MISS
tapn() {
  dumpf
  C=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle.lower() in v.lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  if [ -z "$C" ]; then say "MISS $1"; return 1; fi
  adb_ shell input tap $C; say "TAP $1 at $C"; sleep 3; return 0
}
pushout() {
  cd "$GITHUB_WORKSPACE" || return 0
  git config user.name ci; git config user.email ci@example.com
  git checkout --orphan mind-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/mind-*.png $OUT/mind.log . 2>/dev/null
  git add -A; git commit -qm mind-out >/dev/null 2>&1; git push -f origin mind-out > $OUT/push.log 2>&1
  say "PUSH exit=$?"
}
trap pushout EXIT

# ---- English: the stock build, untouched
curl -sSL -o /tmp/mind.apk https://f-droid.org/repo/io.anuke.mindustry_1116.apk
say "STOCK APK $(stat -c%s /tmp/mind.apk 2>/dev/null) sha=$(sha256sum /tmp/mind.apk 2>/dev/null | cut -d' ' -f1)"
adb_ shell pm uninstall $PKG >/dev/null 2>&1
adb_ install -r /tmp/mind.apk >> $N 2>&1
say "INSTALL exit=$?"
adb_ shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >> $N 2>&1
sleep 25
shot mind-en-1-menu.png
dumpf; python3 - >> $N <<'PY'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print('no dump'); raise SystemExit
for n in root.iter('node'):
    t=(n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if t: print('EN:', t, n.get('bounds'))
PY
tapn "Settings"; sleep 6; shot mind-en-2-settings.png
adb_ shell input keyevent 4; sleep 3
tapn "Play"; sleep 5; shot mind-en-3-play.png
say DONE-EN
