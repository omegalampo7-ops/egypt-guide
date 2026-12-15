#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Install the three finished apps on a clean emulator, open each one, and take a frame from inside it.
# This is the only thing this run does: the answer is the frames, and anything broken is in the log.
set +e
OUT=/tmp/shots; mkdir -p $OUT /tmp/apps
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/appcheck.log
say() { echo "$@" >> $N; echo "$@" >&3; }
BT=$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
AAPT=$ANDROID_HOME/build-tools/$BT/aapt2
say "AAPT $AAPT"

dl() { curl -sL -o "/tmp/apps/$2" "$1"; say "DL $2 bytes=$(stat -c%s /tmp/apps/$2 2>/dev/null)"; }
dl "https://github.com/omegalampo7-ops/melodia/releases/download/v0.8.1/melodia-0.8.1.apk" melodia.apk
dl "https://github.com/omegalampo7-ops/lampo-note/releases/download/store-apk/lampo-note-release.apk" lamponote.apk
dl "https://github.com/omegalampo7-ops/mozakra/releases/download/store-apk/mozakra-release.apk" mozakra.apk

run() { # label apk frame
  local label=$1 apk=$2 frame=$3 pkg
  pkg=$($AAPT dump packagename "$apk" 2>/dev/null | tr -d '\r')
  say "APP $label package=$pkg bytes=$(stat -c%s $apk)"
  $ADB shell input keyevent 3 >/dev/null 2>&1
  $ADB shell am force-stop com.egyptguide.app >/dev/null 2>&1
  $ADB install -r "$apk" >> $N 2>&1
  say "INSTALL $label exit=$?"
  $ADB shell am force-stop "$pkg" >/dev/null 2>&1
  $ADB logcat -c
  $ADB shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >> $N 2>&1
  sleep 20
  $ADB exec-out screencap -p > $OUT/$frame
  say "FRAME $frame bytes=$(stat -c%s $OUT/$frame 2>/dev/null)"
  $ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus >> $N
  local crashes
  crashes=$($ADB logcat -d | grep -c "FATAL EXCEPTION")
  say "CRASH $label fatals=$crashes"
  $ADB logcat -d | grep -A6 "FATAL EXCEPTION" | head -30 >> $N
  # a second frame after one tap, so the shot is not only a splash screen
  $ADB shell input tap 540 1600 >/dev/null 2>&1
  sleep 4
  $ADB exec-out screencap -p > "${frame%.png}-b.png"
  if [ "$(stat -c%s "$OUT/${frame%.png}-b.png" 2>/dev/null || echo 0)" -lt 20000 ]; then
    $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png "$OUT/${frame%.png}-b.png" >/dev/null 2>&1
  fi
  say "FRAME ${frame%.png}-b.png bytes=$(stat -c%s $OUT/${frame%.png}-b.png 2>/dev/null)"
  $ADB shell am force-stop "$pkg" >/dev/null 2>&1
}

run melodia /tmp/apps/melodia.apk app-01-melodia.png
run lamponote /tmp/apps/lamponote.apk app-02-lamponote.png
run mozakra /tmp/apps/mozakra.apk app-03-mozakra.png
say DONE
