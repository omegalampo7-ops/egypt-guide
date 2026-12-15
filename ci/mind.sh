#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# The Mindustry Arabic 0.3.1 main menu, on a real screen: the four buttons read out of the dump, and a
# frame of the menu. Nothing else runs in this pass.
set +e
OUT=/tmp/mind; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/mind.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }
focus() { $ADB shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' | tr -d '\r'; }
dumpf() { $ADB shell uiautomator dump /sdcard/m.xml >/dev/null 2>&1; $ADB shell cat /sdcard/m.xml > /tmp/m.xml 2>&1; }
texts() { dumpf; python3 - <<'PYX'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/m.xml').getroot()
except Exception: print('unreadable'); raise SystemExit
out=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if t: out.append(t)
print(' | '.join(out)[:600] or 'EMPTY SCREEN')
PYX
}

APK_URL=https://github.com/omegalampo7-ops/Arabicization-Games/releases/download/mindustry-ar-0.3.1/mindustry-ar-0.3.1.apk
curl -sL -o /tmp/mind.apk "$APK_URL"
say "APK bytes=$(stat -c%s /tmp/mind.apk 2>/dev/null) sha256=$(sha256sum /tmp/mind.apk 2>/dev/null | cut -c1-16)"
$ADB install -r /tmp/mind.apk >> $LOG 2>&1; say "INSTALL exit=$?"
PKG=$($ADB shell pm list packages 2>/dev/null | grep -i -E 'mindustry|anuke' | head -1 | sed 's/package://' | tr -d '\r')
say "PKG $PKG"
ACT=$($ADB shell cmd package resolve-activity --brief "$PKG" 2>/dev/null | tail -1 | tr -d '\r')
say "ACTIVITY $ACT"
$ADB root >/dev/null 2>&1; sleep 3; $ADB wait-for-device
$ADB shell am start -n "$ACT" >/dev/null 2>&1; sleep 25
say "FOCUS $(focus)"
# the fullscreen hint ("Viewing full screen / Got it") sits over the game until it is dismissed, and it
# is what the first run photographed (2026-12-10). Tap its button, then wait for the game to own the window.
tapword() {
  local c
  dumpf
  c=$(python3 - "$1" <<'PYX'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/m.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle in v:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PYX
)
  [ -n "$c" ] && { say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 2; }
}
for i in 1 2 3 4; do
  f=$(focus)
  case "$f" in
    *ImmersiveModeConfirmation*) say "HINT $f"; tapword "Got it"; sleep 3;;
    *permissioncontroller*) say "PERM $f"; $ADB shell input keyevent 66; sleep 3;;
    *) break;;
  esac
done
say "FOCUS3 $(focus)"
sleep 5
# a system window in front is a step, not the end
for i in 1 2 3; do
  f=$(focus)
  case "$f" in
    *permissioncontroller*|*GrantPermissions*) $ADB shell input keyevent 66; sleep 3;;
    *) break;;
  esac
done
sleep 8
say "FOCUS2 $(focus)"
$ADB exec-out screencap -p > $OUT/mind-menu.png; say "FRAME bytes=$(stat -c%s $OUT/mind-menu.png 2>/dev/null)"
say "TEXTS $(texts)"
$ADB logcat -d 2>/dev/null | grep -i -m8 -E "FATAL|AndroidRuntime|Exception" | tr '\n' ' ' | sed 's/^/LOGCAT /' >> $LOG

# The menu is English because the game follows the device language, and this emulator is en-US. A phone
# set to Arabic should open it in Arabic; that is the question, so the device locale is switched and the
# app is opened again. Both frames are kept: before and after.
$ADB exec-out screencap -p > $OUT/menu-before.png; say "BEFORE bytes=$(stat -c%s $OUT/menu-before.png 2>/dev/null)"
$ADB root >/dev/null 2>&1; sleep 3; $ADB wait-for-device
say "LOCALE BEFORE $($ADB shell getprop persist.sys.locale | tr -d '\r') / $($ADB shell getprop ro.product.locale | tr -d '\r')"
$ADB shell "setprop persist.sys.locale ar-EG; setprop persist.sys.language ar; setprop persist.sys.country EG" >/dev/null 2>&1
$ADB reboot >/dev/null 2>&1; sleep 10
timeout 200 $ADB wait-for-device
for i in $(seq 1 60); do [ "$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 4; done
sleep 12
# After a locale switch the emulator can come back with the system UI hung: on 2026-12-10 an ANR dialog
# for com.android.systemui sat over the launcher and the game never got the window, so the "after" frame
# was a home screen. Anything in front is cleared, the game is cold-started, and the frame is taken only
# once the game owns the window.
tapq() {  # tap a button by its text; return 1 when that text is not on screen
  local c
  dumpf
  c=$(python3 - "$1" <<'PYX'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/m.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle in v:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PYX
)
  [ -z "$c" ] && return 1
  say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 2; return 0
}
clearfront() {  # return 0 only when the game owns the window
  local f i
  for i in 1 2 3 4 5 6; do
    f=$(focus)
    case "$f" in
      *"$PKG"*) return 0;;
      *"Not Responding"*|*"تستجيب"*)
        say "ANR $f"
        tapq "انتظار" || tapq "Wait" || { say "TAPFIX wait 765 1398"; $ADB shell input tap 765 1398; sleep 2; }
        sleep 4;;
      *ImmersiveModeConfirmation*) tapq "Got it" || $ADB shell input keyevent 4; sleep 2;;
      *permissioncontroller*) $ADB shell input keyevent 66; sleep 2;;
      *) say "FRONT $f"; sleep 4;;
    esac
  done
  return 1
}
say "LOCALE AFTER $($ADB shell getprop persist.sys.locale | tr -d '\r')"
for i in $(seq 1 45); do [ "$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 4; done
sleep 20
$ADB shell input keyevent 82 >/dev/null 2>&1; sleep 2
$ADB shell am force-stop "$PKG" >/dev/null 2>&1; sleep 3
OK=no
for try in 1 2 3; do
  $ADB shell am start -n "$ACT" >/dev/null 2>&1; sleep 30
  if clearfront; then OK=yes; break; fi
  say "RETRY $try focus=$(focus)"
  $ADB shell am force-stop "$PKG" >/dev/null 2>&1; sleep 5
done
say "FOCUS4 $(focus)"
say "ARABIC OWNED=$OK"
sleep 6
$ADB exec-out screencap -p > $OUT/menu-arabic.png; say "AFTER bytes=$(stat -c%s $OUT/menu-arabic.png 2>/dev/null)"
say "TEXTS-AR $(texts)"

git checkout -q -B mind-out
cp $OUT/mind-menu.png ./mind-menu.png 2>/dev/null
cp $OUT/menu-before.png ./mind-menu-before.png 2>/dev/null
cp $OUT/menu-arabic.png ./mind-menu-arabic.png 2>/dev/null
cp /tmp/m.xml ./mind-screen.xml 2>/dev/null
cp $LOG ./mind.log 2>/dev/null
git add -A; git -c user.name=ci -c user.email=ci@local commit -qm mind
git push -f origin mind-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
