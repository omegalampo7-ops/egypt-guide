#!/bin/bash
# The consent gate on the current code, photographed on a clean install. Nothing else runs.
# Builds the same variant the tour builds, installs it fresh, and records what the screen actually
# shows: the gate text, three separate unticked consents, the accept button refusing to work until
# all three are ticked, and what the phone stores when it is finally accepted.
set +e
PKG=com.egyptguide.app
OUT=/tmp/gate3; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/gate3.log
say() { echo "$@" >> $N; echo "$@" >&3; }

BANNER_UNIT=ca-app-pub-3940256099942544/6300978111 INTERSTITIAL_UNIT=ca-app-pub-3940256099942544/1033173712 REWARDED_UNIT=ca-app-pub-3940256099942544/5224354917 ABI_ALL=1 ./gradlew assembleRelease --console=plain \
  -Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore \
  -Pandroid.injected.signing.store.password=android \
  -Pandroid.injected.signing.key.alias=androiddebugkey \
  -Pandroid.injected.signing.key.password=android > $OUT/build.log 2>&1
say "BUILD exit=$?"
APK=$(ls app/build/outputs/apk/release/*.apk 2>/dev/null | head -1)
say "APK $APK bytes=$(stat -c%s "$APK" 2>/dev/null)"

install_fresh() {
  $ADB uninstall $PKG >/dev/null 2>&1
  $ADB install -r "$APK" >> $N 2>&1
  say "INSTALL exit=$?"
  $ADB logcat -c >/dev/null 2>&1
  $ADB shell am start -W -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
  sleep 14
}
shot() { $ADB exec-out screencap -p > "$1"; say "FRAME $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null)"; }
dump() { $ADB shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; $ADB shell cat /sdcard/u.xml > "$1" 2>&1; }
readui() { dump "$1"; python3 ci/gate3.py "$1" > $OUT/coords.sh 2>>$N; . $OUT/coords.sh; }
tap() { $ADB shell input tap "$1" "$2" >/dev/null 2>&1; }
prefs() { $ADB shell run-as $PKG ls shared_prefs 2>&1 | tr '\n' ' '; }

install_fresh
say "STEP 1 first launch on a clean install"
say "PREFS BEFORE ACCEPT: $(prefs)"
shot $OUT/gate-01-first-screen.png
readui $OUT/ui-01.xml
say "STEP1 gate=$GATE terms=$TERMS_LABEL privacy=$PRIVACY_LABEL transfer=$TRANSFER_LABEL public_link=$PUBLIC_LINK refuse=$([ "$REFX" -gt 0 ] && echo 1 || echo 0) tabbar=$TABBAR"
say "STEP1 checkboxes=$CB_COUNT ticked=[$CB1CHECKED,$CB2CHECKED,$CB3CHECKED] accept_enabled=$BTNENABLED"

say "STEP 2 tapping accept with nothing ticked"
if [ "$BTNX" -gt 0 ]; then tap "$BTNX" "$BTNY"; sleep 3; fi
shot $OUT/gate-02-accept-with-nothing-ticked.png
readui $OUT/ui-02.xml
say "STEP2 gate_still_on_screen=$GATE tabbar=$TABBAR accept_enabled=$BTNENABLED"
say "STEP2 PREFS: $(prefs)"

say "STEP 3 ticking the three consents one by one"
if [ "$CB1X" -gt 0 ]; then tap "$CB1X" "$CB1Y"; sleep 1; fi
if [ "$CB2X" -gt 0 ]; then tap "$CB2X" "$CB2Y"; sleep 1; fi
readui $OUT/ui-03a.xml
say "STEP3 after two ticked: [$CB1CHECKED,$CB2CHECKED,$CB3CHECKED] accept_enabled=$BTNENABLED"
if [ "$CB3X" -gt 0 ]; then tap "$CB3X" "$CB3Y"; sleep 2; fi
shot $OUT/gate-03-three-ticked.png
readui $OUT/ui-03b.xml
say "STEP3 after three ticked: [$CB1CHECKED,$CB2CHECKED,$CB3CHECKED] accept_enabled=$BTNENABLED"

say "STEP 4 accepting"
if [ "$BTNX" -gt 0 ]; then tap "$BTNX" "$BTNY"; fi
sleep 10
shot $OUT/gate-04-after-accept.png
readui $OUT/ui-04.xml
say "STEP4 gate_on_screen=$GATE tabbar=$TABBAR"
for f in $($ADB shell run-as $PKG ls shared_prefs 2>/dev/null | tr -d '\r'); do
  say "PREFS FILE $f"
  $ADB shell run-as $PKG cat shared_prefs/$f >> $N 2>&1
done

say "STEP 5 refusing, on another clean install"
install_fresh
readui $OUT/ui-05a.xml
if [ "$REFX" -gt 0 ]; then tap "$REFX" "$REFY"; sleep 3; fi
shot $OUT/gate-05-refused.png
readui $OUT/ui-05b.xml
say "STEP5 refused_screen=$REFUSED_SCREEN gate_on_screen=$GATE tabbar=$TABBAR"
say "STEP5 PREFS: $(prefs)"
say "CRASH fatals=$($ADB logcat -d | grep -c 'FATAL EXCEPTION')"

cp $OUT/*.png $OUT/gate3.log $GITHUB_WORKSPACE/ 2>/dev/null
cd $GITHUB_WORKSPACE
git checkout --orphan gate3-out >/dev/null 2>&1
git rm -rf . >/dev/null 2>&1
git clean -fdx >/dev/null 2>&1
cp $OUT/*.png $OUT/gate3.log . 2>/dev/null
git add -A
git -c user.name=ci -c user.email=ci@local commit -qm gate3 >/dev/null 2>&1
git push -f origin gate3-out > $OUT/push.log 2>&1
say "PUSH exit=$?"
say DONE
