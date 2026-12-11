#!/bin/bash
# discover-your-disease: 2.14 against 2.15, timings read from the app's own logcat lines.
# Run 1 failed for three reasons, all fixed here: the "قبل ما تبدأ" disclaimer covered the screen and ate
# every tap; ADBKeyboard never became the default IME; and the app was never waited for.
set +e
OUT=/tmp/dydb; rm -rf $OUT; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/bench.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }
focus() { $ADB shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' | tr -d '\r'; }
dump() { $ADB shell uiautomator dump /sdcard/d.xml >/dev/null 2>&1; $ADB shell cat /sdcard/d.xml > $OUT/d.xml 2>/dev/null; }
alltexts() {
python3 - <<'PYX'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/dydb/d.xml').getroot()
except Exception: print('UNREADABLE'); raise SystemExit
out=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    c=(n.get('class') or '').split('.')[-1]
    if t: out.append(c+':'+t)
print(' | '.join(out)[:900] or 'EMPTY')
PYX
}
tapnode() {  # $1 text substring
  local c
  dump
  c=$(python3 - "$1" <<'PYX'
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
)
  if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 2; else say "MISS $1"; fi
}
editbox() {
  dump
  python3 - <<'PYX'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/dydb/d.xml').getroot()
except Exception: raise SystemExit
for n in root.iter('node'):
    if (n.get('class') or '').endswith('EditText'):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
PYX
}
typechar() { $ADB shell am broadcast -a ADB_INPUT_TEXT --es msg "$1" >/dev/null 2>&1; }

launch_wait() {
  local v="$1"
  for attempt in 1 2 3 4 5; do
    $ADB shell am start -n com.lampo.discoverdisease/.MainActivity >/dev/null 2>&1
    for i in $(seq 1 12); do
      sleep 5
      case "$(focus)" in
        *discoverdisease*) say "FOCUS GAME $v on attempt $attempt"; return 0;;
      esac
    done
    say "NOT FOCUSED $v attempt $attempt: $(focus)"
  done
  say "FAIL: the app never took the window ($v)"
  return 1
}

run_one() {
  local v="$1" url="$2"
  say "===== VERSION $v ====="
  $ADB uninstall com.lampo.discoverdisease >/dev/null 2>&1
  curl -sL -o /tmp/dyd.apk "$url"
  say "APK bytes=$(stat -c%s /tmp/dyd.apk 2>/dev/null)"
  $ADB install -r /tmp/dyd.apk >> $LOG 2>&1; say "INSTALL exit=$?"
  $ADB logcat -c >/dev/null 2>&1
  launch_wait "$v" || return 1
  sleep 8
  say "TEXTS-BEFORE $(alltexts)"
  # the disclaimer dialog covers everything until it is dismissed
  tapnode "فهمت"
  sleep 3
  say "TEXTS-AFTER $(alltexts)"
  local box; box=$(editbox)
  say "SEARCHBOX ${box:-none}"
  if [ -n "$box" ]; then
    $ADB shell input tap $box; sleep 2
    for ch in س س خ س خ و ن; do typechar "$ch"; sleep 1; done
    sleep 3
    say "TEXTS-TYPED $(alltexts)"
  fi
  $ADB exec-out screencap -p > $OUT/symptoms-$v.png; say "SHOT symptoms-$v bytes=$(stat -c%s $OUT/symptoms-$v.png 2>/dev/null)"
  # disease directory has its own filter
  tapnode "دليل"
  sleep 4
  say "TEXTS-DIR $(alltexts)"
  local box2; box2=$(editbox)
  say "DIRBOX ${box2:-none}"
  if [ -n "$box2" ]; then
    $ADB shell input tap $box2; sleep 2
    for ch in س س خ س خ و ن; do typechar "$ch"; sleep 1; done
    sleep 3
  fi
  $ADB exec-out screencap -p > $OUT/directory-$v.png; say "SHOT directory-$v bytes=$(stat -c%s $OUT/directory-$v.png 2>/dev/null)"
  $ADB logcat -d -s DYD 2>/dev/null | sed "s/^/[$v] /" >> $OUT/timings.txt
  say "SEARCHLINES $($ADB logcat -d -s DYD 2>/dev/null | grep -c 'search')"
}

$ADB install -r ci/sana/ADBKeyboard.apk >> $LOG 2>&1; say "ADBKB-INSTALL exit=$?"
# run 1 ran `ime enable` the moment install returned and the package manager had not registered the
# service yet: "Unknown input method". Wait for the package to appear before touching the IME list.
for i in $(seq 1 15); do
  P=$($ADB shell pm list packages 2>/dev/null | grep -c adbkeyboard)
  [ "$P" != "0" ] && break
  sleep 2
done
say "PKG-ADBKEYBOARD $($ADB shell pm list packages 2>/dev/null | grep -i adbkeyboard | tr -d '\r') after $i tries"
say "IMES $($ADB shell ime list -s 2>/dev/null | tr '\n' ' ' | tr -d '\r')"
$ADB shell ime enable com.android.adbkeyboard/com.android.adbkeyboard.AdbIME 2>&1 | tr -d '\r' | sed 's/^/IME-ENABLE /' >> $LOG
$ADB shell ime set com.android.adbkeyboard/com.android.adbkeyboard.AdbIME 2>&1 | tr -d '\r' | sed 's/^/IME-SET /' >> $LOG
sleep 4
say "IME-DEFAULT $($ADB shell settings get secure default_input_method 2>/dev/null | tr -d '\r')"

run_one 2.14 https://github.com/omegalampo7-ops/discover-your-disease/releases/download/v2.14/discover-your-disease-2.14.apk
run_one 2.15 https://github.com/omegalampo7-ops/discover-your-disease/releases/download/v2.15/discover-your-disease-2.15.apk

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan dyd-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/*.png . 2>/dev/null; cp $OUT/timings.txt . 2>/dev/null; cp $LOG ./bench.log 2>/dev/null
git add -A; git commit -qm bench; git push -f origin dyd-out > $OUT/push.log 2>&1
say "PUSH $(tail -1 $OUT/push.log)"
