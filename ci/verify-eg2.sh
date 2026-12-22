#!/usr/bin/env bash
set -uo pipefail
OUT=/tmp/egv2; mkdir -p "$OUT"
say(){ echo "$*"; }
shot(){ adb exec-out screencap -p > "$OUT/$1.png"; say "SHOT $1 ($(wc -c < "$OUT/$1.png") bytes)"; }
dump(){ adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb shell cat /sdcard/u.xml > "$OUT/$1.xml" 2>/dev/null; say "DUMP $1 ($(wc -c < "$OUT/$1.xml") bytes)"; }
tapText(){
  adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1
  adb shell cat /sdcard/u.xml > /tmp/u.xml 2>/dev/null
  local B
  B=$(python3 - "$1" <<'PY'
import re,sys
needle=sys.argv[1].lower()
x=open('/tmp/u.xml',encoding='utf-8',errors='replace').read()
for m in re.finditer(r'<node[^>]*>',x):
    t=m.group(0)
    tm=re.search(r'text="([^"]*)"',t); cm=re.search(r'content-desc="([^"]*)"',t)
    lab=((tm.group(1) if tm else '')+' '+(cm.group(1) if cm else '')).strip()
    if needle in lab.lower():
        b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',t)
        if b:
            x1,y1,x2,y2=map(int,b.groups())
            print(f"{(x1+x2)//2} {(y1+y2)//2}"); break
PY
)
  if [ -z "${B:-}" ]; then say "TAP-MISS: '$1'"; return 1; fi
  say "TAP '$1' at $B"; adb shell input tap $B; return 0
}
adb wait-for-device
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; do sleep 5; done
sleep 15
{ echo "wm size: $(adb shell wm size | tr -d '\r')"; echo "locale: $(adb shell getprop persist.sys.locale | tr -d '\r') / $(adb shell settings get system system_locales | tr -d '\r')"; } | tee "$OUT/device.txt"
adb install -r /tmp/egverify/apk/egypt-guide-universal-debug.apk 2>&1 | tail -2 | tee "$OUT/install.txt"
adb logcat -c
adb shell am start -n com.egyptguide.app/com.egyptguide.MainActivity
sleep 8
say "=== consent: tick three, agree ==="
tapText "Terms of Use"; sleep 1
tapText "Privacy Policy"; sleep 1
tapText "data is transferred"; sleep 1
shot v1-ticked
tapText "I agree and start"; sleep 10
shot v2-after-consent; dump after-consent
say "=== pick Arabic, press OK ==="
tapText "العربية" && sleep 2
shot v3-picked-ar
tapText "OK" && sleep 10
shot v4-home-ar; dump home-ar
echo "=== home texts (Arabic) ==="; grep -oE 'text="[^"]+"' "$OUT/home-ar.xml" | sort -u | head -50 | tee "$OUT/home-ar-texts.txt"
say "=== try to open the map ==="
tapText "خريطة" || tapText "الخريطة" || tapText "Map" || say "no map control found"
sleep 10
shot v5-map; dump map
echo "=== map texts ==="; grep -oE 'text="[^"]+"' "$OUT/map.xml" | sort -u | head -30
say "=== try a governorate / city chip ==="
tapText "القاهرة" || tapText "أسوان" || tapText "الأقصر" || say "no city chip"
sleep 8
shot v6-city; dump city
echo "=== city texts ==="; grep -oE 'text="[^"]+"' "$OUT/city.xml" | sort -u | head -30
say "=== try translate ==="
tapText "ترجم" || tapText "Translate" || tapText "ترجمة" || say "no translate control"
sleep 8
shot v7-translate; dump translate
echo "=== translate texts ==="; grep -oE 'text="[^"]+"' "$OUT/translate.xml" | sort -u | head -30
adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus" | tee "$OUT/focus.txt"
adb logcat -d > "$OUT/logcat.txt"
grep -acE "FATAL EXCEPTION|AndroidRuntime.*FATAL" "$OUT/logcat.txt" | tee "$OUT/fatal-count.txt"
grep -aE "FATAL EXCEPTION|AndroidRuntime.*FATAL" "$OUT/logcat.txt" | head -20 | tee "$OUT/crash.txt"
echo "=== map/translate native + gl lines ==="; grep -aiE "maplibre|translate_jni|OpenGL|GLSurface|EGL" "$OUT/logcat.txt" | tail -15 | tee "$OUT/gl.txt"
md5sum "$OUT"/*.png | tee "$OUT/md5s.txt"
tar czf /tmp/egv2.tgz -C /tmp egv2
say DONE
