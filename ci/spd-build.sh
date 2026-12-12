#!/bin/bash
# Shattered Pixel Dungeon v4.0.3 + the nine Arabic properties.
# Finding from the last run: this build opens on the first-launch intro title screen, which has ONE button
# ("Enter the Dungeon") and no Settings. The full title screen (Play, Rankings, Journal, News, Settings,
# About) only appears once the intro has been dismissed, and that flag is persisted by the first tap on
# Play. So: tap Play, then force-stop and relaunch, and the title screen should come back with Settings on it.
set +e
PKG=com.shatteredpixel.shatteredpixeldungeon.indev
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
shot(){ echo "SPD-FOCUS $1 $(tadb shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
        tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "SPD-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
tap(){ echo "SPD-TAP $1 $2 $3" >&3; tadb shell input tap "$2" "$3" >/dev/null 2>&1; sleep "$4"; }
launch(){ tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; }

cd $GITHUB_WORKSPACE
git fetch -q origin spd-out
git checkout -q origin/spd-out -- spd-debug.apk
APK="$GITHUB_WORKSPACE/spd-debug.apk"
echo "SPD-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
launch; sleep 45
shot spd-01-intro.png
tap play 540 2058 20
shot spd-02-heroselect.png
# intro flag is now written; bring the app back up and the full title screen should show
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 3
launch; sleep 30
shot spd-03-title-full.png
sleep 8
shot spd-04-title-full-b.png
tadb shell input swipe 540 1900 540 1200 400 >/dev/null 2>&1; sleep 4
shot spd-05-title-swiped.png
echo "SPD-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan spd5-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/spd-0*.png . 2>/dev/null
git add -A; git commit -qm spd5 >/dev/null 2>&1; git push -f origin spd5-out > "$OUT/push.txt" 2>&1
echo "SPD5-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
