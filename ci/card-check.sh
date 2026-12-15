#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# One card, one frame: the place at Luxor that used to head its card with the bare English word
# "Temple". Read-only: no keys, no rows, no writes.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
C=$OUT/card.log
say() { echo "$@" >> $C; echo "$@" >&3; }
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
mapstat() { dumpf; grep -o 'zoom=[^"]*' /tmp/v.xml | head -1; }
field() { echo "$1" | sed -n "s/.*$2=\([^ ]*\).*/\1/p"; }

NO_ADS=1 ABI_ALL=1 ./gradlew :app:assembleRelease --console=plain \
  -Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore -Pandroid.injected.signing.store.password=android \
  -Pandroid.injected.signing.key.alias=androiddebugkey -Pandroid.injected.signing.key.password=android > $OUT/card-build.log 2>&1
say "CARD BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/release/*.apk | head -1)
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r $APK >> $C 2>&1
$ADB shell pm grant $PKG android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1
$ADB shell settings put system show_touches 0
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 14
$ADB shell input tap 540 718; sleep 8
$ADB shell input tap 757 2180; sleep 14
for i in 1 2 3 4; do
  [ -n "$(mapstat)" ] && break
  say "map not up, retry $i"
  $ADB shell input tap 757 2180; sleep 8
done
say "MAP start $(mapstat)"
# The same two cluster presses the promo used, from the country view down onto Luxor.
for i in 1 2 3 4 5; do
  LINE=$(mapstat); Z=$(field "$LINE" zoom); C0=$(field "$LINE" c0)
  [ -z "$C0" ] && break
  awk -v z="$Z" 'BEGIN{exit !(z+0>=8)}' && break
  say "tap cluster $C0 from zoom=$Z"
  $ADB shell input tap ${C0%,*} ${C0#*,}; sleep 5
done
say "MAP zoomed $(mapstat)"
P1=$(field "$(mapstat)" p1)
say "P1 $P1"
XY=${P1%%|*}; NAME=${P1#*|}
if [ -n "$XY" ] && [ "$XY" != "$P1" ]; then
  $ADB shell input tap ${XY%,*} ${XY#*,}; sleep 5
  dumpf
  $ADB exec-out screencap -p > $OUT/card-01-temple.png
  say "CARD frame taken for '$NAME'"
  python3 - <<'PY' >> $C 2>&1
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception as e: print('dump failed', e); raise SystemExit
texts=[n.get('text') for n in root.iter('node') if n.get('text')]
print('CARD TEXTS ' + ' | '.join(texts[:14]))
PY
else
  say "NO PIN for the card beat"
fi
