#!/bin/bash
# LampBook 2.8: the link fix and the treasure model, on one emulator run.
#   release APK  -> tap "المصدر"  -> the system browser must come to the foreground
#   test APK     -> open a treasure that carries a model -> the 3D model must render
# The test APK differs only in assets: six baked treasures carry a model name and the live fetch is
# pointed at a dead host, so the baked data is what runs. The release APK's data is untouched.
set +e
PKG=com.omegasong.lampbook
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
dump(){ $ADB shell uiautomator dump /sdcard/lb.xml >/dev/null 2>&1; $ADB shell cat /sdcard/lb.xml > "$OUT/lb-$1.xml" 2>&1; }
node(){ python3 - "$OUT/lb-$1.xml" <<'PY'
import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for m in re.finditer(r'<node[^>]*>', x):
    t=m.group(0)
    tx=re.search(r'text="([^"]*)"',t); cd=re.search(r'content-desc="([^"]*)"',t)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',t)
    label=(tx.group(1) if tx else '') or (cd.group(1) if cd else '')
    if not label or not b: continue
    print(label[:50], (int(b.group(1))+int(b.group(3)))//2, (int(b.group(2))+int(b.group(4)))//2)
PY
}
tap_text(){ local hit; hit=$(node "$2" | grep -F "$1" | head -1)
  [ -z "$hit" ] && { echo "LB-NOTAP $1" >&3; return 1; }
  local x y; x=$(echo "$hit"|awk '{print $(NF-1)}'); y=$(echo "$hit"|awk '{print $NF}')
  echo "LB-TAP $1 at $x,$y" >&3; $ADB shell input tap "$x" "$y" >/dev/null 2>&1; sleep 5; }

for variant in release test; do
  APK="$GITHUB_WORKSPACE/LampBook-$variant.apk"
  echo "LB-$variant bytes=$(stat -c%s "$APK")" >&3
  $ADB uninstall $PKG >/dev/null 2>&1
  $ADB install -r "$APK" > "$OUT/lb-$variant-install.log" 2>&1
  echo "LB-$variant-INSTALL exit=$? $(tail -1 "$OUT/lb-$variant-install.log"|tr -d '\r')" >&3
  $ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
  $ADB logcat -c >/dev/null 2>&1
  $ADB shell am start -W -n $PKG/.Main >/dev/null 2>&1
  sleep 14
  dump "$variant-home"
  echo "LB-$variant-FOCUS $($ADB shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
  if [ "$variant" = release ]; then
    tap_text "المصدر" "$variant-home"
    sleep 6
    echo "LB-RELEASE-FOCUS-AFTER $($ADB shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
    $ADB exec-out screencap -p > "$OUT/lb-r1-link.png" 2>/dev/null
    $ADB shell am force-stop com.android.chrome >/dev/null 2>&1
    $ADB shell am start -W -n $PKG/.Main >/dev/null 2>&1; sleep 8
  else
    tap_text "بحر كراكن" "$variant-home" || tap_text "الكنوز" "$variant-home" || tap_text "كنز" "$variant-home"
    sleep 10
    $ADB exec-out screencap -p > "$OUT/lb-t1-model.png" 2>/dev/null
    dump "$variant-treasure"
    node "$variant-treasure" | head -20 >&3
    sleep 6
    $ADB exec-out screencap -p > "$OUT/lb-t2-model-later.png" 2>/dev/null
    echo "LB-TEST-FOCUS $($ADB shell dumpsys window 2>/dev/null|grep -m1 mCurrentFocus|tr -d '\r')" >&3
  fi
  echo "LB-$variant-CRASH $($ADB logcat -d -b crash 2>/dev/null|grep -c 'FATAL EXCEPTION')" >&3
done
ls -l "$OUT"/lb-r1-*.png "$OUT"/lb-t1-*.png "$OUT"/lb-t2-*.png >&3
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lb28-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/lb-r1-*.png "$OUT"/lb-t1-*.png "$OUT"/lb-t2-*.png . 2>/dev/null
git add -A; git commit -qm lb28 >/dev/null 2>&1; git push -f origin lb28-out > "$OUT/push-lb28.log" 2>&1
echo "LB28-PUSH exit=$?" >&3
