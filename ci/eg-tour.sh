#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Egypt guide app tour: installs the PUBLISHED release APK, walks the screens with uiautomator,
# and captures a screenshot per screen. Every step also dumps the visible text so a wrong tap is
# visible in the log instead of being guessed at.
set +e
PKG=com.egyptguide.app
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
exec 3>&1
exec > >(tee "$OUT/eg-tour.log") 2>&1
tadb(){ timeout 60 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 2; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  echo "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)" >&3; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }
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
  if [ -n "$xy" ]; then tadb shell input tap $xy; echo "TAP '$1' at $xy" >&3; return 0; fi
  echo "TAP '$1' NOT FOUND" >&3; return 1
}

APK=/tmp/eg-release.apk
curl -sL -o "$APK" "https://github.com/omegalampo7-ops/egypt-guide/releases/download/store-apk/egypt-guide-release.apk"
echo "APK bytes=$(stat -c%s "$APK" 2>/dev/null||echo 0) sha256=$(sha256sum "$APK" 2>/dev/null | cut -c1-16)" >&3
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -2
tadb logcat -c >/dev/null 2>&1
tadb shell am start -n $PKG/com.egyptguide.MainActivity >&3 2>&1 | tail -2
sleep 12
shot "$OUT/e-01-home.png"; echo "TEXTS home: $(texts)" >&3

# 1. the guide directory (search + filters live here)
tap_text "دليل" || tap_text "مرشد"
sleep 6; shot "$OUT/e-02-catalog.png"; echo "TEXTS catalog: $(texts)" >&3

# 2. a filter, if the catalog offers one
tap_text "القاهرة" && { sleep 5; shot "$OUT/e-03-filter.png"; echo "TEXTS filter: $(texts)" >&3; }

# 3. the registration screen
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3
tap_text "أنا مرشد" || tap_text "سجّل"
sleep 6; shot "$OUT/e-04-register.png"; echo "TEXTS register: $(texts)" >&3

# 4. about / menu
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3
tap_text "عن التطبيق" || tap_text "المزيد" || tap_text "إعدادات"
sleep 5; shot "$OUT/e-05-about.png"; echo "TEXTS about: $(texts)" >&3

# 5. back home, then try to open a guide profile and the booking sheet
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 3
shot "$OUT/e-06-back-home.png"; echo "TEXTS back: $(texts)" >&3
tap_text "احجز" || tap_text "اطلب"
sleep 5; shot "$OUT/e-07-booking.png"; echo "TEXTS booking: $(texts)" >&3

tadb logcat -d > "$OUT/eg-tour-logcat.txt" 2>/dev/null

# publish the shots: the tour exits before the harness's own push step, so it pushes them itself
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan t-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/e-*.png . 2>/dev/null
cp "$OUT/eg-tour.log" . 2>/dev/null
git add -A; git commit -qm "egypt guide tour" >/dev/null 2>&1
git push -f origin t-out > "$OUT/push.log" 2>&1
echo "EG-TOUR PUSH $?" >&3
echo "EG-TOUR DONE" >&3
