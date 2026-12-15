#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Get Mindustry to actually run in Arabic and photograph the menu. Two routes, both tried:
#  1) write the game's own locale setting in its prefs (needs adb root, fine on an emulator)
#  2) fall back to tapping the "ar" row in the in-game language list
set +e
PKG=io.anuke.mindustry
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
STOCK_URL="https://f-droid.org/repo/io.anuke.mindustry_1115.apk"
STOCK_SHA="64bf33842d8f5495656c44868ea3d11ca5998bf6e36bbb428064dcc58c2e9f44"
curl -sL --retry 3 -o /tmp/mind-stock.apk "$STOCK_URL"
echo "$STOCK_SHA  /tmp/mind-stock.apk" | sha256sum --check - >/dev/null || { echo "MA-STOCK bad" >&3; exit 1; }
rm -rf /tmp/mb2 && mkdir -p /tmp/mb2 && cd /tmp/mb2 && unzip -q /tmp/mind-stock.apk
cp "$GITHUB_WORKSPACE/ci/bundle_ar-0.4.7.properties" assets/bundles/bundle_ar.properties
python3 - <<'PYEOF'
p='assets/locales'
lines=[l.strip() for l in open(p,encoding='utf-8') if l.strip()]
if 'ar' not in lines:
    lines.insert(1 if lines and lines[0]=='en' else 0,'ar')
open(p,'w',encoding='utf-8').write('\n'.join(lines)+'\n')
PYEOF
zip -q -X -r /tmp/mb2/u.apk . -x resources.arsc && zip -q -X -0 /tmp/mb2/u.apk resources.arsc
BT=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -n1)
"$BT/zipalign" -p -f 4 /tmp/mb2/u.apk /tmp/mb2/a.apk
KS="$GITHUB_WORKSPACE/debug.keystore"
[ -s "$KS" ] || keytool -genkeypair -keystore "$KS" -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
"$BT/apksigner" sign --ks "$KS" --ks-key-alias androiddebugkey --ks-pass pass:android --key-pass pass:android --out /tmp/mb2/g.apk /tmp/mb2/a.apk >/dev/null 2>&1
echo "MA-APK bytes=$(stat -c%s /tmp/mb2/g.apk)" >&3
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r /tmp/mb2/g.apk >/dev/null 2>&1
echo "MA-INSTALL $?" >&3
$ADB shell pm clear $PKG >/dev/null 2>&1
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 40
$ADB root >/dev/null 2>&1; sleep 3
echo "MA-ROOT $($ADB shell id 2>/dev/null | tr -d '\r')" >&3
PREFS=$($ADB shell ls /data/data/$PKG/shared_prefs/ 2>/dev/null | tr -d '\r')
echo "MA-PREFS $PREFS" >&3
for f in $PREFS; do $ADB shell cat /data/data/$PKG/shared_prefs/$f 2>/dev/null | tr -d '\r' | grep -i 'locale' | head -3 >&3; done
# route 1: set locale directly in the prefs the game reads
for f in $PREFS; do
  $ADB shell "sed -i 's#<string name=\"locale\">[^<]*</string>#<string name=\"locale\">ar</string>#' /data/data/$PKG/shared_prefs/$f" >/dev/null 2>&1
done
$ADB shell am force-stop $PKG >/dev/null 2>&1; sleep 2
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
$ADB exec-out screencap -p > "$OUT/ma-01-menu.png" 2>/dev/null
echo "MA-FOCUS $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3
# route 2 (fallback): open Settings -> Language and tap the first row, which is "ar"
$ADB shell input tap 670 1346 >/dev/null 2>&1; sleep 8
$ADB shell input tap 589 1264 >/dev/null 2>&1; sleep 8
$ADB exec-out screencap -p > "$OUT/ma-02-lang.png" 2>/dev/null
$ADB shell input tap 539 150 >/dev/null 2>&1; sleep 6
$ADB exec-out screencap -p > "$OUT/ma-03-after-pick.png" 2>/dev/null
$ADB shell input tap 540 1900 >/dev/null 2>&1; sleep 3
$ADB shell am force-stop $PKG >/dev/null 2>&1; sleep 2
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
$ADB exec-out screencap -p > "$OUT/ma-04-menu-ar.png" 2>/dev/null
echo "MA-CRASH $($ADB logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
$ADB logcat -d 2>/dev/null | grep -i 'Setting locale' | tail -3 >&3
ls -l "$OUT"/ma-0*.png >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan ma-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/ma-0*.png . 2>/dev/null
git add -A; git commit -qm ma >/dev/null 2>&1; git push -f origin ma-out > /dev/null 2>&1
echo "MA-PUSH $?" >&3
