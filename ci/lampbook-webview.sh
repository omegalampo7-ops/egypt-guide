#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# LampBook: prove that a target="_blank" link leaves the WebView and opens the system browser.
# The APK under test is the fixed build (shouldOverrideUrlLoading + setSupportMultipleWindows +
# onCreateWindow), pushed to the ci/lampbook-test branch of this repo for the run.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"

# A bare `git fetch origin <branch>` only writes FETCH_HEAD; the remote-tracking ref is what git show
# needs, and without it the APK came out 0 bytes and the install failed.
git fetch -q origin lampbook-test:lampbook-test
git show refs/remotes/origin/lampbook-test:LampBook-webview-fix.apk > /tmp/lampbook-fix.apk
echo "LB-APK bytes=$(stat -c%s /tmp/lampbook-fix.apk)" >&3
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r /tmp/lampbook-fix.apk > "$OUT/lb-install.log" 2>&1
echo "LB-INSTALL exit=$? $(tail -1 "$OUT/lb-install.log" | tr -d '\r')" >&3
echo "LB-BROWSERS $($ADB shell pm list packages 2>/dev/null | grep -iE 'chrome|browser|firefox' | tr -d '\r' | tr '\n' ' ')" >&3
$ADB logcat -c >/dev/null 2>&1
$ADB logcat -b crash -c >/dev/null 2>&1
$ADB shell am start -W -n $PKG/.Main > "$OUT/lb-launch.log" 2>&1
sleep 12
$ADB exec-out screencap -p > "$OUT/lb-01-home.png" 2>/dev/null
dump() { $ADB shell uiautomator dump /sdcard/lb.xml >/dev/null 2>&1; $ADB shell cat /sdcard/lb.xml > "$OUT/lb-$1.xml" 2>&1; }
dump home
# Print every clickable node with its bounds, so the tap targets are visible in the run log.
node() { python3 - "$OUT/lb-$1.xml" <<'PY'
import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for m in re.finditer(r'<node[^>]*>', x):
    t=m.group(0)
    tx=re.search(r'text="([^"]*)"',t); cd=re.search(r'content-desc="([^"]*)"',t)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',t); cl=re.search(r'clickable="(\w+)"',t)
    label=(tx.group(1) if tx else '') or (cd.group(1) if cd else '')
    if not label: continue
    if b: print(label[:40], cl.group(1) if cl else '?', (int(b.group(1))+int(b.group(3)))//2, (int(b.group(2))+int(b.group(4)))//2)
PY
}
node home | head -40 >&3
echo "LB-FOCUS-BEFORE $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3
# Tap the "تطبيقاتنا" entry, wherever the page put it, then the first app card.
tap_text() { # $1 = needle, $2 = tag
  local hit
  hit=$(node "$2" | grep -F "$1" | head -1)
  [ -z "$hit" ] && { echo "LB-NOTAP $1 (no node)" >&3; return 1; }
  local x y; x=$(echo "$hit" | awk '{print $(NF-1)}'); y=$(echo "$hit" | awk '{print $NF}')
  echo "LB-TAP $1 at $x,$y" >&3
  $ADB shell input tap "$x" "$y" >/dev/null 2>&1
  sleep 4
  return 0
}
found=0
for i in 1 2 3 4 5 6; do
  if node "s$i" >/dev/null 2>&1; then :; fi
  dump "s$i"
  if node "s$i" | grep -qE 'تطبيقات'; then tap_text "تطبيقات" "s$i" && found=1; break; fi
  $ADB shell input swipe 540 1600 540 700 300 >/dev/null 2>&1
  sleep 2
done
echo "LB-APPS-SECTION found=$found" >&3
dump apps
node apps | head -30 >&3
$ADB exec-out screencap -p > "$OUT/lb-02-apps.png" 2>/dev/null
# The home screen carries target="_blank" links of its own ("المصدر: NASA Science — Sun Facts"),
# and uiautomator does see the WebView DOM, so this tap is the shortest honest test.
tap_text "المصدر" home || tap_text "المصدر" apps
sleep 6
echo "LB-FOCUS-AFTER $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3
$ADB exec-out screencap -p > "$OUT/lb-03-after-tap.png" 2>/dev/null
sleep 8
$ADB exec-out screencap -p > "$OUT/lb-04-after-tap-later.png" 2>/dev/null
$ADB logcat -d 2>/dev/null | grep -iE 'ActivityTaskManager: START|act=android.intent.action.VIEW' | tail -8 >&3
echo "LB-CRASH $($ADB logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
$ADB logcat -d -b crash 2>/dev/null | grep -A6 'FATAL EXCEPTION' | head -20 >&3
ls -l "$OUT"/lb-0*.png >&3

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb-0*.png . 2>/dev/null
git add -A; git commit -qm lb >/dev/null 2>&1; git push -f origin lb-out > "$OUT/push-lb.log" 2>&1
echo "LB-PUSH exit=$?" >&3
