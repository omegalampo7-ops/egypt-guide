#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook as published today, on a clean install: does it open without crashing, what is on screen
# in the first ten seconds, and is the channel's video content there. One question per screenshot and
# the log records the visible text, the resumed activity and any FATAL EXCEPTION, so the answer is
# read from the build and not from the plan.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/lampbook-check.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 3; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  say "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }
resumed(){ tadb shell dumpsys activity activities 2>/dev/null | grep -m2 -E "mResumedActivity|topResumedActivity" | tr -s ' '; }

APK="$GITHUB_WORKSPACE/LampBook-2.9.8-release.apk"
say "APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
say "CHECK start $(date -u +%H:%M:%S)"
tadb wait-for-device
for i in $(seq 1 40); do
  [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break
  sleep 5
done
say "BOOT completed=$(tadb shell getprop sys.boot_completed | tr -d '\r')"
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" > "$OUT/install.txt" 2>&1
say "INSTALL $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 200)"
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb logcat -c >/dev/null 2>&1
say "LAUNCH $(date -u +%H:%M:%S)"
tadb shell am start -n $PKG/.Main > "$OUT/start.txt" 2>&1
say "START $(tr '\n' ' ' < "$OUT/start.txt" | tail -c 160)"
sleep 3
shot "$OUT/lb-01-3s.png"; say "PID3=$(tadb shell pidof $PKG | tr -d '\r')"; say "RESUMED3 $(resumed)"; say "TEXTS3 $(texts)"
sleep 5
shot "$OUT/lb-02-8s.png"; say "PID8=$(tadb shell pidof $PKG | tr -d '\r')"; say "TEXTS8 $(texts)"
sleep 7
shot "$OUT/lb-03-15s.png"; say "PID15=$(tadb shell pidof $PKG | tr -d '\r')"; say "RESUMED15 $(resumed)"; say "TEXTS15 $(texts)"

tadb logcat -d > "$OUT/logcat.txt" 2>/dev/null
say "FATAL $(grep -c -E 'FATAL EXCEPTION' "$OUT/logcat.txt")"
say "ANR $(grep -c -E 'ANR in' "$OUT/logcat.txt")"
say "CRASHCTX $(grep -A3 -E 'FATAL EXCEPTION' "$OUT/logcat.txt" | tr '\n' ' ' | tail -c 400)"
say "WEBVIEW_ERRORS $(grep -c -iE 'net::ERR|crash|onRenderProcessGone' "$OUT/logcat.txt")"

# the channel's videos: one tap into the feed, one screenshot of what the tap opened
tadb shell input swipe 540 1600 540 900 300 </dev/null; sleep 4
shot "$OUT/lb-04-scrolled.png"; say "TEXTS-scroll $(texts)"
say "CHECK done $(date -u +%H:%M:%S)"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lbc-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb-0*.png . 2>/dev/null
cp "$LOG" logcat.txt . 2>/dev/null
git add -A; git commit -qm "lampbook check" >/dev/null 2>&1
git push -f origin lbc-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 200 "$OUT/push.log")"
