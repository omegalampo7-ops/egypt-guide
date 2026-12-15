#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# The release APK that was just built and uploaded, installed on a clean emulator with nothing saved,
# opened once. What the frame shows is what a person sees the first time they open the store build.
set +e
OUT=/tmp/gate; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
PKG=com.egyptguide.app
N=$OUT/gate.log
say() { echo "$@" >> $N; echo "$@" >&3; }
# The file on the release, not a local build: this is exactly what the itch page serves.
curl -sL -o /tmp/gate/egypt-guide-release.apk "https://github.com/omegalampo7-ops/egypt-guide/releases/download/store-apk/egypt-guide-release.apk"
APK=/tmp/gate/egypt-guide-release.apk
say "APK $APK bytes=$(stat -c%s "$APK" 2>/dev/null)"
say "SHA256 $(sha256sum "$APK" | cut -d' ' -f1)"
$ADB shell pm uninstall $PKG >> $N 2>&1
$ADB shell pm uninstall com.example.egyptguide >> $N 2>&1
$ADB install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"
$ADB shell run-as $PKG ls shared_prefs >> $N 2>&1
$ADB logcat -c
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >> $N 2>&1
sleep 18
$ADB exec-out screencap -p > $OUT/gate-01-first-launch.png
say "FRAME gate-01 bytes=$(stat -c%s $OUT/gate-01-first-launch.png 2>/dev/null)"
$ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1
$ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1
if grep -q "قبل ما تستخدم التطبيق" /tmp/v.xml; then say "STEP the gate is on screen in the release build"; else say "STEP THE GATE IS NOT ON SCREEN"; fi
if grep -q "أقرأت شروط الاستخدام" /tmp/v.xml; then say "STEP the consent box is there"; else say "STEP no consent box"; fi
grep -o 'text="[^"]*"' /tmp/v.xml | head -25 >> $N
say "CRASH fatals=$($ADB logcat -d | grep -c 'FATAL EXCEPTION')"
$ADB logcat -d | grep -A6 "FATAL EXCEPTION" | head -30 >> $N
# the terms, as they open from the gate
$ADB shell input tap 540 1450 >/dev/null 2>&1
sleep 3
$ADB exec-out screencap -p > $OUT/gate-02-after-tap.png
say "FRAME gate-02 bytes=$(stat -c%s $OUT/gate-02-after-tap.png 2>/dev/null)"
say DONE
