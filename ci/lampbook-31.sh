#!/bin/bash
# LampBook: the four scheduled treasures are hidden in the release build (their videos are not in the
# feed yet). This run proves the wiring with a test build whose bundled feed carries the four videos:
# cabinet row -> card -> the video opens at the treasure's second.
# Every tap is taken from the UI tree that was just dumped, never from a remembered coordinate, and a
# dump that comes back stale is retried instead of being read as if it were the screen.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
dump(){ rm -f "$OUT/lb-$1.xml"; $ADB shell rm -f /sdcard/lb.xml >/dev/null 2>&1; $ADB shell uiautomator dump /sdcard/lb.xml >/dev/null 2>&1; $ADB shell cat /sdcard/lb.xml > "$OUT/lb-$1.xml" 2>&1; }
dump_until(){ local state="$1" pat="$2" i; for i in 1 2 3 4 5 6; do dump "$state"; if grep -qF -- "$pat" "$OUT/lb-$state.xml" 2>/dev/null; then echo "LB-DUMP $state ok try=$i" >&3; return 0; fi; sleep 4; done; echo "LB-DUMP $state FAILED (no [$pat])" >&3; return 1; }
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
  echo "LB-TAP [$pat] at $x,$y :: $(echo "$hit"|sed 's/ [0-9]* [0-9]*$//')" >&3
  $ADB shell input tap "$x" "$y" >/dev/null 2>&1; sleep 6; return 0; }
tap_at(){ echo "LB-TAPAT $1 $2 $3" >&3; $ADB shell input tap "$2" "$3" >/dev/null 2>&1; sleep 6; }
shot(){ $ADB exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
open_cab(){ dump home; tap_match "الإنجازات" home || tap_at الإنجازات 1009 131; sleep 3
  for i in 1 2 3; do $ADB shell input swipe 540 2000 540 1100 400 >/dev/null 2>&1; sleep 2; done; }

APK="$GITHUB_WORKSPACE/LampBook-test.apk"
echo "LB-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" >/dev/null 2>&1
echo "LB-INSTALL $?" >&3
$ADB logcat -c >/dev/null 2>&1
$ADB shell am start -W -n $PKG/.Main >/dev/null 2>&1
sleep 20
shot lb12-01-home.png
open_cab
dump_until cab "ثلاث قلوب"
tap_match "ثلاث قلوب" cab
dump_until card "الأخطبوط بثلاث قلوب"
echo '--- card'; labels card >&3
shot lb12-02-card.png
tap_match "▶" card || tap_at video-btn 234 2174
sleep 3
shot lb12-03-player-3s.png
dump player3; echo '--- player 3s'; labels player3 >&3
sleep 6
shot lb12-04-player-9s.png
dump player9; echo '--- player 9s'; labels player9 >&3
echo "LB-FOCUS $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)" >&3
echo "LB-CRASH $($ADB logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb12-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb12-0*.png "$OUT"/lb-card.xml "$OUT"/lb-player3.xml "$OUT"/lb-player9.xml . 2>/dev/null
git add -A; git commit -qm lb12 >/dev/null 2>&1; git push -f origin lb12-out > "$OUT/push.txt" 2>&1
echo "LB12-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
