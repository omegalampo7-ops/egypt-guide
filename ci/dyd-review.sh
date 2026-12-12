#!/bin/bash
# رن المراجعة على 2.16: بيشغّل ci/drive.py من ريبو discover-your-disease (main) على نفس الـAPK المنشور،
# وبيصوّر كل الشاشات ويطبع توقيتات ١٢ استعلام، ويرفع الصور واللوج على فرع dyd-review-out.
set +e
OUT=/tmp/dydrev; rm -rf $OUT; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
export PATH="$ANDROID_HOME/platform-tools:$PATH"
LOG=$OUT/review.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }
shot() { $ADB exec-out screencap -p > $OUT/$1.png 2>/dev/null; say "SHOT $1 bytes=$(stat -c%s $OUT/$1.png 2>/dev/null)"; }

$ADB uninstall com.lampo.discoverdisease >/dev/null 2>&1
$ADB install -r ci/sana/dyd-bench.apk >> $LOG 2>&1; say "INSTALL exit=$?"
say "APK sha256 $(sha256sum ci/sana/dyd-bench.apk | cut -d' ' -f1) bytes $(stat -c%s ci/sana/dyd-bench.apk)"
$ADB logcat -c >/dev/null 2>&1

mkdir -p /tmp/dydrun && cd /tmp/dydrun && rm -rf shots && mkdir -p shots
python3 "$GITHUB_WORKSPACE/ci/drive.py" > $OUT/drive.out 2>&1
say "DRIVE exit=$?"
tail -60 $OUT/drive.out >> $LOG
cp /tmp/dydrun/shots/*.png $OUT/ 2>/dev/null
say "SHOTS $(ls $OUT/*.png 2>/dev/null | wc -l)"
$ADB logcat -d -s DYD 2>/dev/null | grep -E 'search "' > $OUT/timings.txt
say "TIMINGS $(wc -l < $OUT/timings.txt)"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan dyd-review-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/*.png . 2>/dev/null; cp $OUT/review.log ./review.log 2>/dev/null
cp $OUT/drive.out ./drive.out 2>/dev/null; cp $OUT/timings.txt ./timings.txt 2>/dev/null
git add -A; git commit -qm review; git push -f origin dyd-review-out > $OUT/push.log 2>&1
say "PUSH $(tail -1 $OUT/push.log)"
