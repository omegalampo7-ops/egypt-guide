#!/bin/bash
# LampBook 2.9.2: why the Mercury card renders a flat brown ball.
# Three shots in one run, each from a clean app session, plus the WebView's own console lines from logcat:
#   1) the Mercury treasure card (the frame the parent is judging)
#   2) the Earth globe from the home screen (same renderer, known-good texture)
#   3) the Mercury globe from the home screen (same body, without the card around it)
# If Earth shows continents and Mercury does not, the mercury texture is the problem; if both are flat,
# the renderer fell back (the app logs LAMPBOOK_TEXTEST_RESULT when that happens).
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
tadb(){ timeout 25 "$ADB" "$@"; }
OUT=/tmp/shots; mkdir -p "$OUT"
dump(){ rm -f "$OUT/lb-$1.xml"; tadb shell rm -f /sdcard/lb.xml >/dev/null 2>&1; tadb shell uiautomator dump /sdcard/lb.xml >/dev/null 2>&1; tadb shell cat /sdcard/lb.xml > "$OUT/lb-$1.xml" 2>&1; }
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
  echo "LB-TAP [$pat] at $x,$y" >&3
  tadb shell input tap "$x" "$y" >/dev/null 2>&1; sleep 7; return 0; }
shot(){ echo "LB-FOCUS $1 $(tadb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3; tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
session(){ tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 2; tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 20; }
logs(){ tadb logcat -d 2>/dev/null | grep -iE "LAMPBOOK|chromium|CONSOLE|texture|webgl" | tail -40 > "$OUT/lb15-log-$1.txt"; echo "LB-LOG $1 lines=$(wc -l < "$OUT/lb15-log-$1.txt")" >&3; }

tadb wait-for-device >/dev/null 2>&1
for i in $(seq 1 48); do
  B=$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$B" = "1" ] && { echo "LB-BOOT ok try=$i" >&3; break; }
  sleep 5
done
[ "$B" = "1" ] || { echo "LB-BOOT FAILED (never booted)" >&3; exit 1; }

APK="$GITHUB_WORKSPACE/LampBook-test.apk"
echo "LB-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >/dev/null 2>&1
echo "LB-INSTALL $?" >&3
tadb logcat -c >/dev/null 2>&1

# 1) Mercury treasure card
session
dump_until home "الإنجازات"
tap_match "الإنجازات" home
sleep 3
for i in 1 2 3; do tadb shell input swipe 540 2000 540 1100 400 >/dev/null 2>&1; sleep 2; done
dump_until cab "أصغر كوكب"
tap_match "أصغر كوكب" cab
sleep 12
shot lb15-01-mercury-card.png
logs card

# 2) Earth globe from home
session
dump_until home2 "الأرض"
tap_match "الأرض" home2
sleep 12
shot lb15-02-earth-globe.png

# 3) Mercury globe from home
session
dump_until home3 "عطارد"
tap_match "عطارد" home3
sleep 12
shot lb15-03-mercury-globe.png
logs globe
echo "LB-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb15-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb15-*.png "$OUT"/lb15-log-*.txt . 2>/dev/null
git add -A; git commit -qm lb15 >/dev/null 2>&1; git push -f origin lb15-out > "$OUT/push.txt" 2>&1
echo "LB15-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
