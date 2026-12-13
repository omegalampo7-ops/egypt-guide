#!/bin/bash
# Same APK, two phases: ENGLISH first (control), then ARABIC. Both walk menu -> الحملة/Campaign,
# photograph every step, and keep the full logcat for each phase.
set +e
PKG=io.anuke.mindustry
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 60 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "MN-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
focus(){ echo "MN-FOCUS $1 $($ADB shell dumpsys activity activities 2>/dev/null | grep -m2 -E 'mResumedActivity|mFocusedApp' | tr -d '\r' | tr '\n' ' ')" >&3; }

cd $GITHUB_WORKSPACE
git fetch -q origin md56-tmp
git checkout -q origin/md56-tmp -- mindustry-ar-0.5.0.apk
APK="$GITHUB_WORKSPACE/mindustry-ar-0.5.0.apk"
echo "MN-APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1

phase(){ # $1 = tag
  tag=$1
  focus "$tag-menu"; shot "mn4-$tag-01-menu.png"
  tadb shell input tap 409 823 >/dev/null 2>&1      # الحملة / Campaign
  sleep 10; focus "$tag-10s"; shot "mn4-$tag-02-camp-10s.png"
  sleep 10; shot "mn4-$tag-03-camp-20s.png"
  sleep 20; shot "mn4-$tag-04-camp-40s.png"
  focus "$tag-40s"
  echo "MN-MEM-$tag $($ADB shell dumpsys meminfo $PKG 2>/dev/null | grep -m1 TOTAL | tr -d '\r')" >&3
  echo "MN-CRASH-$tag $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
  echo "MN-ANR-$tag $(tadb logcat -d 2>/dev/null | grep -c 'ANR in io.anuke.mindustry')" >&3
  tadb logcat -d > "$OUT/mn4-$tag-logcat.txt" 2>/dev/null
  tadb logcat -d -b crash > "$OUT/mn4-$tag-crash.txt" 2>/dev/null
  echo "MN-LOGCAT-$tag bytes=$(stat -c%s "$OUT/mn4-$tag-logcat.txt")" >&3
}

# ---- phase 1: ENGLISH control (fresh install keeps the default language) ----
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 30
phase en

# ---- phase 2: ARABIC, switched inside the game ----
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 3
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 30
tadb shell input tap 670 1346 >/dev/null 2>&1; sleep 8   # الإعدادات / Settings
tadb shell input tap 589 1264 >/dev/null 2>&1; sleep 8   # Language row
tadb shell input tap 539 150  >/dev/null 2>&1; sleep 6   # العربية
shot mn4-ar-00-picked.png
tadb shell input tap 540 1900 >/dev/null 2>&1; sleep 5   # confirm
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 3
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 30
phase ar

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan mn4-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/mn4-* . 2>/dev/null
git add -A; git commit -qm mn4 >/dev/null 2>&1; git push -f origin mn4-out > "$OUT/push-mn4.log" 2>&1
echo "MN4-PUSH $?" >&3; tail -2 "$OUT/push-mn4.log" >&3
