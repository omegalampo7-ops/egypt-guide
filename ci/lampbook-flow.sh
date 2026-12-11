#!/bin/bash
# LampBook 2.7 on a real screen: does the app read the live feed, and does the embed play inside the app?
set +e
OUT=/tmp/lb; rm -rf $OUT; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/lb.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }
focus() { $ADB shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' | tr -d '\r'; }
shot() { $ADB exec-out screencap -p > $OUT/$1.png 2>/dev/null; say "SHOT $1 bytes=$(stat -c%s $OUT/$1.png 2>/dev/null)"; }

$ADB uninstall com.omegasong.lampbook >/dev/null 2>&1
$ADB install -r ci/sana/lampbook.apk >> $LOG 2>&1; say "INSTALL exit=$?"
say "PING-IP $($ADB shell ping -c 2 -W 2 8.8.8.8 2>&1 | tail -2 | tr '\n' ' ' | tr -d '\r')"
say "PING-HOST $($ADB shell ping -c 2 -W 2 raw.githubusercontent.com 2>&1 | tail -2 | tr '\n' ' ' | tr -d '\r')"
say "DNS $($ADB shell getprop net.dns1 2>/dev/null | tr -d '\r')"
$ADB logcat -c >/dev/null 2>&1
# أداة التشخيص: التطبيق يتفتح بـlampwatch فيفتح المشغل على الفيديو ده لوحده (من غير أي دوس بإحداثيات)
$ADB shell am start -n com.omegasong.lampbook/.Main --es lampwatch 9TSBMaDim6A >/dev/null 2>&1
GAME=0
for i in $(seq 1 10); do
  sleep 4
  case "$(focus)" in *lampbook*) GAME=1; break;; esac
done
say "FOCUS $GAME $(focus)"
sleep 22
say "FOCUS-AFTER-PLAY $(focus)"
shot 03-watch
say "WATCHLINE $($ADB logcat -d -s LAMPBOOK-WATCH 2>/dev/null | tail -2 | tr '\n' ' ')"
say "FEED-LINE $($ADB logcat -d -s LAMPBOOK-FEED 2>/dev/null | tail -1)"
say "IFRAME $($ADB logcat -d -s LampBookWeb 2>/dev/null | grep -iE 'youtube|embed|ytimg|nocookie' | tail -8 | tr '\n' ' ')"
say "WEB-ERR $($ADB logcat -d -s LampBookWeb 2>/dev/null | grep -iE 'error|refused|blocked' | tail -4 | tr '\n' ' ')"
$ADB logcat -d 2>/dev/null | grep -i -m5 -E 'FATAL|ANR' | tr '\n' ' ' | sed 's/^/CRASH /' >> $LOG

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan lampbook-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/*.png . 2>/dev/null; cp $LOG ./lb.log 2>/dev/null; cp $OUT/panel.xml . 2>/dev/null
git add -A; git commit -qm lampbook; git push -f origin lampbook-out > $OUT/push.log 2>&1
say "PUSH $(tail -1 $OUT/push.log)"
