#!/bin/bash
# Shattered Pixel Dungeon v4.0.3 + the nine Arabic properties files, built exactly as the distribution
# agent described: no code changes, debug signing, ./gradlew android:assembleDebug on JDK 17.
set +e
PKG=com.shatteredpixel.shatteredpixeldungeon
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
shot(){ echo "SPD-FOCUS $1 $($ADB shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
        $ADB exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "SPD-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
tap(){ echo "SPD-TAP $1 $2 $3" >&3; $ADB shell input tap "$2" "$3" >/dev/null 2>&1; sleep "$4"; }

echo "SPD-JAVA $(java -version 2>&1 | head -1)" >&3
rm -rf /tmp/spd
git clone --depth 1 --branch v4.0.3 https://github.com/00-Evan/shattered-pixel-dungeon /tmp/spd > /tmp/spd-clone.log 2>&1
echo "SPD-CLONE $? head=$(git -C /tmp/spd rev-parse --short HEAD 2>/dev/null)" >&3
cd /tmp/spd || exit 1
for g in actors items journal levels misc plants scenes ui windows; do
  mkdir -p "core/src/main/assets/messages/$g"
  cp "$GITHUB_WORKSPACE/spd/${g}_ar.properties" "core/src/main/assets/messages/$g/${g}_ar.properties"
done
echo "SPD-FILES $(ls core/src/main/assets/messages/*/*_ar.properties | wc -l) placed" >&3
git status --short | head -12 >&3
chmod +x ./gradlew
./gradlew android:assembleDebug --no-daemon > /tmp/spd-build.log 2>&1
echo "SPD-BUILD exit=$?" >&3
grep -E "BUILD (SUCCESSFUL|FAILED)|error:" /tmp/spd-build.log | tail -6 >&3
APK=$(find /tmp/spd/android/build/outputs/apk -name "*.apk" | head -1)
echo "SPD-APK $APK bytes=$(stat -c%s "$APK" 2>/dev/null||echo 0) sha=$(sha256sum "$APK" 2>/dev/null|cut -c1-16)" >&3
[ -f "$APK" ] || { echo "SPD-NO-APK" >&3; exit 1; }

rm -rf /tmp/spdx && mkdir -p /tmp/spdx && unzip -o -q "$APK" -d /tmp/spdx
for pat in "com/google/android/gms" "admob" "firebase" "crashlytics" "facebook" "appsflyer" "analytics"; do
  n=$(cat /tmp/spdx/classes*.dex 2>/dev/null | grep -c "$pat")
  echo "SPD-DEX $pat $n" >&3
done
BT=$(ls -d "$ANDROID_HOME"/build-tools/* 2>/dev/null | sort -V | tail -1)
"$BT/aapt2" dump badging "$APK" 2>/dev/null | grep -E "^package|uses-permission|sdkVersion|application-label:" | head -20 >&3

$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" >&3 2>&1 | tail -2
$ADB logcat -c >/dev/null 2>&1
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 35
shot spd-01-menu.png
tap menu-first 540 1900 8
shot spd-02-after-first.png
tap menu-second 540 2050 8
shot spd-03-after-second.png
echo "SPD-CRASH $($ADB logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
$ADB logcat -d 2>/dev/null | grep -iE "FATAL|AndroidRuntime.*Exception" | tail -15 >&3

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
cp "$APK" /tmp/spd-debug.apk
git checkout --orphan spd-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp /tmp/spd-debug.apk spd-debug.apk 2>/dev/null
cp "$OUT"/spd-0*.png . 2>/dev/null
cp /tmp/spd-build.log spd-build.log 2>/dev/null
git add -A; git commit -qm spd-out >/dev/null 2>&1; git push -f origin spd-out > "$OUT/push.txt" 2>&1
echo "SPD-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
