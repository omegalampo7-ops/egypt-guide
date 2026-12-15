#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# HuntBot install and setup, recorded for the owner. The video shows the screens he will see on his own
# phone: uninstall the old copy, install 2.10 from the download (including the unknown-source step),
# open the app, turn the accessibility service on, then START.
# Calibration is not in the video on purpose: the game is ARM-only and this x86_64 emulator cannot run it,
# so there is nothing honest to calibrate against.
set +e
PKG=com.omega.huntbot
OUT=${OUT:-/tmp/hbinst}; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
exec 3>&1
exec > $OUT/hbinst.log 2>&1
say() { echo "$@" >&3; echo "$@"; }
APKURL="https://omegalampo7-ops.github.io/egypt-guide/huntbot/huntbot-2.10-arm64.apk"

# Arabic first: his phone is in Arabic, so the video should show the Arabic labels he will actually read.
$ADB root >/dev/null 2>&1; sleep 3
$ADB shell "setprop persist.sys.locale ar-EG" >/dev/null 2>&1
$ADB shell "setprop persist.sys.language ar; setprop persist.sys.country EG" >/dev/null 2>&1
$ADB shell stop >/dev/null 2>&1; sleep 2; $ADB shell start >/dev/null 2>&1
for i in $(seq 1 40); do
  [ "$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 3
done
sleep 8
$ADB shell settings put system show_touches 1 >/dev/null 2>&1
$ADB shell settings put system pointer_location 0 >/dev/null 2>&1
$ADB shell settings put global window_animation_scale 0 >/dev/null 2>&1
$ADB shell settings put global transition_animation_scale 0 >/dev/null 2>&1
$ADB shell svc power stayon true >/dev/null 2>&1
say "LOCALE $($ADB shell getprop persist.sys.locale | tr -d '\r')"

# The file he downloads, exactly as published.
curl -sL -o $OUT/huntbot-2.10-arm64.apk "$APKURL?cb=$RANDOM"
say "APK bytes=$(stat -c%s $OUT/huntbot-2.10-arm64.apk) sha=$(sha256sum $OUT/huntbot-2.10-arm64.apk | cut -d' ' -f1)"
$ADB push $OUT/huntbot-2.10-arm64.apk /sdcard/Download/huntbot-2.10-arm64.apk >> $OUT/hbinst.log 2>&1

# Does an arm64-only APK install on this x86_64 emulator at all? Everything else depends on the answer.
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install /sdcard/Download/huntbot-2.10-arm64.apk > $OUT/abi-install.txt 2>&1
say "ABI INSTALL: $(tail -2 $OUT/abi-install.txt | tr '\n' ' ')"
if ! $ADB shell pm list packages | grep -q "$PKG"; then
  say "RESULT: the published arm64 APK does not install on this emulator. Nothing recorded."
  exit 0
fi

dump() { $ADB shell uiautomator dump /sdcard/d.xml >/dev/null 2>&1; $ADB shell cat /sdcard/d.xml > /tmp/d.xml 2>&1; }
tapText() {  # tapText "<needle>" ... : first match wins, substring, case-insensitive
  dump
  local c
  c=$(python3 - "$@" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needles=[n.strip().lower() for n in sys.argv[1:]]
try: root=ET.parse('/tmp/d.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        v=(n.get(a) or '').strip().lower()
        if v and any(x in v for x in needles):
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  if [ -z "$c" ]; then say "MISS: $*"; return 1; fi
  say "TAP [$*] -> $c"; $ADB shell input tap $c; sleep 2
}
waitText() {  # waitText "<needle>" <seconds>
  local i=0
  while [ $i -lt $2 ]; do
    dump
    if grep -qi "$1" /tmp/d.xml; then return 0; fi
    sleep 2; i=$((i + 2))
  done
  return 1
}
recStart() { $ADB shell screenrecord --size 720x1600 --bit-rate 6M --time-limit 40 /sdcard/$1.mp4 >/dev/null 2>&1 & sleep 2; }
recStop() { $ADB shell pkill -INT screenrecord >/dev/null 2>&1; sleep 3; $ADB pull /sdcard/$1.mp4 $OUT/$1.mp4 >/dev/null 2>&1; say "CLIP $1 $(stat -c%s $OUT/$1.mp4 2>/dev/null) bytes"; }
shot() { $ADB exec-out screencap -p > $OUT/$1.png; }

# ---- step 1: uninstall the old copy. The old build's key is gone, so the "old copy" here is this same
# 2.10 build put on by adb first; the screens and the wording are the ones he will see.
$ADB shell am start -a android.settings.APPLICATION_SETTINGS >/dev/null 2>&1; sleep 3
recStart s1-uninstall
tapText "huntbot" || true; sleep 3
shot s1-app-info
tapText "إلغاء التثبيت" "uninstall" || true; sleep 2
tapText "إلغاء التثبيت" "uninstall" "موافق" "ok" || true; sleep 4
recStop s1-uninstall
say "AFTER UNINSTALL: $($ADB shell pm list packages | grep -c $PKG)"

# ---- step 2: install from the download, including the unknown-source permission
$ADB shell am start -a android.intent.action.VIEW -d "content://com.android.externalstorage.documents/root/primary" >/dev/null 2>&1
sleep 2
$ADB shell am start -n com.google.android.documentsui/.LauncherActivity >/dev/null 2>&1; sleep 4
recStart s2-install
tapText "التنزيلات" "downloads" || true; sleep 3
shot s2-downloads
tapText "huntbot" || true; sleep 4
shot s2-installer
tapText "إعدادات" "settings" || true; sleep 3
tapText "السماح" "allow" || true; sleep 2
$ADB shell input keyevent 4; sleep 3
tapText "تثبيت" "install" || true; sleep 6
shot s2-installed
tapText "فتح" "open" || true; sleep 6
recStop s2-install
say "AFTER INSTALL: $($ADB shell pm list packages | grep -c $PKG)"

# ---- step 3: the app on its own
recStart s3-open
sleep 6
shot s3-app
recStop s3-open

# ---- step 4: accessibility service
$ADB shell am start -a android.settings.ACCESSIBILITY_SETTINGS >/dev/null 2>&1; sleep 4
recStart s4-accessibility
tapText "التطبيقات التي تم تنزيلها" "downloaded" "التطبيقات المثب" "installed" || true; sleep 3
shot s4-downloaded
tapText "huntbot" || true; sleep 3
shot s4-service
tapText "huntbot" || true; sleep 3
tapText "سماح" "allow" "موافق" "ok" || true; sleep 4
shot s4-allowed
recStop s4-accessibility

# ---- step 6: back to the app, START, and the log lines
$ADB shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 5
$ADB shell cat /sdcard/Android/data/$PKG/files/log.txt > $OUT/log-before.txt 2>/dev/null
recStart s5-start
sleep 3
tapText "start" || true; sleep 8
shot s5-after-start
recStop s5-start
$ADB shell cat /sdcard/Android/data/$PKG/files/log.txt > $OUT/log-after.txt 2>/dev/null
say "LOG BEFORE $(wc -l < $OUT/log-before.txt) LINES, AFTER $(wc -l < $OUT/log-after.txt) LINES"
tail -20 $OUT/log-after.txt > $OUT/log-tail.txt 2>/dev/null

# ---- join the clips with hard cuts
: > $OUT/list.txt
for c in s1-uninstall s2-install s3-open s4-accessibility s5-start; do
  [ -s "$OUT/$c.mp4" ] && echo "file '$OUT/$c.mp4'" >> $OUT/list.txt
done
if command -v ffmpeg >/dev/null 2>&1; then
  ffmpeg -y -f concat -safe 0 -i $OUT/list.txt -c copy $OUT/huntbot-install-setup.mp4 > $OUT/ffmpeg.log 2>&1
  say "VIDEO bytes=$(stat -c%s $OUT/huntbot-install-setup.mp4 2>/dev/null) dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $OUT/huntbot-install-setup.mp4 2>/dev/null)"
else
  say "NO FFMPEG"
fi

# ---- publish the result on a branch so it can be fetched
if [ -n "$GITHUB_WORKSPACE" ] && [ -d "$GITHUB_WORKSPACE/.git" ]; then
  cd "$GITHUB_WORKSPACE"
  git config user.name ci; git config user.email ci@example.com
  git checkout --orphan hbinst-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/huntbot-install-setup.mp4 $OUT/*.png $OUT/*.txt $OUT/hbinst.log . 2>/dev/null
  git add -A; git commit -qm "huntbot install video"
  git push -f origin HEAD:refs/heads/hbinst-out >/dev/null 2>&1
  say "PUSHED hbinst-out"
fi
