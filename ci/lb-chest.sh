#!/bin/bash
# LampBook 2.9.8 (the exact file published on itch): open the treasures cabinet and photograph it.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "CH SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
dump(){ tadb shell rm -f /sdcard/ui.xml >/dev/null 2>&1; tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml > "$OUT/$1.xml" 2>&1; echo "CH DUMP $1 bytes=$(stat -c%s "$OUT/$1.xml" 2>/dev/null||echo 0)" >&3; }
cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/LampBook-2.9.8-release.apk"
echo "CH APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell dumpsys package $PKG | grep -m2 -E 'versionName|versionCode' >&3
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
tap_label(){ local pat="$1" st="$2" hit x y
  hit=$(python3 ci/uipick.py "$OUT/$st.xml" "$pat" 2>>$OUT/ui.log)
  [ -z "$hit" ] && { echo "CH-NOTAP $pat" >&3; return 1; }
  x=$(echo "$hit"|awk '{print $1}'); y=$(echo "$hit"|awk '{print $2}')
  echo "CH-TAP [$pat] $x,$y" >&3
  tadb shell input tap "$x" "$y" >/dev/null 2>&1; sleep 5; return 0; }
sleep 12; dump ch-00
tadb shell input tap 540 1461 >/dev/null 2>&1; echo "CH-TAP dontallow" >&3
sleep 40; shot ch-01-home.png; dump ch-01
# The WebView's tabs are not in the accessibility tree, so sweep the two likely tab-bar rows
# and photograph after every tap; one run then shows which position is the treasures tab.
for y in 210 2200; do
  for x in 120 320 540 760 960; do
    tadb shell input tap $x $y >/dev/null 2>&1; sleep 3
    shot ch-tap-$y-$x.png
  done
done
tap_label "الكنوز" ch-01 && { sleep 4; shot ch-02-treasures.png; dump ch-02; }
tap_label "خزانة" ch-02 && { sleep 4; shot ch-03-cabinet.png; dump ch-03; }
tap_label "الإنجازات" ch-02 && { sleep 4; shot ch-03b-cabinet.png; dump ch-03b; }
tadb shell input swipe 540 1600 540 900 400 >/dev/null 2>&1; sleep 3; shot ch-04-scrolled.png
echo "CH CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan chest-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/ch-* . 2>/dev/null; cp "$OUT"/ui.log . 2>/dev/null
git add -A; git commit -qm "lampbook 2.9.8 cabinet" >/dev/null 2>&1
git push -f origin chest-out > "$OUT/push.log" 2>&1
echo "CH PUSH $?" >&3
