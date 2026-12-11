#!/bin/bash
# discover-your-disease: 2.14 against 2.15, timings read from the app's own logcat lines.
#   search "س" 1 chars cat -1 total=4739 compute=N ms ui=N ms fromKey=N ms
#   dir search "س" total=4739 compute=N ms ui=N ms fromKey=N ms
# fromKey is the number the user feels: keypress to frame.
set +e
OUT=/tmp/dydb; rm -rf $OUT; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/bench.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }
dump() { $ADB shell uiautomator dump /sdcard/d.xml >/dev/null 2>&1; $ADB shell cat /sdcard/d.xml > $OUT/d.xml 2>/dev/null; }
findnode() {  # $1 = text to match (substring), prints "x y" or nothing
python3 - "$1" <<'PYX'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/dydb/d.xml').getroot()
except Exception: raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle in v:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
PYX
}
tapword() { local c; dump; c=$(findnode "$1"); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 2; else say "MISS $1"; fi; }
typechar() {  # $1 = arabic text
  $ADB shell am broadcast -a ADB_INPUT_TEXT --es msg "$1" >/dev/null 2>&1
  say "TYPE $1"
  sleep 1
}

setup_ime() {
  $ADB install -r ci/sana/ADBKeyboard.apk >/dev/null 2>&1
  $ADB shell ime enable com.android.adbkeyboard/.AdbIME >/dev/null 2>&1
  $ADB shell ime set com.android.adbkeyboard/.AdbIME >/dev/null 2>&1
  say "IME $($ADB shell settings get secure default_input_method | tr -d '\r')"
}

run_one() {  # $1 = version, $2 = apk url
  local v="$1" url="$2"
  say "===== VERSION $v ====="
  $ADB uninstall com.lampo.discoverdisease >/dev/null 2>&1
  curl -sL -o /tmp/dyd.apk "$url"
  say "APK bytes=$(stat -c%s /tmp/dyd.apk 2>/dev/null)"
  $ADB install -r /tmp/dyd.apk >> $LOG 2>&1; say "INSTALL exit=$?"
  $ADB logcat -c >/dev/null 2>&1
  $ADB shell am start -n com.lampo.discoverdisease/.MainActivity >/dev/null 2>&1
  for i in $(seq 1 20); do sleep 2; $ADB logcat -d -s DYD 2>/dev/null | grep -q 'first frame ready' && break; done
  say "READY $($ADB logcat -d -s DYD 2>/dev/null | grep -c 'first frame ready')"
  sleep 3
  # symptoms screen: find the search box and type the worst case, one letter at a time
  dump
  tapword "دوّر"
  dump
  local box; box=$(python3 - <<'PYX'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/dydb/d.xml').getroot()
except Exception: raise SystemExit
for n in root.iter('node'):
    if (n.get('class') or '').endswith('EditText'):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
PYX
)
  say "SEARCHBOX ${box:-none}"
  [ -n "$box" ] && $ADB shell input tap $box
  sleep 2
  for ch in س س خ س خ و ن; do typechar "$ch"; done
  sleep 2
  $ADB exec-out screencap -p > $OUT/symptoms-$v.png; say "SHOT symptoms-$v bytes=$(stat -c%s $OUT/symptoms-$v.png 2>/dev/null)"
  # disease directory: its own filter
  $ADB shell input keyevent 4 >/dev/null 2>&1; sleep 2
  tapword "دليل الأمراض"
  sleep 3
  dump
  local box2; box2=$(python3 - <<'PYX'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/dydb/d.xml').getroot()
except Exception: raise SystemExit
for n in root.iter('node'):
    if (n.get('class') or '').endswith('EditText'):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
PYX
)
  say "DIRBOX ${box2:-none}"
  [ -n "$box2" ] && $ADB shell input tap $box2
  sleep 2
  for ch in س س خ س خ و ن; do typechar "$ch"; done
  sleep 2
  $ADB exec-out screencap -p > $OUT/directory-$v.png; say "SHOT directory-$v bytes=$(stat -c%s $OUT/directory-$v.png 2>/dev/null)"
  $ADB logcat -d -s DYD 2>/dev/null | sed "s/^/[$v] /" >> $OUT/timings.txt
  say "LINES $($ADB logcat -d -s DYD 2>/dev/null | grep -c 'search')"
  $ADB logcat -d 2>/dev/null | grep -i -m5 -E 'FATAL|ANR' | tr '\n' ' ' | sed "s/^/[${v}] CRASH /" >> $LOG
}

setup_ime
run_one 2.14 https://github.com/omegalampo7-ops/discover-your-disease/releases/download/v2.14/discover-your-disease-2.14.apk
run_one 2.15 https://github.com/omegalampo7-ops/discover-your-disease/releases/download/v2.15/discover-your-disease-2.15.apk

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan dyd-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/*.png . 2>/dev/null; cp $OUT/timings.txt . 2>/dev/null; cp $LOG ./bench.log 2>/dev/null
git add -A; git commit -qm bench; git push -f origin dyd-out > $OUT/push.log 2>&1
say "PUSH $(tail -1 $OUT/push.log)"
