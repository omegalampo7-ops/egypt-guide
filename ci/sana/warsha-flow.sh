#!/bin/bash
# ورشتك 1.1 — real first-run flow on the emulator: role -> sign up (email + password) -> request -> craftsman sees it.
# Reached through ci/RUN_WARSHA from ci/shots.sh. The APK is committed because the app is built outside
# this repo with a local SDK; the file under test is the one that ships.
set +e
PKG=com.omegalampo.warsha
OUT=/tmp/warsha-shots; mkdir -p "$OUT"
ADB=${ADB:-adb}
export ANDROID_SDK_ROOT=${ANDROID_HOME:-/usr/local/lib/android/sdk}
[ -x "$ANDROID_SDK_ROOT/platform-tools/adb" ] && ADB="$ANDROID_SDK_ROOT/platform-tools/adb"
exec > >(tee -a "$OUT/script.log") 2>&1
shot() { "$ADB" exec-out screencap -p > "$OUT/$1.png" 2>/dev/null; echo "SHOT $1 bytes=$(stat -c%s "$OUT/$1.png" 2>/dev/null)"; }
dumpf() { "$ADB" shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1; "$ADB" shell cat /sdcard/w.xml > "$OUT/w.xml" 2>/dev/null; }
texts() {
  dumpf
  python3 - "$OUT/w.xml" <<'PY'
import sys, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: print('UNREADABLE'); raise SystemExit
out=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if t: out.append(t)
print(' | '.join(out)[:700] or 'EMPTY SCREEN')
PY
}
coords() {
  dumpf
  python3 - "$OUT/w.xml" "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[2]
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or ''):
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PY
}
taptext() {
  local c; c=$(coords "$1")
  if [ -z "$c" ]; then echo "MISS '$1'"; return 1; fi
  echo "TAP '$1' -> $c"; "$ADB" shell input tap $c; sleep "${2:-4}"
}
field_n() { # $1 index of EditText
  dumpf
  local c
  c=$(python3 - "$OUT/w.xml" "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
i=int(sys.argv[2]); seen=[]
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    if 'EditText' in (n.get('class') or ''):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        seen.append(((b[0]+b[2])//2, (b[1]+b[3])//2))
print(seen[i][0], seen[i][1]) if len(seen)>i else print('')
PY
)
  [ -z "$c" ] && { echo "MISS EditText $1"; return 1; }
  echo "TAP field $1 -> $c"; "$ADB" shell input tap $c; sleep 2
}
# A throwaway password for the test account. Never printed; the account is reset to a vault-stored
# password from outside after the run.
PASS=QcxFKLtmHiAfRaqgfmek  # throwaway CI account on this project: no link to the user, no data, worthless if public

"$ADB" install -r ci/sana/warsha.apk 2>&1 | tail -2
"$ADB" shell pm clear $PKG >/dev/null 2>&1
# Run 48784618762: every frame was the system dialog "Allow ورشة to send you notifications?".
# Grant it up front, and tap Allow anyway if a dialog still shows.
"$ADB" shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
"$ADB" shell am start -n $PKG/.Main >/dev/null 2>&1
sleep 10
for i in $(seq 1 20); do
  f=$("$ADB" shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')
  case "$f" in *$PKG*) echo "FOREGROUND ok: $f"; break;; esac
  sleep 3
done
# dismiss any first-launch system dialog (notifications / battery)
for dlg in "Allow" "Don’t allow" "OK"; do
  c=$(coords "$dlg")
  if [ -n "$c" ]; then echo "DIALOG '$dlg' -> $c"; "$ADB" shell input tap $c; sleep 3; break; fi
done
sleep 2
echo "TEXTS 01: $(texts)"; shot 01-launch

taptext "أنا صاحب سيارة" 5
echo "TEXTS 02: $(texts)"; shot 02-role-customer

field_n 0 && "$ADB" shell input text "ci-warsha-6j9ofnrb@example.com" && sleep 1
field_n 1 && "$ADB" shell input text "$PASS" && sleep 1
echo "TEXTS 03: $(texts)"; shot 03-signup-form

taptext "دخول بكلمة السر" 12
echo "TEXTS 04: $(texts)"; shot 04-after-signup

taptext "صيانة دورية" 4
echo "TEXTS 05: $(texts)"; shot 05-service

field_n 0 && "$ADB" shell input text "Kia%aCerato%a2016%anoise%ain%abrakes" && sleep 1
field_n 1 && "$ADB" shell input text "Mahalla%aEl%aKubra" && sleep 1
echo "TEXTS 06: $(texts)"; shot 06-request-form

taptext "إرسال الطلب" 10
echo "TEXTS 07: $(texts)"; shot 07-sent

# craftsman side: the request must be visible with its text
taptext "تسجيل الخروج" 6
taptext "أنا ورشة" 6
echo "TEXTS 08: $(texts)"; shot 08-role-workshop
taptext "صيانة دورية" 8
echo "TEXTS 09: $(texts)"; shot 09-workshop-requests
sleep 6
echo "TEXTS 10: $(texts)"; shot 10-workshop-settled

"$ADB" logcat -d -v brief | grep -iE "warsha|supabase|AndroidRuntime|FATAL" | tail -60 > "$OUT/logcat.txt"
ls -l "$OUT"/*.png
cd "$GITHUB_WORKSPACE" || exit 0
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan warsha-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/*.png "$OUT"/script.log "$OUT"/logcat.txt . 2>/dev/null
git add -A; git commit -qm "warsha flow"; git push -f origin warsha-out > "$OUT/push.log" 2>&1
echo "PUSH WARSHA exit=$?"
