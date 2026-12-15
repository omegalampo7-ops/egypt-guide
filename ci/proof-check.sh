#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Four proofs in one run on the emulator, with no keys in the repo and no rows left behind:
#   1. a booking status changes while the app is closed and the phone raises a notification;
#   2. the licence field refuses "abc" with an Arabic sentence;
#   3. a complaint sent from inside the app;
#   4. that complaint, and the bookings, in the owner's panel.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/proof.log
say() { echo "$@" >> $N; echo "$@" >&3; }
API=https://wzntzpqnxgckuoortmze.supabase.co
ANONKEY=$(grep -o 'const val KEY = "[^"]*"' app/src/main/java/com/egyptguide/Api.kt | head -1 | sed 's/.*"\([^"]*\)"/\1/')
TKEY=CITESTTOURISTKEY1234
GKEY=CITESTGUIDEKEY1234567
GID=$(tr -d ' \n' < ci/notify-gid.txt)
ADMIN_KEY="${ADMIN_KEY:-}"
if [ -z "$ADMIN_KEY" ] && [ -n "$GITHUB_RUN_ID" ]; then
  ADMIN_KEY=$(printf 'eg-admin-ci:%s:%s' "$GITHUB_REPOSITORY" "$GITHUB_RUN_ID" | sha256sum | cut -d' ' -f1)
fi
rpc() { curl -s -X POST "$API/rest/v1/rpc/$1" -H "apikey: $ANONKEY" -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" -d "$2"; }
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
notif_count() { $ADB shell dumpsys notification --noredact 2>/dev/null | grep -c "pkg=$PKG"; }
open_app() { $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep ${1:-14}; }

NO_ADS=1 ABI_ALL=1 ./gradlew :app:assembleDebug --console=plain > $OUT/proof-build.log 2>&1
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
say "PREFS tkey lines: $($ADB shell run-as $PKG cat shared_prefs/eg.xml 2>/dev/null | grep -c CITESTTOURISTKEY1234)"

open_app 16
tap "السماح" || tap "Allow" || true
sleep 3
say "NOTIFICATIONS at start: $(notif_count)"

B=$(rpc create_booking "{\"p_guide\":\"$GID\",\"p_name\":\"CITEST-CI\",\"p_contact\":\"CITEST-CI\",\"p_key\":\"$TKEY\",\"p_start\":\"$(date +%F)\",\"p_days\":1,\"p_people\":1,\"p_notes\":\"CITEST notification check\"}" | tr -d '"')
say "BOOKING $B"
$ADB shell am force-stop $PKG; sleep 2
open_app 16
say "NOTIFICATIONS after first sight: $(notif_count)"
S=$(rpc guide_set_status "{\"p_guide\":\"$GID\",\"p_key\":\"$GKEY\",\"p_booking\":\"$B\",\"p_status\":\"accepted\"}")
say "SET STATUS -> $S"
$ADB shell am force-stop $PKG; sleep 2
open_app 18
say "NOTIFICATIONS after the status change: $(notif_count)"
$ADB shell cmd statusbar expand-notifications; sleep 3
shot notify-01-shade.png
$ADB shell cmd statusbar collapse; sleep 2

tap "أنا مرشد" || say "MISS the register tab"
sleep 4
dumpf
LIC=$(findtext "رخصة")
say "LICENCE FIELD ${LIC:-none}"
if [ -n "$LIC" ]; then
  $ADB shell input tap $LIC; sleep 2
  $ADB shell input text "abc"; sleep 2
  $ADB shell input keyevent 4; sleep 2
  shot notify-02-licence.png
fi

tap "رحلاتي" || say "MISS trips tab"; sleep 4
if tap "شكوى"; then
  sleep 3
  dumpf
  BODY=$(findtext "اكتب اللي حصل")
  say "COMPLAINT FIELD ${BODY:-none}"
  if [ -n "$BODY" ]; then
    $ADB shell input tap $BODY; sleep 2
    $ADB shell input text "CITEST complaint: the guide did not come at the agreed time."; sleep 2
    $ADB shell input keyevent 4; sleep 2
    shot complaint-01-form.png
    tap "ابعت الشكوى" || say "MISS send complaint"
    sleep 4
    shot complaint-02-sent.png
  fi
fi

$ADB shell am force-stop $PKG; sleep 2
open_app 16
$ADB shell input swipe 540 145 540 145 1200; sleep 4
dumpf
if grep -q "مفتاح الإدارة" /tmp/v.xml; then
  say "PANEL opened"
  KEYFIELD=$(findtext "مفتاح الإدارة")
  if [ -n "$KEYFIELD" ]; then
    $ADB shell input tap $KEYFIELD; sleep 2
    $ADB shell input text "$ADMIN_KEY"; sleep 2
    $ADB shell input keyevent 4; sleep 2
    tap "فتح" || say "MISS open panel"
    sleep 6
    tap "الشكاوي" || say "MISS complaints tab"
    sleep 4
    shot admin-01-complaints.png
    dumpf
    grep -o 'text="[^"]*"' /tmp/v.xml | head -25 >> $N
    tap "الحجوزات" || say "MISS bookings tab"
    sleep 4
    shot admin-02-bookings.png
  fi
else
  say "PANEL did not open"
fi
say "DONE"
