#!/usr/bin/env bash
set -uo pipefail
OUT="${OUT:-/tmp/lbboot}"; mkdir -p "$OUT"
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
say(){ echo "$*" | tee -a "$OUT/lb-boot.log"; }
shot(){ $ADB exec-out screencap -p > "$OUT/$1"; say "SHOT $1 bytes=$(stat -c%s "$OUT/$1")"; }

say "APK bytes=$(stat -c%s LampBook-2.9.9-boot.apk) sha256=$(sha256sum LampBook-2.9.9-boot.apk | cut -c1-64)"
$ADB install -r -t LampBook-2.9.9-boot.apk 2>&1 | tail -2 | tee -a "$OUT/lb-boot.log"
$ADB shell am force-stop $PKG; sleep 2
$ADB logcat -c 2>/dev/null || true
$ADB shell am start -n $PKG/.Main >/dev/null 2>&1
sleep 4;  shot boot-04s.png
sleep 6;  shot boot-10s.png
sleep 10; shot boot-20s.png
sleep 10; shot boot-30s.png

# ساعة الإقلاع: كل النقاط على elapsedRealtime
$ADB logcat -d -v time > "$OUT/lb-all.log" 2>/dev/null
grep -E "LBTIME" "$OUT/lb-all.log" > "$OUT/lb-time.log" 2>/dev/null
say "ALLLOG $(wc -l < "$OUT/lb-all.log") TIMELOG $(wc -l < "$OUT/lb-time.log")"
say "LBTIME LINES $(wc -l < "$OUT/lb-time.log")"
grep -o "LBTIME.*" "$OUT/lb-time.log" | head -12 | tee -a "$OUT/lb-boot.log"
# نوع الـGPU: swiftshader معناها الأرقام دي مش دليل على موبايل حقيقي
say "EGL $( $ADB shell getprop ro.hardware.egl 2>/dev/null | tr -d "\r" )"
say "QEMU $( $ADB shell getprop ro.kernel.qemu 2>/dev/null | tr -d "\r" )"
say "GLES $( $ADB shell dumpsys SurfaceFlinger 2>/dev/null | grep -iE "GLES" | head -1 | tr -d "\r" )"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan boot-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/boot-*.png . 2>/dev/null
cp "$OUT/lb-boot.log" lb-boot.log.txt 2>/dev/null
cp "$OUT/lb-time.log" lb-time.log.txt 2>/dev/null
git add -A; git commit -qm "boot timing" >/dev/null 2>&1
git push -f origin boot-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 120 "$OUT/push.log")"
