#!/bin/bash
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 25 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
APK="$GITHUB_WORKSPACE/LampBook-2.9.3-release.apk"
echo "LB-APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb wait-for-device >/dev/null 2>&1
for i in $(seq 1 48); do B=$(tadb shell getprop sys.boot_completed 2>/dev/null|tr -d '\r'); [ "$B" = "1" ] && break; sleep 5; done
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
echo "LB-VERSION $(tadb shell dumpsys package $PKG 2>/dev/null | grep -m1 versionName | tr -d '\r')" >&3
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 2
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 5;  shot lb26-01-5s.png
sleep 25; shot lb26-02-30s.png
sleep 15; shot lb26-03-45s.png
sleep 15; shot lb26-04-60s.png
echo "LB-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb26-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb26-*.png . 2>/dev/null
git add -A; git commit -qm lb26 >/dev/null 2>&1; git push -f origin lb26-out > "$OUT/push.txt" 2>&1
echo "LB26-PUSH $?" >&3; tail -2 "$OUT/push.txt" >&3
