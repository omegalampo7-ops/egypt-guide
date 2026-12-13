#!/bin/bash
# CDDA: does its own renderer draw Arabic connected and right-to-left?
# The device locale is the input (CDDA reads it), so: root, set ar-EG, reboot, verify, then look.
set +e
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "CD-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
focus(){ echo "CD-FOCUS $1 $($ADB shell dumpsys activity activities 2>/dev/null | grep -m1 mResumedActivity | tr -d '\r')" >&3; }
booted(){ for i in $(seq 1 40); do [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && return 0; sleep 4; done; return 1; }

cd $GITHUB_WORKSPACE
curl -sL -H "Authorization: token ${GITHUB_TOKEN:-}" https://api.github.com/repos/CleverRaven/Cataclysm-DDA/releases/latest -o /tmp/rel.json
python3 - <<'PY' > /tmp/assets.txt
import json
d=json.load(open('/tmp/rel.json'))
print('TAG', d.get('tag_name',''))
for a in d.get('assets',[]):
    n=a['name']
    if n.startswith('cdda-android') and n.endswith('.apk'):
        print('ASSET', n, a['size'], a['browser_download_url'])
PY
cat /tmp/assets.txt >&3
URL=$(awk '/ASSET/ && /x64/ {print $4}' /tmp/assets.txt | head -1)
[ -z "$URL" ] && URL="https://github.com/CleverRaven/Cataclysm-DDA/releases/download/0.I-1/cdda-android-x64-2026-09-19-2324.apk"
echo "CD-URL $URL" >&3
curl -sL "$URL" -o /tmp/cdda.apk
echo "CD-APK bytes=$(stat -c%s /tmp/cdda.apk) sha256=$(sha256sum /tmp/cdda.apk|cut -d' ' -f1)" >&3

# The device locale is the app's language input: set it as root, then reboot so the framework picks it up.
tadb root >/dev/null 2>&1; sleep 4
tadb shell "setprop persist.sys.locale ar-EG; setprop persist.sys.language ar; setprop persist.sys.country EG" >/dev/null 2>&1
tadb shell settings put system system_locales ar-EG >/dev/null 2>&1
echo "CD-PRE $(tadb shell getprop persist.sys.locale | tr -d '\r')" >&3
tadb reboot >/dev/null 2>&1; sleep 20; tadb wait-for-device >/dev/null 2>&1; booted; sleep 10
echo "CD-POST locale=[$(tadb shell getprop persist.sys.locale | tr -d '\r')] config=[$(tadb shell am get-config 2>/dev/null | grep -m1 -o 'ar[^ ]*' | tr -d '\r')] $(tadb shell getprop ro.product.locale | tr -d '\r')" >&3

[ "$(stat -c%s /tmp/cdda.apk)" -lt 1000000 ] && { echo "CD-APK-BAD $(stat -c%s /tmp/cdda.apk)" >&3; exit 0; }
tadb install -r /tmp/cdda.apk >&3 2>&1 | tail -2
PKG=com.cleverraven.cataclysmdda.experimental
tadb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 30; focus 30s; shot cdda4-01-launcher.png
# the launcher's own prefs, so the next step does not guess key names
tadb shell su 0 cat /data/data/$PKG/shared_prefs/*.xml > "$OUT/cdda4-prefs.xml" 2>/dev/null
echo "CD-PREFS bytes=$(stat -c%s "$OUT/cdda4-prefs.xml")" >&3
# Arabic UI mirrors the dialog: the native-menus checkbox sits on the right
tadb shell input tap 1871 664 >/dev/null 2>&1; sleep 5; shot cdda4-02-unchecked.png
tadb shell input tap 742 861 >/dev/null 2>&1; sleep 25; focus 25s; shot cdda4-03-menu-25s.png
sleep 20; shot cdda4-04-menu-45s.png
sleep 20; shot cdda4-05-menu-65s.png
focus end
echo "CD-CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
tadb logcat -d > "$OUT/cdda4-logcat.txt" 2>/dev/null
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan cdda4-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/cdda4-* . 2>/dev/null
git add -A; git commit -qm cdda4 >/dev/null 2>&1; git push -f origin cdda4-out > "$OUT/push-cdda4.log" 2>&1
echo "CDDA4-PUSH $?" >&3; tail -2 "$OUT/push-cdda4.log" >&3
