#!/bin/bash
# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# A/B of the boot change on ONE runner: same emulator, alternating builds, so the runner's speed
# cancels out. Each measurement installs fresh, launches, and waits for the app's own tabs.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/lb-ab.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }

tadb wait-for-device
for i in $(seq 1 40); do
  [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break
  sleep 5
done
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1

run_one(){
  local apk="$1" tag="$2"
  tadb uninstall $PKG >/dev/null 2>&1
  tadb install -r "$apk" > "$OUT/install-$tag.txt" 2>&1
  say "INSTALL $tag $(tail -c 60 "$OUT/install-$tag.txt" | tr '\n' ' ')"
  tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
  tadb logcat -c >/dev/null 2>&1
  local c0=$(date +%s%3N) ready=0
  tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  for i in $(seq 1 90); do
    if texts | grep -q "الجوار"; then ready=1; break; fi
    sleep 1
  done
  local ms=$(( $(date +%s%3N) - c0 ))
  say "AB $tag cold_ms=$ms ready=$ready"
  say "AB $tag bootbreak $(tadb logcat -d 2>/dev/null | grep -o 'LBCON BOOTBREAK[^\"]*' | head -1)"
  say "AB $tag restbuild $(tadb logcat -d 2>/dev/null | grep -o 'LBCON RESTBUILD[^\"]*' | head -1)"
  tadb exec-out screencap -p > "$OUT/ab-$tag.png" 2>/dev/null
  say "AB $tag shot=$(stat -c%s "$OUT/ab-$tag.png" 2>/dev/null || echo 0)"
  sleep 4
}

A="$GITHUB_WORKSPACE/LampBook-nosplit.apk"
B="$GITHUB_WORKSPACE/LampBook-split.apk"
say "A bytes=$(stat -c%s "$A") stamp=$(unzip -p "$A" assets/build.js)"
say "B bytes=$(stat -c%s "$B") stamp=$(unzip -p "$B" assets/build.js)"
run_one "$A" nosplit-1
run_one "$B" split-1
run_one "$A" nosplit-2
run_one "$B" split-2

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb-ab >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/ab-*.png . 2>/dev/null
cp "$LOG" . 2>/dev/null
git add -A; git commit -qm "lampbook boot A/B" >/dev/null 2>&1
git push -f origin lb-ab > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 200 "$OUT/push.log")"
