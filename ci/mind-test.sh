#!/bin/bash
# Mindustry Arabic 0.4.9 (the other agent's build, installed as-is): does the language list offer
# Arabic, and does the game run with Arabic text in-game? Every step is photographed.
set +e
PKG=io.anuke.mindustry
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
shot(){ $ADB exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "MT-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
tap(){ echo "MT-TAP $1 $2 $3" >&3; $ADB shell input tap "$2" "$3" >/dev/null 2>&1; sleep "$4"; }

APK="$GITHUB_WORKSPACE/mindustry-ar-0.4.9.apk"
echo "MT-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" >&3 2>&1 | tail -2
echo "MT-INSTALL $?" >&3
$ADB shell pm clear $PKG >/dev/null 2>&1
$ADB logcat -c >/dev/null 2>&1
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 50
shot mt-01-menu.png
tap settings 670 1346 8
shot mt-02-settings.png
tap language 589 1264 8
shot mt-03-langlist.png
tap ar-row 539 126 6
shot mt-04-after-ar.png
$ADB shell am force-stop $PKG >/dev/null 2>&1; sleep 2
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 50
shot mt-05-menu-ar.png
tap campaign 414 819 25
shot mt-06-campaign.png
tap ok 539 2325 12
shot mt-07-after-ok.png
tap planet 743 1059 12
shot mt-08-planet.png
tap sector 540 1150 10
shot mt-09-sector.png
tap launch 900 1900 12
shot mt-10-launch.png
sleep 70
shot mt-11-ingame.png
tap hud-core 120 2200 8
shot mt-12-hud.png
echo "MT-FOCUS $($ADB shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
echo "MT-CRASH $($ADB logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
$ADB logcat -d 2>/dev/null | grep -iE "FATAL|AndroidRuntime|mindustry.*(Exception|Error)" | tail -25 >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan md49-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/mt-*.png . 2>/dev/null
git add -A; git commit -qm md49 >/dev/null 2>&1; git push -f origin md49-out > "$OUT/push.txt" 2>&1
echo "MT-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
