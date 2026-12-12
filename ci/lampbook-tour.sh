#!/bin/bash
# Why is the 3D scene sometimes empty? Five cold starts, a frame at 10s / 20s / 40s after each, plus the
# WebGL and JS lines from logcat. Numbers, not impressions.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 25 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
APK="$GITHUB_WORKSPACE/LampBook-2.9.2-release.apk"
echo "LB-APK sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb wait-for-device >/dev/null 2>&1
for i in $(seq 1 48); do B=$(tadb shell getprop sys.boot_completed 2>/dev/null|tr -d '\r'); [ "$B" = "1" ] && break; sleep 5; done
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb logcat -c >/dev/null 2>&1
for i in 1 2 3 4 5; do
  tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 3
  tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 10; shot lb24-run$i-10s.png
  sleep 10; shot lb24-run$i-20s.png
  sleep 20; shot lb24-run$i-40s.png
  echo "LB-RUN $i done" >&3
done
tadb logcat -d 2>/dev/null | grep -iE "webgl|gles|chromium|Uncaught|TypeError|CONSOLE|three" | tail -60 > "$OUT/lb24-logcat.txt"
tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION' > "$OUT/lb24-crash.txt"
echo "LB-CRASH $(cat "$OUT/lb24-crash.txt")" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb24-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb24-*.png "$OUT"/lb24-logcat.txt "$OUT"/lb24-crash.txt . 2>/dev/null
git add -A; git commit -qm lb24 >/dev/null 2>&1; git push -f origin lb24-out > "$OUT/push.txt" 2>&1
echo "LB24-PUSH $?" >&3; tail -2 "$OUT/push.txt" >&3
