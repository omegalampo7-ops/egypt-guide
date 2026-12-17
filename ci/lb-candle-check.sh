#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Three answers from the shipped LampBook build, one run:
#  1. where the startup seconds go (a shot every second, so the native splash, the WebView boot
#     overlay and the first rendered frame each get a time),
#  2. the candle interaction (cabinet -> candle model -> its الفيديو button) and what the video
#     button actually opens,
#  3. cold and warm start on the same install.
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
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 2; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  say "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }
resumed(){ tadb shell dumpsys activity activities 2>/dev/null | grep -m1 -E 'topResumedActivity|mResumedActivity' | tr -s ' ' | cut -c1-140; }

APK="$GITHUB_WORKSPACE/LampBook-2.9.9-boot.apk"
say "APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
tadb wait-for-device
for i in $(seq 1 40); do
  [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break
  sleep 5
done
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" > "$OUT/install.txt" 2>&1
say "INSTALL $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 160)"
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb logcat -c >/dev/null 2>&1

T0=$(date +%s%3N)
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 > "$OUT/start.txt" 2>&1
for i in $(seq 1 16); do
  tadb exec-out screencap -p > "$OUT/lc-t$(printf %02d $i).png" 2>/dev/null
  say "T$i ms=$(( $(date +%s%3N) - T0 )) bytes=$(stat -c%s "$OUT/lc-t$(printf %02d $i).png" 2>/dev/null || echo 0)"
done

COLD0=$(date +%s%3N)
READY=0
for i in $(seq 1 40); do
  if texts | grep -q "الجوار"; then READY=1; break; fi
  sleep 2
done
say "COLD_START_MS=$(( $(date +%s%3N) - COLD0 )) ready=$READY"
shot "$OUT/lc-01-loaded.png"

tap_text_xy(){ tadb shell input tap $1 $2 </dev/null; say "TAPXY $1 $2"; }
tap_text(){
  dumpui > /tmp/ui.xml
  local xy
  xy=$(python3 /tmp/tapfind.py "$1" /tmp/ui.xml)
  if [ -n "$xy" ]; then tadb shell input tap $xy </dev/null; say "TAP '$1' at $xy"; return 0; fi
  say "TAP '$1' NOT FOUND"; return 1
}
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
        if x2>x1 and y2>y1:
            print(f'{(x1+x2)//2} {(y1+y2)//2}'); raise SystemExit
print('')
PYEOF

# cabinet -> the candle entry -> the model's own video button, by the coordinates read off the
# screenshots the earlier runs produced
tap_text "الإنجازات"; sleep 6
shot "$OUT/lc-02-cabinet.png"; say "TEXTS2 $(texts)"
tap_text_xy 540 980; sleep 7
shot "$OUT/lc-03-candle-model.png"; say "TEXTS3 $(texts)"
tap_text_xy 547 2181; sleep 8
shot "$OUT/lc-04-video.png"; say "TEXTS4 $(texts)"
say "RESUMED_AFTER_VIDEO $(resumed)"
tadb logcat -d > "$OUT/logcat-video.txt" 2>/dev/null
say "VIDEO_URLS $(grep -o 'https://[^ ]*youtu[^ ]*' "$OUT/logcat-video.txt" | sort -u | head -5 | tr '\n' ' ')"
say "VIEW_INTENT $(grep -m3 -iE 'START u0.*(VIEW|youtube)' "$OUT/logcat-video.txt" | tr '\n' ' ' | cut -c1-300)"

# warm start on the same install, measured the same way
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 3
# المؤقّت يبدأ قبل أمر التشغيل نفسه، والتشغيل بـmonkey (نفس الطريقة اللي بتشتغل في البارد)
W0=$(date +%s%3N)
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 > "$OUT/warmstart.txt" 2>&1
WREADY=0
for i in $(seq 1 25); do
  if texts | grep -q "الجوار"; then WREADY=1; break; fi
  sleep 1
done
say "WARM_START_MS=$(( $(date +%s%3N) - W0 )) ready=$WREADY"
# الرقم اللي يهم المستخدم: من الدوسة لحد ما المشهد نفسه يبقى على الشاشة (مش شريط التبويبات)
WSCENE=0
for i in $(seq 1 40); do
  if texts | grep -q "عرض تقريبي"; then WSCENE=1; break; fi
  sleep 1
done
say "WARM_SCENE_MS=$(( $(date +%s%3N) - W0 )) scene=$WSCENE"
shot "$OUT/lc-05-warm.png"

tadb logcat -d > "$OUT/logcat.txt" 2>/dev/null
say "LOGCAT bytes=$(stat -c%s "$OUT/logcat.txt" 2>/dev/null || echo 0)"
say "FATAL $(grep -c 'FATAL EXCEPTION' "$OUT/logcat.txt")"
say "LAMPBOOK_LOGS $(grep -o 'LAMPBOOK_[A-Z_]*[^"]\{0,60\}' "$OUT/logcat.txt" | head -10 | tr '\n' '|' | cut -c1-600)"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lc-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lc-*.png . 2>/dev/null
cp "$LOG" logcat.txt . 2>/dev/null
git add -A; git commit -qm "lampbook candle + timing" >/dev/null 2>&1
git push -f origin lc-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 200 "$OUT/push.log")"
