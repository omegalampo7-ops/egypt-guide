#!/usr/bin/env bash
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
sleep 15
$ADB exec-out screencap -p > "$OUT/release-02-ad.png" 2>/dev/null || true
$ADB shell input tap 540 1900 >/dev/null 2>&1 || true
sleep 12
$ADB exec-out screencap -p > "$OUT/release-03-after.png" 2>/dev/null || true

CRASHES=$($ADB logcat -d -b crash 2>/dev/null | grep -c "FATAL EXCEPTION")
echo "RELEASE-CRASH $CRASHES"
echo "RELEASE-PID $($ADB shell pidof $PKG | tr -d "\r")"
echo "RELEASE-ADLINES $($ADB logcat -d 2>/dev/null | grep -icE 'onAdLoaded|onAdFailedToLoad|InterstitialAd|AdView')"
$ADB logcat -d 2>/dev/null | grep -iE 'onAdLoaded|onAdFailedToLoad|AdMob|InterstitialAd' | tail -8
ls -l "$OUT"/release-0*.png 2>/dev/null
# Leave the device clean: the tour that follows installs a debug build with a different signature.
$ADB uninstall "$PKG" >/dev/null 2>&1 || true
