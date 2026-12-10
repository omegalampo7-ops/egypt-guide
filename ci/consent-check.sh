#!/bin/bash
# The consent gate on a fresh install of the published build, checked on the emulator:
# 1 the gate appears with three separate checkboxes, none ticked; 2 the agree button is dead while any
# box is unticked; 3 ticking all three lets it through; 4 after force-stop the gate stays gone and the
# accepted version is stored. Plus the terms text as the app renders it, and the public link opening.
set +e
PKG=com.egyptguide.app
ACT=$PKG/com.egyptguide.MainActivity
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/consent.log
say() { echo "$@" >> $N; echo "$@" >&3; }

dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; if [ "$(stat -c%s $OUT/$1 2>/dev/null || echo 0)" -lt 20000 ]; then $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png $OUT/$1 >/dev/null 2>&1; fi; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
fgline() { $ADB shell dumpsys window 2>/dev/null | grep -E 'mCurrentFocus' | head -1 | tr -d '\r'; }
fgpkg() { fgline | sed -n 's/.*u0 \([^ /]*\)\/.*/\1/p'; }
boxes() { python3 - <<'PY'
import xml.etree.ElementTree as ET
root=ET.parse('/tmp/v.xml').getroot()
b=[n for n in root.iter('node') if n.get('checkable')=='true']
print(len(b), sum(1 for n in b if n.get('checked')=='true'))
PY
}
tapnode() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle in v:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
print('')
PY
}
tapw() { local i c; for i in 1 2 3; do dumpf; c=$(tapnode "$1"); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; say "MISS $1"; return 1; }
boxcenter() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
want=int(sys.argv[1]); i=0
root=ET.parse('/tmp/v.xml').getroot()
for n in root.iter('node'):
    if n.get('checkable')=='true':
        if i==want:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2, (b[1]+b[3])//2); raise SystemExit
        i+=1
print('')
PY
}
buttonstate() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
root=ET.parse('/tmp/v.xml').getroot()
for n in root.iter('node'):
    if needle in (n.get('text') or ''):
        print('enabled=' + str(n.get('enabled')), 'clickable=' + str(n.get('clickable')), 'class=' + str(n.get('class')), 'bounds=' + str(n.get('bounds')))
        raise SystemExit
print('button-not-found')
PY
}

APK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
say "APK $APK"
$ADB shell pm uninstall $PKG >> $N 2>&1
$ADB install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"
say "PREFS before first launch: $($ADB shell run-as $PKG ls shared_prefs 2>&1 | tr '\n' ' ')"

$ADB shell am start -W -n $ACT >> $N 2>&1
sleep 8
for i in $(seq 1 15); do dumpf; grep -q 'قبل ما تبدأ' /tmp/v.xml && break; sleep 2; done
grep -q 'قبل ما تبدأ' /tmp/v.xml && say "GATE-PRESENT yes" || say "GATE-PRESENT no"

# CHECK 1 - three separate boxes, none ticked
say "CHECK1 boxes/ticked: $(boxes)"
shot consent-01-gate.png

# the terms text as the app renders it, before scrolling and after
shot consent-02-terms-top.png
SIZE=$($ADB shell wm size | tr -d '\r' | sed 's/.*: //'); W=${SIZE%x*}; H=${SIZE#*x}
$ADB shell input swipe $((W/2)) $((H*2/5)) $((W/2)) $((H/5)) 400; sleep 2
shot consent-03-terms-scrolled.png

# the public terms link: does it leave the app for the browser
tapw "الشروط وسياسة الخصوصية"; sleep 6
say "PUBLIC-LINK foreground=$(fgline)"
shot consent-04-public-link.png
$ADB shell input keyevent 4; sleep 4
$ADB shell am start -W -n $ACT >/dev/null 2>&1; sleep 5
for i in $(seq 1 10); do dumpf; grep -q 'قبل ما تبدأ' /tmp/v.xml && break; sleep 2; done

# CHECK 2 - the agree button is dead while boxes are unticked
say "CHECK2 button: $(buttonstate 'أوافق وأبدأ')"
c=$(tapnode "أوافق وأبدأ")
if [ -n "$c" ]; then say "CHECK2 tapping disabled button at $c"; $ADB shell input tap $c; sleep 4; fi
dumpf
say "CHECK2 after tap: gate=$(grep -c 'قبل ما تبدأ' /tmp/v.xml) boxes/ticked=$(boxes)"
shot consent-05-blocked.png

# CHECK 3 - tick all three, then it goes through
for i in 0 1 2; do dumpf; c=$(boxcenter $i); if [ -n "$c" ]; then say "CHECK3 tick box $i at $c"; $ADB shell input tap $c; sleep 2; fi; done
dumpf
say "CHECK3 boxes/ticked: $(boxes)"
shot consent-06-ticked.png
tapw "أوافق وأبدأ"; sleep 10
dumpf
say "CHECK3 gate after agree: $(grep -c 'قبل ما تبدأ' /tmp/v.xml) foreground=$(fgline)"
shot consent-07-accepted.png

# CHECK 4 - force-stop, relaunch, the gate must stay gone, and the version must be stored
$ADB shell am force-stop $PKG; sleep 3
$ADB shell am start -W -n $ACT >> $N 2>&1; sleep 10
dumpf
say "CHECK4 gate after relaunch: $(grep -c 'قبل ما تبدأ' /tmp/v.xml) foreground=$(fgline)"
shot consent-08-relaunch.png
say "CHECK4 prefs files: $($ADB shell run-as $PKG ls shared_prefs 2>&1 | tr '\n' ' ')"
for f in $($ADB shell run-as $PKG ls shared_prefs 2>/dev/null | tr -d '\r'); do
  say "PREFS $f: $($ADB shell run-as $PKG cat shared_prefs/$f 2>/dev/null | tr -d '\r' | grep -o 'consent[^<]*<[^<]*' | tr '\n' ' ')"
done
say DONE
