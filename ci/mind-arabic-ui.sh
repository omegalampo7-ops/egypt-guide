#!/bin/bash
# Mindustry with our bundle, switched to Arabic INSIDE the game, so the Arabic on screen is ours.
# Purpose: compare an on-screen sentence word by word against the bundle file it came from (bidi check).
set +e
PKG=io.anuke.mindustry
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "MN-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }

cd $GITHUB_WORKSPACE
git fetch -q origin md56-tmp
git checkout -q origin/md56-tmp -- mindustry-ar-0.5.0.apk
APK="$GITHUB_WORKSPACE/mindustry-ar-0.5.0.apk"
echo "MN-APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 30
shot mn-00-menu-en.png
tadb shell input tap 670 1346 >/dev/null 2>&1; sleep 10
tadb shell input tap 589 1264 >/dev/null 2>&1; sleep 10
shot mn-01-langlist.png
tadb shell input tap 540 129 >/dev/null 2>&1; sleep 14
shot mn-02-settings-ar.png
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 8
shot mn-03-menu-ar.png
echo "MN-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan mn-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/mn-0*.png . 2>/dev/null
git add -A; git commit -qm mn >/dev/null 2>&1; git push -f origin mn-out > "$OUT/push-mn.log" 2>&1
echo "MN-PUSH $?" >&3; tail -2 "$OUT/push-mn.log" >&3
