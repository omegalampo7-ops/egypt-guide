set -e
SDK=/tmp/sdk/android-13/android.jar
BT=/tmp/bt/android-14
cd /tmp/lampbook
rm -rf out gen classes dex && mkdir -p out gen classes dex
# بصمة البناء: أول ٨ حروف من sha1 لملف app.js — بتظهر في الشاشة عشان نتأكد إن اللي بيتصور هو اللي اتبني
_stamp=$( { sha1sum assets/js/app.js; sha1sum assets/js/map.js; sha1sum assets/index.html; sha1sum assets/map/style-ar.json; sha1sum assets/content.json; sha1sum AndroidManifest.xml; sha1sum src/com/omegasong/lampbook/Main.java; } | sha1sum | cut -c1-8)
printf "window.__lbBuild='%s';window.__lbDebug=%s;" "$_stamp" "${LB_DEBUG:-false}" > assets/build.js
echo "BUILD STAMP $_stamp"
$BT/aapt2 compile --dir res -o out/res.zip
$BT/aapt2 link -o out/base.apk -I $SDK --manifest AndroidManifest.xml -R out/res.zip --java gen -A assets --auto-add-overlay
# every .java under src, not just Main: adding a class and forgetting it here produced an APK whose
# classes.dex had no Main at all, and the app crashed on launch with ClassNotFoundException.
javac_ok=1
java -jar /tmp/sdk/ecj.jar -source 1.8 -target 1.8 -nowarn -cp $SDK -d classes \
  $(find src -name '*.java') gen/com/omegasong/lampbook/R.java > out/ecj.log 2>&1 || javac_ok=0
tail -5 out/ecj.log
if [ "$javac_ok" != "1" ]; then echo "BUILD FAILED: javac errors, see out/ecj.log"; exit 1; fi
if [ ! -f classes/com/omegasong/lampbook/Main.class ]; then echo "BUILD FAILED: Main.class was not produced"; exit 1; fi
$BT/d8 --lib $SDK --min-api 21 --output dex $(find classes -name '*.class')
cd out
cp base.apk work.apk
cp ../dex/classes.dex ./classes.dex
zip -q work.apk classes.dex
rm classes.dex
cd ..
$BT/zipalign -f 4 out/work.apk out/aligned.apk

# mandatory gate: classes.dex must sit at the APK root, and no entry may escape the archive
BAD=$(unzip -l out/aligned.apk | awk 'NF>=4 {print $4}' | grep -E '(^|/)\.\./|^dex/' || true)
if [ -n "$BAD" ]; then echo "BUILD FAILED: bad entry paths inside the APK: $BAD"; exit 1; fi
if ! unzip -l out/aligned.apk | awk 'NF>=4 {print $4}' | grep -qx 'classes.dex'; then
  echo "BUILD FAILED: classes.dex is not at the APK root"; exit 1; fi
echo "VERIFY OK: classes.dex at APK root, no escaping paths"

# Signing is part of the build, not a step someone has to remember: every LampBook APK comes out
# signed with the one release key in keystore/. SIGN=0 skips it (for a throwaway test build only).
if [ "${SIGN:-1}" = "1" ]; then
  KS="${KS:-keystore/lampbook-release.jks}"
  PASS="${KS_PASS:-$(tr -d '\r\n' < keystore/PASSWORD.txt)}"
  $BT/apksigner sign --ks "$KS" --ks-key-alias lampbook \
    --ks-pass "pass:$PASS" --key-pass "pass:$PASS" \
    --out out/LampBook-release.apk out/aligned.apk
  $BT/apksigner verify --print-certs out/LampBook-release.apk | grep -E 'Signer #1 certificate (DN|SHA-256)'
  ls -l out/LampBook-release.apk
fi
ls -l out/aligned.apk
