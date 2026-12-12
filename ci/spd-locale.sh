#!/bin/bash
# Shattered Pixel Dungeon v4.0.3 + the Arabic properties, on an ARABIC device.
# Previous runs proved the intro title screen has no Settings and the in-game menu tap opens nothing.
# The real question is simpler: the game follows the device locale, and this emulator is English, so set
# the emulator to ar-EG, restart the framework, relaunch, and photograph what a person would see.
set +e
PKG=com.shatteredpixel.shatteredpixeldungeon.indev
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
shot(){ echo "SPD-FOCUS $1 $(tadb shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
        tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "SPD-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
tap(){ echo "SPD-TAP $1 $2 $3" >&3; tadb shell input tap "$2" "$3" >/dev/null 2>&1; sleep "$4"; }

cd $GITHUB_WORKSPACE
git fetch -q origin spd-out
git checkout -q origin/spd-out -- spd-debug.apk
APK="$GITHUB_WORKSPACE/spd-debug.apk"
echo "SPD-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3

echo "SPD-LOCALE-BEFORE $(tadb shell getprop persist.sys.locale | tr -d '\r') / $(tadb shell getprop ro.product.locale | tr -d '\r')" >&3
# The shell user cannot write persist.* properties, so adbd has to come up as root first (emulator
# images are userdebug and allow it). Without this the setprop below silently does nothing.
tadb root >/dev/null 2>&1; sleep 5; tadb wait-for-device >/dev/null 2>&1
echo "SPD-WHOAMI $(tadb shell id 2>/dev/null | tr -d '\r')" >&3
tadb shell setprop persist.sys.locale ar-EG >/dev/null 2>&1
tadb shell setprop persist.sys.language ar >/dev/null 2>&1
tadb shell setprop persist.sys.country EG >/dev/null 2>&1
echo "SPD-SETPROP-RC $? / $(tadb shell getprop persist.sys.locale | tr -d '\r')" >&3
tadb shell cmd locale set-app-locales $PKG --locales ar-EG >/dev/null 2>&1
tadb shell setprop ctl.restart zygote >/dev/null 2>&1
sleep 25
for i in $(seq 1 12); do
  B=$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r'); [ "$B" = "1" ] && break; sleep 5
done
echo "SPD-LOCALE-AFTER $(tadb shell getprop persist.sys.locale | tr -d '\r') / $(tadb shell getprop ro.product.locale | tr -d '\r')" >&3
echo "SPD-LOCALE-SYS $(tadb shell settings get system system_locales | tr -d '\r')" >&3

tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
shot spd8-01-title.png
tap play 540 2058 55
shot spd8-02-hero.png
sleep 10
shot spd8-02b-hero.png
tap hero1 112 2317 12
shot spd8-03-detail.png
tap start 985 2320 20
shot spd8-04-ingame.png
echo "SPD-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
tadb logcat -d 2>/dev/null | grep -iE "locale|language" | tail -10 > "$OUT/spd8-log.txt"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan spd8-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/spd8-*.png "$OUT"/spd8-log.txt . 2>/dev/null
git add -A; git commit -qm spd8 >/dev/null 2>&1; git push -f origin spd8-out > "$OUT/push.txt" 2>&1
echo "SPD8-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
