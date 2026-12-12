#!/bin/bash
# LampBook: the four scheduled treasures are hidden in the release build (their videos are not in the
# feed yet). This run proves the wiring with a test build whose bundled feed carries the four videos:
# cabinet row -> card -> the video opens at the treasure's second.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
dump(){ $ADB shell uiautomator dump /sdcard/lb.xml >/dev/null 2>&1; $ADB shell cat /sdcard/lb.xml > "$OUT/lb-$1.xml" 2>&1; }
labels(){ python3 - "$OUT/lb-$1.xml" <<'PY'
import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for m in re.finditer(r'<node[^>]*>', x):
    t=m.group(0)
    tx=re.search(r'text="([^"]*)"',t); cd=re.search(r'content-desc="([^"]*)"',t)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',t)
    label=(tx.group(1) if tx else '') or (cd.group(1) if cd else '')
    if not label or not b: continue
    print(label[:60].replace('\n',' '), (int(b.group(1))+int(b.group(3)))//2, (int(b.group(2))+int(b.group(4)))//2)
PY
}
tap_text(){ local hit; hit=$(labels "$2" | grep -F -- "$1" | head -1)
  [ -z "$hit" ] && { echo "LB-NOTAP $1" >&3; return 1; }
  local x y; x=$(echo "$hit"|awk '{print $(NF-1)}'); y=$(echo "$hit"|awk '{print $NF}')
  echo "LB-TAP $1 at $x,$y" >&3; $ADB shell input tap "$x" "$y" >/dev/null 2>&1; sleep 6; return 0; }
tap_at(){ echo "LB-TAPAT $1 $2 $3" >&3; $ADB shell input tap "$2" "$3" >/dev/null 2>&1; sleep 6; }
shot(){ $ADB exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }

APK="$GITHUB_WORKSPACE/LampBook-test.apk"
echo "LB-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" >/dev/null 2>&1
echo "LB-INSTALL $?" >&3
$ADB logcat -c >/dev/null 2>&1
$ADB shell am start -W -n $PKG/.Main >/dev/null 2>&1
sleep 20
shot lb7-01-home.png
tap_text "الإنجازات" home || tap_at الإنجازات 1009 131
sleep 3
shot lb7-02-cab.png; dump cab; echo '--- cab'; labels cab >&3
# the four new rows are at the end of the cabinet
for i in 1 2 3; do $ADB shell input swipe 540 2000 540 1100 400 >/dev/null 2>&1; sleep 2; done
dump cab2; echo '--- cab2'; labels cab2 >&3
shot lb7-03-cab-scrolled.png
tap_at "octopus-row" 540 1612
shot lb7-04-card.png; dump card; echo '--- card'; labels card >&3
tap_text "الفيديو" card || tap_at video-btn 443 2171
sleep 8
shot lb7-05-player.png; sleep 6; shot lb7-06-player-later.png
echo "LB-CRASH $($ADB logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb7-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb7-0*.png "$OUT"/lb-cab*.xml "$OUT"/lb-card.xml . 2>/dev/null
git add -A; git commit -qm lb6 >/dev/null 2>&1; git push -f origin lb7-out > "$OUT/push.txt" 2>&1
echo "LB7-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
