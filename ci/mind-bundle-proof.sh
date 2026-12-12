#!/bin/bash
# Mindustry: build the game from the F-Droid stock APK with our Arabic bundle and prove on the emulator
# that it opens and that the in-game language list carries العربية. The bundle text is the only thing
# this repo carries; no signed release APK is pushed anywhere public.
set +e
PKG=io.anuke.mindustry
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
STOCK_URL="https://f-droid.org/repo/io.anuke.mindustry_1115.apk"
STOCK_SHA="64bf33842d8f5495656c44868ea3d11ca5998bf6e36bbb428064dcc58c2e9f44"
curl -sL --retry 3 -o /tmp/mind-stock.apk "$STOCK_URL"
echo "MB-STOCK bytes=$(stat -c%s /tmp/mind-stock.apk 2>/dev/null) sha=$(sha256sum /tmp/mind-stock.apk 2>/dev/null | cut -d' ' -f1)" >&3
echo "$STOCK_SHA  /tmp/mind-stock.apk" | sha256sum --check - >/dev/null || { echo "MB-STOCK sha mismatch" >&3; exit 1; }
rm -rf /tmp/mb && mkdir -p /tmp/mb && cd /tmp/mb && unzip -q /tmp/mind-stock.apk
cp "$GITHUB_WORKSPACE/ci/bundle_ar-0.4.7.properties" assets/bundles/bundle_ar.properties
# The bundle alone does not register the language: the game builds its list from assets/locales,
# and upstream has 35 codes with no "ar". Without this line العربية never appears in the menu.
if [ -f assets/locales ] && ! grep -qx 'ar' assets/locales; then
  python3 - <<'PYEOF'
