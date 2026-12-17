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
# the emulator must have a network before an ad request means anything: a device without internet
# would fail every request and make a healthy build look dead
say "NET ping=$(tadb shell ping -c1 -W2 8.8.8.8 2>&1 | tr '\n' ' ' | tail -c 120)"
# ICMP can be blocked on a device that still has working HTTP, so prove HTTP itself
say "NET http=$(tadb shell 'toybox wget -O - http://example.com 2>&1 | head -c 60' 2>&1 | tr '\n' ' ' | tail -c 120)"
say "NET dns=$(tadb shell 'getprop net.dns1' 2>&1 | tr -d '\r')"
say "NET wifi=$(tadb shell dumpsys connectivity 2>/dev/null | grep -m1 -o 'Active default network.*' | cut -c1-90)"

sleep 12
shot "$OUT/ln-01-picker.png"; say "PID1=$(tadb shell pidof $PKG | tr -d '\r')"; say "TEXTS1 $(texts)"

# past the language picker, where the app's own screens and its ads live
cat > /tmp/tapfind.py <<'PYEOF'
import re,sys
needle=sys.argv[1]
try: xml=open(sys.argv[2],encoding='utf-8',errors='ignore').read()
except Exception: print(''); raise SystemExit
for m in re.finditer(r'<node[^>]*>', xml):
    tag=m.group(0)
    t=re.search(r'text="([^"]*)"', tag)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if not t or not b: continue
    if needle in t.group(1):
        x1,y1,x2,y2=map(int,b.groups())
        print(f'{(x1+x2)//2} {(y1+y2)//2}'); raise SystemExit
print('')
PYEOF
dumpui > /tmp/ui.xml
XY=$(python3 /tmp/tapfind.py "العربية" /tmp/ui.xml)
[ -z "$XY" ] && XY=$(python3 /tmp/tapfind.py "English" /tmp/ui.xml)
if [ -n "$XY" ]; then tadb shell input tap $XY </dev/null; say "TAP language at $XY"; else say "TAP language NOT FOUND"; fi
sleep 8
shot "$OUT/ln-02-after-lang.png"; say "TEXTS2 $(texts)"
sleep 6
shot "$OUT/ln-03-onboard.png"; say "TEXTS3 $(texts)"
# walk the onboarding to the screen the banner lives on
for step in 1 2 3 4 5 6; do
  if tap_text "التالي" || tap_text "تخطي" || tap_text "Next" || tap_text "Skip"; then sleep 5; else break; fi
done
sleep 8
shot "$OUT/ln-04-main.png"; say "PID4=$(tadb shell pidof $PKG | tr -d '\r')"; say "TEXTS4 $(texts)"
sleep 8
shot "$OUT/ln-05-20s.png"; say "TEXTS5 $(texts)"

tadb logcat -d -v time > "$OUT/logcat.txt" 2>/dev/null
say "LOGCAT bytes=$(stat -c%s "$OUT/logcat.txt" 2>/dev/null || echo 0)"
say "FATAL $(grep -c -E 'FATAL EXCEPTION' "$OUT/logcat.txt")"
say "ADS_TAG_LINES $(grep -cE ' (Ads|Ads-Gma|GMA|AdRequest|Cronet) *[:/]' "$OUT/logcat.txt")"
say "ADS_TAGGED $(grep -E ' (Ads|Ads-Gma|GMA|AdRequest) *[:/]' "$OUT/logcat.txt" | head -c 1500 | tr '\n' ' ')"
say "AD_FAIL $(grep -iE 'onAdFailedToLoad|failed to load ad|no fill|ERROR_CODE' "$OUT/logcat.txt" | head -c 800 | tr '\n' ' ')"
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
