#!/bin/bash
# Shattered Pixel Dungeon v4.0.3 + the Arabic properties: the SAME screen, English then Arabic, one device,
# one APK, one run. The game follows the device locale, and adbd must be root to write persist.sys.locale.
set +e
PKG=com.shatteredpixel.shatteredpixeldungeon.indev
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
shot(){ echo "SPD-FOCUS $1 $(tadb shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
        tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "SPD-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
tap(){ echo "SPD-TAP $1 $2 $3" >&3; tadb shell input tap "$2" "$3" >/dev/null 2>&1; sleep "$4"; }
setloc(){ echo "SPD-SETLOC $1 now=$(tadb shell setprop persist.sys.locale $1 >/dev/null 2>&1; tadb shell getprop persist.sys.locale | tr -d '\r')" >&3
          tadb shell setprop ctl.restart zygote >/dev/null 2>&1; sleep 25; }

cd $GITHUB_WORKSPACE
git fetch -q origin spd-out
git checkout -q origin/spd-out -- spd-debug.apk
APK="$GITHUB_WORKSPACE/spd-debug.apk"
echo "SPD-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
tadb root >/dev/null 2>&1; sleep 5; tadb wait-for-device >/dev/null 2>&1
echo "SPD-WHOAMI $(tadb shell id 2>/dev/null | cut -c1-20)" >&3
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1

setloc en-US
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
shot spd9-01-title-en.png

setloc ar-EG
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
shot spd9-02-title-ar.png
tap play 540 2058 55
shot spd9-03-hero-ar.png
echo "SPD-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan spd9-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/spd9-*.png . 2>/dev/null
git add -A; git commit -qm spd9 >/dev/null 2>&1; git push -f origin spd9-out > "$OUT/push.txt" 2>&1
echo "SPD9-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
