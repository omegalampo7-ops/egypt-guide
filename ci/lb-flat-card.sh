#!/bin/bash
# LampBook: the flat-style treasure card + a full, uncropped cabinet shot.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/lb-flat.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 2; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  say "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }
tap_text(){ dumpui | python3 -c "
import sys,re
want=sys.argv[1]; s=sys.stdin.read()
for m in re.finditer(r'text=\"([^\"]*)\"[^>]*bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]\"', s):
    if want in m.group(1):
        x1,y1,x2,y2=map(int,m.groups()[1:]); print((x1+x2)//2,(y1+y2)//2); break
" "$1" | { read x y; [ -n "$x" ] && { tadb shell input tap $x $y </dev/null; say "TAP $1 $x $y"; } || say "TAP-MISS $1"; }; }

APK="$GITHUB_WORKSPACE/LampBook-2.9.9-boot.apk"
say "APK bytes=$(stat -c%s "$APK") sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
tadb wait-for-device
for i in $(seq 1 40); do [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 5; done
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" > "$OUT/install.txt" 2>&1
say "INSTALL $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 140)"
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb logcat -c >/dev/null 2>&1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
for i in $(seq 1 40); do texts | grep -q "الإنجازات" && break; sleep 2; done
sleep 3
tap_text "الإنجازات"; sleep 6
shot "$OUT/flat-01-cabinet.png"; say "TEXTS1 $(texts)"
tadb shell input tap 540 980 </dev/null; say "TAP treasure"; sleep 8
shot "$OUT/flat-02-card.png"
tadb shell input tap 863 2171 </dev/null; say "TAP claim -> flat view"; sleep 6
shot "$OUT/flat-03-flatview.png"
say "TEXTS3 $(texts)"
tadb logcat -d > "$OUT/logcat.txt" 2>/dev/null
say "LBCAB $(grep -o 'LBCAB[^"]\{0,220\}' "$OUT/logcat.txt" | tail -2 | tr '\n' '|')"
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lc-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/flat-*.png . 2>/dev/null
cp "$LOG" lb-flat.log.txt . 2>/dev/null
git add -A; git commit -qm "flat card + cabinet" >/dev/null 2>&1
git push -f origin lc-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 160 "$OUT/push.log")"
