#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Proves the update path on a real emulator, end to end, without touching the store builds:
#   1. boot an emulator (this script owns its own, it is called before the screenshot tour)
#   2. build the new version (vc3) and publish it, with a version.json, on a test branch
#   3. build the previous version (vc2) pointing at that manifest, install it fresh
#   4. write data through the app, then launch it and let it offer the update
#   5. tap update: the app downloads, checks the sha256 and hands the file to the system installer
#   6. after the install, check the data written in step 4 is still there and the versionCode went up
# Everything is signed with the CI debug key so it can install here; the package name is unchanged.
set +e
PKG=com.egyptguide.app
OUT=/tmp/upd; mkdir -p $OUT
exec 3>&1
exec > $OUT/update.log 2>&1

echo "STAGE 1/6 emulator" >&3
sudo apt-get install -y libpulse0 libnss3 libxkbfile1 libgl1 >/dev/null 2>&1
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules >/dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
export ANDROID_SDK_ROOT=$ANDROID_HOME
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p $ANDROID_AVD_HOME
SDKM=$ANDROID_HOME/cmdline-tools/latest/bin
yes | timeout 120 $SDKM/sdkmanager --licenses >/dev/null 2>&1
timeout 900 $SDKM/sdkmanager "emulator" "platform-tools" "system-images;android-34;google_apis;x86_64" 2>&1 | tail -2
echo no | timeout 120 $SDKM/avdmanager create avd -n t -k "system-images;android-34;google_apis;x86_64" -d pixel_6 --force
nohup $ANDROID_HOME/emulator/emulator -avd t -no-window -no-audio -gpu swiftshader_indirect -no-snapshot -no-boot-anim > $OUT/emu.log 2>&1 &
ADB=$ANDROID_HOME/platform-tools/adb
timeout 240 $ADB wait-for-device
for i in $(seq 1 75); do [ "$(timeout 20 $ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 4; done
BOOT=$(timeout 20 $ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
echo "BOOT sys.boot_completed=$BOOT" >&3
# root on this image lets the proof read the app's private data; the release build is not debuggable,
# so run-as is not an option.
timeout 60 $ADB root >/dev/null 2>&1; sleep 5; timeout 120 $ADB wait-for-device
echo "ROOT $(timeout 30 $ADB shell id -u 2>/dev/null | tr -d '\r')" >&3
[ "$BOOT" != "1" ] && { echo "ABORT emulator never booted" >&3; tail -20 $OUT/emu.log >&3; exit 0; }

BR=update-test
sign_inject="-Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore \
 -Pandroid.injected.signing.store.password=android \
 -Pandroid.injected.signing.key.alias=androiddebugkey \
 -Pandroid.injected.signing.key.password=android"

echo "STAGE 2/6 build new (vc3)" >&3
VC=3 VN=0.2.1 ABI_FILTER=x86_64 timeout 1500 ./gradlew assembleRelease --console=plain $sign_inject > $OUT/build3.log 2>&1
echo "BUILD3 EXIT $?" >&3
APK3=$(ls app/build/outputs/apk/release/*.apk 2>/dev/null | head -1)
echo "APK3 $APK3" >&3
[ -z "$APK3" ] && { echo "ABORT no vc3 apk" >&3; tail -30 $OUT/build3.log >&3; exit 0; }
SHA3=$(sha256sum "$APK3" | cut -d' ' -f1)
echo "SHA3 $SHA3" >&3
mkdir -p /tmp/pub && cp "$APK3" /tmp/pub/eg-3.apk
cat > /tmp/pub/version.json <<EOF
{"versionCode":3,"versionName":"0.2.1","apk":"https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$BR/eg-3.apk","sha256":"$SHA3","notes":"نسخة تجريبية للاختبار: لازم تثبت فوق القديمة والبيانات تفضل."}
EOF
git checkout -q -B $BR; echo "CKOUT $?" >&3
cp /tmp/pub/eg-3.apk /tmp/pub/version.json .
git add -f eg-3.apk version.json; echo "ADD $?" >&3
git -c user.email=ci@local -c user.name=ci commit -qm "update test artefacts"; echo "COMMIT $?" >&3
timeout 240 git push -f origin $BR > $OUT/push1.log 2>&1
PUB=$?
echo "PUBLISH EXIT $PUB" >&3
ls -l eg-3.apk >&3
echo "--- push1.log"; cat $OUT/push1.log >&3; echo "--- end push1.log" >&3
echo "REMOTE $(git config --get remote.origin.url)" >&3
git checkout -q main 2>/dev/null || git checkout -q -

MANIFEST="https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$BR/version.json"
echo "MANIFEST $MANIFEST" >&3
timeout 60 curl -s "$MANIFEST" > $OUT/manifest-check.json; echo "MANIFEST-FETCH $(head -c 120 $OUT/manifest-check.json)" >&3

echo "STAGE 3/6 build old (vc2) pointing at the test manifest" >&3
VC=2 VN=0.2.0 UPDATE_MANIFEST="$MANIFEST" ABI_FILTER=x86_64 timeout 1500 ./gradlew assembleRelease --console=plain $sign_inject > $OUT/build2.log 2>&1
echo "BUILD2 EXIT $?" >&3
APK2=$(ls app/build/outputs/apk/release/*.apk 2>/dev/null | head -1)
echo "APK2 $APK2" >&3
[ -z "$APK2" ] && { echo "ABORT no vc2 apk" >&3; tail -30 $OUT/build2.log >&3; exit 0; }

echo "STAGE 4/6 install old and write data" >&3
tap() {
  timeout 90 $ADB shell uiautomator dump /sdcard/s.xml >/dev/null 2>&1
  timeout 60 $ADB shell cat /sdcard/s.xml > /tmp/s.xml 2>&1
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
  timeout 60 $ADB shell input tap $c; sleep 3
}

tap_exact() {
  timeout 90 $ADB shell uiautomator dump /sdcard/s.xml >/dev/null 2>&1
  timeout 60 $ADB shell cat /sdcard/s.xml > /tmp/s.xml 2>&1
  local c
  c=$(python3 - "$1" <<'XMLPY'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1].strip().lower()
try: root = ET.parse('/tmp/s.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if (n.get(a) or '').strip().lower() == needle:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
XMLPY
)
  [ -z "$c" ] && { echo "MISS-EXACT $1" >&3; return 1; }
  echo "TAP-EXACT $1 -> $c" >&3
  timeout 60 $ADB shell input tap $c; sleep 3
}

timeout 120 $ADB uninstall $PKG >/dev/null 2>&1
timeout 300 $ADB install -r "$APK2" > $OUT/install2.log 2>&1
echo "INSTALL-OLD EXIT $?" >&3
timeout 60 $ADB shell appops set $PKG REQUEST_INSTALL_PACKAGES allow >/dev/null 2>&1
echo "APPOP $(timeout 30 $ADB shell appops get $PKG REQUEST_INSTALL_PACKAGES 2>/dev/null | tr -d '\r')" >&3
timeout 60 $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 12
timeout 60 $ADB exec-out screencap -p > $OUT/00-first-launch.png
tap "العربية" || tap "English"
sleep 3
timeout 60 $ADB exec-out screencap -p > $OUT/00b-after-language.png
# data written by the old version, read with root: every file the app keeps for itself
timeout 60 $ADB shell "ls -l /data/data/$PKG/shared_prefs/" > $OUT/prefs-before.txt 2>&1
timeout 60 $ADB shell "cat /data/data/$PKG/shared_prefs/eg.xml" > $OUT/eg-before.xml 2>&1
BEFORE=$(sha256sum $OUT/eg-before.xml | cut -d' ' -f1)
echo "PREFS-BEFORE $BEFORE" >&3
cat $OUT/prefs-before.txt >&3
cat $OUT/eg-before.xml >&3

echo "STAGE 5/6 banner and tap" >&3
timeout 60 $ADB shell am force-stop $PKG; sleep 2
timeout 60 $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 14
timeout 90 $ADB shell uiautomator dump /sdcard/u1.xml >/dev/null 2>&1; timeout 60 $ADB shell cat /sdcard/u1.xml > $OUT/banner.xml 2>&1
timeout 60 $ADB exec-out screencap -p > $OUT/01-update-banner.png
echo "BANNER-TEXT $(grep -c 'نسخة جديدة' $OUT/banner.xml)" >&3
echo "BANNER-BUTTON $(grep -c 'حدّث دلوقتي\|Update now' $OUT/banner.xml)" >&3


tap "حدّث دلوقتي" || tap "Update now"
sleep 15
timeout 60 $ADB exec-out screencap -p > $OUT/01b-mid-download.png
sleep 30
timeout 60 $ADB exec-out screencap -p > $OUT/02-after-download.png
timeout 60 $ADB logcat -d | grep -iE "EgyptGuide|updates|sha256" | tail -30 > $OUT/logcat-update.txt
echo "=== installer on screen?" >&3
timeout 60 $ADB shell dumpsys window | grep -E "mCurrentFocus" >&3

echo "STAGE 6/6 confirm installer, verify data and version" >&3
# the system installer: confirm with its own button, whatever it is called in this image
for label in "Update" "تحديث" "Install" "تثبيت" "OK"; do tap_exact "$label" && break; done
for i in $(seq 1 12); do
  VC_NOW=$(timeout 30 $ADB shell dumpsys package $PKG 2>/dev/null | grep -o 'versionCode=[0-9]*' | head -1 | cut -d= -f2)
  echo "POLL $i versionCode=$VC_NOW" >&3
  [ "$VC_NOW" = "3" ] && break
  sleep 5
done
sleep 5
timeout 60 $ADB exec-out screencap -p > $OUT/03-after-install.png

# data written by the old version must still be there, and the version code must have changed
timeout 60 $ADB shell "cat /data/data/$PKG/shared_prefs/eg.xml" > $OUT/eg-after.xml 2>&1
AFTER=$(sha256sum $OUT/eg-after.xml | cut -d' ' -f1)
echo "PREFS-AFTER $AFTER" >&3
echo "PREFS-SAME $([ "$BEFORE" = "$AFTER" ] && echo YES || echo NO)" >&3
echo "PREFS-BYTES-BEFORE $(wc -c < $OUT/eg-before.xml) AFTER $(wc -c < $OUT/eg-after.xml)" >&3
echo "PREFS-FILES-AFTER" >&3; timeout 60 $ADB shell "ls -l /data/data/$PKG/shared_prefs/" >&3
timeout 60 $ADB shell dumpsys package $PKG | grep -E "versionCode|versionName" | head -3 >&3
cat $OUT/eg-after.xml >&3

cd $GITHUB_WORKSPACE
git checkout -q -B $BR
cp $OUT/*.png $OUT/*.xml $OUT/*.txt $OUT/update.log . 2>/dev/null
git add -A; echo "ADD2 $?" >&3
git -c user.email=ci@local -c user.name=ci commit -qm "update test results"; echo "COMMIT2 $?" >&3
timeout 240 git push -f origin $BR > $OUT/push2.log 2>&1
echo "RESULTS PUSH EXIT $?" >&3
echo "--- push2.log"; cat $OUT/push2.log >&3; echo "--- end push2.log" >&3
echo "UPDATE TEST DONE" >&3
