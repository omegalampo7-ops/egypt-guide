#!/bin/bash
# Mindustry with our Arabic bundle, actually PLAYING: menu -> campaign -> sector -> launched map.
# Every step photographs, so a wrong tap still leaves the frame that shows where it went.
set +e
PKG=io.anuke.mindustry
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "MN-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
focus(){ echo "MN-FOCUS $1 $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3; }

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
# Settings -> Language -> العربية -> confirm, so the UI is Arabic without touching the APK.
tadb shell input tap 670 1346 >/dev/null 2>&1; sleep 8
tadb shell input tap 589 1264 >/dev/null 2>&1; sleep 8
tadb shell input tap 539 150  >/dev/null 2>&1; sleep 6
shot mn3-00-picked.png
tadb shell input tap 540 1900 >/dev/null 2>&1; sleep 5
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 3
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 30
focus menu; shot mn6-01-menu-ar.png
tadb shell input tap 409 823 >/dev/null 2>&1     # الحملة
sleep 12; shot mn6-02-planets.png
tadb shell input tap 314 1097 >/dev/null 2>&1    # سيربيول
sleep 15; shot mn6-03-planetview.png
tadb shell input tap 540 1150 >/dev/null 2>&1    # select the starting sector -> panel
sleep 8; shot mn6-04-sectorpanel.png
tadb shell input tap 539 2226 >/dev/null 2>&1    # إطلاق (Launch) — measured on the 1080-wide frame
sleep 15; shot mn6-05-launching.png
sleep 20; shot mn6-06-game-20s.png
sleep 20; shot mn6-07-game-40s.png
sleep 20; shot mn6-08-game-60s.png
sleep 20; shot mn6-09-game-80s.png
focus end
echo "MN-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
echo "MN-MEM $($ADB shell dumpsys meminfo $PKG 2>/dev/null | grep -m1 TOTAL | tr -d '\r')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan mn6-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/mn6-*.png . 2>/dev/null
git add -A; git commit -qm mn6 >/dev/null 2>&1; git push -f origin mn6-out > "$OUT/push-mn6.log" 2>&1
echo "MN6-PUSH $?" >&3; tail -2 "$OUT/push-mn6.log" >&3
