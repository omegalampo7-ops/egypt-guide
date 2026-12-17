#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Egypt guide app tour: installs the PUBLISHED release APK, walks the screens with uiautomator,
# and captures a screenshot per screen. Every step also dumps the visible text so a wrong tap is
# visible in the log instead of being guessed at.
#
# Hard rules learned the expensive way:
#  - a screenshot showing the Android launcher is a FAILED test, not a passed one, so the script
#    proves which activity is on screen before it shoots;
#  - pressing BACK exits the app, so the walk never uses keyevent 4;
#  - the app must be checked in Arabic too, because its audience is Egyptian.
set +e
# One-question tours switch the harness to a short script: ci/softdelete-only asks only whether a
# deleted post keeps other people's replies.
if [ -f ci/softdelete-only ]; then ADB="${ADB:-adb}" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/softdelete-proof.sh; echo "SOFTDELETE DONE" >&3; exit 0; fi
PKG=com.egyptguide.app
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/eg-tour.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 3; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  echo "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }
fgact(){ tadb shell dumpsys activity activities 2>/dev/null | grep -m1 -E 'mResumedActivity|topResumedActivity' | sed 's/^ *//'; }

# tap the first node whose text contains $1
tap_text(){
  dumpui > /tmp/ui.xml
  local xy
  xy=$(python3 /tmp/tapfind.py "$1" /tmp/ui.xml)
  if [ -n "$xy" ]; then tadb shell input tap $xy; say "TAP '$1' at $xy"; return 0; fi
  say "TAP '$1' NOT FOUND"; return 1
}
# tick every consent box: Compose only exposes the box itself as checkable, so take the y of each
# agreement label and tap the box beside it (left in English, right in Arabic).
tick_all(){
  # The agreement labels are plain text nodes whose row is toggleable, so tap the label of each
  # agreement line (every line that says "I agree" / "أوافق" except the start button). The layout does
  # not move when a box toggles, so one dump is enough.
  dumpui > /tmp/ui.xml
  python3 /tmp/agreerows.py /tmp/ui.xml > /tmp/pts.txt
  say "AGREE ROWS: $(wc -l < /tmp/pts.txt)"
  while read -r x y; do
    [ -n "$x" ] && { tadb shell input tap "$x" "$y" </dev/null; say "TICK at $x,$y"; sleep 1; }
  done < /tmp/pts.txt
}
# tap the widest clickable node that carries text: the primary button on any screen
tap_primary(){ dumpui > /tmp/ui.xml
  local xy
  xy=$(python3 /tmp/primaryfind.py /tmp/ui.xml)
  if [ -n "$xy" ]; then tadb shell input tap $xy; say "PRIMARY at $xy"; else say "PRIMARY NOT FOUND"; fi
}

