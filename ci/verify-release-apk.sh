#!/usr/bin/env bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Verify the PUBLISHED release APK (not a debug build): it installs, it opens,
# it shows an ad, and it does not crash. Runs before the usual tour.
set -uo pipefail
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p "$OUT"
URL="https://github.com/omegalampo7-ops/egypt-guide/releases/download/store-apk/egypt-guide-release.apk"
SHA="f77cf22065ac4f6abb0d620ce357c157f4ed84c406e8ec472f2c7eb84e5bcc34"
ADB="${ADB:-adb}"

curl -sL --retry 3 -o "$OUT/release.apk" "$URL" || { echo "RELEASE-DL FAILED"; exit 1; }
GOT="$(sha256sum "$OUT/release.apk" | cut -d' ' -f1)"
echo "RELEASE-APK sha256=$GOT bytes=$(stat -c%s "$OUT/release.apk")"
[[ "$GOT" == "$SHA" ]] || { echo "RELEASE-APK sha mismatch"; exit 1; }

$ADB uninstall "$PKG" >/dev/null 2>&1 || true
$ADB install -r "$OUT/release.apk" || { echo "RELEASE-INSTALL FAILED"; exit 1; }
$ADB logcat -c >/dev/null 2>&1 || true
$ADB shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 || true
sleep 25
echo "RELEASE-FOCUS $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
$ADB exec-out screencap -p > "$OUT/release-01-open.png" 2>/dev/null || true
# The first screen is the consent gate. Accept it (three boxes, then the start button), otherwise the
# app never leaves the gate and no ad is ever requested: that is how the first frames came back with
# the gate on screen and 0 ad lines in the log. Coordinates are for the pixel_6 AVD (1080x2400),
# scaled from the 719x1598 screenshot of the gate.
for xy in "117 874" "117 1030" "117 1209"; do $ADB shell input tap $xy >/dev/null 2>&1; sleep 2; done
$ADB exec-out screencap -p > "$OUT/release-01b-gate-accepted.png" 2>/dev/null || true
$ADB shell input tap 539 1401 >/dev/null 2>&1 || true
# Right after consent the app opens its language dialog, which covers the screen and the ad slot.
# Tap OK (819,1791 on the pixel_6) so the guides screen is visible before shooting.
sleep 8
$ADB exec-out screencap -p > "$OUT/release-01c-after-consent.png" 2>/dev/null || true
$ADB shell input tap 819 1791 >/dev/null 2>&1 || true
# Next blocker: the notification-permission dialog. Tap Allow (539,1239) so the guides screen,
# where the banner sits above the nav bar, is on screen before the ad frame.
sleep 8
$ADB exec-out screencap -p > "$OUT/release-01d-notif-dialog.png" 2>/dev/null || true
$ADB shell input tap 539 1239 >/dev/null 2>&1 || true
sleep 25
$ADB exec-out screencap -p > "$OUT/release-02-ad.png" 2>/dev/null || true
sleep 15
$ADB exec-out screencap -p > "$OUT/release-03-after.png" 2>/dev/null || true

CRASHES=$($ADB logcat -d -b crash 2>/dev/null | grep -c "FATAL EXCEPTION")
echo "RELEASE-CRASH $CRASHES"
echo "RELEASE-PID $($ADB shell pidof $PKG | tr -d "\r")"
echo "RELEASE-ADLINES $($ADB logcat -d 2>/dev/null | grep -icE 'onAdLoaded|onAdFailedToLoad|InterstitialAd|AdView')"
echo "RELEASE-EGADS $($ADB logcat -d 2>/dev/null | grep -c EGADS)"
$ADB logcat -d 2>/dev/null | grep -E 'EGADS' | tail -6
$ADB logcat -d 2>/dev/null | grep -iE 'onAdLoaded|onAdFailedToLoad|AdMob|InterstitialAd|Ads *:|ad response|ad request|Received ad' | tail -14
ls -l "$OUT"/release-0*.png 2>/dev/null
# Leave the device clean: the tour that follows installs a debug build with a different signature.
$ADB uninstall "$PKG" >/dev/null 2>&1 || true
