#!/bin/bash
# Shattered Pixel Dungeon v4.0.3 + the nine Arabic properties (APK already built, on branch spd-out).
# The last run proved the app launches but renders ENGLISH: the Arabic files are inside the APK
# (assets/messages/*/*_ar.properties, checked), and SPD follows the device language, which was English.
# So this run sets the emulator locale to Arabic first, then walks the screens.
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

tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb shell setprop persist.sys.locale ar-EG >/dev/null 2>&1
tadb shell setprop persist.sys.language ar >/dev/null 2>&1
tadb shell setprop persist.sys.country EG >/dev/null 2>&1
echo "SPD-LOCALE $(tadb shell getprop persist.sys.locale | tr -d '\r')" >&3
tadb shell am restart >/dev/null 2>&1
sleep 20
tadb wait-for-device >/dev/null 2>&1
for i in $(seq 1 24); do B=$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r'); [ "$B" = "1" ] && break; sleep 5; done
echo "SPD-RESTART boot=$B" >&3
sleep 15
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb shell getprop persist.sys.locale >&3

tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -2
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
shot spd-01-menu.png
tap enter-dungeon 540 2064 12
shot spd-02-hero-select.png
tap hero 250 700 8
shot spd-03-hero-picked.png
echo "SPD-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
tadb logcat -d 2>/dev/null | grep -iE "FATAL|AndroidRuntime.*Exception" | tail -12 >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan spd3-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/spd-0*.png . 2>/dev/null
git add -A; git commit -qm spd3 >/dev/null 2>&1; git push -f origin spd3-out > "$OUT/push.txt" 2>&1
echo "SPD3-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