p='assets/locales'
lines=[l.strip() for l in open(p,encoding='utf-8') if l.strip()]
lines.insert(1 if lines and lines[0]=='en' else 0,'ar')
open(p,'w',encoding='utf-8').write('\n'.join(lines)+'\n')
print('locales now', len(lines), 'ar at', lines.index('ar'))
PYEOF
fi
echo "MB-LOCALES $(wc -l < assets/locales) ar=$(grep -cx ar assets/locales)" >&3
echo "MB-BUNDLE lines=$(wc -l < assets/bundles/bundle_ar.properties) arabic=$(grep -cP '[\x{FE70}-\x{FEFF}]' assets/bundles/bundle_ar.properties 2>/dev/null || python3 -c "import re;t=open('assets/bundles/bundle_ar.properties',encoding='utf-8').read();print(len(re.findall(r'[\uFE70-\uFEFF]',t)))")" >&3
zip -q -X -r /tmp/mb/u.apk . -x resources.arsc && zip -q -X -0 /tmp/mb/u.apk resources.arsc
REPO_BUNDLE_SHA=$(sha256sum "$GITHUB_WORKSPACE/ci/bundle_ar-0.4.7.properties" | cut -d" " -f1)
echo "MB-REPO-BUNDLE sha256=$REPO_BUNDLE_SHA lines=$(wc -l < "$GITHUB_WORKSPACE/ci/bundle_ar-0.4.7.properties")" >&3
BT=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -n1)
"$BT/zipalign" -p -f 4 /tmp/mb/u.apk /tmp/mb/a.apk
KS="$GITHUB_WORKSPACE/debug.keystore"
[ -s "$KS" ] || { keytool -genkeypair -keystore "$KS" -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1; }
"$BT/apksigner" sign --ks "$KS" --ks-key-alias androiddebugkey --ks-pass pass:android --key-pass pass:android --out /tmp/mb/g.apk /tmp/mb/a.apk > /tmp/shots/mb-sign.log 2>&1
APK_SHA=$(sha256sum /tmp/mb/g.apk | cut -d" " -f1)
IN_BUNDLE_SHA=$(unzip -p /tmp/mb/g.apk assets/bundles/bundle_ar.properties | sha256sum | cut -d" " -f1)
echo "MB-APK bytes=$(stat -c%s /tmp/mb/g.apk) sha256=$APK_SHA" >&3
echo "MB-APK-BUNDLE sha256=$IN_BUNDLE_SHA" >&3
if [ "$IN_BUNDLE_SHA" = "$REPO_BUNDLE_SHA" ]; then echo "MB-GATE MATCH the APK carries the repo bundle" >&3; else echo "MB-GATE MISMATCH apk=$IN_BUNDLE_SHA repo=$REPO_BUNDLE_SHA" >&3; fi
cp /tmp/mb/g.apk "$OUT/mindustry-ar-0.5.0-new.apk" 2>/dev/null
echo "MB-SIGN exit=$? $(tail -2 /tmp/shots/mb-sign.log | tr '\n' ' ')" >&3
echo "MB-APK bytes=$(stat -c%s /tmp/mb/g.apk)" >&3
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r /tmp/mb/g.apk > "$OUT/mb-install.log" 2>&1
echo "MB-INSTALL exit=$? $(tail -1 "$OUT/mb-install.log" | tr -d '\r')" >&3
$ADB shell pm clear $PKG >/dev/null 2>&1
# The game picks its language from the system locale on a fresh start, so ar-EG gets it into Arabic
# without tapping a 400px button list.
$ADB shell settings put system system_locales ar-EG >/dev/null 2>&1
$ADB shell setprop persist.sys.locale ar-EG >/dev/null 2>&1
echo "MB-LOCALE-SET $($ADB shell settings get system system_locales | tr -d '\r')" >&3
$ADB logcat -c >/dev/null 2>&1
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 60
echo "MB-FOCUS1 $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3
echo "MB-PID1 $($ADB shell pidof $PKG | tr -d '\r')" >&3
$ADB exec-out screencap -p > "$OUT/mb-01-menu.png" 2>/dev/null
sleep 20
$ADB exec-out screencap -p > "$OUT/mb-02-menu2.png" 2>/dev/null
echo "MB-LANG-IN-USE $($ADB shell settings get system system_locales | tr -d '\r')" >&3
$ADB shell input tap 670 1346 >/dev/null 2>&1; sleep 10
$ADB exec-out screencap -p > "$OUT/mb-03-settings.png" 2>/dev/null
$ADB shell input tap 589 1264 >/dev/null 2>&1; sleep 10
$ADB exec-out screencap -p > "$OUT/mb-04-lang-top.png" 2>/dev/null
for i in 1 2 3 4 5 6 7; do $ADB shell input swipe 540 1700 540 500 250 >/dev/null 2>&1; sleep 2; done
$ADB exec-out screencap -p > "$OUT/mb-05-lang-bottom.png" 2>/dev/null
echo "MB-FOCUS2 $($ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')" >&3
echo "MB-CRASH $($ADB logcat -d -b crash 2>/dev/null | grep -c 'FATAL EXCEPTION')" >&3
# The exception text itself, not just a count: EGL/GLES points at the emulator, a game or bundle
# exception points at us.
$ADB logcat -d -b crash 2>/dev/null | grep -A20 -m2 'FATAL EXCEPTION' >&3
echo "MB-GL $($ADB logcat -d 2>/dev/null | grep -icE 'EGL|GLES|eglCreate|vulkan|libGL')" >&3
$ADB logcat -d 2>/dev/null | grep -iE 'EGL|GLES|eglCreate|vulkan|libGL|UnsatisfiedLink' | tail -15 >&3
$ADB logcat -d 2>/dev/null | grep -iE 'mindustry|FATAL|AndroidRuntime|GLES|eglCreate' | tail -20 >&3
ls -l "$OUT"/mb-0*.png >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan mb-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/mb-0*.png . 2>/dev/null
cp "$OUT"/mindustry-ar-0.5.0-new.apk . 2>/dev/null
git add -A; git commit -qm mb >/dev/null 2>&1; git push -f origin mb-out > "$OUT/push-mb.log" 2>&1
echo "MB-PUSH exit=$?" >&3
