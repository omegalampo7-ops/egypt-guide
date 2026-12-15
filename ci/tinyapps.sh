#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Four itch pages carry 21 KB "apps". Install each one on a real emulator, open it, and record what the
# screen shows. This only looks; it edits nothing on itch.
set +e
OUT=/tmp/tiny; mkdir -p $OUT /tmp/tinyapk
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/tiny.log
say() { echo "$@" >> $N; echo "$@" >&3; }
dumpf() { $ADB shell uiautomator dump /sdcard/t.xml >/dev/null 2>&1; $ADB shell cat /sdcard/t.xml > /tmp/t.xml 2>&1; }
texts() { dumpf; python3 - <<'PY'
import xml.etree.ElementTree as ET
try: root=ET.parse('/tmp/t.xml').getroot()
except Exception: print('unreadable'); raise SystemExit
out=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if t: out.append(t)
print(' | '.join(out)[:500] or 'EMPTY SCREEN')
PY
}
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }

# slug upload_id label
LIST="kahraba|21229176|kahraba
khatma|21206803|khatma
qest|21240724|qest
zakat|21240978|zakat"

echo "$LIST" | while IFS='|' read -r slug uid label; do
  [ -z "$slug" ] && continue
  TOK=$(curl -s -o $OUT/$slug.html "https://omegalampo.itch.io/$slug"; grep -oE 'name="csrf_token" value="[^"]+"' $OUT/$slug.html | head -1 | sed 's/.*value="//;s/"$//')
  curl -s -c $OUT/ck_$slug -b $OUT/ck_$slug -o $OUT/dl_$slug.json -X POST --data-urlencode "csrf_token=$TOK" "https://omegalampo.itch.io/$slug/file/$uid"
  URL=$(python3 -c "import json;print(json.load(open('$OUT/dl_$slug.json'))['url'])" 2>/dev/null)
  if [ -z "$URL" ]; then say "$label DOWNLOAD_FAILED $(head -c 80 $OUT/dl_$slug.json | tr -d '\n')"; sleep 10; continue; fi
  curl -sL -o /tmp/tinyapk/$label.apk "$URL"
  say "$label BYTES $(stat -c%s /tmp/tinyapk/$label.apk) sha256=$(sha256sum /tmp/tinyapk/$label.apk | cut -c1-16)"
  PKG=$(unzip -p /tmp/tinyapk/$label.apk AndroidManifest.xml | strings -el | grep -m1 -E '^[a-z][a-z0-9_]*(\.[a-z0-9_]+)+$')
  say "$label PKG $PKG"
  $ADB shell pm uninstall "$PKG" >/dev/null 2>&1
  $ADB install -r /tmp/tinyapk/$label.apk > $OUT/inst_$label.log 2>&1; say "$label INSTALL exit=$?"
  $ADB logcat -c >/dev/null 2>&1
  $ADB shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > $OUT/run_$label.log 2>&1
  sleep 12
  say "$label FOCUS $($ADB shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r')"
  shot tiny-$label.png
  say "$label SCREEN $(texts)"
  say "$label FATALS $($ADB logcat -d | grep -c 'FATAL EXCEPTION')"
  $ADB logcat -d | grep -A5 "FATAL EXCEPTION" | head -12 >> $N
  $ADB shell am force-stop "$PKG" >/dev/null 2>&1
  sleep 5
done

git checkout -q -B tiny-out
cp $OUT/*.png ./ 2>/dev/null
cp $N ./tiny.log
git add -A; git -c user.name=ci -c user.email=ci@local commit -qm tiny
git push -f origin tiny-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
