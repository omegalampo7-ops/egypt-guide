#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# The Moon and the candle, from the shipped build: wait for the scene, open الجوار, pick القمر, then
# look for the candle element and what pressing it opens. One screenshot per step plus the visible
# text of that step, so each claim in the promo script is checked against a screen and not a plan.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/lb-candle.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 3; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  say "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }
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
tap_text(){
  dumpui > /tmp/ui.xml
  local xy
  xy=$(python3 /tmp/tapfind.py "$1" /tmp/ui.xml)
  if [ -n "$xy" ]; then tadb shell input tap $xy </dev/null; say "TAP '$1' at $xy"; return 0; fi
  say "TAP '$1' NOT FOUND"; return 1
}

APK="$GITHUB_WORKSPACE/LampBook-2.9.8-release.apk"
say "APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
tadb wait-for-device
for i in $(seq 1 40); do
  [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break
  sleep 5
done
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" > "$OUT/install.txt" 2>&1
say "INSTALL $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 160)"
# the notification prompt is a system dialog that covers the scene and eats every tap
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 > "$OUT/start.txt" 2>&1
sleep 4
tap_text "Allow" >/dev/null 2>&1
say "START $(tr '\n' ' ' < "$OUT/start.txt" | tail -c 120)"
# phase timing: a shot every second for the first 15 s, so the gap between the native splash, the
# WebView boot overlay and the first rendered frame is measured rather than guessed
T0=$(date +%s%3N)
for i in $(seq 1 15); do
  tadb exec-out screencap -p > "$OUT/lc-t$(printf %02d $i).png" 2>/dev/null
  say "T$i ms=$(( $(date +%s%3N) - T0 )) bytes=$(stat -c%s "$OUT/lc-t$(printf %02d $i).png" 2>/dev/null || echo 0)"
done

# cold start measured, not described: poll until the scene's own tabs are on screen
COLD0=$(date +%s)
READY=0
for i in $(seq 1 40); do
  if texts | grep -q "الجوار"; then READY=1; break; fi
  sleep 2
done
COLD=$(( $(date +%s) - COLD0 ))
say "COLD_START_SECONDS=$COLD ready=$READY"
shot "$OUT/lc-01-loaded.png"; say "TEXTS1 $(texts)"

# the candle lives on the Moon at Mare Tranquillitatis (treasures.js: candle-moon)
tap_text "الإنجازات"; sleep 6
shot "$OUT/lc-02-cabinet.png"; say "TEXTS2 $(texts)"
# what a locked treasure does when it is pressed: this is the honest answer to "press it and the
# video opens"
tadb shell input tap 540 980 </dev/null; sleep 6
shot "$OUT/lc-03-candle-model.png"; say "TEXTS3 $(texts)"
# the card's own الفيديو button: does it really open the channel video
tap_text "الفيديو"; sleep 7
shot "$OUT/lc-03b-video.png"; say "TEXTS3b $(texts)"
say "RESUMED_AFTER_VIDEO $(tadb shell dumpsys activity activities 2>/dev/null | grep -m1 -E 'topResumedActivity|mResumedActivity' | tr -s ' ')"
say "VIDEO_INTENT $(tadb shell dumpsys activity intents 2>/dev/null | grep -m1 -o 'https://[^ ]*youtu[^ ]*' | head -c 120)"
tadb shell input keyevent 4 </dev/null; sleep 3
tap_text "إغلاق" >/dev/null 2>&1 || tadb shell input tap 68 719 </dev/null; sleep 3

tap_text "الجوار"; sleep 7
shot "$OUT/lc-04-neighborhood.png"; say "TEXTS4 $(texts)"
tap_text "القمر"; sleep 8
shot "$OUT/lc-05-moon.png"; say "TEXTS5 $(texts)"
tadb shell input tap 540 1000 </dev/null; sleep 6
shot "$OUT/lc-06-moon-tap.png"; say "TEXTS6 $(texts)"
tadb shell input swipe 540 1400 540 700 300 </dev/null; sleep 5
shot "$OUT/lc-07-zoom.png"; say "TEXTS7 $(texts)"
if tap_text "شاهد"; then sleep 5; shot "$OUT/lc-07b-watch.png"; say "TEXTS7b $(texts)"; fi

# warm start on the same install, measured the same way
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 3
tadb logcat -c >/dev/null 2>&1
WARM0=$(date +%s)
tadb shell am start -n $PKG/.Main > "$OUT/warmstart.txt" 2>&1
sleep 4
tap_text "Allow" >/dev/null 2>&1
WREADY=0
for i in $(seq 1 60); do
  if texts | grep -q "الجوار"; then WREADY=1; break; fi
  sleep 2
done
WARM=$(( $(date +%s) - WARM0 ))
say "WARM_START_SECONDS=$WARM ready=$WREADY"
shot "$OUT/lc-08-warm.png"
say "DISPLAYED $(tadb logcat -d | grep -m2 -E 'Displayed com.omegasong.lampbook' | tr '\n' ' ' | tail -c 200)"

tadb logcat -d -v brief > "$OUT/logcat.txt" 2>/dev/null
say "LOGCAT bytes=$(stat -c%s "$OUT/logcat.txt" 2>/dev/null || echo 0)"
say "FATAL $(grep -c 'FATAL EXCEPTION' "$OUT/logcat.txt")"
say "LAMPBOOK_LOGS $(grep -o 'LAMPBOOK_[A-Z_]* [^"]\{0,80\}' "$OUT/logcat.txt" | head -20 | tr '\n' '|')"
say "CONSOLE_FIRST $(grep -m6 -o 'chromium: \[INFO:CONSOLE[^\"]*' "$OUT/logcat.txt" | tr '\n' '|' | head -c 600)"
say "CRASH $(grep -c -iE 'onRenderProcessGone|Renderer process' "$OUT/logcat.txt")"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lc-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lc-0*.png . 2>/dev/null
cp "$LOG" logcat.txt . 2>/dev/null
git add -A; git commit -qm "lampbook candle check" >/dev/null 2>&1
git push -f origin lc-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 200 "$OUT/push.log")"
