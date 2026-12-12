#!/bin/bash
# Shattered Pixel Dungeon v4.0.3 + the nine Arabic properties.
# The intro title screen has no Settings and does not survive a relaunch, so the language has to be set
# from inside the game: title -> Play -> hero -> start -> in-game "..." menu -> Settings -> Language.
# The in-game menu also opens with the Android back button, so this run tries both and shoots after each
# step; a wrong tap shows up in the next frame instead of costing another run.
# The hero screen takes about 35s to load (last run shot it at 18s and got black, so every tap missed),
set +e
PKG=com.shatteredpixel.shatteredpixeldungeon.indev
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
shot(){ echo "SPD-FOCUS $1 $(tadb shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
        tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "SPD-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
tap(){ echo "SPD-TAP $1 $2 $3" >&3; tadb shell input tap "$2" "$3" >/dev/null 2>&1; sleep "$4"; }
key(){ echo "SPD-KEY $1 $2" >&3; tadb shell input keyevent "$2" >/dev/null 2>&1; sleep "$3"; }

cd $GITHUB_WORKSPACE
git fetch -q origin spd-out
git checkout -q origin/spd-out -- spd-debug.apk
APK="$GITHUB_WORKSPACE/spd-debug.apk"
echo "SPD-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
tap play 540 2058 45
shot spd-01-hero.png
tap hero1 112 2317 10
shot spd-02-detail.png
tap start 985 2320 14
shot spd-03-after-start.png
sleep 15
shot spd-04-ingame.png
tap dots 1010 90 7
shot spd-05-menu-tap.png
key back 4 6
shot spd-06-menu-back.png
echo "SPD-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan spd7-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/spd-0*.png . 2>/dev/null
git add -A; git commit -qm spd7 >/dev/null 2>&1; git push -f origin spd7-out > "$OUT/push.txt" 2>&1
echo "SPD7-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