cat > /tmp/agreerows.py <<'PYEOF'
import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'<node[^>]*>', xml):
    tag=m.group(0)
    t=re.search(r'text="([^"]*)"', tag)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if not t or not b: continue
    txt=t.group(1)
    for ch in ('\u2066','\u2067','\u2068','\u2069'): txt=txt.replace(ch,'')
    agree = txt.startswith('I agree') or txt.startswith('\u0623\u0648\u0627\u0641\u0642')
    start = ('start' in txt) or ('\u0648\u0623\u0628\u062f\u0623' in txt)
    if agree and not start:
        x1,y1,x2,y2=map(int,b.groups()); print((x1+x2)//2,(y1+y2)//2)
PYEOF
cat > /tmp/tapfind.py <<'PYEOF'
import re,sys
needle=sys.argv[1]
try: xml=open(sys.argv[2],encoding='utf-8',errors='ignore').read()
except Exception: print(''); raise SystemExit
for m in re.finditer(r'<node[^>]*>', xml):
    tag=m.group(0)
    t=re.search(r'text="([^"]*)"', tag)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if not t or not b: continue
    if needle in t.group(1):
        x1,y1,x2,y2=map(int,b.groups())
        print(f'{(x1+x2)//2} {(y1+y2)//2}'); raise SystemExit
print('')
PYEOF

cat > /tmp/geotick.py <<'PYEOF'
import re,sys
# The consent rows are the last three long text nodes above the primary button. Matching by text
# breaks in the other language, so this matches by where the rows sit instead.
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
nodes=[]
for m in re.finditer(r'<node[^>]*>', xml):
    tag=m.group(0)
    t=re.search(r'text="([^"]*)"', tag)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if not t or not b: continue
    txt=t.group(1).replace('\u2068','').replace('\u2069','').strip()
    x1,y1,x2,y2=map(int,b.groups())
    nodes.append((txt,x1,y1,x2,y2))
btn=None
for txt,x1,y1,x2,y2 in nodes:
    low=txt.lower()
    if 'i agree and start' in low or '\u0623\u0648\u0627\u0641\u0642 \u0648\u0623\u0628\u062f\u0623' in txt:
        btn=(x1,y1,x2,y2); break
if btn is None:
    cands=[n for n in nodes if len(n[0])<=40 and n[2]>800]
    if cands: btn=max(cands,key=lambda n:(n[3]-n[1]))
if btn is None: raise SystemExit
by=(btn[1]+btn[3])//2
rows=[n for n in nodes if len(n[0])>12 and ((n[2]+n[4])//2)<by]
rows.sort(key=lambda n:(n[2]+n[4])//2)
for txt,x1,y1,x2,y2 in rows[-3:]:
    print((x1+x2)//2,(y1+y2)//2)
PYEOF
cat > /tmp/labeltick.py <<'PYEOF'
import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
m=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml)
W=int(m.group(3)) if m else 1080
for m in re.finditer(r'<node[^>]*>', xml):
    tag=m.group(0)
    t=re.search(r'text="([^"]*)"', tag)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if not t or not b: continue
    txt=t.group(1)
    if ('I agree' in txt) or ('\u0623\u0648\u0627\u0641\u0642' in txt):
        x1,y1,x2,y2=map(int,b.groups())
        yc=(y1+y2)//2
        print(117, yc) if 'I agree' in txt else print(W-117, yc)
PYEOF
cat > /tmp/tickfind.py <<'PYEOF'
import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'<node[^>]*>', xml):
    tag=m.group(0)
    if 'checkable="true"' in tag and 'checked="false"' in tag:
        b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
        if b:
            x1,y1,x2,y2=map(int,b.groups()); print((x1+x2)//2,(y1+y2)//2)
PYEOF

cat > /tmp/primaryfind.py <<'PYEOF'
import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
best=None
for m in re.finditer(r'<node[^>]*>', xml):
    tag=m.group(0)
    if 'clickable="true"' not in tag: continue
    t=re.search(r'text="([^"]*)"', tag)
    b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if not t or not t.group(1).strip() or not b: continue
    x1,y1,x2,y2=map(int,b.groups()); w=x2-x1
    if best is None or w>best[0]: best=(w,(x1+x2)//2,(y1+y2)//2)
print(f"{best[1]} {best[2]}" if best else "")
PYEOF

say "TOUR start $(date -u +%H:%M:%S)"
tadb start-server >/dev/null 2>&1
say "DEVICES: $(tadb devices | tr '\n' ' ')"
say "BOOT completed=$(tadb shell getprop sys.boot_completed | tr -d '\r') sdk=$(tadb shell getprop ro.build.version.sdk | tr -d '\r')"

APK=/tmp/eg-release.apk
TAG=$(cat ci/apk-tag 2>/dev/null | tr -d "[:space:]"); [ -z "$TAG" ] && TAG=store-apk
say "APK TAG: $TAG"
ASSET=egypt-guide-release.apk; [ "$TAG" = latest-apk ] && ASSET=egypt-guide.apk
curl -sL -o "$APK" "https://github.com/omegalampo7-ops/egypt-guide/releases/download/$TAG/$ASSET"
say "APK bytes=$(stat -c%s "$APK" 2>/dev/null||echo 0) sha256=$(sha256sum "$APK" 2>/dev/null | cut -c1-16)"
tadb uninstall $PKG >/dev/null 2>&1
tadb install -r "$APK" > "$OUT/install.txt" 2>&1
say "INSTALL: $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 300)"
say "PKG listed: $(tadb shell pm list packages 2>/dev/null | grep -c "$PKG")"
tadb logcat -c >/dev/null 2>&1
tadb shell am start -W -n $PKG/com.egyptguide.MainActivity > "$OUT/amstart.txt" 2>&1
say "AMSTART: $(tr '\n' ' ' < "$OUT/amstart.txt" | tail -c 300)"
sleep 12

FG=$(fgact); say "FG: $FG"
case "$FG" in
  *"$PKG"*) say "FOREGROUND ok - the app is on screen" ;;
  *) say "FOREGROUND FAIL - the app is NOT on screen, so every shot below is worthless"
     tadb logcat -d 2>/dev/null | grep -iE "egyptguide|AndroidRuntime|FATAL" | tail -40 > "$OUT/crash.txt"
     say "CRASH: $(tail -c 600 "$OUT/crash.txt" | tr '\n' ' ')"
     shot "$OUT/e-00-not-the-app.png"
     cd $GITHUB_WORKSPACE
     git config user.name "ci"; git config user.email "ci@example.com"
     git checkout --orphan t-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
     cp "$OUT"/e-*.png . 2>/dev/null; cp "$LOG" . 2>/dev/null; cp "$OUT"/crash.txt . 2>/dev/null
     git add -A; git commit -qm "egypt guide tour: app did not come to the foreground" >/dev/null 2>&1
     git push -f origin t-out > "$OUT/push.log" 2>&1
     say "PUSH $(cat "$OUT/push.log" | tail -c 200)"
     exit 1 ;;
esac

# ---- English pass (device locale is English) ---------------------------------
dumpui > "$OUT/ui-gate.xml"
shot "$OUT/e-01-gate.png"; say "TEXTS gate: $(texts)"

# The first screen is the consent gate. Its button stays disabled until every box is ticked.
tick_all; sleep 2; shot "$OUT/e-02-gate-ticked.png"
tap_text "I agree and start" || tap_text "أوافق" || tap_primary; sleep 9; shot "$OUT/e-03-after-gate.png"; say "TEXTS after-gate: $(texts)"

# consent must be remembered: kill the app and bring it back, the gate must not return
tadb shell am force-stop $PKG >/dev/null 2>&1; sleep 3
tadb shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 10
shot "$OUT/e-04-relaunch.png"; say "TEXTS relaunch: $(texts)"

# whatever the app opened on: try the guide directory, then a filter, then registration, then about
tap_text "دليل" || tap_text "مرشد" || tap_text "Directory" || tap_text "Guides"
sleep 6; shot "$OUT/e-05-catalog.png"; say "TEXTS catalog: $(texts)"
tap_text "القاهرة" || tap_text "Cairo"
sleep 5; shot "$OUT/e-06-filter.png"; say "TEXTS filter: $(texts)"
tap_text "أنا مرشد" || tap_text "سجّل" || tap_text "I am a guide" || tap_text "Register"
sleep 6; shot "$OUT/e-07-register.png"; say "TEXTS register: $(texts)"
tap_text "عن التطبيق" || tap_text "المزيد" || tap_text "About" || tap_text "Settings"
sleep 5; shot "$OUT/e-08-about.png"; say "TEXTS about: $(texts)"

# Deleting a guide profile must not take other people's replies with it
# (db/20261217-soft-delete-posts.sql). The tombstone post is the newest one in the feed.
tap_text "Community"; sleep 6
shot "$OUT/e-09-community.png"; say "TEXTS en-community: $(texts)"
if texts | grep -q "This post was deleted"; then say "PASS en deleted post shows the tombstone"; else say "FAIL en deleted post shows the tombstone"; fi
tap_text "Replies"; sleep 5
shot "$OUT/e-10-replies.png"; say "TEXTS en-replies: $(texts)"
if texts | grep -q "TEST reply by someone else"; then say "PASS en the other person's reply is still visible"; else say "FAIL en the other person's reply is still visible"; fi
say "EN FG: $(fgact)"

# ---- Arabic pass -------------------------------------------------------------
# The app is for Egyptian guides and tourists. If the device is Arabic and the app is still
# English, the app has no Arabic strings, and that is a defect worth seeing in a screenshot.
say "AR PASS start"
tadb shell pm clear $PKG >/dev/null 2>&1
tadb root >/dev/null 2>&1; sleep 3
tadb shell "setprop persist.sys.locale ar-EG" >/dev/null 2>&1
tadb shell "setprop ctl.restart zygote" >/dev/null 2>&1
sleep 30
say "AR LOCALE: $(tadb shell getprop persist.sys.locale | tr -d '\r')"
tadb shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
sleep 14
shot "$OUT/a-01-gate.png"; say "TEXTS ar-gate: $(texts)"
tick_all; sleep 2; shot "$OUT/a-02-ticked.png"
tap_text "I agree and start" || tap_text "أوافق" || tap_primary; sleep 9; shot "$OUT/a-03-after-gate.png"; say "TEXTS ar-after-gate: $(texts)"
tap_text "التالي" || tap_text "Next" || tap_text "متابعة" || tap_primary; sleep 8; shot "$OUT/a-04-next.png"; say "TEXTS ar-next: $(texts)"

say "AR FG: $(fgact)"

tadb logcat -d > "$OUT/eg-tour-logcat.txt" 2>/dev/null

# publish the shots: the tour exits before the harness's own push step, so it pushes them itself
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan t-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/*.png . 2>/dev/null
cp "$LOG" . 2>/dev/null
cp "$OUT"/install.txt "$OUT"/amstart.txt . 2>/dev/null
cp "$OUT"/*.xml . 2>/dev/null
git add -A; git commit -qm "egypt guide tour" >/dev/null 2>&1
git push -f origin t-out > "$OUT/push.log" 2>&1
say "PUSH $(cat "$OUT/push.log" | tail -c 200)"
say "FILES: $(ls *.png 2>/dev/null | wc -l) shots, log $(stat -c%s "$LOG" 2>/dev/null) bytes"
say "EG-TOUR DONE"
