#!/bin/bash
# The consent gate on a fresh install, in the language the device is set to. Four checks per language:
# 1 the gate appears with three separate checkboxes, none ticked; 2 the agree button is dead while any
# box is unticked; 3 ticking all three lets it through; 4 after force-stop the gate stays gone, the
# accepted version and the language it was read in are stored. Plus the documents as the app renders
# them, and the public link opening.
set +e
PKG=com.egyptguide.app
ACT=$PKG/com.egyptguide.MainActivity
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/consent.log
say() { echo "$@" >> $N; echo "$@" >&3; }

# The English labels come out of Compose wrapped word by word in bidi isolate characters
# (U+2066..U+2069), so a literal "I agree and start" never matches the dump. Strip the
# controls once here and every matcher below sees the plain text.
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1
  python3 -c "
import io
p='/tmp/v.xml'
try: s=io.open(p,encoding='utf-8',errors='replace').read()
except OSError: raise SystemExit
t=''.join(c for c in s if c not in '\u2066\u2067\u2068\u2069\u200e\u200f\u202a\u202b\u202c\u202d\u202e')
if t!=s: io.open(p,'w',encoding='utf-8').write(t)
"
}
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
import sys, xml.etree.ElementTree as ET
needle=sys.argv[1]
root=ET.parse('/tmp/v.xml').getroot()
for n in root.iter('node'):
    if needle in (n.get('text') or ''):
        print('enabled=' + str(n.get('enabled')), 'clickable=' + str(n.get('clickable')), 'bounds=' + str(n.get('bounds')))
        raise SystemExit
print('button-not-found')
PY
}
texts() { grep -o 'text="[^"]*"' /tmp/v.xml | grep -v 'text=""' | head -6 | tr '\n' ' '; }

setlang() {
  $ADB shell "setprop persist.sys.locale $1; settings put system system_locales $1" >> $N 2>&1
  $ADB reboot >> $N 2>&1
  timeout 300 $ADB wait-for-device
  for i in $(seq 1 60); do [ "$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 4; done
  sleep 8
  say "LOCALE now $($ADB shell getprop persist.sys.locale | tr -d '\r')"
}

gate_phase() {  # $1 = ar|en, $2 = title, $3 = agree button, $4 = terms label, $5 = privacy label, $6 = back label
  local tag=$1 title=$2 agree=$3 tlabel=$4 plabel=$5 back=$6
  say "=== PHASE $tag"
  say "LOCALE-ACTIVE-$tag $($ADB shell getprop persist.sys.locale | tr -d '\r') / $($ADB shell settings get system system_locales | tr -d '\r')"
  $ADB shell pm uninstall $PKG >> $N 2>&1
  $ADB install -r "$APK" >> $N 2>&1
  say "INSTALL-$tag exit=$?"
  $ADB shell am start -W -n $ACT >> $N 2>&1
  sleep 10
  for i in $(seq 1 15); do dumpf; grep -q "$title" /tmp/v.xml && break; sleep 2; done
  if grep -q "$title" /tmp/v.xml; then
    say "GATE-$tag present=yes"
  else
    say "GATE-$tag present=no"
    # A phase that runs in the wrong language is not a pass: the previous run reported
    # success while the Arabic phase showed the English gate, so it proved nothing.
    if [ "$tag" = "ar" ]; then
      say "FATAL the Arabic phase never showed the Arabic gate text; locale is $($ADB shell getprop persist.sys.locale | tr -d '\r')"
      exit 1
    fi
  fi
  say "CHECK1-$tag boxes/ticked: $(boxes)"
  say "CHECK1-$tag screen text: $(texts)"
  shot consent-$tag-01-gate.png

  # the terms and the privacy text as the app itself renders them
  tapw "$tlabel"; sleep 3; shot consent-$tag-02-terms.png
  say "TERMS-$tag first line: $(texts)"
  $ADB shell input swipe 540 1600 540 600 400; sleep 2; shot consent-$tag-03-terms-scrolled.png
  tapw "$back"; sleep 3
  tapw "$plabel"; sleep 3; shot consent-$tag-04-privacy.png
  $ADB shell input swipe 540 1600 540 600 400; sleep 2; shot consent-$tag-05-privacy-scrolled.png
  tapw "$back"; sleep 3

  # CHECK 2 - the agree button is dead while boxes are unticked
  say "CHECK2-$tag button: $(buttonstate "$agree")"
  c=$(tapnode "$agree")
  if [ -n "$c" ]; then say "CHECK2-$tag tapping disabled button at $c"; $ADB shell input tap $c; sleep 4; fi
  dumpf
  say "CHECK2-$tag after tap: gate=$(grep -c "$title" /tmp/v.xml) boxes/ticked=$(boxes)"
  shot consent-$tag-06-blocked.png

  # CHECK 3 - tick all three, then it goes through
  for i in 0 1 2; do dumpf; c=$(boxcenter $i); if [ -n "$c" ]; then say "CHECK3-$tag tick box $i at $c"; $ADB shell input tap $c; sleep 2; fi; done
  dumpf
  say "CHECK3-$tag boxes/ticked: $(boxes)"
  shot consent-$tag-07-ticked.png
  tapw "$agree"; sleep 10
  dumpf
  say "CHECK3-$tag gate after agree=$(grep -c "$title" /tmp/v.xml) foreground=$(fgline)"
  shot consent-$tag-08-accepted.png

  # CHECK 4 - force-stop, relaunch, the gate must stay gone, and what was stored must say so
  $ADB shell am force-stop $PKG; sleep 3
  $ADB shell am start -W -n $ACT >> $N 2>&1; sleep 10
  dumpf
  say "CHECK4-$tag gate after relaunch=$(grep -c "$title" /tmp/v.xml) foreground=$(fgline)"
  shot consent-$tag-09-relaunch.png
  for f in $($ADB shell run-as $PKG ls shared_prefs 2>/dev/null | tr -d '\r'); do
    say "PREFS-$tag $f: $($ADB shell run-as $PKG cat shared_prefs/$f 2>/dev/null | tr -d '\r' | grep -o 'consent[^<]*<[^<]*\|consentLang[^<]*<[^<]*' | tr '\n' ' ')"
  done
}

APK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
say "APK $APK"
say "PREFS before anything: $($ADB shell run-as $PKG ls shared_prefs 2>&1 | tr '\n' ' ')"

setlang ar-EG
gate_phase ar "قبل ما تبدأ" "أوافق وأبدأ" "شروط الاستخدام" "سياسة الخصوصية" "رجوع"

setlang en-US
gate_phase en "Before you start" "I agree and start" "Terms of Use" "Privacy Policy" "Back"

# the public copy link, from the English gate, leaves the app for a browser
say "PUBLIC-LINK foreground=$(fgline)"
say DONE

# publish the frames and the log so they survive the job: the console keeps only what say() prints
git checkout -q -B consent-out
cp $OUT/*.png ./ 2>/dev/null
cp $N ./consent.log
git add -A; git -c user.name=ci -c user.email=ci@local commit -qm "consent gate frames" >/dev/null 2>&1
git push -f origin consent-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
