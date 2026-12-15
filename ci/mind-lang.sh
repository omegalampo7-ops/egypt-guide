#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Mindustry: the language list inside the game, scrolled to the bottom, to show whether العربية is
# there. Runs the APK that is actually published on GitHub releases, not a rebuild.
set +e
PKG=io.anuke.mindustry
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
URL="https://github.com/omegalampo7-ops/Arabicization-Games/releases/download/mindustry-ar-0.4.6/mindustry-ar-0.4.6.apk"
curl -sL --retry 3 -o /tmp/mind.apk "$URL"
echo "MIND-APK bytes=$(stat -c%s /tmp/mind.apk 2>/dev/null) sha256=$(sha256sum /tmp/mind.apk 2>/dev/null | cut -d' ' -f1)" >&3
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r /tmp/mind.apk > "$OUT/mind-install.log" 2>&1
echo "MIND-INSTALL exit=$? $(tail -1 "$OUT/mind-install.log" | tr -d '\r')" >&3
$ADB logcat -c >/dev/null 2>&1
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
echo "MIND-LAUNCH-1 $($ADB shell pidof $PKG | tr -d '\r')" >&3
sleep 45
echo "MIND-LAUNCH-2 $($ADB shell pidof $PKG | tr -d '\r')" >&3
$ADB logcat -d 2>/dev/null | grep -iE 'mindustry|FATAL|AndroidRuntime|libGLES|eglCreate|OutOfMemory' | tail -25 >&3
echo "MIND-FOCUS $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3
$ADB exec-out screencap -p > "$OUT/mind-01-menu.png" 2>/dev/null
# Settings, then the Language row: the coordinates are the ones that worked on this pixel_6 AVD.
$ADB shell input tap 670 1346 >/dev/null 2>&1; sleep 10
$ADB exec-out screencap -p > "$OUT/mind-02-settings.png" 2>/dev/null
$ADB shell input tap 589 1264 >/dev/null 2>&1; sleep 10
$ADB exec-out screencap -p > "$OUT/mind-03-lang-top.png" 2>/dev/null
# The list is alphabetical with Latin names, so Arabic sits at the very bottom: swipe to the end.
for i in 1 2 3 4 5 6; do $ADB shell input swipe 540 1700 540 500 250 >/dev/null 2>&1; sleep 2; done
$ADB exec-out screencap -p > "$OUT/mind-04-lang-bottom.png" 2>/dev/null
sleep 2
$ADB exec-out screencap -p > "$OUT/mind-05-lang-bottom2.png" 2>/dev/null
echo "MIND-FOCUS-END $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3
echo "MIND-CRASH $($ADB logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
ls -l "$OUT"/mind-0*.png >&3

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan mind-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/mind-0*.png . 2>/dev/null
git add -A; git commit -qm mind >/dev/null 2>&1; git push -f origin mind-out > "$OUT/push-mind.log" 2>&1
echo "MIND-PUSH exit=$?" >&3
