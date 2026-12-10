#!/bin/bash
# The guide registration screen with the storage consent line, and the privacy page section.
set +e
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
PKG=com.egyptguide.app
N=$OUT/consent.log
say() { echo "$@" >> $N; echo "$@" >&3; }
dumpf() { $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findtext() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if needle in v:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
}
tap() { local i c; for i in 1 2 3; do dumpf; c=$(findtext "$1"); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 4; return 0; fi; sleep 3; done; say "MISS $1"; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; if [ "$(stat -c%s $OUT/$1 2>/dev/null || echo 0)" -lt 20000 ]; then $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png $OUT/$1 >/dev/null 2>&1; fi; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }

APK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
say "APK $APK sha=$(sha256sum "$APK" 2>/dev/null | cut -d' ' -f1)"
$ADB install -r "$APK" >/dev/null 2>&1; say "INSTALL exit=$?"
$ADB shell pm clear $PKG >/dev/null 2>&1
cat > /tmp/eg.xml <<'XML'
<?xml version='1.0' encoding='utf-8' standalone='yes' ?>
<map>
    <string name="consent">2026-12-09-legal-v1.1</string>
    <string name="lang">ar</string>
    <boolean name="lp" value="true" />
</map>
XML
$ADB push /tmp/eg.xml /data/local/tmp/eg.xml >/dev/null 2>&1
$ADB shell run-as $PKG mkdir -p shared_prefs >/dev/null 2>&1
$ADB shell run-as $PKG cp /data/local/tmp/eg.xml shared_prefs/eg.xml >/dev/null 2>&1
say "PREFS $($ADB shell run-as $PKG cat shared_prefs/eg.xml 2>/dev/null | tr -d '\r' | tr '\n' ' ')"
$ADB shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
sleep 25
tap "Don't allow" || tap "Allow" || true
sleep 3; shot c-01-main
dumpf; say "BAR $(grep -o 'text="[^"]*"' /tmp/v.xml | tail -8 | tr '\n' ' ')"
tap 'أنا مرشد'
sleep 6; shot c-02-register-top
for i in 1 2 3 4 5 6 7; do $ADB shell input swipe 540 1700 540 500 300; sleep 2; done
sleep 2; shot c-03-register-consent
dumpf
say "HAS-CONSENT-LINE $(grep -c 'سيرفرات خارج مصر' /tmp/v.xml)"
say "HAS-PRIVACY-LINK $(grep -c 'سياسة الخصوصية' /tmp/v.xml)"
say "TEXTS $(grep -o 'text="[^"]*"' /tmp/v.xml | tail -12 | tr '\n' ' ')"
cd "$GITHUB_WORKSPACE" || exit 0
git config user.name ci; git config user.email ci@example.com
: > /tmp/entries.txt
for f in $OUT/c-0*.png $OUT/consent.log; do
  [ -f "$f" ] || continue
  H=$(git hash-object -w "$f") || continue
  printf '100644 blob %s\t%s\n' "$H" "$(basename "$f")" >> /tmp/entries.txt
done
TREE=$(git mktree < /tmp/entries.txt) || exit 0
COMMIT=$(git commit-tree "$TREE" -m "egypt guide consent line frames") || exit 0
git push -f origin "$COMMIT:refs/heads/consent-out" > "$OUT/push.log" 2>&1
say "PUBLISH $(tail -2 "$OUT/push.log" | tr '\n' ' ')"
exit 0
