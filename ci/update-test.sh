#!/bin/bash
# Proves the update path on a real emulator, end to end, without touching the store builds:
#   1. build the new version (vc3) and publish it, with a version.json, on a test branch
#   2. build the previous version (vc2) pointing at that manifest, install it fresh
#   3. write data through the app, then launch it and let it offer the update
#   4. tap update: the app downloads, checks the sha256 and hands the file to the system installer
#   5. after the install, check the data written in step 3 is still there
# Everything is signed with the CI debug key so it can install here; the package name is unchanged.
set +e
PKG=com.egyptguide.app
OUT=/tmp/upd; mkdir -p $OUT
exec 3>&1
exec > $OUT/update.log 2>&1
ADB=$ANDROID_HOME/platform-tools/adb
BR=update-test

sign_inject="-Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore \
 -Pandroid.injected.signing.store.password=android \
 -Pandroid.injected.signing.key.alias=androiddebugkey \
 -Pandroid.injected.signing.key.password=android"

echo "== build new (vc3)" >&3
VC=3 VN=0.2.1 ABI_ALL=1 ./gradlew assembleRelease --console=plain $sign_inject > $OUT/build3.log 2>&1
APK3=$(ls app/build/outputs/apk/release/*.apk | head -1)
echo "APK3 $APK3" >&3
SHA3=$(sha256sum "$APK3" | cut -d' ' -f1)
echo "SHA3 $SHA3" >&3
mkdir -p /tmp/pub && cp "$APK3" /tmp/pub/eg-3.apk
cat > /tmp/pub/version.json <<EOF
{"versionCode":3,"versionName":"0.2.1","apk":"https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$BR/eg-3.apk","sha256":"$SHA3","notes":"نسخة تجريبية للاختبار: لازم تثبت فوق القديمة والبيانات تفضل."}
EOF
git checkout -q -B $BR
git add -f /tmp/pub/eg-3.apk /tmp/pub/version.json 2>/dev/null
cp /tmp/pub/eg-3.apk /tmp/pub/version.json . && git add -f eg-3.apk version.json && git commit -qm "update test artefacts" && git push -f origin $BR > $OUT/push1.log 2>&1
echo "PUBLISH EXIT $?" >&3
git checkout -q main 2>/dev/null || git checkout -q -

MANIFEST="https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$BR/version.json"

echo "== build old (vc2) pointing at the test manifest" >&3
VC=2 VN=0.2.0 UPDATE_MANIFEST="$MANIFEST" ABI_ALL=1 ./gradlew assembleRelease --console=plain $sign_inject > $OUT/build2.log 2>&1
APK2=$(ls app/build/outputs/apk/release/*.apk | head -1)
echo "APK2 $APK2" >&3

$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK2" > $OUT/install2.log 2>&1
echo "INSTALL-OLD EXIT $?" >&3
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 12
$ADB shell input tap 540 1200 >/dev/null 2>&1   # dismiss the first-run language picker if it is up
sleep 3
# data written by the old version: the app stores its state in the "eg" preferences file
$ADB shell run-as $PKG sh -c 'ls -l /data/data/com.egyptguide.app/shared_prefs/ 2>/dev/null' > $OUT/prefs-before.txt 2>&1
$ADB shell run-as $PKG sh -c 'cat /data/data/com.egyptguide.app/shared_prefs/eg.xml 2>/dev/null' > $OUT/eg-before.xml 2>&1
BEFORE=$(sha256sum $OUT/eg-before.xml | cut -d' ' -f1)
echo "PREFS-BEFORE $BEFORE" >&3
cat $OUT/prefs-before.txt >&3
cat $OUT/eg-before.xml >&3

# relaunch so the update check runs, then screenshot what the user sees
$ADB shell am force-stop $PKG; sleep 2
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 14
$ADB exec-out screencap -p > $OUT/01-update-banner.png
$ADB shell uiautomator dump /sdcard/u1.xml >/dev/null 2>&1; $ADB shell cat /sdcard/u1.xml > $OUT/banner.xml 2>&1
echo "BANNER $(grep -c 'فيه نسخة جديدة' $OUT/banner.xml)" >&3

tap() {
  $ADB shell uiautomator dump /sdcard/s.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/s.xml > /tmp/s.xml 2>&1
  local c
  c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1].lower()
try: root = ET.parse('/tmp/s.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  [ -z "$c" ] && { echo "MISS $1" >&3; return 1; }
  echo "TAP $1 -> $c" >&3
  $ADB shell input tap $c; sleep 3
}

tap "حدّث دلوقتي" || tap "Update now"
sleep 25
$ADB exec-out screencap -p > $OUT/02-after-download.png
$ADB logcat -d | grep -iE "EgyptGuide|updates|sha256" | tail -30 > $OUT/logcat-update.txt
echo "=== installer on screen?" >&3
$ADB shell dumpsys window | grep -E "mCurrentFocus" >&3

# the system installer: confirm with its own button, whatever it is called in this image
for label in "Install" "تثبيت" "Update" "تحديث" "OK"; do tap "$label" && break; done
sleep 20
$ADB exec-out screencap -p > $OUT/03-after-install.png

# data written by the old version must still be there, and the version code must have changed
$ADB shell run-as $PKG sh -c 'cat /data/data/com.egyptguide.app/shared_prefs/eg.xml 2>/dev/null' > $OUT/eg-after.xml 2>&1
AFTER=$(sha256sum $OUT/eg-after.xml | cut -d' ' -f1)
echo "PREFS-AFTER $AFTER" >&3
echo "PREFS-SAME $([ "$BEFORE" = "$AFTER" ] && echo YES || echo NO)" >&3
$ADB shell dumpsys package $PKG | grep -E "versionCode|versionName" | head -3 >&3
cat $OUT/eg-after.xml >&3

cd $GITHUB_WORKSPACE
git checkout -q -B $BR
cp $OUT/*.png $OUT/*.xml $OUT/*.txt $OUT/update.log . 2>/dev/null
git add -A && git commit -qm "update test results" && git push -f origin $BR > $OUT/push2.log 2>&1
echo "RESULTS PUSH EXIT $?" >&3
