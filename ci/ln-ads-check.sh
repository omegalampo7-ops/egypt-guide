#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# The ads build on a clean install: does it ask AdMob for an ad when it opens, and what does the SDK
# answer. Nothing is fixed here — the run records what the build actually does: the ad-related log
# lines, any error code, the screen, and whether the process stayed alive.
set +e
PKG=com.aistudio.spaceocean.rvmpxq
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/ln-ads-check.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 3; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  say "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }

APK="$GITHUB_WORKSPACE/lampo-note-1.0.26-ads.apk"
say "APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
say "PKGID $(unzip -p "$APK" AndroidManifest.xml | strings -el | grep -o 'ca-app-pub-[0-9]*~[0-9]*' | head -1)"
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
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 > "$OUT/start.txt" 2>&1
say "START $(tr '\n' ' ' < "$OUT/start.txt" | tail -c 160)"
sleep 6
shot "$OUT/ln-01-6s.png"; say "PID6=$(tadb shell pidof $PKG | tr -d '\r')"; say "TEXTS6 $(texts)"
sleep 10
shot "$OUT/ln-02-16s.png"; say "PID16=$(tadb shell pidof $PKG | tr -d '\r')"; say "TEXTS16 $(texts)"
sleep 12
shot "$OUT/ln-03-28s.png"; say "PID28=$(tadb shell pidof $PKG | tr -d '\r')"; say "TEXTS28 $(texts)"

tadb logcat -d > "$OUT/logcat.txt" 2>/dev/null
say "FATAL $(grep -c -E 'FATAL EXCEPTION' "$OUT/logcat.txt")"
# every line the ads SDK wrote, plus the failure paths a request leaves behind
grep -iE "ads|gma|admob|adrequest|onAdFailedToLoad|onAdLoaded|AdView|InterstitialAd|RewardedAd|RequestConfiguration" "$OUT/logcat.txt" > "$OUT/ads-lines.txt" 2>/dev/null
say "ADSLINES $(wc -l < "$OUT/ads-lines.txt")"
say "ADSFIRST $(head -c 1200 "$OUT/ads-lines.txt" | tr '\n' ' ')"
say "ERRCODES $(grep -o -iE 'ERROR_CODE_[A-Z_]+ ?\(?[0-9]*\)?|code: ?[0-9]+|status code: ?[0-9]+' "$OUT/ads-lines.txt" | sort | uniq -c | tr '\n' ' ')"
say "NETLINES $(grep -c -iE 'net::ERR|UnknownHost|SSLHandshake|timeout|Unable to resolve host' "$OUT/logcat.txt")"
say "CHECK done $(date -u +%H:%M:%S)"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lna-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/ln-0*.png . 2>/dev/null
cp "$LOG" logcat.txt ads-lines.txt . 2>/dev/null
git add -A; git commit -qm "ads request check" >/dev/null 2>&1
git push -f origin lna-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 200 "$OUT/push.log")"
