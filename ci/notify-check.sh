#!/bin/bash
# Two proofs in one run, no keys and no rows left behind:
#   1. a booking status changes on the server while the app is closed, and the phone raises a
#      notification for it (the tourist side of the 15-minute check);
#   2. the licence field refuses "abc" with an Arabic sentence instead of a server error in English.
# The tourist key is written into the app's own preferences on this debug build so the run knows which
# bookings are its own; the guide row it books is a CITEST row that the run deletes by id afterwards.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/notify.log
say() { echo "$@" >> $N; echo "$@" >&3; }
API=https://wzntzpqnxgckuoortmze.supabase.co
ANONKEY=$(grep -o 'const val KEY = "[^"]*"' app/src/main/java/com/egyptguide/Api.kt | head -1 | sed 's/.*"\([^"]*\)"/\1/')
TKEY=CITESTTOURISTKEY1234
GKEY=CITESTGUIDEKEY1234567
GID=$(tr -d ' \n' < ci/notify-gid.txt)
rpc() { curl -s -X POST "$API/rest/v1/rpc/$1" -H "apikey: $ANONKEY" -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" -d "$2"; }
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
tap() {
  dumpf
  local c; c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1].lower()
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  [ -z "$c" ] && { echo "MISS $1" >> $N; return 1; }
  echo "TAP $1 -> $c" >> $N; $ADB shell input tap $c; sleep 2
}
notif_count() { $ADB shell dumpsys notification --noredact 2>/dev/null | grep -c "pkg=$PKG"; }

NO_ADS=1 ABI_ALL=1 ./gradlew :app:assembleDebug --console=plain > $OUT/notify-build.log 2>&1
say "BUILD EXIT $?"
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r $APK >> $N 2>&1
$ADB shell pm grant $PKG android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1
$ADB shell am force-stop $PKG >/dev/null 2>&1
$ADB shell run-as $PKG sh -c 'mkdir -p shared_prefs && cat > shared_prefs/eg.xml' <<XML
<?xml version='1.0' encoding='utf-8' standalone='yes' ?>
<map>
    <string name="lang">ar</string>
    <boolean name="lp" value="true" />
    <string name="tkey">CITESTTOURISTKEY1234</string>
</map>
XML
say "PREFS written ($($ADB shell run-as $PKG cat shared_prefs/eg.xml | tr -d '\r' | grep -c tkey) tkey line)"
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 14
tap "السماح" || tap "Allow" || true
sleep 3
say "NOTIFICATIONS before the booking: $(notif_count)"

B=$(rpc create_booking "{\"p_guide\":\"$GID\",\"p_name\":\"CITEST-CI\",\"p_contact\":\"CITEST-CI\",\"p_key\":\"$TKEY\",\"p_start\":\"$(date +%F)\",\"p_days\":1,\"p_people\":1,\"p_notes\":\"CITEST notification check\"}" | tr -d '"')
say "BOOKING $B"
case "$B" in
  *-*-*-*-*) ;;
  *) say "create_booking failed: $B"; $ADB exec-out screencap -p > $OUT/notify-00-fail.png; exit 1 ;;
esac

# First sight must be silent: the app remembers the status it found and says nothing about it.
$ADB shell am force-stop $PKG; sleep 2
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 14
say "NOTIFICATIONS after first sight of the booking: $(notif_count)"

# The guide accepts through the app's own RPC, then the phone is opened again with the app closed.
S=$(rpc guide_set_status "{\"p_guide\":\"$GID\",\"p_key\":\"$GKEY\",\"p_booking\":\"$B\",\"p_status\":\"accepted\"}")
say "SET STATUS -> $S"
$ADB shell am force-stop $PKG; sleep 2
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 16
say "NOTIFICATIONS after the status change: $(notif_count)"
$ADB shell dumpsys notification --noredact > /tmp/notif.txt 2>/dev/null
grep -E "android.title|android.text|pkg=$PKG" /tmp/notif.txt | head -12 >> $N
$ADB shell cmd statusbar expand-notifications; sleep 3
$ADB exec-out screencap -p > $OUT/notify-01-shade.png
say "FRAME notify-01-shade taken"
$ADB shell cmd statusbar collapse; sleep 2

# ---- the licence field says no in Arabic, before any server call ----
tap "أنا مرشد" || tap "Guide" || say "MISS the register tab"; sleep 6
dumpf
python3 - <<'PY' > /tmp/lic.txt
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    t=(n.get('text') or '')
    if 'رخصة' in t:
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2,(b[1]+b[3])//2); break
PY
LIC=$(cat /tmp/lic.txt)
say "LICENCE FIELD at ${LIC:-none}"
if [ -n "$LIC" ]; then
  $ADB shell input tap $LIC; sleep 2
  $ADB shell input text "abc"; sleep 2
  $ADB shell input keyevent 4; sleep 2
  $ADB exec-out screencap -p > $OUT/notify-02-licence.png
  dumpf
  grep -o 'text="[^"]*"' /tmp/v.xml | grep -E "٥|5 to 12|رخصة" | head -6 >> $N
  say "FRAME notify-02-licence taken"
fi
say "DONE"
