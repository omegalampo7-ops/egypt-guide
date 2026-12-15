#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook 2.9.2 release APK: does the new «الأحجام» screen render on a real device?
# The size screen is pure DOM (textures as CSS backgrounds, a ring drawn with a border), so the risk is
# layout on the device's WebView, not WebGL. Two shots: the top of the screen (reference line + Jupiter)
# and one after scrolling to the small bodies.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
tadb(){ timeout 25 "$ADB" "$@"; }
OUT=/tmp/shots; mkdir -p "$OUT"
dump(){ rm -f "$OUT/lb-$1.xml"; tadb shell rm -f /sdcard/lb.xml >/dev/null 2>&1; tadb shell uiautomator dump /sdcard/lb.xml >/dev/null 2>&1; tadb shell cat /sdcard/lb.xml > "$OUT/lb-$1.xml" 2>&1; }
labels(){ python3 - "$OUT/lb-$1.xml" <<'PY'
import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for m in re.finditer(r'<node[^>]*>', x):
    t=m.group(0)
    tx=re.search(r'text="([^"]*)"',t); cd=re.search(r'content-desc="([^"]*)"',t)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',t)
    label=(tx.group(1) if tx else '') or (cd.group(1) if cd else '')
    if not label or not b: continue
    print(label[:80].replace('\n',' '), (int(b.group(1))+int(b.group(3)))//2, (int(b.group(2))+int(b.group(4)))//2)
PY
}
tap_match(){ local pat="$1" state="$2" hit x y
  hit=$(labels "$state" | grep -F -- "$pat" | head -1)
  [ -z "$hit" ] && { echo "LB-NOTAP $pat" >&3; return 1; }
  x=$(echo "$hit"|awk '{print $(NF-1)}'); y=$(echo "$hit"|awk '{print $NF}')
  echo "LB-TAP [$pat] at $x,$y" >&3
  tadb shell input tap "$x" "$y" >/dev/null 2>&1; sleep 5; return 0; }
shot(){ echo "LB-FOCUS $1 $(tadb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3; tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }

tadb wait-for-device >/dev/null 2>&1
for i in $(seq 1 48); do
  B=$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$B" = "1" ] && { echo "LB-BOOT ok try=$i" >&3; break; }
  sleep 5
done
[ "$B" = "1" ] || { echo "LB-BOOT FAILED" >&3; exit 1; }

APK="$GITHUB_WORKSPACE/LampBook-test.apk"
echo "LB-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >/dev/null 2>&1
echo "LB-INSTALL $?" >&3
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 22
for i in 1 2 3; do dump home; grep -qF "الأحجام" "$OUT/lb-home.xml" && break; sleep 4; done
tap_match "الأحجام" home
sleep 5
shot lb16-01-sizes-top.png
for i in 1 2 3; do tadb shell input swipe 540 1900 540 700 350 >/dev/null 2>&1; sleep 2; done
shot lb16-02-sizes-scrolled.png
echo "LB-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
tadb logcat -d 2>/dev/null | grep -iE "chromium|Uncaught|TypeError" | tail -15 > "$OUT/lb16-log.txt"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb16-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb16-*.png "$OUT"/lb16-log.txt . 2>/dev/null
git add -A; git commit -qm lb16 >/dev/null 2>&1; git push -f origin lb16-out > "$OUT/push.txt" 2>&1
echo "LB16-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
