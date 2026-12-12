#!/bin/bash
# Mindustry with our bundle: switch the game itself to Arabic (select "ar" -> confirm -> restart), then
# photograph the Arabic UI: main menu, settings, and the campaign screen. Same APK every time.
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
tadb shell input tap 670 1346 >/dev/null 2>&1; sleep 8
tadb shell input tap 589 1264 >/dev/null 2>&1; sleep 8
tadb shell input tap 539 150  >/dev/null 2>&1; sleep 6
shot mn2-00-picked.png
tadb shell input tap 540 1900 >/dev/null 2>&1; sleep 5
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 3
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 30
shot mn2-01-menu-ar.png
tadb shell input tap 670 1346 >/dev/null 2>&1; sleep 8
shot mn2-02-settings-ar.png
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 5
tadb shell input tap 410 803 >/dev/null 2>&1; sleep 18
shot mn2-03-campaign.png
echo "MN-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan mn2-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/mn2-*.png . 2>/dev/null
git add -A; git commit -qm mn2 >/dev/null 2>&1; git push -f origin mn2-out > "$OUT/push-mn2.log" 2>&1
echo "MN2-PUSH $?" >&3; tail -2 "$OUT/push-mn2.log" >&3
