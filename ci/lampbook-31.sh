#!/bin/bash
# LampBook 2.9.2: Mercury and the Moon after the polar-band texture fix, and the player fallback panel.
# Each body gets its own app session (the last run lost the app between two bodies), the camera is given
# time to settle, and mCurrentFocus is printed before every shot so a frame from the launcher or another
# app can never be read as the app.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
# كل نداء adb له سقف زمني: مرة علّق الـrun ٣٥ دقيقة على نداء واحد من غير سقف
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
  $ADB shell input tap "$x" "$y" >/dev/null 2>&1; sleep 7; return 0; }
focus(){ echo "LB-FOCUS $1 $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3; }
shot(){ focus "$1"; $ADB exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
session(){ $ADB shell am force-stop $PKG >/dev/null 2>&1; sleep 2; $ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 22; }
open_cab(){ dump home; tap_match "الإنجازات" home || { echo "LB-NOTAP الإنجازات" >&3; }; sleep 3
  for i in 1 2 3; do $ADB shell input swipe 540 2000 540 1100 400 >/dev/null 2>&1; sleep 2; done; }

# لا نبدأ قبل ما الجهاز يعلن إنه قام فعلًا
tadb wait-for-device >/dev/null 2>&1
for i in $(seq 1 48); do
  B=$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$B" = "1" ] && { echo "LB-BOOT ok try=$i" >&3; break; }
  sleep 5
done
[ "$B" = "1" ] || { echo "LB-BOOT FAILED (never booted)" >&3; exit 1; }

APK="$GITHUB_WORKSPACE/LampBook-test.apk"
echo "LB-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" >/dev/null 2>&1
echo "LB-INSTALL $?" >&3
$ADB logcat -c >/dev/null 2>&1

session
open_cab
dump_until cab "أصغر كوكب"
tap_match "أصغر كوكب" cab
dump_until card "سطح عطارد بالفوهات"
sleep 10
shot lb14-01-mercury.png
sleep 6
shot lb14-02-mercury-b.png

session
open_cab
dump_until cab2 "شمعة على القمر"
tap_match "شمعة على القمر" cab2
dump_until card2 "شمعة على القمر"
sleep 10
shot lb14-03-moon.png
sleep 6
shot lb14-04-moon-b.png

session
open_cab
dump_until cab3 "ثلاث قلوب"
tap_match "ثلاث قلوب" cab3
dump_until card3 "الأخطبوط بثلاث قلوب"
tap_match "▶" card3
sleep 2
dump player2; echo '--- player at 2s'; labels player2 >&3
shot lb14-05-player-2s.png
sleep 8
dump player10; echo '--- player at 10s'; labels player10 >&3
shot lb14-06-player-10s.png
echo "LB-CRASH $($ADB logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb14-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb14-0*.png "$OUT"/lb-card*.xml "$OUT"/lb-player2.xml "$OUT"/lb-player10.xml . 2>/dev/null
git add -A; git commit -qm lb14 >/dev/null 2>&1; git push -f origin lb14-out > "$OUT/push.txt" 2>&1
echo "LB14-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
