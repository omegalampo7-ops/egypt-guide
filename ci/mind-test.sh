#!/bin/bash
# Mindustry Arabic 0.5.0 (the localization agent's build, installed exactly as shipped):
# (1) the language list offers the Arabic entry, (2) the campaign screen's icons are real glyphs and not
# missing-glyph boxes, (3) the game actually reaches the map/HUD with Arabic text.
# Mindustry is a libGDX canvas, so uiautomator sees nothing: every tap is measured from a frame
# (screenshot 719 wide = device 1080, factor 1.5) and key events are tried as well.
set +e
PKG=io.anuke.mindustry
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
shot(){ echo "MT-FOCUS $1 $($ADB shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
        $ADB exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "MT-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
tap(){ echo "MT-TAP $1 $2 $3" >&3; $ADB shell input tap "$2" "$3" >/dev/null 2>&1; sleep "$4"; }
key(){ echo "MT-KEY $1 $2" >&3; $ADB shell input keyevent "$2" >/dev/null 2>&1; sleep "$3"; }

APK="$GITHUB_WORKSPACE/mindustry-ar-0.5.0.apk"
echo "MT-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" >&3 2>&1 | tail -2
$ADB shell pm clear $PKG >/dev/null 2>&1
$ADB logcat -c >/dev/null 2>&1
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 55
shot mt2-01-menu.png
tap settings 670 1346 8
shot mt2-02-settings.png
tap language 589 1264 8
shot mt2-03-langlist.png
tap ar-row 539 126 6
shot mt2-04-after-ar.png
$ADB shell am force-stop $PKG >/dev/null 2>&1; sleep 2
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 55
shot mt2-05-menu-ar.png
tap campaign 414 819 25
shot mt2-06-campaign.png
# the campaign chooser: nothing is selected until a planet card is tapped (the checkmark stays inert),
# so select the card first and only then press «حسنا».
tap planet-card 743 1059 6
shot mt2-07-planet-picked.png
# «حسنًا» — the sector map opens here (proved by mt2-08 in the previous run)
tap ok 539 2323 12
shot mt2-08-sector-map.png
# «إطلاق» measured from that frame: image y 1470 of 1598 -> device y 2207, x 150..930 -> centre 540
tap launch 540 2207 20
shot mt2-09-after-launch.png
sleep 45
shot mt2-10-loading.png
sleep 80
shot mt2-14-ingame.png
tap hud 120 2200 8
shot mt2-15-hud.png
echo "MT-CRASH $($ADB logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
$ADB logcat -d 2>/dev/null | grep -iE "FATAL|AndroidRuntime.*Exception" | tail -15 >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan md50-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/mt2-*.png . 2>/dev/null
git add -A; git commit -qm md50 >/dev/null 2>&1; git push -f origin md50-out > "$OUT/push.txt" 2>&1
echo "MT2-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
