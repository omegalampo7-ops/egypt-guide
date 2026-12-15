# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# DANGER: WRITES TO THE LIVE DATABASE (creates bookings and posts). Do not run against production.
# E2E self-test: a brand-new tourist's journey. Two modes, picked from live data:
#  - guide mode: the approved test guide exists -> full booking/accept/complete/rate/reply journey
#  - empty mode: no approved guides -> verify the empty state and the open-request form
# Needs: $ADB, $OUT, helpers dump/tapText/shot, $ANONKEY, $GID (approved test guide), $GKEY.
tapExact() {
  dump
  local coords
  coords=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1]
try: root = ET.parse('/tmp/ui.xml').getroot()
except Exception:
    print(''); raise SystemExit
for node in root.iter('node'):
    for attr in ('text', 'content-desc'):
        if needle == (node.get(attr) or ''):
            b = [int(x) for x in re.findall(r'\d+', node.get('bounds', '[0,0][0,0]'))]
            print((b[0] + b[2]) // 2, (b[1] + b[3]) // 2); raise SystemExit
print('')
PY
)
  if [ -z "$coords" ]; then echo "MISSX $1" >> $OUT/tour.log; return 1; fi
  echo "TAPX $1 -> $coords" >> $OUT/tour.log
  $ADB shell input tap $coords; sleep ${2:-4}
}
typeText() {
  # chunked typing: long single `input text` calls drop tail characters on the emulator
  local s="${1// /%s}"
  while [ -n "$s" ]; do
    $ADB shell input text "${s:0:40}"; sleep 1; s="${s:40}"
  done
  sleep 1; $ADB shell input keyevent 4; sleep 1
}
SB=https://wzntzpqnxgckuoortmze.supabase.co
api() { curl -s -X POST "$SB/rest/v1/rpc/$1" -H "apikey: $ANONKEY" -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" -d "$2"; }

echo "E2E START" >> $OUT/tour.log
# back to English first (tour ended in Arabic; in RTL the globe button sits top-left)
if ! tapExact "🌐 AR" 3; then $ADB shell input tap 110 207; sleep 3; fi
tapText "English" 6
sleep 2
dump
if grep -q 'مرشد مصر' /tmp/ui.xml; then echo "STILL-ARABIC retry" >> $OUT/tour.log; $ADB shell input tap 110 207; sleep 3; tapText "English" 6; sleep 2; fi
# which mode? ask the live backend
GUIDE_PRESENT=$(curl -s "$SB/rest/v1/guides?select=id&name=eq.Test%20Guide%20Amr" -H "apikey: $ANONKEY" -H "Authorization: Bearer $ANONKEY" | python3 -c 'import sys,json
try: print("yes" if json.load(sys.stdin) else "")
except Exception: print("")' 2>/dev/null)
echo "GUIDE_PRESENT=$GUIDE_PRESENT" >> $OUT/tour.log
tapExact "Guides" 4

if [ -z "$GUIDE_PRESENT" ]; then
  echo "MODE=empty (no approved guides)" >> $OUT/tour.log
  # 1. empty state: onboarding message + open-request form. Top of the form first.
  $ADB shell input swipe 540 700 540 1700 500; sleep 2
  shot e2e-01-empty-state
  tapText "Your name" 3 && typeText "Sara E2E"
  tapText "WhatsApp or phone" 3 && typeText "201222333444"
  tapText "Pick start date" 4
  if ! tapExact "15" 3; then tapText "15" 3; fi
  tapExact "OK" 3
  $ADB shell input swipe 540 1800 540 700 400; sleep 2
  shot e2e-02-open-request-form
  if ! tapText "Send request" 6; then $ADB shell input swipe 540 1800 540 500 400; sleep 2; tapText "Send request" 6; fi
  sleep 4; shot e2e-03-request-sent
  # 2. verify the open request landed in the backend with the right label
  TKEY=""
  for i in 1 2 3; do
    TKEY=$($ADB shell run-as com.egyptguide.app cat /data/data/com.egyptguide.app/shared_prefs/eg.xml 2>/dev/null | grep -o '<string name="tkey">[^<]*' | sed 's/.*>//')
    [ -n "$TKEY" ] && break; sleep 2
  done
  echo "TKEY len=${#TKEY}" >> $OUT/tour.log
  if [ -z "$TKEY" ]; then $ADB shell run-as com.egyptguide.app cat /data/data/com.egyptguide.app/shared_prefs/eg.xml >> $OUT/tour.log 2>&1; fi
  sleep 1
  OB=$(api tourist_bookings "{\"p_key\":\"$TKEY\"}" | python3 -c 'import sys,json
a=json.load(sys.stdin)
print(a[0]["guide_name"]+"|"+a[0]["status"]+"|price="+str(a[0]["agreed_price"]) if a else "MISSING")' 2>/dev/null)
  echo "OPENREQ=$OB" >> $OUT/tour.log
  tapExact "My trips" 4; sleep 2; shot e2e-04-my-trips-open
  # 3. language picker: should list exactly the curated set
  tapExact "🌐 EN" 4; sleep 2; shot e2e-05-lang-picker
  dump
  python3 - >> $OUT/tour.log <<'PY'
import xml.etree.ElementTree as ET
try: root = ET.parse('/tmp/ui.xml').getroot()
except Exception: print('LANGPICK dump failed'); raise SystemExit
texts = [n.get('text') or '' for n in root.iter('node')]
expect = ["العربية","English","Deutsch","Français","Italiano","Español","中文","Türkçe","Português","Русский"]
found = [e for e in expect if any(e in t for t in texts)]
print('LANGPICK found %d/10: %s' % (len(found), ','.join(found)))
PY
  tapExact "English" 3; sleep 2
  # 4. community: post as the tourist (name field is empty on a fresh install)
  tapText "Community" 5
  tapText "Share your trip or ask a question" 4
  tapText "Your name" 3 && typeText "Sara E2E"
  tapText "Write here" 3 && typeText "Just finished 3 days in Cairo. Pyramids at sunrise were worth it!"
  shot e2e-08-writing-post
  tapExact "Post" 5
  sleep 3; shot e2e-09-community-feed
  echo "EMPTY MODE: guide reply step skipped - needs an approved guide" >> $OUT/tour.log
  echo "E2E END" >> $OUT/tour.log
  exit 0
fi

echo "MODE=guide" >> $OUT/tour.log
# 1. open the test guide, badges visible
# 1. open the test guide, badges visible
tapText "Test Guide Amr" 6; shot e2e-01-guide-badges
# 2. fill the booking form
$ADB shell input swipe 540 1800 540 700 400; sleep 2
tapText "Your name" 3 && typeText "Sara E2E"
tapText "WhatsApp or phone" 3 && typeText "201222333444"
tapText "Pick start date" 4
if ! tapExact "15" 3; then tapText "15" 3; fi
tapExact "OK" 3
$ADB shell input swipe 540 1800 540 700 400; sleep 2
shot e2e-02-form-filled
if ! tapText "Send request" 6; then $ADB shell input swipe 540 1800 540 500 400; sleep 2; tapText "Send request" 6; fi
sleep 3; shot e2e-03-trip-requested
tapExact "My trips" 4
# 3. guide accepts and completes (backend, as the guide)
TKEY=$($ADB shell run-as com.egyptguide.app cat /data/data/com.egyptguide.app/shared_prefs/eg.xml 2>/dev/null | grep -o '<string name="tkey">[^<]*' | sed 's/.*>//')
echo "TKEY=${TKEY:0:6}..." >> $OUT/tour.log
BID=$(api tourist_bookings "{\"p_key\":\"$TKEY\"}" | python3 -c 'import sys,json; a=json.load(sys.stdin); print(a[0]["id"] if a else "")' 2>/dev/null)
echo "BID=$BID" >> $OUT/tour.log
if [ -n "$BID" ]; then
api guide_set_status "{\"p_guide\":\"$GID\",\"p_key\":\"$GKEY\",\"p_booking\":\"$BID\",\"p_status\":\"accepted\"}" >> $OUT/api.log 2>&1
else echo "NO-BOOKING skip accept" >> $OUT/tour.log; fi
sleep 2; tapText "Refresh" 4; shot e2e-04-trip-accepted
if [ -n "$BID" ]; then
api guide_set_status "{\"p_guide\":\"$GID\",\"p_key\":\"$GKEY\",\"p_booking\":\"$BID\",\"p_status\":\"completed\"}" >> $OUT/api.log 2>&1
fi
sleep 2; tapText "Refresh" 4; shot e2e-05-trip-completed
# 4. rate in the UI: tap the 5th star (rightmost clickable between the title and the comment field), then submit
dump
STAR=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try: root = ET.parse('/tmp/ui.xml').getroot()
except Exception: print(''); raise SystemExit
def bb(n): return [int(x) for x in re.findall(r'\d+', n.get('bounds', '[0,0][0,0]'))]
y1 = y2 = None
for node in root.iter('node'):
    t = node.get('text') or ''
    if t == 'Rate your guide': y1 = bb(node)[3]
    if t.startswith('Comment'): y2 = bb(node)[1]
best = None
for node in root.iter('node'):
    if node.get('clickable') == 'true' and y1 is not None and y2 is not None:
        b = bb(node); cx = (b[0]+b[2])//2; cy = (b[1]+b[3])//2
        if y1 < cy < y2 and (best is None or cx > best[0]): best = (cx, cy)
print(' '.join(map(str, best)) if best else '')
PY
)
if [ -n "$STAR" ]; then echo "TAPSTAR -> $STAR" >> $OUT/tour.log; $ADB shell input tap $STAR; sleep 2; else echo "MISSSTAR" >> $OUT/tour.log; fi
shot e2e-06-stars-picked
tapText "Submit rating" 5
sleep 2; shot e2e-07-rated
# 5. community: post as the tourist
tapText "Community" 5
tapText "Share your trip or ask a question" 4
# name is pre-filled from the booking (prefs.touristName); just write the body
tapText "Write here" 3 && typeText "Just finished 3 days in Cairo with a guide from this app. Pyramids at sunrise were worth it!"
shot e2e-08-writing-post
tapExact "Post" 5
sleep 3; shot e2e-09-community-feed
# 6. guide replies (backend, as the approved guide)
PID=$(api list_posts "{}" | python3 -c 'import sys,json; a=json.load(sys.stdin); print(a[0]["id"] if a else "")' 2>/dev/null)
echo "PID=$PID" >> $OUT/tour.log
if [ -n "$PID" ]; then
api create_post "{\"p_parent\":\"$PID\",\"p_kind\":\"guide\",\"p_name\":\"Test Guide Amr (test only)\",\"p_key\":\"$GKEY\",\"p_city\":null,\"p_body\":\"Thank you Sara! It was a pleasure. Next time try the Citadel at sunset.\",\"p_photo\":null}" >> $OUT/api.log 2>&1
sleep 2
tapExact "Replies" 5; shot e2e-10-replies
tapExact "Close" 3
else echo "NO-POST skip reply" >> $OUT/tour.log; fi
# 7. back to the guide profile: badges now show a completed trip + rating
tapExact "Guides" 4
tapText "Test Guide Amr" 5
shot e2e-11-badges-after-trip
echo "E2E END" >> $OUT/tour.log
