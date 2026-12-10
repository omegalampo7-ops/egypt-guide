#!/bin/bash
# Arabic tour of Egypt Guide: the phone is Arabic, the app follows it, then record the map.
set +e
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
PKG=com.egyptguide.app
N=$OUT/rec3.log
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
tap() { local i c; for i in 1 2 3 4; do dumpf; c=$(findtext "$1"); if [ -n "$c" ]; then say "TAP $1 -> $c"; $ADB shell input tap $c; sleep 4; return 0; fi; sleep 3; done; say "MISS $1"; return 1; }
shot() { $ADB exec-out screencap -p > $OUT/$1; if [ "$(stat -c%s $OUT/$1 2>/dev/null || echo 0)" -lt 20000 ]; then $ADB shell screencap -p /sdcard/s.png >/dev/null 2>&1; $ADB pull /sdcard/s.png $OUT/$1 >/dev/null 2>&1; fi; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }

APK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
say "APK $APK sha=$(sha256sum "$APK" 2>/dev/null | cut -d' ' -f1)"
$ADB shell wm size 1080x1920 >/dev/null 2>&1
$ADB shell wm density 420 >/dev/null 2>&1
# the phone itself speaks Arabic before the app is ever opened
$ADB shell 'setprop persist.sys.locale ar-EG; setprop persist.sys.language ar; setprop persist.sys.country EG' >/dev/null 2>&1
$ADB shell settings put system system_locales ar-EG >/dev/null 2>&1
$ADB reboot >/dev/null 2>&1
timeout 300 $ADB wait-for-device >/dev/null 2>&1
for b in $(seq 1 150); do [ "$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 2; done
sleep 5
$ADB shell wm size 1080x1920 >/dev/null 2>&1
$ADB shell wm density 420 >/dev/null 2>&1
say "DEVICE-LOCALE $($ADB shell getprop persist.sys.locale 2>/dev/null | tr -d '\r')"
say "SIZE $($ADB shell wm size 2>/dev/null | tr -d '\r')"
$ADB install -r "$APK" >/dev/null 2>&1; say "INSTALL exit=$?"
$ADB shell pm clear $PKG >/dev/null 2>&1
cat > /tmp/eg2.xml <<'XML'
<?xml version='1.0' encoding='utf-8' standalone='yes' ?>
<map>
    <string name="consent">2026-12-09-legal-v1.1</string>
    <boolean name="lp" value="true" />
</map>
XML
$ADB push /tmp/eg2.xml /data/local/tmp/eg2.xml >/dev/null 2>&1
$ADB shell run-as $PKG mkdir -p shared_prefs >/dev/null 2>&1
$ADB shell run-as $PKG cp /data/local/tmp/eg2.xml shared_prefs/eg.xml >/dev/null 2>&1
$ADB shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
sleep 22
tap "Don't allow" || tap "Allow"
sleep 3; shot a-01-followed
dumpf; say "ARABIC-TAB $(grep -c 'المرشدين' /tmp/v.xml)"
say "LANG-TEXTS $(grep -o 'text="[^"]*"' /tmp/v.xml | head -8 | tr '\n' ' ')"
say "TEXTS $(grep -o 'text="[^"]*"' /tmp/v.xml | head -14 | tr '\n' ' ')"
# the tour
tap 'الخريطة'
sleep 6; shot a-05-map
$ADB shell rm -f /sdcard/rec.mp4
$ADB shell screenrecord --size 1080x1920 --bit-rate 4000000 --time-limit 40 /sdcard/rec.mp4 >/dev/null 2>&1 &
RECPID=$!
sleep 2
$ADB shell input swipe 540 1250 540 950 900; sleep 2
$ADB shell input swipe 540 950 720 1150 900; sleep 2
$ADB shell input tap 240 1244; sleep 5
shot a-06-place
dumpf; say "PLACE $(grep -o 'text="[^"]*"' /tmp/v.xml | head -8 | tr '\n' ' ')"
if [ "$(grep -c 'احجز\|Book' /tmp/v.xml)" = "0" ]; then
  $ADB shell input keyevent KEYCODE_BACK; sleep 2
  $ADB shell input tap 620 1300; sleep 5; shot a-07-place2
  dumpf; say "PLACE2 $(grep -o 'text="[^"]*"' /tmp/v.xml | head -8 | tr '\n' ' ')"
fi
$ADB shell input keyevent KEYCODE_BACK; sleep 3
tap 'المجتمع'
sleep 5
tap 'رحلاتي'
sleep 4
tap 'الخريطة'
sleep 4
wait $RECPID
$ADB pull /sdcard/rec.mp4 $OUT/egypt-guide-ar3.mp4 >/dev/null 2>&1
say "VIDEO $(stat -c%s $OUT/egypt-guide-ar3.mp4 2>/dev/null)"
ffprobe -v error -show_entries format=duration,size -show_entries stream=width,height,codec_name -of default=noprint_wrappers=1 $OUT/egypt-guide-ar3.mp4 >> $N 2>&1
cd "$GITHUB_WORKSPACE" || exit 0
git config user.name ci; git config user.email ci@example.com
: > /tmp/entries.txt
for f in $OUT/egypt-guide-ar3.mp4 $OUT/a-0*.png $OUT/rec3.log; do
  [ -f "$f" ] || continue
  H=$(git hash-object -w "$f") || continue
  printf '100644 blob %s\t%s\n' "$H" "$(basename "$f")" >> /tmp/entries.txt
done
TREE=$(git mktree < /tmp/entries.txt) || exit 0
COMMIT=$(git commit-tree "$TREE" -m "egypt guide arabic tour") || exit 0
git push -f origin "$COMMIT:refs/heads/video3-out" > "$OUT/push.log" 2>&1
say "PUBLISH $(tail -2 "$OUT/push.log" | tr '\n' ' ')"
exit 0
