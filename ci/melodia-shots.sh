#!/bin/bash
# Melodia 2.7 store screenshots: install the published v2.7 APK, run one search, take three shots.
set +e
PKG=com.melodia.app
OUT=/tmp/shots; mkdir -p $OUT
exec 3>&1
exec > $OUT/script.log 2>&1
ADB=$ANDROID_HOME/platform-tools/adb
APK=/tmp/melodia-2.7.apk
WANT=38c6880f7d87f9a70583b3793ae9270a8dff0707b57c12f819c7a7fb4acc70ba
for try in 1 2 3 4 5; do
  curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 --max-time 300 -o $APK \
    https://github.com/omegalampo7-ops/melodia-v2/releases/download/v2.7/melodia-2.7.apk && break
  echo "download try $try failed"; rm -f $APK; sleep 10
done
GOT=$(sha256sum $APK | cut -d' ' -f1)
echo "APK sha256: $GOT bytes: $(stat -c%s $APK)"
if [ "$GOT" != "$WANT" ]; then echo "SHA256 MISMATCH: refusing to install" >&3; exit 1; fi
$ADB install -r $APK
$ADB shell dumpsys package $PKG | grep -E 'versionCode|versionName' | head -3
shot() { $ADB exec-out screencap -p > $OUT/$1.png; echo "SHOT $1 $(stat -c%s $OUT/$1.png)" >> $OUT/tour.log; }
dump() { rm -f /tmp/ui.xml; for i in 1 2 3; do $ADB shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; $ADB pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1; [ -s /tmp/ui.xml ] && break; sleep 2; done; cp /tmp/ui.xml $OUT/ui-$1.xml 2>/dev/null; }
hideKb() { for i in 1 2 3; do if ! $ADB shell dumpsys input_method 2>/dev/null | grep -q 'mInputShown=true'; then return 0; fi; $ADB shell input keyevent KEYCODE_BACK; sleep 1; done; }
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 18
dump home; shot 01-home
# tap the first editable field on screen
COORDS=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try: root = ET.parse('/tmp/ui.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    if 'EditText' in (n.get('class') or ''):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2, (b[1]+b[3])//2); break
PY
)
echo "EDIT FIELD: $COORDS" >> $OUT/tour.log
if [ -n "$COORDS" ]; then $ADB shell input tap $COORDS; sleep 2; fi
$ADB shell input text "Imagine%sBeliever"; sleep 2
hideKb; sleep 2
dump typed; shot 02-typed
TAP=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try: root = ET.parse('/tmp/ui.xml').getroot()
except Exception: print(''); raise SystemExit
cands=['دوّر','دور','ابحث','بحث','Find','Search']
for n in root.iter('node'):
    for a in ('text','content-desc'):
        t=(n.get(a) or '').strip()
        if any(c in t for c in cands):
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2, t); raise SystemExit
print('')
PY
)
echo "SEARCH BUTTON: $TAP" >> $OUT/tour.log
if [ -n "$TAP" ]; then $ADB shell input tap $(echo $TAP | cut -d' ' -f1,2); else $ADB shell input keyevent 66; fi
sleep 45; shot 03-loading
sleep 45; shot 04-results
$ADB shell input swipe 540 1800 540 700 400; sleep 3; shot 05-results-scrolled
$ADB logcat -d | grep -iE "FATAL EXCEPTION|AndroidRuntime" | tail -20 > $OUT/crash.txt
$ADB logcat -d | grep -i melodia | tail -100 > $OUT/log.txt
echo "=== TOUR LOG ===" >&3; cat $OUT/tour.log >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan melodia-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/*.png $OUT/*.xml $OUT/tour.log $OUT/crash.txt $OUT/log.txt $OUT/script.log . 2>/dev/null
git add -A; git commit -qm "melodia 2.7 shots"; git push -f origin melodia-out > $OUT/push.log 2>&1
echo "PUSH EXIT $?" >&3; cat $OUT/push.log >&3
