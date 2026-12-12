#!/bin/bash
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 25 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
md5of(){ md5sum "$OUT/$1" 2>/dev/null | cut -d' ' -f1; }
APK="$GITHUB_WORKSPACE/LampBook-2.9.2-release.apk"
echo "LB-APK sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb wait-for-device >/dev/null 2>&1
for i in $(seq 1 48); do B=$(tadb shell getprop sys.boot_completed 2>/dev/null|tr -d '\r'); [ "$B" = "1" ] && break; sleep 5; done
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 22
shot lb23-00-base.png
BASE=$(md5of lb23-00-base.png)
echo "LB-BASE $BASE" >&3
found=0
for x in 960 990 1020 1005; do
  for y in 85 105 125 145; do
    tadb shell input tap $x $y >/dev/null 2>&1; sleep 3
    shot lb23-try.png
    if [ "$(md5of lb23-try.png)" != "$BASE" ]; then
      echo "LB-TROPHY-HIT $x,$y" >&3; cp "$OUT/lb23-try.png" "$OUT/lb23-01-achievements.png"; found=1; break 2
    fi
  done
done
echo "LB-TROPHY found=$found" >&3
if [ "$found" = "1" ]; then tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3; fi
for x in 108 190 270 350 430 510 590 670 750 830 906; do
  tadb shell input tap $x 322 >/dev/null 2>&1; sleep 4
  shot lb23-02-tab-$x.png
done
echo "LB-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb23-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb23-*.png . 2>/dev/null
git add -A; git commit -qm lb23 >/dev/null 2>&1; git push -f origin lb23-out > "$OUT/push.txt" 2>&1
echo "LB23-PUSH $?" >&3; tail -2 "$OUT/push.txt" >&3
