#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# One screen, one claim: a post whose author deleted their profile is shown as a tombstone and the
# replies other people wrote under it are still readable (db/20261217-soft-delete-posts.sql).
# The tour is deliberately short: the long tour has its own steps, and a broken step there would
# hide the answer to this one question.
set +e
PKG=com.egyptguide.app
ADB="${ADB:-adb}"
OUT=/tmp/shots; mkdir -p "$OUT"
LOG="$OUT/softdelete.log"
exec 3>&1
exec > "$LOG" 2>&1
say(){ echo "$@" >&3; echo "$@"; }
tadb(){ timeout 90 "$ADB" "$@"; }
shot(){ tadb exec-out screencap -p > "$1" 2>/dev/null
  [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 5000 ] && { sleep 3; tadb exec-out screencap -p > "$1" 2>/dev/null; }
  say "SHOT $(basename "$1") bytes=$(stat -c%s "$1" 2>/dev/null||echo 0)"; }
dumpui(){ tadb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; tadb shell cat /sdcard/ui.xml 2>/dev/null; }
texts(){ dumpui | tr '<' '\n' | grep -o 'text="[^"]\+"' | sed 's/text="//;s/"$//' | tr '\n' '|'; }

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
tap_text(){
  dumpui > /tmp/ui.xml
  local xy
  xy=$(python3 /tmp/tapfind.py "$1" /tmp/ui.xml)
  if [ -n "$xy" ]; then tadb shell input tap $xy; say "TAP '$1' at $xy"; return 0; fi
  say "TAP '$1' NOT FOUND"; return 1
}

say "PROOF start $(date -u +%H:%M:%S)"
tadb wait-for-device
for i in $(seq 1 40); do
  [ "$(tadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break
  sleep 5
done
say "BOOT completed=$(tadb shell getprop sys.boot_completed | tr -d '\r')"
tadb install -r app/build/outputs/apk/debug/app-debug.apk > "$OUT/install.txt" 2>&1
say "INSTALL $(tr '\n' ' ' < "$OUT/install.txt" | tail -c 200)"
tadb shell pm clear $PKG >/dev/null 2>&1; sleep 2
# The notification prompt is a system dialog that would sit over the community screen. Grant the
# permission up front so it is never asked.
tadb shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
tadb shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 14
shot "$OUT/sd-01-gate.png"; say "TEXTS gate: $(texts)"

# consent gate: tick every agreement row, then start
dumpui > /tmp/ui.xml
python3 /tmp/agreerows.py /tmp/ui.xml > /tmp/pts.txt
say "AGREE ROWS $(wc -l < /tmp/pts.txt)"
while read -r x y; do [ -n "$x" ] && { tadb shell input tap "$x" "$y" </dev/null; sleep 1; }; done < /tmp/pts.txt
sleep 2
tap_text "I agree and start" || tap_text "أوافق وأبدأ"
sleep 10
shot "$OUT/sd-02-after-gate.png"; say "TEXTS after-gate: $(texts)"

# the app asks for a language once, before anything else
tap_text "English"; sleep 5
# picking a language can raise a system prompt (notifications) and needs its OK
for i in 1 2 3 4; do
  if texts | grep -q "Community"; then break; fi
  tap_text "OK" >/dev/null 2>&1
  tap_text "Allow" >/dev/null 2>&1
  sleep 4
done
shot "$OUT/sd-03-language.png"; say "TEXTS language: $(texts)"

tap_text "Community"; sleep 8
shot "$OUT/sd-04-community.png"; say "TEXTS community: $(texts)"
if texts | grep -q "This post was deleted"; then say "PASS en deleted post shows the tombstone"; else say "FAIL en deleted post shows the tombstone"; fi
tap_text "Replies"; sleep 6
shot "$OUT/sd-05-replies.png"; say "TEXTS replies: $(texts)"
if texts | grep -q "TEST reply by someone else"; then say "PASS en the other person's reply is still visible"; else say "FAIL en the other person's reply is still visible"; fi
say "PROOF done $(date -u +%H:%M:%S)"

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan sd-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp "$OUT"/*.png . 2>/dev/null
cp "$LOG" . 2>/dev/null
git add -A; git commit -qm "soft delete proof" >/dev/null 2>&1
git push -f origin sd-out > "$OUT/push.log" 2>&1
say "PUSH $(tail -c 200 "$OUT/push.log")"
