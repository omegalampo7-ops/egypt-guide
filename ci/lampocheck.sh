#!/bin/bash
# Lampo Note: install exactly the APK a visitor downloads from itch (no login), open it, and look at the
# first screen. Nothing here edits the app or the page; it only records what the phone shows.
set +e
PKG=com.aistudio.spaceocean.rvmpxq
OUT=/tmp/lampo; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
LOG=$OUT/lampo.log
say() { echo "$@" >> $LOG; echo "$@" >&3; }
focus() { $ADB shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' | tr -d '\r'; }
shot() { $ADB exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
texts() { $ADB shell uiautomator dump /sdcard/lampo.xml >/dev/null 2>&1; $ADB shell cat /sdcard/lampo.xml > $OUT/lampo.xml 2>&1
python3 - "$OUT/lampo.xml" <<'PY'
import sys, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: print('unreadable'); raise SystemExit
out=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if t: out.append(t)
print(' | '.join(out)[:700] or 'EMPTY SCREEN')
PY
}

cd "$GITHUB_WORKSPACE" 2>/dev/null || true

# --- download exactly what a visitor gets (no cookies, no login) -------------
curl -s -o $OUT/page.html "https://omegalampo.itch.io/lampo-note"
say "PAGE bytes=$(stat -c%s $OUT/page.html 2>/dev/null)"
TOK=$(grep -oE 'name="csrf_token" value="[^"]+"' $OUT/page.html | head -1 | sed 's/.*value="//;s/"$//')
say "CSRF $([ -n "$TOK" ] && echo present || echo missing)"
curl -s -c $OUT/ck -b $OUT/ck -o $OUT/dl.json -X POST --data-urlencode "csrf_token=$TOK" "https://omegalampo.itch.io/lampo-note/file/21279796"
URL=$(python3 -c "import json;print(json.load(open('$OUT/dl.json'))['url'])" 2>/dev/null)
say "DL host=$(echo "$URL" | cut -d/ -f3)"
curl -sL -o $OUT/lampo.apk "$URL"
say "APK bytes=$(stat -c%s $OUT/lampo.apk 2>/dev/null) sha256=$(sha256sum $OUT/lampo.apk 2>/dev/null | cut -c1-64)"

# --- install and look -------------------------------------------------------
$ADB shell pm uninstall $PKG >/dev/null 2>&1
$ADB install -r $OUT/lampo.apk >> $LOG 2>&1; say "INSTALL exit=$?"
say "VERSION $($ADB shell dumpsys package $PKG 2>/dev/null | grep -m1 versionName | tr -d '\r')"
ACT=$($ADB shell cmd package resolve-activity --brief $PKG 2>/dev/null | tail -1 | tr -d '\r'); say "ACT $ACT"
$ADB logcat -c >/dev/null 2>&1
$ADB shell am start -n "$ACT" >/dev/null 2>&1; sleep 15
say "FOCUS $(focus)"
shot lampo-1-home.png; say "SCREEN1 $(texts)"
sleep 4
shot lampo-2-home.png; say "SCREEN2 $(texts)"
$ADB shell input keyevent 3 >/dev/null 2>&1; sleep 2
$ADB shell am start -n "$ACT" >/dev/null 2>&1; sleep 8
say "FOCUS2 $(focus)"
shot lampo-3-reopen.png; say "SCREEN3 $(texts)"
say "CRASHES $(($ADB logcat -d -b crash 2>/dev/null || true) | grep -c 'FATAL EXCEPTION')"
$ADB logcat -d 2>/dev/null | grep -iE "FATAL|AndroidRuntime" | tail -10 | tr '\n' ' ' | sed 's/^/LOGCAT /' >> $LOG

git checkout -q -B lampo-out
cp $OUT/*.png ./ 2>/dev/null
cp $LOG ./lampo.log
git add -A; git -c user.name=ci -c user.email=ci@local commit -qm lampo
git push -f origin lampo-out > $OUT/push.log 2>&1
say "PUSH $(tail -2 $OUT/push.log | tr '\n' ' ')"
