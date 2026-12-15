#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Can we run انتقام السلاطين ourselves? This answers it with evidence instead of a guess:
#   1. does this x86_64 emulator run an arm64-only app at all (HuntBot 2.10 is arm64-only and small)
#   2. does the game's own APK from ONEMT install and launch, and what does it print if it does not
set +e
OUT=/tmp/game; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
exec 3>&1
exec > $OUT/game.log 2>&1
say() { echo "$@" >&3; echo "$@"; }
shot() { $ADB exec-out screencap -p > $OUT/$1.png; }
BT=$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
AAPT2=$ANDROID_HOME/build-tools/$BT/aapt2

say "=== DEVICE: $($ADB shell getprop ro.product.cpu.abilist | tr -d '\r')"
say "=== DATA FREE: $($ADB shell df -h /data | tail -1 | tr -s ' ')"
$ADB shell settings put system show_touches 1 >/dev/null 2>&1

# ---- probe 1: an arm64-only app on this emulator
curl -sL -o $OUT/hb210.apk "https://omegalampo7-ops.github.io/egypt-guide/huntbot/huntbot-2.10-arm64.apk?cb=$RANDOM"
say "PROBE APK $(stat -c%s $OUT/hb210.apk) bytes"
$ADB install $OUT/hb210.apk > $OUT/probe-install.txt 2>&1
say "PROBE INSTALL: $(tail -2 $OUT/probe-install.txt | tr '\n' ' ')"
$ADB shell pm list packages | grep -q com.omega.huntbot && PROBE=ok || PROBE=fail
say "PROBE RESULT: $PROBE"
if [ "$PROBE" = "fail" ]; then
  say "STOP: this emulator cannot install an arm64-only app, so it cannot run the game either."
  $ADB logcat -d | grep -iE "installd|PackageManager|NO_MATCHING_ABIS" | tail -20 > $OUT/probe-logcat.txt
else
  # the probe app itself: does it launch?
  $ADB shell monkey -p com.omega.huntbot -c android.intent.category.LAUNCHER 1 > $OUT/probe-launch.txt 2>&1
  sleep 12; shot 00-probe-huntbot
  say "PROBE PID: $($ADB shell pidof com.omega.huntbot | tr -d '\r')"
  $ADB logcat -d | grep -iE "huntbot|UnsatisfiedLink|dlopen" | tail -20 > $OUT/probe-logcat.txt
fi

# ---- the game, from ONEMT's own download
URL=http://download.revengeofsultans.com/ros/1.11.85.apk
say "=== DOWNLOAD $URL"
curl -sL --max-time 900 -o $OUT/game.apk "$URL"
say "GAME APK $(stat -c%s $OUT/game.apk) bytes sha=$(sha256sum $OUT/game.apk | cut -d' ' -f1)"
$AAPT2 dump badging $OUT/game.apk 2>/dev/null | head -4 > $OUT/game-badging.txt
cat $OUT/game-badging.txt >&3
GPKG=$(head -1 $OUT/game-badging.txt | cut -d"'" -f2)
say "GAME PACKAGE: $GPKG"
say "GAME LIBS: $(python3 -c "
import zipfile
z=zipfile.ZipFile('$OUT/game.apk')
libs=[n for n in z.namelist() if n.startswith('lib/')]
print(sorted({n.split('/')[1] for n in libs}), len(libs), 'libs')
" 2>&1)"

say "=== DATA FREE BEFORE: $($ADB shell df -h /data | tail -1 | tr -s ' ')"
timeout 900 $ADB install $OUT/game.apk > $OUT/game-install.txt 2>&1
say "GAME INSTALL: $(tail -3 $OUT/game-install.txt | tr '\n' ' ')"
if ! $ADB shell pm list packages | grep -q "$GPKG"; then
  say "STOP: the game did not install. Log above."
  $ADB logcat -d | grep -iE "PackageManager|installd|NO_MATCHING_ABIS|INSUFFICIENT" | tail -20 > $OUT/game-install-logcat.txt
else
  $ADB logcat -c >/dev/null 2>&1
  $ADB shell monkey -p "$GPKG" -c android.intent.category.LAUNCHER 1 > $OUT/game-launch.txt 2>&1
  say "LAUNCH: $(tail -2 $OUT/game-launch.txt | tr '\n' ' ')"
  sleep 20; shot 01-game-20s; say "PID@20s: $($ADB shell pidof $GPKG | tr -d '\r')"
  sleep 20; shot 02-game-40s; say "PID@40s: $($ADB shell pidof $GPKG | tr -d '\r')"
  sleep 30; shot 03-game-70s; say "PID@70s: $($ADB shell pidof $GPKG | tr -d '\r')"
  $ADB shell dumpsys activity activities | grep -iE "mResumedActivity|mFocusedApp" | head -3 > $OUT/game-focus.txt
  cat $OUT/game-focus.txt >&3
  $ADB logcat -d > $OUT/game-logcat-full.txt 2>&1
  $ADB logcat -d | grep -iE "FATAL EXCEPTION|AndroidRuntime|il2cpp|dlopen|UnsatisfiedLink|unity|PlayCore|asset pack|splitcompat|ANR in" | tail -60 > $OUT/game-logcat.txt
  say "--- logcat tail ---"
  tail -25 $OUT/game-logcat.txt >&3
fi

if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  cd "$GITHUB_WORKSPACE"
  git config user.name ci; git config user.email ci@example.com
  git checkout --orphan gametest-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/*.png $OUT/*.txt $OUT/game.log . 2>/dev/null
  git add -A; git commit -qm "game test"; git push -f origin HEAD:refs/heads/gametest-out >/dev/null 2>&1
  say "PUSHED gametest-out"
fi
