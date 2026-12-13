#!/bin/bash
# LampBook: prove the per-body map source line renders, and the zoom-limit note.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 40 "$ADB" "$@"; }
cd $GITHUB_WORKSPACE
APK="$GITHUB_WORKSPACE/LampBook-perf.apk"
echo "SH APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 10
tadb shell input tap 540 1461 >/dev/null 2>&1
sleep 28
tadb exec-out screencap -p > "$OUT/sh-01-home.png" 2>/dev/null
echo "SH 01 $(stat -c%s "$OUT/sh-01-home.png" 2>/dev/null||echo 0)" >&3
# body chips row: tap Earth
tadb shell input tap 585 1575 >/dev/null 2>&1
sleep 6
tadb exec-out screencap -p > "$OUT/sh-02-earth-card.png" 2>/dev/null
echo "SH 02 $(stat -c%s "$OUT/sh-02-earth-card.png" 2>/dev/null||echo 0)" >&3
# scroll the info panel to the map source line
tadb shell input swipe 540 1900 540 1200 300 >/dev/null 2>&1
sleep 3
tadb exec-out screencap -p > "$OUT/sh-03-map-source.png" 2>/dev/null
echo "SH 03 $(stat -c%s "$OUT/sh-03-map-source.png" 2>/dev/null||echo 0)" >&3
# a moon with a small map: tap Ganymede via the moons chip row if present, else Europa
tadb shell input tap 300 1575 >/dev/null 2>&1
sleep 5
tadb exec-out screencap -p > "$OUT/sh-04-second-body.png" 2>/dev/null
echo "SH 04 $(stat -c%s "$OUT/sh-04-second-body.png" 2>/dev/null||echo 0)" >&3
tadb logcat -d > "$OUT/sh-logcat.txt" 2>/dev/null
grep -a "LBCON PHASE\|LBCON FPS" "$OUT/sh-logcat.txt" | sed 's/.*LBCON *: //' | tail -20 > "$OUT/sh-probe.txt"
echo "SH CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan sh-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/sh-* . 2>/dev/null
git add -A; git commit -qm "lampbook ui shots" >/dev/null 2>&1
git push -f origin sh-out > "$OUT/push.log" 2>&1
echo "SH PUSH $?" >&3
