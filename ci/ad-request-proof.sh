#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Ad-request proof for 0.4.0. The question is not "does an ad show" but "does the app actually ask
# AdMob for one", which is what was silently off for a week.
#
# Three scenarios, one PROOF line each:
#   normal  - default settings.            Expect ads traffic > 0.
#   eea     - UMP says EEA, no message.    Expect ZERO ad requests.
#   offline - UMP cannot reach the network. Expect ZERO ad requests.
#
# The eea/offline scenarios use the debug-only hooks in UmpConsent, read from Settings.Global:
#   settings put global ump_debug_geo eea | ump_debug_device <hash> | ump_debug_offline 1
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
LOG=$OUT/ad-proof.log
: > $LOG
say(){ echo "$*" | tee -a $LOG; }
ADB=$(command -v adb); [ -z "$ADB" ] && ADB="$ANDROID_HOME/platform-tools/adb"

apk=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
[ -s "$apk" ] || { say "PROOF apk MISSING"; exit 1; }
say "PROOF apk $(sha256sum "$apk" | cut -d' ' -f1) $(stat -c%s "$apk")"

launch(){
  $ADB shell am force-stop $PKG >/dev/null 2>&1
  $ADB logcat -c >/dev/null 2>&1
  $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
  sleep 30
}
# Two independent signals: our own line (UMP canRequest=...) and the ads SDK's own tags.
report(){
  local name="$1"
  local can; can=$($ADB logcat -d 2>/dev/null | grep -o 'UMP canRequest=[a-z]*' | tail -1)
  local adlines; adlines=$($ADB logcat -d 2>/dev/null | grep -cE 'Ads|AdRequest|onAdLoaded|onAdFailedToLoad')
  say "PROOF $name $can ads_loglines=$adlines"
  $ADB logcat -d 2>/dev/null | grep -E 'EGADS|Ads' | tail -4 | sed 's/^/    /' >> $LOG
}

$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$apk" >/dev/null 2>&1
$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell settings delete global ump_debug_geo >/dev/null 2>&1
$ADB shell settings delete global ump_debug_device >/dev/null 2>&1
$ADB shell settings delete global ump_debug_offline >/dev/null 2>&1

say "PROOF start $(date -u +%FT%TZ)"
launch; report normal

# The device hash UMP prints is the only id debug geography accepts.
HASH=$($ADB logcat -d 2>/dev/null | grep -oE 'addTestDeviceHashedId\([A-F0-9]{16,}\)' | head -1 | tr -d 'addTestDeviceHashedId()')
[ -z "$HASH" ] && HASH=$($ADB logcat -d 2>/dev/null | grep -oiE 'test device[^A-F0-9]*[A-F0-9]{16,}' | grep -oE '[A-F0-9]{16,}' | head -1)
say "PROOF device_hash=${HASH:-none}"

$ADB shell settings put global ump_debug_geo eea >/dev/null 2>&1
[ -n "$HASH" ] && $ADB shell settings put global ump_debug_device "$HASH" >/dev/null 2>&1
launch; report eea

$ADB shell settings delete global ump_debug_geo >/dev/null 2>&1
$ADB shell settings put global ump_debug_offline 1 >/dev/null 2>&1
launch; report offline
$ADB shell settings delete global ump_debug_offline >/dev/null 2>&1
say "PROOF done $(date -u +%FT%TZ)"

# Evidence has to leave the runner. shots.sh redirects stdout into /tmp/shots/script.log and never
# uploads an artifact, so a green run with the PROOF lines buried in a temp file proves nothing.
# Push the log itself to a branch, the same way the screenshot tour does.
cd "$(git rev-parse --show-toplevel)" 2>/dev/null || exit 0
cp "$LOG" ./ad-proof.log
git checkout --orphan proof-out >/dev/null 2>&1 || git checkout -f proof-out >/dev/null 2>&1
cp "$LOG" ./ad-proof.log
git add -f ad-proof.log >/dev/null 2>&1
git -c user.email=ci@lampo.local -c user.name=ci commit -qm "ad-request proof $(date -u +%FT%TZ)" >/dev/null 2>&1
git push -f origin proof-out > "$OUT/push-proof.log" 2>&1
echo "PROOF pushed proof-out rc=$?"
