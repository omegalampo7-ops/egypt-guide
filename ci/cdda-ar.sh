#!/bin/bash
# Does the Cataclysm: Dark Days Ahead engine draw Arabic connected and right-to-left?
# Newest official Android x64 APK, device locale to ar-EG, then photograph what it draws.
set +e
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "CD-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
focus(){ echo "CD-FOCUS $1 $($ADB shell dumpsys activity activities 2>/dev/null | grep -m1 mResumedActivity | tr -d '\r')" >&3; }

cd $GITHUB_WORKSPACE
curl -sL https://api.github.com/repos/CleverRaven/Cataclysm-DDA/releases/latest -o /tmp/rel.json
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
[ -z "$URL" ] && URL=$(awk '/ASSET/ {print $4}' /tmp/assets.txt | head -1)
echo "CD-URL $URL" >&3
curl -sL "$URL" -o /tmp/cdda.apk
echo "CD-APK bytes=$(stat -c%s /tmp/cdda.apk) sha256=$(sha256sum /tmp/cdda.apk|cut -d' ' -f1)" >&3

# device locale to Arabic before the app ever starts
tadb shell "setprop persist.sys.locale ar-EG; setprop persist.sys.language ar; setprop persist.sys.country EG" >/dev/null 2>&1
tadb shell settings put system system_locales ar-EG >/dev/null 2>&1
tadb shell stop >/dev/null 2>&1; sleep 4; tadb shell start >/dev/null 2>&1
tadb wait-for-device >/dev/null 2>&1
for i in $(seq 1 30); do [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 3; done
sleep 8
echo "CD-LOCALE $(tadb shell getprop persist.sys.locale | tr -d '\r') / $(tadb shell getprop ro.product.locale | tr -d '\r')" >&3

tadb install -r /tmp/cdda.apk >&3 2>&1 | tail -2
PKG=$(tadb shell pm list packages 2>/dev/null | grep -iE 'cataclysm|cdda' | head -1 | sed 's/package://' | tr -d '\r')
echo "CD-PKG $PKG" >&3
[ -z "$PKG" ] && { echo "CD-NO-PKG" >&3; exit 0; }
tadb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 25; focus 25s; shot cdda-01-25s.png
sleep 20; focus 45s; shot cdda-02-45s.png
sleep 20; shot cdda-03-65s.png
echo "CD-CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
tadb logcat -d > "$OUT/cdda-logcat.txt" 2>/dev/null
echo "CD-LOGCAT bytes=$(stat -c%s "$OUT/cdda-logcat.txt")" >&3

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan cdda-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/cdda-* . 2>/dev/null
git add -A; git commit -qm cdda >/dev/null 2>&1; git push -f origin cdda-out > "$OUT/push-cdda.log" 2>&1
echo "CDDA-PUSH $?" >&3; tail -2 "$OUT/push-cdda.log" >&3
