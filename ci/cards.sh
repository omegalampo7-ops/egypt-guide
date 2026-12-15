#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Twenty place cards photographed on the emulator: ten from the places that have a sourced description and
# ten from the places that do not, so the second kind is proven to open with something useful in it rather
# than an empty box. The debug build reads a place index from the launch intent (see MapScreen); the store
# build has no such path.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/cards.log
say() { echo "$@" >> $N; echo "$@" >&3; }
adb_() { timeout 40 $ADB "$@" ; }
dumpf() { adb_ shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; adb_ shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findnode() { python3 - "$1" "$2" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]; mode=sys.argv[2]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
exact=[]; part=[]; cls=[]
for n in root.iter('node'):
    b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    c=((b[0]+b[2])//2,(b[1]+b[3])//2)
    if mode=='class':
        if needle in (n.get('class') or ''): cls.append(c)
        continue
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if v == needle: exact.append(c)
        elif needle in v: part.append(c)
out = cls if mode=='class' else (exact or part)
print(*out[0]) if out else print('')
PY
}
tapw() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then adb_ shell input tap $c; sleep 2; say "TAP ok $1"; return 0; fi; sleep 1; done; say "MISS $1"; return 1; }
tapclass() { local i c; for i in 1 2 3; do dumpf; c=$(findnode "$1" class); if [ -n "$c" ]; then adb_ shell input tap $c; sleep 2; say "TAP class $1"; return 0; fi; sleep 1; done; say "MISS class $1"; return 1; }
shot() { adb_ exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
pushout() {
  cd "$GITHUB_WORKSPACE" || return 0
  git config user.name ci; git config user.email ci@example.com
  git checkout --orphan cards-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/card-*.png $OUT/cards.log . 2>/dev/null
  git add -A; git commit -qm cards >/dev/null 2>&1; git push -f origin cards-out > $OUT/push.log 2>&1
  say "PUSH exit=$?"
}
trap pushout EXIT

adb_ shell pm uninstall $PKG >/dev/null 2>&1
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
adb_ install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"

# Past the consent gate and into Arabic, once.
adb_ shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
sleep 8
tapclass "CheckBox"; sleep 1
tapw "I agree"; sleep 8
tapw "Don't allow" >/dev/null 2>&1; sleep 1
tapw "Allow" >/dev/null 2>&1; sleep 1
tapw "OK" >/dev/null 2>&1; sleep 2
tapw "EN"; sleep 3
tapw "العربية"; sleep 3
tapw "OK"; sleep 3
say "SETUP done"

# The list is read into an array first: an adb call inside the loop eats the rest of stdin otherwise,
# which is what left the first run with a single card.
CARDS=()
while read -r kind idx; do [ -n "$idx" ] && CARDS+=("$kind $idx"); done < ci/cards.txt
say "cards to shoot: ${#CARDS[@]}"
for line in "${CARDS[@]}"; do
  kind=${line% *}; idx=${line#* }
  adb_ shell am force-stop $PKG </dev/null >/dev/null 2>&1
  sleep 1
  adb_ shell am start -n $PKG/com.egyptguide.MainActivity --ei selPlace "$idx" </dev/null >/dev/null 2>&1
  sleep 9
  tapw "الخريطة" >/dev/null 2>&1 || tapw "Map" >/dev/null 2>&1
  sleep 9
  shot "card-$kind-$idx.png"
  dumpf; python3 - /tmp/v.xml "card-$kind-$idx" >> $N <<'PY'
import sys, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
t=[]
for n in root.iter('node'):
    s=(n.get('text') or '').strip()
    if s: t.append(s)
print(sys.argv[2]+' :: '+' | '.join(t[:14]))
PY
done
say DONE
