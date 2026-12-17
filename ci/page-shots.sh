#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Store-page screenshots, nothing else: three screens of the release UI in Arabic, captured from a
# build with NO_ADS=1 so no ad strip (and no Google test-ad creative) can land on a public page.
# Every shot is a real screen; the log records the visible text of each one so a wrong tap shows up
# in the log instead of being guessed at.
set +e
PKG=com.egyptguide.app
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/page-shots.log"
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
cat > /tmp/agreerows.py <<'PYEOF'
import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'<node[^>]*>', xml):
    tag=m.group(0)
    t=re.search(r'text="([^"]*)"', tag)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if not t or not b: continue
    txt=t.group(1)
    for ch in ('\u2066','\u2067','\u2068','\u2069'): txt=txt.replace(ch,'')
    agree = txt.startswith('I agree') or txt.startswith('\u0623\u0648\u0627\u0641\u0642')
    start = ('start' in txt) or ('\u0648\u0623\u0628\u062f\u0623' in txt)
    if agree and not start:
        x1,y1,x2,y2=map(int,b.groups()); print((x1+x2)//2,(y1+y2)//2)
PYEOF
tap_text(){
  dumpui > /tmp/ui.xml
  local xy
  xy=$(python3 /tmp/tapfind.py "$1" /tmp/ui.xml)
  if [ -n "$xy" ]; then tadb shell input tap $xy; say "TAP '$1' at $xy"; return 0; fi
  say "TAP '$1' NOT FOUND"; return 1
}

# The workflow that calls this builds the app without NO_ADS, so build the ads-off debug APK here:
# nothing on a public page may show an ad strip, and an emulator must never request the real units.
say "BUILD start $(date -u +%H:%M:%S)"
NO_ADS=1 ./gradlew assembleDebug --console=plain > "$OUT/build.log" 2>&1
say "BUILD exit=$? apk=$(ls -la app/build/outputs/apk/debug/app-debug.apk 2>/dev/null | awk '{print $5}')"

say "PAGESHOTS start $(date -u +%H:%M:%S)"
tadb wait-for-device
for i in $(seq 1 40); do
  [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break
  sleep 5
done
say "BOOT completed=$(tadb shell getprop sys.boot_completed | tr -d '\r')"
tadb install -r app/build/outputs/apk/debug/app-debug.apk > "$OUT/install.txt" 2>&1
say "INSTALL $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 200)"
tadb shell pm clear $PKG >/dev/null 2>&1; sleep 2
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 14
shot "$OUT/ps-00-gate.png"; say "TEXTS gate: $(texts)"

# consent gate: tick every agreement row, then start
dumpui > /tmp/ui.xml
python3 /tmp/agreerows.py /tmp/ui.xml > /tmp/pts.txt
say "AGREE ROWS $(wc -l < /tmp/pts.txt)"
while read -r x y; do [ -n "$x" ] && { tadb shell input tap "$x" "$y" </dev/null; sleep 1; }; done < /tmp/pts.txt
sleep 2
tap_text "I agree and start" || tap_text "أوافق وأبدأ"
sleep 12
say "TEXTS after-gate: $(texts)"

# the app asks for a language once, before anything else: the page is Arabic
tap_text "العربية"; sleep 6
for i in 1 2 3 4 5; do
  if texts | grep -q "المرشدين"; then break; fi
  tap_text "OK" >/dev/null 2>&1
  tap_text "Allow" >/dev/null 2>&1
  tap_text "While using the app" >/dev/null 2>&1
  sleep 4
done
sleep 3
shot "$OUT/ps-01-home.png"; say "TEXTS home: $(texts)"

tap_text "المرشدين"; sleep 9
shot "$OUT/ps-02-guides.png"; say "TEXTS guides: $(texts)"

tap_text "الخريطة"; sleep 10
shot "$OUT/ps-03-map.png"; say "TEXTS map: $(texts)"

# a place on the map: the sheet is the app's richest screen and the one a tourist actually uses
tadb shell input tap 563 949 </dev/null; sleep 7
shot "$OUT/ps-04-place.png"; say "TEXTS place1: $(texts)"
tadb shell input tap 563 949 </dev/null; sleep 7
shot "$OUT/ps-05-place2.png"; say "TEXTS place2: $(texts)"

tap_text "رحلاتي"; sleep 8
shot "$OUT/ps-06-trips.png"; say "TEXTS trips: $(texts)"

tap_text "أنا مرشد"; sleep 8
shot "$OUT/ps-07-guide.png"; say "TEXTS guide: $(texts)"

tap_text "المجتمع"; sleep 9
shot "$OUT/ps-08-community.png"; say "TEXTS community: $(texts)"

say "PAGESHOTS done $(date -u +%H:%M:%S)"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan ps-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/ps-*.png . 2>/dev/null
cp "$LOG" . 2>/dev/null
git add -A; git commit -qm "page screenshots" >/dev/null 2>&1
git push -f origin ps-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 200 "$OUT/push.log")"
