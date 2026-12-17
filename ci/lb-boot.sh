#!/bin/bash
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/lb-boot.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null; say "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }
APK="$GITHUB_WORKSPACE/LampBook-2.9.9-boot.apk"
say "APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK" | cut -d' ' -f1) stamp=$(unzip -p "$APK" assets/build.js)"
tadb wait-for-device
for i in $(seq 1 40); do [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 5; done
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" > "$OUT/install.txt" 2>&1
say "INSTALL $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 120)"
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb logcat -c >/dev/null 2>&1
C0=$(date +%s%3N); READY=0
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
for i in $(seq 1 60); do if texts | grep -q "الجوار"; then READY=1; break; fi; sleep 2; done
say "COLD_START_MS=$(( $(date +%s%3N) - C0 )) ready=$READY"
sleep 6
shot "$OUT/lb-frame.png"
tadb shell input tap 360 671 </dev/null; sleep 4
shot "$OUT/lb-frame-sun.png"
tadb logcat -d -v time > "$OUT/logcat.txt" 2>/dev/null
say "BOOTBREAK $(grep -o 'LBCON BOOTBREAK[^"]*' "$OUT/logcat.txt" | head -1)"
say "DBG $(grep -o 'LBCON DBG.*' "$OUT/logcat.txt" | head -1 | cut -c1-400)"
say "TEXTS $(texts)"
say "FATAL $(grep -c 'FATAL EXCEPTION' "$OUT/logcat.txt")"
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb-boot >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb-frame*.png . 2>/dev/null; cp "$LOG" . 2>/dev/null
git add -A; git commit -qm "lampbook frame" >/dev/null 2>&1
git push -f origin lb-boot > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 160 "$OUT/push.log")"
