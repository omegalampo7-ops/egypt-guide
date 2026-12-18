#!/bin/bash
# lb_treasure=<id> بيفتح كارت الكنز على طول — من غير أي دوس على إحداثيات.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/lb-link.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 2; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  say "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
APK="$GITHUB_WORKSPACE/LampBook-2.9.9-boot.apk"
say "APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
tadb wait-for-device
for i in $(seq 1 40); do [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 5; done
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" > "$OUT/install.txt" 2>&1
say "INSTALL $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 120)"
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb logcat -c >/dev/null 2>&1

# 1) معرّف غلط الأول: التطبيق لازم يفتح عادي مش يكرش
tadb shell am start -n $PKG/.Main --es lb_treasure no-such-treasure >/dev/null 2>&1
for i in $(seq 1 30); do
  tadb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1
  tadb shell cat /sdcard/u.xml 2>/dev/null | grep -q "الإنجازات" && break
  sleep 4
done
shot "$OUT/link-01-bad-id.png"
say "CRASH-BADID $(tadb shell dumpsys activity activities 2>/dev/null | grep -c 'com.omegasong.lampbook/.Main')"
tadb shell am force-stop $PKG; sleep 3

# 2) المعرّف الصح
tadb shell am start -n $PKG/.Main --es lb_treasure candle-moon >/dev/null 2>&1
for i in $(seq 1 30); do
  tadb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1
  tadb shell cat /sdcard/u.xml 2>/dev/null | grep -qE "الشمعة|خذ الإنجاز" && break
  sleep 4
done
shot "$OUT/link-02-card.png"
say "HASHLOG $(tadb logcat -d 2>/dev/null | grep -o 'LBHASH[^"]\{0,40\}' | tail -2 | tr '\n' '|')"
# زرار الفيديو في الكارت
tadb shell input tap 272 2168 </dev/null; say "TAP video"
sleep 12
shot "$OUT/link-03-player.png"
tadb shell input tap 541 1202 </dev/null; say "TAP play"
sleep 14
shot "$OUT/link-04-playing.png"
tadb shell am force-stop $PKG; sleep 3
# خانة تطبيقاتنا عبر lb_mode=apps (بيدوس على الزرار من الكود، مش بإحداثيات)
tadb shell am start -n $PKG/.Main --es lb_mode apps >/dev/null 2>&1
for i in $(seq 1 30); do
  tadb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1
  tadb shell cat /sdcard/u.xml 2>/dev/null | grep -qE "تطبيقاتنا|LampBook" && break
  sleep 4
done
shot "$OUT/link-05-apps.png"
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan link-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/link-*.png . 2>/dev/null
cp "$LOG" lb-link.log.txt . 2>/dev/null
git add -A; git commit -qm "treasure link" >/dev/null 2>&1
git push -f origin link-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 140 "$OUT/push.log")"
