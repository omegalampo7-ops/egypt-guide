#!/bin/bash
# Shattered Pixel Dungeon v4.0.3 + the nine Arabic properties (APK on branch spd-out, already built).
# The device locale trick did not take (title screen still English), so this run walks the game's own
# language selector: title -> hero select -> hero -> in-game menu -> settings -> language.
# Hero select needs real loading time: the last run shot it at +12s and got a black screen, so this run
# shoots at +10/+20/+35 and taps only what a frame actually shows.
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
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -2
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
shot spd-01-title.png
tap enter 540 2064 10
shot spd-02-hero-10s.png
sleep 10
shot spd-03-hero-20s.png
sleep 15
shot spd-04-hero-35s.png
echo "SPD-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
tadb logcat -d 2>/dev/null | grep -iE "FATAL|AndroidRuntime.*Exception" | tail -10 >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan spd4-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/spd-0*.png . 2>/dev/null
git add -A; git commit -qm spd4 >/dev/null 2>&1; git push -f origin spd4-out > "$OUT/push.txt" 2>&1
echo "SPD4-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
