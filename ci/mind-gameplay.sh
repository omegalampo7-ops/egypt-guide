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
focus menu; shot mn3-01-menu-ar.png
# الحملة (Campaign): image (272,548) on the 719-wide frame, x1.502 to device.
tadb shell input tap 409 823 >/dev/null 2>&1
sleep 10; focus camp10; shot mn3-02-camp-10s.png
sleep 10; shot mn3-03-camp-20s.png
sleep 15; shot mn3-04-camp-35s.png
focus camp35
echo "MN-MEM $($ADB shell dumpsys meminfo $PKG 2>/dev/null | grep -m1 TOTAL | tr -d '\r')" >&3
# planet centre, then the sector panel's action button, then let the map load
tadb shell input tap 540 1200 >/dev/null 2>&1; sleep 7; shot mn3-05-sector.png
tadb shell input tap 900 2150 >/dev/null 2>&1; sleep 10; shot mn3-06-launchtap.png
sleep 25; shot mn3-07-game-35s.png
sleep 20; shot mn3-08-game-55s.png
focus end
echo "MN-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
echo "MN-KILL $(tadb logcat -d 2>/dev/null|grep -icE 'lowmemorykiller|am_kill|Killing .*mindustry|ANR in io.anuke')" >&3
echo "MN-ACT $(tadb logcat -d 2>/dev/null|grep -iE 'mindustry'|tail -12|tr '\n' ';')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan mn3-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/mn3-*.png . 2>/dev/null
git add -A; git commit -qm mn3 >/dev/null 2>&1; git push -f origin mn3-out > "$OUT/push-mn3.log" 2>&1
echo "MN3-PUSH $?" >&3; tail -2 "$OUT/push-mn3.log" >&3
