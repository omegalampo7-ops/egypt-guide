#!/bin/bash
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
tadb(){ timeout 25 "$ADB" "$@"; }
dump(){ rm -f "$OUT/lb.xml"; tadb shell rm -f /sdcard/lb.xml >/dev/null 2>&1; tadb shell uiautomator dump /sdcard/lb.xml >/dev/null 2>&1; tadb shell cat /sdcard/lb.xml > "$OUT/lb.xml" 2>&1; }
labels(){ python3 - "$OUT/lb.xml" <<'PY'
import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for m in re.finditer(r'<node[^>]*>', x):
    t=m.group(0)
    tx=re.search(r'text="([^"]*)"',t); cd=re.search(r'content-desc="([^"]*)"',t)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',t)
    label=(tx.group(1) if tx else '') or (cd.group(1) if cd else '')
    if not label or not b: continue
    print(label[:80].replace('\n',' '), (int(b.group(1))+int(b.group(3)))//2, (int(b.group(2))+int(b.group(4)))//2)
PY
}
tap_label(){ local pat="$1"; dump; local hit x y
  hit=$(labels | grep -F -- "$pat" | head -1)
  if [ -z "$hit" ]; then echo "LB-NOTAP [$pat]" >&3; return 1; fi
  x=$(echo "$hit"|awk '{print $(NF-1)}'); y=$(echo "$hit"|awk '{print $NF}')
  echo "LB-TAP [$pat] $x,$y" >&3; tadb shell input tap "$x" "$y" >/dev/null 2>&1; sleep 5; return 0; }
shot(){ echo "LB-FOCUS $1 $(tadb shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
        tadb exec-out screencap -p > "$OUT/$1" 2>/dev/null; echo "LB-SHOT $1 bytes=$(stat -c%s "$OUT/$1" 2>/dev/null||echo 0)" >&3; }
APK="$GITHUB_WORKSPACE/LampBook-2.9.2-release.apk"
echo "LB-APK bytes=$(stat -c%s "$APK" 2>/dev/null) sha256=$(sha256sum "$APK"|cut -d' ' -f1)" >&3
tadb wait-for-device >/dev/null 2>&1
for i in $(seq 1 48); do B=$(tadb shell getprop sys.boot_completed 2>/dev/null|tr -d '\r'); [ "$B" = "1" ] && break; sleep 5; done
tadb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" >&3 2>&1 | tail -1
tadb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 20
shot lb22-01-home.png
tadb shell input tap 108 322 >/dev/null 2>&1; sleep 6
shot lb22-02-sizes.png
tadb shell input tap 906 322 >/dev/null 2>&1; sleep 6
tadb shell input tap 1010 120 >/dev/null 2>&1; sleep 7
shot lb22-03-trophy.png
tadb shell input keyevent 4 >/dev/null 2>&1; sleep 4
tadb shell input tap 72 193 >/dev/null 2>&1; sleep 6
shot lb22-04-menu.png
echo "LB-CRASH $(tadb logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb22-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb22-*.png . 2>/dev/null
git add -A; git commit -qm lb22 >/dev/null 2>&1; git push -f origin lb22-out > "$OUT/push.txt" 2>&1
echo "LB22-PUSH $?" >&3; tail -3 "$OUT/push.txt" >&3
