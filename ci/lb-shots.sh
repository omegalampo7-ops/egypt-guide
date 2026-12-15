#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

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
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 12
sleep 42
tadb exec-out screencap -p > "$OUT/sh-01-home.png" 2>/dev/null
tadb shell input swipe 200 1401 900 1401 300 >/dev/null 2>&1   # chips row back to its start
sleep 2
tadb shell input tap 428 1401 >/dev/null 2>&1
sleep 6
echo "SH 01 $(stat -c%s "$OUT/sh-01-home.png" 2>/dev/null||echo 0)" >&3
# body chips row: tap Mars (second body)
tadb shell input tap 255 1401 >/dev/null 2>&1
sleep 6
tadb exec-out screencap -p > "$OUT/sh-02-earth-card.png" 2>/dev/null
echo "SH 02 $(stat -c%s "$OUT/sh-02-earth-card.png" 2>/dev/null||echo 0)" >&3
# scroll the info panel to the map source line
tadb shell input swipe 540 1900 540 1200 300 >/dev/null 2>&1
sleep 3
tadb exec-out screencap -p > "$OUT/sh-03-map-source.png" 2>/dev/null
echo "SH 03 $(stat -c%s "$OUT/sh-03-map-source.png" 2>/dev/null||echo 0)" >&3
# third body: Venus
tadb shell input tap 602 1401 >/dev/null 2>&1
sleep 5
tadb exec-out screencap -p > "$OUT/sh-04-second-body.png" 2>/dev/null
echo "SH 04 $(stat -c%s "$OUT/sh-04-second-body.png" 2>/dev/null||echo 0)" >&3
# كل الكواكب: إبعاد الكاميرا لأقصى مدى — اختبار بالعين إن التطبيق ما قفلش
tadb shell input tap 540 1965 >/dev/null 2>&1
sleep 6
tadb exec-out screencap -p > "$OUT/sh-06-fitall.png" 2>/dev/null
echo "SH 06 $(stat -c%s "$OUT/sh-06-fitall.png" 2>/dev/null||echo 0)" >&3
FOCUS2=$(tadb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)
echo "SH AFTER-FITALL focus=$FOCUS2" >&3
# الإنجازات وخانة التطبيقات والتكبير — نفس أزرار المستخدم
for m in ach apps zoom; do
  tadb shell am force-stop $PKG >/dev/null 2>&1
  sleep 2
  tadb shell am start -n $PKG/.Main --es lb_mode $m >&3 2>&1 | tail -1
  sleep 50
  tadb exec-out screencap -p > "$OUT/sh-07-$m.png" 2>/dev/null
  echo "SH $m $(stat -c%s "$OUT/sh-07-$m.png" 2>/dev/null||echo 0)" >&3
done
# صفحة المقارنة: الأرض والقمر والمريخ من نفس البناء، كل واحد بخرينطته الحقيقية
for try in 1 2 3; do
  tadb shell am force-stop $PKG >/dev/null 2>&1
  sleep 2
  tadb shell am start -n $PKG/.Main --es lb_mode cmp >&3 2>&1 | tail -1
  sleep 16
  FOCUS=$(tadb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)
  echo "SH CMP try=$try focus=$FOCUS" >&3
  case "$FOCUS" in *lampbook*) break;; esac
done
tadb exec-out screencap -p > "$OUT/sh-05-compare.png" 2>/dev/null
echo "SH 05 $(stat -c%s "$OUT/sh-05-compare.png" 2>/dev/null||echo 0)" >&3
tadb logcat -d > "$OUT/sh-logcat.txt" 2>/dev/null
grep -a "LBCON DBG" "$OUT/sh-logcat.txt" | sed 's/.*LBCON *: //' > "$OUT/sh-dbg.txt"
grep -a "LBCON DBG2" "$OUT/sh-logcat.txt" | sed 's/.*LBCON *: //' >> "$OUT/sh-dbg.txt"
grep -a "LBCON MEAS" "$OUT/sh-logcat.txt" | sed 's/.*LBCON *: //' >> "$OUT/sh-dbg.txt"
grep -a "LBCON CMP\|LBCON TEXPX\|LBCON GLERR\|LBCON BOOT\|LBCON BASIC\|CMP CANVAS\|CMP TEXFAIL" "$OUT/sh-logcat.txt" | sed 's/.*LBCON *: //' >> "$OUT/sh-dbg.txt"
grep -a "LBCON CAM" "$OUT/sh-logcat.txt" | sed 's/.*LBCON *: //' | tail -2 > "$OUT/sh-cam.txt"
grep -a "LBCON PHASE\|LBCON FPS" "$OUT/sh-logcat.txt" | sed 's/.*LBCON *: //' | tail -20 > "$OUT/sh-probe.txt"
echo "SH CRASH $(tadb logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan sh-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/sh-* . 2>/dev/null
git add -A; git commit -qm "lampbook ui shots" >/dev/null 2>&1
git push -f origin sh-out > "$OUT/push.log" 2>&1
echo "SH PUSH $?" >&3
