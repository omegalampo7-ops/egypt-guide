#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# One run, four frames: the help card on the first screen, the complaint form behind it, a place
# request dropped on the map, and that request approved in the owner's panel and then drawn on the map.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/place.log
say() { echo "$@" >> $N; echo "$@" >&3; }
API=https://wzntzpqnxgckuoortmze.supabase.co
ANONKEY=$(grep -o 'const val KEY = "[^"]*"' app/src/main/java/com/egyptguide/Api.kt | head -1 | sed 's/.*"\([^"]*\)"/\1/')
TKEY=CITESTTOURISTKEY1234
PNAME=CITEST-PLACE-1
PICKX=300
PICKY=1250
ADMIN_KEY="${ADMIN_KEY:-}"
if [ -z "$ADMIN_KEY" ] && [ -n "$GITHUB_RUN_ID" ]; then
  ADMIN_KEY=$(printf 'eg-admin-ci:%s:%s' "$GITHUB_REPOSITORY" "$GITHUB_RUN_ID" | sha256sum | cut -d' ' -f1)
fi
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findtext() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    if needle in (n.get('text') or '') or needle in (n.get('content-desc') or ''):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
}
tap() {
  local i c
  for i in 1 2 3; do
    dumpf; c=$(findtext "$1")
    if [ -n "$c" ]; then echo "TAP $1 -> $c (try $i)" >> $N; $ADB shell input tap $c; sleep 3; return 0; fi
    sleep 3
  done
  echo "MISS $1" >> $N; return 1
}
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 taken"; }
mapstat() { dumpf; grep -o 'zoom=[^"]*' /tmp/v.xml | head -1; }
open_app() { $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep ${1:-14}; }

NO_ADS=1 ABI_ALL=1 ./gradlew :app:assembleDebug --console=plain > $OUT/place-build.log 2>&1
say "BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r $APK >> $N 2>&1
$ADB shell pm grant $PKG android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1
$ADB shell am force-stop $PKG >/dev/null 2>&1
cat > /tmp/eg.xml <<XML
<?xml version='1.0' encoding='utf-8' standalone='yes' ?>
<map>
    <string name="lang">ar</string>
    <boolean name="lp" value="true" />
    <string name="tkey">$TKEY</string>
    <string name="consent">2026-12-07-draft</string>
</map>
XML
$ADB push /tmp/eg.xml /data/local/tmp/eg.xml >/dev/null 2>&1
$ADB shell run-as $PKG mkdir -p shared_prefs >/dev/null 2>&1
$ADB shell run-as $PKG cp /data/local/tmp/eg.xml shared_prefs/eg.xml >/dev/null 2>&1
say "PREFS ok: $($ADB shell run-as $PKG cat shared_prefs/eg.xml 2>/dev/null | grep -c CITESTTOURISTKEY1234)"

open_app 16
tap "السماح" || tap "Allow" || true
sleep 2
# 1. the help card, on the first screen
$ADB shell input swipe 540 1600 540 900 500; sleep 2
shot help-01-card.png
dumpf
grep -o 'text="[^"]*"' /tmp/v.xml | head -25 >> $N
# 2. the complaint form behind it
tap "ابعت شكوى" || say "MISS the complaint button"
sleep 3
shot help-02-complaint.png
tap "إغلاق" || true; sleep 2

# 3. a place that is not on the map
tap "الخريطة" || say "MISS the map tab"; sleep 14
say "MAP before $(mapstat)"
tap "مش لاقي مكان؟" || say "MISS the can't-find button"
sleep 3
$ADB shell input tap $PICKX $PICKY; sleep 3
dumpf
FIELD=$(findtext "اسم المكان")
say "NAME FIELD ${FIELD:-none}"
if [ -n "$FIELD" ]; then
  $ADB shell input tap $FIELD; sleep 2
  $ADB shell input text "$PNAME"; sleep 2
  $ADB shell input keyevent 4; sleep 2
  shot place-01-form.png
  tap "ابعت" || say "MISS send"
  sleep 4
  shot place-02-sent.png
fi

# 4. the owner's panel approves it
$ADB shell am force-stop $PKG; sleep 2
open_app 16
$ADB shell input swipe 540 145 540 145 1200; sleep 4
dumpf
if grep -q "مفتاح الإدارة" /tmp/v.xml; then
  KEYFIELD=$(findtext "مفتاح الإدارة")
  if [ -n "$KEYFIELD" ]; then
    $ADB shell input tap $KEYFIELD; sleep 2
    $ADB shell input text "$ADMIN_KEY"; sleep 2
    $ADB shell input keyevent 4; sleep 2
    tap "فتح" || say "MISS open panel"
    sleep 8
    tap "طلبات أماكن" || say "MISS place requests tab"
    sleep 5
    shot place-03-admin.png
    dumpf
    grep -o 'text="[^"]*"' /tmp/v.xml | head -25 >> $N
    tap "اعتماد وإضافة" || say "MISS approve"
    sleep 5
    shot place-04-approved.png
  fi
else
  say "PANEL did not open"
fi

# 5. the approved place on the map
$ADB shell am force-stop $PKG; sleep 2
open_app 18
tap "الخريطة" || say "MISS the map tab"; sleep 16
say "MAP after $(mapstat)"
$ADB shell input tap $PICKX $PICKY; sleep 4
dumpf
grep -qF "$PNAME" /tmp/v.xml && say "STEP the new place opens its own card" || say "STEP the card did not show $PNAME"
shot place-05-on-map.png
say "DONE"
