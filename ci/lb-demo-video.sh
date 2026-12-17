#!/bin/bash
# LampBook demo: open the app, open the cabinet, tap a treasure, then play its video — recorded.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/lb-demo.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 2; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  say "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }
tap_text(){ # tap the centre of the first node whose text contains $1
  dumpui | python3 -c "
import sys,re
want=sys.argv[1]; s=sys.stdin.read()
for m in re.finditer(r'text=\"([^\"]*)\"[^>]*bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]\"', s):
    if want in m.group(1):
        x1,y1,x2,y2=map(int,m.groups()[1:]); print((x1+x2)//2,(y1+y2)//2); break
" "$1" | { read x y; [ -n "$x" ] && { tadb shell input tap $x $y </dev/null; say "TAP $1 at $x $y"; } || say "TAP-MISS $1"; }
}

APK="$GITHUB_WORKSPACE/LampBook-2.9.9-boot.apk"
say "APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
tadb wait-for-device
for i in $(seq 1 40); do
  [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break
  sleep 5
done
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" > "$OUT/install.txt" 2>&1
say "INSTALL $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 160)"
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb logcat -c >/dev/null 2>&1

T0=$(date +%s%3N)
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 > "$OUT/start.txt" 2>&1
READY=0
for i in $(seq 1 40); do
  if texts | grep -qE "الجوار|عرض تقريبي"; then READY=1; break; fi
  sleep 2
done
say "SCENE_READY_MS=$(( $(date +%s%3N) - T0 )) ready=$READY"
sleep 3

# التسجيل يبدأ قبل أول لمسة عشان الفيديو يبان من أول ثانية
tadb shell rm -f /sdcard/lb-demo.mp4 >/dev/null 2>&1
( tadb shell screenrecord --time-limit 40 --bit-rate 6000000 --size 720x1280 /sdcard/lb-demo.mp4 ) &
RECPID=$!
sleep 2
say "RECORDING start"

tap_text "الإنجازات"; sleep 6
shot "$OUT/demo-01-cabinet.png"; say "TEXTS1 $(texts)"
# أول صف في الخزانة = كنز الشمعة
tadb shell input tap 540 990 </dev/null; say "TAP first treasure row"; sleep 7
shot "$OUT/demo-02-card.png"
# خد الإنجاز (يمين تحت) بعدين الفيديو (شمال تحت)
tadb shell input tap 786 2168 </dev/null; say "TAP claim"; sleep 5; tadb shell input tap 786 2168 </dev/null; sleep 3
shot "$OUT/demo-03-claimed.png"
tadb shell input tap 272 2168 </dev/null; say "TAP video"; sleep 7; tadb shell input tap 272 2168 </dev/null; sleep 7
shot "$OUT/demo-04-player.png"
tadb shell input tap 541 1202 </dev/null; say "TAP play"; sleep 15
shot "$OUT/demo-05-playing.png"; say "TEXTS5 $(texts)"
# وقّف التسجيل واسحبه — السطرين دول كانوا اتشالوا في إعادة الكتابة والـmp4 ضاع
tadb shell pkill -INT screenrecord >/dev/null 2>&1
wait $RECPID 2>/dev/null
sleep 2
tadb pull /sdcard/lb-demo.mp4 "$OUT/lb-demo.mp4" >/dev/null 2>&1
say "VIDEO bytes=$(stat -c%s "$OUT/lb-demo.mp4" 2>/dev/null || echo 0)"
[ "$(stat -c%s "$OUT/lb-demo.mp4" 2>/dev/null || echo 0)" -gt 100000 ] || say "VIDEO-FAIL recorder produced nothing"
# خانة تطبيقاتنا
tadb shell input keyevent 4 </dev/null; sleep 3
tap_text "تطبيقات" 4 || tadb shell input tap 1009 196
sleep 3
shot "$OUT/demo-06-apps.png"; say "TEXTS6 $(texts)"
say "DEMO DONE"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan demo-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/demo-*.png . 2>/dev/null
cp "$OUT"/lb-demo.mp4 . 2>/dev/null
cp "$LOG" lb-demo.log.txt . 2>/dev/null
git add -A; git commit -qm "lampbook demo video + apps tab" >/dev/null 2>&1
git push -f origin demo-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 200 "$OUT/push.log")"
