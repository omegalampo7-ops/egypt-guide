#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# The map, measured twice on the same emulator: the published build as it is, then the same code with
# the new grouping. Numbers come from gfxinfo, and a short screen recording of the same pan each time.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/map-perf.log

# The first launch stacks three things on top of each other: the language dialog, the system
# notification prompt, and the gate. Clear the two dialogs before touching a tab, or every tap after
# this lands on a dialog and the tour reports a missing label instead of the screen it wanted.
settle() {
  tapw "Don't allow" >/dev/null 2>&1; sleep 2
  tapw "Allow" >/dev/null 2>&1; sleep 2
  tapw "OK" >/dev/null 2>&1; sleep 3
  tapw "OK" >/dev/null 2>&1; sleep 2
  dumpf
}
say() { echo "$@" >> $N; echo "$@" >&3; }
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findnode() { python3 - "$1" "$2" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]; mode=sys.argv[2]
try: root=ET.parse('/tmp/v.xml').getroot()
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
print(*out[0]) if out else print('')
PY
}
tapw() { local i c; for i in 1 2 3 4 6; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
tapclass() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" class); if [ -n "$c" ]; then $ADB shell input tap $c; sleep 2; return 0; fi; sleep 2; done; say "MISS class $1"; return 1; }
waitfor() { local i; for i in $(seq 1 $2); do dumpf; grep -q "$1" /tmp/v.xml && return 0; sleep 2; done; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
to_map() {
  $ADB shell pm uninstall $PKG >/dev/null 2>&1
  $ADB install -r "$1" >> $N 2>&1
  say "INSTALL $2 exit=$?"
  $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
  waitfor "Before you use the app" 30 || say "STEP gate not seen ($2)"
  tapclass "CheckBox"; sleep 1
  tapw "I agree"; sleep 10
  settle
  tapw "Map"; sleep 16
  settle
  dumpf
  grep -o 'content-desc="[^"]*zoom=[^"]*"' /tmp/v.xml | head -2 >> $N
}
measure() {
  local tag="$1"
  $ADB shell dumpsys gfxinfo $PKG reset >/dev/null 2>&1
  $ADB shell rm -f /sdcard/$tag.mp4 >/dev/null 2>&1
  ($ADB shell screenrecord --time-limit 14 --bit-rate 4000000 /sdcard/$tag.mp4 >/dev/null 2>&1) &
  sleep 2
  for i in 1 2 3 4 5 6; do $ADB shell input swipe 800 1200 300 1200 250; sleep 1; done
  for i in 1 2 3; do $ADB shell input swipe 540 900 540 1500 250; sleep 1; done
  $ADB shell input tap 540 1200; sleep 1
  $ADB shell input tap 540 1200; sleep 1
  wait
  sleep 2
  $ADB pull /sdcard/$tag.mp4 $OUT/$tag.mp4 >/dev/null 2>&1
  say "VIDEO $tag bytes=$(stat -c%s $OUT/$tag.mp4 2>/dev/null)"
  $ADB shell dumpsys gfxinfo $PKG > /tmp/gfx-$tag.txt 2>&1
  grep -E "Total frames rendered|Janky frames|50th percentile|90th percentile|95th percentile|99th percentile" /tmp/gfx-$tag.txt | head -8 >> $N
  dumpf
  grep -o 'content-desc="[^"]*zoom=[^"]*"' /tmp/v.xml | head -2 >> $N
  shot map-$tag.png
}
say "=== BEFORE: the published build"
curl -sL -o /tmp/published.apk "https://github.com/omegalampo7-ops/egypt-guide/releases/download/store-apk/egypt-guide-release.apk"
say "PUBLISHED bytes=$(stat -c%s /tmp/published.apk) sha256=$(sha256sum /tmp/published.apk | cut -d' ' -f1)"
to_map /tmp/published.apk before
measure before
say "=== AFTER: the same code with the new grouping"
NO_ADS=1 ./gradlew :app:assembleDebug --console=plain > $OUT/map-perf-build.log 2>&1
say "BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
to_map "$APK" after
measure after
say DONE
