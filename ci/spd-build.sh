#!/bin/bash
# Shattered Pixel Dungeon v4.0.3 + the nine Arabic properties, already built and pushed as spd-debug.apk
# on branch spd-out. This run installs that exact APK and walks five screens. The package name is
# com.shatteredpixel.shatteredpixeldungeon.indev (the debug/INDEV variant) — the previous run used the
# release package name, so nothing launched and all three frames were the launcher.
set +e
PKG=com.shatteredpixel.shatteredpixeldungeon.indev
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
shot(){ echo "SPD-FOCUS $1 $($ADB shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
        $ADB exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "SPD-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
tap(){ echo "SPD-TAP $1 $2 $3" >&3; $ADB shell input tap "$2" "$3" >/dev/null 2>&1; sleep "$4"; }

cd $GITHUB_WORKSPACE
git fetch -q origin spd-out
git checkout -q origin/spd-out -- spd-debug.apk
APK="$GITHUB_WORKSPACE/spd-debug.apk"
echo "SPD-APK bytes=$(stat -c%s "$APK") sha=$(sha256sum "$APK"|cut -c1-16)" >&3

$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" >&3 2>&1 | tail -2
$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB logcat -c >/dev/null 2>&1
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 40
shot spd-01-menu.png
tap enter1 540 1780 10
shot spd-02-hero-select.png
tap enter2 540 1900 10
shot spd-03-after-second.png
tap hero-warrior 300 900 8
shot spd-04-hero-picked.png
echo "SPD-CRASH $($ADB logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
$ADB logcat -d 2>/dev/null | grep -iE "FATAL|AndroidRuntime.*Exception" | tail -15 >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan spd2-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/spd-0*.png . 2>/dev/null
git add -A; git commit -qm spd2 >/dev/null 2>&1; git push -f origin spd2-out > "$OUT/push.txt" 2>&1
echo "SPD2-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
