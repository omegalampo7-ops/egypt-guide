#!/bin/bash
# discover-your-disease: the same search function, driven with prepared Arabic text, letter by letter.
# adb cannot type Arabic and the ADBKeyboard IME does not register on Android 14, so the app takes a
# list in an intent extra and puts each string into the same EditText a person types into.
set +e
exec bash "$(dirname "$0")/dyd-review.sh"
OUT=/tmp/dyd2; rm -rf $OUT; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/bench.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }
focus() { $ADB shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' | tr -d '\r'; }
shot() { $ADB exec-out screencap -p > $OUT/$1.png 2>/dev/null; say "SHOT $1 bytes=$(stat -c%s $OUT/$1.png 2>/dev/null)"; }

$ADB uninstall com.lampo.discoverdisease >/dev/null 2>&1
$ADB install -r ci/sana/dyd-bench.apk >> $LOG 2>&1; say "INSTALL exit=$?"
$ADB logcat -c >/dev/null 2>&1
$ADB shell am start -n com.lampo.discoverdisease/.MainActivity --es dydbench "س,سن,سنا,سناب,سنابل,سخونية,كحة,صداع,حرارة,بطن,سعال,طفح,دوخة,قيء,إسهال,ألم,تعب" >/dev/null 2>&1
GAME=0
for i in $(seq 1 12); do sleep 4; case "$(focus)" in *discoverdisease*) GAME=1; break;; esac; done
say "FOCUS $GAME $(focus)"
sleep 10
# the disclaimer button is found in the view tree, not guessed: a blind tap at 540,1850 in run
# 48827071484 put the app in the background and the screenshot came out as the launcher
$ADB shell uiautomator dump /sdcard/d.xml >/dev/null 2>&1; $ADB shell cat /sdcard/d.xml > $OUT/d.xml 2>/dev/null
BTN=$(python3 - <<'PYX'
import re, xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/dyd2/d.xml').getroot()
except Exception: raise SystemExit
for n in root.iter('node'):
    t=(n.get('text') or '')+(n.get('content-desc') or '')
    if 'فهمت' in t:
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
PYX
)
say "DISCLAIMER-BTN ${BTN:-none}"
[ -n "$BTN" ] && $ADB shell input tap $BTN
sleep 3
shot 01-typed
sleep 45
shot 02-settled
say "CRASH-LINE $(grep -c 'FATAL EXCEPTION' $LOG)"
# a second and a third pass, one string each, so the screenshot after «سن» and «سناب» is the real result list
for w in "سن:03-res-sen" "سناب:04-res-senab"; do
  STR="${w%%:*}"; NAME="${w##*:}"
  $ADB shell am force-stop com.lampo.discoverdisease >/dev/null 2>&1; sleep 2
  $ADB shell am start -n com.lampo.discoverdisease/.MainActivity --es dydbench "$STR" >/dev/null 2>&1
  sleep 14
  $ADB shell uiautomator dump /sdcard/d.xml >/dev/null 2>&1; $ADB shell cat /sdcard/d.xml > $OUT/d.xml 2>/dev/null
  B2=$(python3 - <<PYX
import re, xml.etree.ElementTree as ET
try: root=ET.parse('$OUT/d.xml').getroot()
except Exception: raise SystemExit
for n in root.iter('node'):
    t=(n.get('text') or '')+(n.get('content-desc') or '')
    if 'فهمت' in t:
        b=[int(x) for x in re.findall(r'\\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
PYX
)
  [ -n "$B2" ] && $ADB shell input tap $B2
  sleep 8
  shot $NAME
  say "RESULT-$STR $(grep 'search "' $LOG | tail -1)"
done
$ADB logcat -d -s DYD 2>/dev/null | grep -E 'search "|dydbench' > $OUT/lines.txt
say "SEARCHLINES $(grep -c 'search "' $OUT/lines.txt)"
cat $OUT/lines.txt | sed 's/^/LINE /' >> $LOG
$ADB logcat -d 2>/dev/null | grep -i -m5 -E 'FATAL|ANR' | tr '\n' ' ' | sed 's/^/CRASH /' >> $LOG
# the app died right after the fourth string was set: keep the whole trace, not just the first line
$ADB logcat -d -s AndroidRuntime 2>/dev/null > $OUT/stack.txt
$ADB logcat -d 2>/dev/null | grep -A60 'FATAL EXCEPTION' >> $OUT/stack.txt
say "STACKBYTES $(stat -c%s $OUT/stack.txt 2>/dev/null)"
say "STACKFRAMES $(grep -c 'at com.lampo' $OUT/stack.txt 2>/dev/null)"
say "STACKTRACE $(head -3 $OUT/stack.txt | tr '\n' ' ')"
cp $OUT/stack.txt . 2>/dev/null

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan dyd-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/*.png . 2>/dev/null; cp $LOG ./bench.log 2>/dev/null; cp $OUT/lines.txt . 2>/dev/null; cp $OUT/stack.txt . 2>/dev/null
git add -A; git commit -qm bench2; git push -f origin dyd-out > $OUT/push.log 2>&1
say "PUSH $(tail -1 $OUT/push.log)"
