#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Prove two things about the published code on a Play-services emulator: the empty-guides screen reads
# truthfully, and the banner slot renders. It builds the release variant with Google's TEST ad units,
# never the real ones: an emulator impression on a real unit is invalid traffic against the owner's
# AdMob account. That is why this script never installs the published APK.
set +e
PKG=com.egyptguide.app
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
BANNER_UNIT=ca-app-pub-3940256099942544/6300978111 \
INTERSTITIAL_UNIT=ca-app-pub-3940256099942544/1033173712 \
REWARDED_UNIT=ca-app-pub-3940256099942544/5224354917 \
ABI_ALL=1 ./gradlew assembleRelease --console=plain \
  -Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore \
  -Pandroid.injected.signing.store.password=android \
  -Pandroid.injected.signing.key.alias=androiddebugkey \
  -Pandroid.injected.signing.key.password=android > "$OUT/copy-build.log" 2>&1
echo "COPY-BUILD exit=$?" >&3
APK=$(ls app/build/outputs/apk/release/*.apk 2>/dev/null | head -1)
[ -s "$APK" ] || { echo "COPY-BUILD no apk" >&3; exit 1; }
echo "COPY-APK bytes=$(stat -c%s "$APK")" >&3

$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" > "$OUT/copy-install.log" 2>&1
echo "COPY-INSTALL exit=$? $(tail -1 "$OUT/copy-install.log" | tr -d '\r')" >&3
$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB logcat -c >/dev/null 2>&1
$ADB shell am start -W -n $PKG/com.egyptguide.MainActivity > "$OUT/copy-launch.log" 2>&1
sleep 20
$ADB exec-out screencap -p > "$OUT/copy-01-gate.png" 2>/dev/null
for xy in "117 874" "117 1030" "117 1209"; do $ADB shell input tap $xy >/dev/null 2>&1; sleep 2; done
$ADB exec-out screencap -p > "$OUT/copy-02-gate-accepted.png" 2>/dev/null
$ADB shell input tap 539 1401 >/dev/null 2>&1
sleep 10
$ADB exec-out screencap -p > "$OUT/copy-03-after-consent.png" 2>/dev/null
# The language dialog sits over the guides screen; OK dismisses it.
$ADB shell input tap 819 1791 >/dev/null 2>&1
sleep 25
$ADB exec-out screencap -p > "$OUT/copy-04-guides.png" 2>/dev/null
sleep 20
$ADB exec-out screencap -p > "$OUT/copy-05-guides-later.png" 2>/dev/null
# The empty-state paragraph and the request form sit under the fold; scroll once so the copy is readable.
$ADB shell input swipe 540 1500 540 800 300 >/dev/null 2>&1
sleep 3
$ADB exec-out screencap -p > "$OUT/copy-06-copy-scrolled.png" 2>/dev/null
$ADB shell input swipe 540 1500 540 800 300 >/dev/null 2>&1
sleep 3
$ADB exec-out screencap -p > "$OUT/copy-07-copy-scrolled2.png" 2>/dev/null
echo "COPY-FOCUS $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3
echo "COPY-CRASH $($ADB logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
echo "COPY-EGADS $($ADB logcat -d 2>/dev/null | grep -c EGADS)" >&3
$ADB logcat -d 2>/dev/null | grep -E 'EGADS' | tail -6 >&3
$ADB logcat -d 2>/dev/null | grep -iE 'Ads *:|ad response|onAdLoaded|onAdFailedToLoad|Ad failed' | tail -12 >&3
ls -l "$OUT"/copy-0*.png >&3

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan copy-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/copy-0*.png . 2>/dev/null
git add -A; git commit -qm copy >/dev/null 2>&1; git push -f origin copy-out > "$OUT/push-copy.log" 2>&1
echo "COPY-PUSH exit=$?" >&3
