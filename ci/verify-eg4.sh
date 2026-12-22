#!/usr/bin/env bash
set -uo pipefail
OUT=/tmp/egv4; mkdir -p "$OUT"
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
adb install -r /tmp/egverify/apk/egypt-guide-universal-debug.apk 2>&1 | tail -2 | tee "$OUT/install.txt"
adb shell pm grant com.egyptguide.app android.permission.POST_NOTIFICATIONS 2>&1 | tee "$OUT/grant.txt"
adb logcat -c
adb shell am start -n com.egyptguide.app/com.egyptguide.MainActivity
sleep 8
tapText "Terms of Use"; sleep 1
tapText "Privacy Policy"; sleep 1
tapText "data is transferred"; sleep 1
tapText "I agree and start"; sleep 10
shot w1-after-consent; dump after-consent
tapText "العربية" && sleep 2
tapText "OK" && sleep 8
say "=== grant notifications again if the dialog still shows ==="
adb shell pm grant com.egyptguide.app android.permission.POST_NOTIFICATIONS 2>&1 | tail -1
adb shell input keyevent 4; sleep 3
say "=== permission dialog ==="
shot w2-dialog; dump dialog
tapText "ALLOW" || tapText "Allow" || tapText "DON" || say "no permission dialog"
sleep 6
shot w3-home; dump home
echo "=== home texts ==="; grep -oE 'text="[^"]+"' "$OUT/home.xml" | sort -u | head -60 | tee "$OUT/home-texts.txt"
say "=== try map ==="
tapText "خريطة" || tapText "الخريطة" || tapText "Map" || tapText "خريط" || say "no map control"
sleep 12
shot w4-map; dump map
echo "=== map texts ==="; grep -oE 'text="[^"]+"' "$OUT/map.xml" | sort -u | head -30 | tee "$OUT/map-texts.txt"
say "=== try a governorate chip ==="
tapText "القاهرة" || tapText "أسوان" || tapText "الأقصر" || tapText "الجيزة" || say "no chip"
sleep 10
shot w5-city; dump city
echo "=== city texts ==="; grep -oE 'text="[^"]+"' "$OUT/city.xml" | sort -u | head -40 | tee "$OUT/city-texts.txt"
say "=== try translate ==="
tapText "ترجم" || tapText "ترجمة" || tapText "Translate" || say "no translate control"
sleep 10
shot w6-translate; dump translate
echo "=== translate texts ==="; grep -oE 'text="[^"]+"' "$OUT/translate.xml" | sort -u | head -40 | tee "$OUT/translate-texts.txt"
adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus" | tee "$OUT/focus.txt"
adb logcat -d > "$OUT/logcat.txt"
grep -acE "FATAL EXCEPTION|AndroidRuntime.*FATAL" "$OUT/logcat.txt" | tee "$OUT/fatal-count.txt"
grep -aE "FATAL EXCEPTION|AndroidRuntime.*FATAL" "$OUT/logcat.txt" | head -15 | tee "$OUT/crash.txt"
echo "=== renderer lines ==="; grep -aiE "maplibre|Mbgl|translate_jni" "$OUT/logcat.txt" | tail -15 | tee "$OUT/gl.txt"
md5sum "$OUT"/*.png | tee "$OUT/md5s.txt"
tar czf /tmp/egv4.tgz -C /tmp egv4
say DONE
