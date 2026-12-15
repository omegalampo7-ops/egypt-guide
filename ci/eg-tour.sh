#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Egypt guide app tour: installs the PUBLISHED release APK, walks the screens with uiautomator,
# and captures a screenshot per screen. Every step also dumps the visible text so a wrong tap is
# visible in the log instead of being guessed at.
#
# Hard rule learned the expensive way: a screenshot that shows the Android launcher is a FAILED
# test, not a passed one. So this script proves which activity is on screen before it shoots, and
# fails the run when the app is not the thing in front of the camera.
set +e
PKG=com.egyptguide.app
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/eg-tour.log"
# fd 3 is the step log the workflow shows; everything else goes to the file we publish.
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 3; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  echo "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }
fgact(){ tadb shell dumpsys activity activities 2>/dev/null | grep -m1 -E 'mResumedActivity|topResumedActivity' | sed 's/^ *//'; }
# tap the first node whose text contains $1
tap_text(){
  dumpui > /tmp/ui.xml
  local xy
  xy=$(python3 - "$1" <<'PY'
import re,sys
needle=sys.argv[1]
try: xml=open('/tmp/ui.xml',encoding='utf-8',errors='ignore').read()
except Exception: print(''); raise SystemExit
for m in re.finditer(r'<node[^>]*>', xml):
    tag=m.group(0)
    t=re.search(r'text="([^"]*)"', tag)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if not t or not b: continue
    if needle in t.group(1):
        x1,y1,x2,y2=map(int,b.groups())
        print(f'{(x1+x2)//2} {(y1+y2)//2}'); raise SystemExit
print('')
PY
)
  if [ -n "$xy" ]; then tadb shell input tap $xy; say "TAP '$1' at $xy"; return 0; fi
  say "TAP '$1' NOT FOUND"; return 1
}

say "TOUR start $(date -u +%H:%M:%S)"
tadb start-server >/dev/null 2>&1
say "DEVICES: $(tadb devices | tr '\n' ' ')"
say "BOOT completed=$(tadb shell getprop sys.boot_completed | tr -d '\r') sdk=$(tadb shell getprop ro.build.version.sdk | tr -d '\r')"

APK=/tmp/eg-release.apk
curl -sL -o "$APK" "https://github.com/omegalampo7-ops/egypt-guide/releases/download/store-apk/egypt-guide-release.apk"
say "APK bytes=$(stat -c%s "$APK" 2>/dev/null||echo 0) sha256=$(sha256sum "$APK" 2>/dev/null | cut -c1-16)"
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" > "$OUT/install.txt" 2>&1
say "INSTALL: $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 300)"
say "PKG listed: $(tadb shell pm list packages 2>/dev/null | grep -c "$PKG")"
tadb logcat -c >/dev/null 2>&1
tadb shell am start -W -n $PKG/com.egyptguide.MainActivity > "$OUT/amstart.txt" 2>&1
say "AMSTART: $(tr '\n' ' ' < "$OUT/amstart.txt" | tail -c 300)"
sleep 12

FG=$(fgact); say "FG: $FG"
case "$FG" in
  *"$PKG"*) say "FOREGROUND ok - the app is on screen" ;;
  *) say "FOREGROUND FAIL - the app is NOT on screen, so every shot below is worthless"
     tadb logcat -d 2>/dev/null | grep -iE "egyptguide|AndroidRuntime|FATAL" | tail -40 > "$OUT/crash.txt"
     say "CRASH: $(tail -c 600 "$OUT/crash.txt" | tr '\n' ' ')"
     shot "$OUT/e-00-not-the-app.png"
     cd $GITHUB_WORKSPACE
     git config user.name "ci"; git config user.email "ci@example.com"
     git checkout --orphan t-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
     cp "$OUT"/e-*.png . 2>/dev/null; cp "$LOG" . 2>/dev/null; cp "$OUT"/crash.txt . 2>/dev/null
     git add -A; git commit -qm "egypt guide tour: app did not come to the foreground" >/dev/null 2>&1
     git push -f origin t-out > "$OUT/push.log" 2>&1
     say "PUSH $(cat "$OUT/push.log" | tail -c 200)"
     exit 1 ;;
esac

shot "$OUT/e-01-home.png"; say "TEXTS home: $(texts)"

# 1. the guide directory (search + filters live here)
tap_text "دليل" || tap_text "مرشد"
sleep 6; shot "$OUT/e-02-catalog.png"; say "TEXTS catalog: $(texts)"

# 2. a filter, if the catalog offers one
tap_text "القاهرة" && { sleep 5; shot "$OUT/e-03-filter.png"; say "TEXTS filter: $(texts)"; }

# 3. the registration screen
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3
tap_text "أنا مرشد" || tap_text "سجّل"
sleep 6; shot "$OUT/e-04-register.png"; say "TEXTS register: $(texts)"

# 4. about / menu
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3
tap_text "عن التطبيق" || tap_text "المزيد" || tap_text "إعدادات"
sleep 5; shot "$OUT/e-05-about.png"; say "TEXTS about: $(texts)"

# 5. back home, then try to open a guide profile and the booking sheet
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3
shot "$OUT/e-06-back-home.png"; say "TEXTS back: $(texts)"
tap_text "احجز" || tap_text "اطلب"
sleep 5; shot "$OUT/e-07-booking.png"; say "TEXTS booking: $(texts)"
say "FG END: $(fgact)"

tadb logcat -d > "$OUT/eg-tour-logcat.txt" 2>/dev/null

# publish the shots: the tour exits before the harness's own push step, so it pushes them itself
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan t-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/e-*.png . 2>/dev/null
cp "$LOG" . 2>/dev/null
cp "$OUT"/install.txt "$OUT"/amstart.txt "$OUT"/eg-tour-logcat.txt . 2>/dev/null
git add -A; git commit -qm "egypt guide tour" >/dev/null 2>&1
git push -f origin t-out > "$OUT/push.log" 2>&1
say "PUSH $(cat "$OUT/push.log" | tail -c 200)"
say "FILES: $(ls e-*.png 2>/dev/null | wc -l) shots, log $(stat -c%s "$LOG" 2>/dev/null) bytes"
say "EG-TOUR DONE"
