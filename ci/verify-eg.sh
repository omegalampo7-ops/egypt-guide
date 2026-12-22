#!/usr/bin/env bash
set -uo pipefail
OUT=/tmp/egverify; mkdir -p "$OUT"
say(){ echo "$*"; }
shot(){ adb exec-out screencap -p > "$OUT/$1.png"; say "SHOT $1 ($(wc -c < "$OUT/$1.png") bytes)"; }
dump(){ adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb shell cat /sdcard/u.xml > "$OUT/$1.xml" 2>/dev/null; say "DUMP $1 ($(wc -c < "$OUT/$1.xml") bytes)"; }
# tap the center of the first node whose text or content-desc contains $1
tapText(){
  adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1
  adb shell cat /sdcard/u.xml > /tmp/u.xml 2>/dev/null
  local B
  B=$(python3 - "$1" <<'PY'
import re,sys
needle=sys.argv[1].lower()
x=open('/tmp/u.xml',encoding='utf-8',errors='replace').read()
best=None
for m in re.finditer(r'<node[^>]*>',x):
    t=m.group(0)
    tm=re.search(r'text="([^"]*)"',t); cm=re.search(r'content-desc="([^"]*)"',t)
    lab=((tm.group(1) if tm else '')+' '+(cm.group(1) if cm else '')).strip()
    if needle in lab.lower():
        b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',t)
        if b:
            x1,y1,x2,y2=map(int,b.groups())
            best=(x1+x2)//2; besty=(y1+y2)//2
            print(f"{best} {besty}"); break
PY
)
  if [ -z "${B:-}" ]; then say "TAP-MISS: no node matching '$1'"; return 1; fi
  say "TAP '$1' at $B"
  adb shell input tap $B
  return 0
}
adb wait-for-device
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; do sleep 5; done
sleep 15
{ echo "wm size: $(adb shell wm size | tr -d '\r')"; echo "wm density: $(adb shell wm density | tr -d '\r')"
  echo "abi: $(adb shell getprop ro.product.cpu.abi | tr -d '\r')"; } | tee "$OUT/device.txt"
adb install -r /tmp/egverify/apk/egypt-guide-universal-debug.apk 2>&1 | tail -3 | tee "$OUT/install.txt"
adb logcat -c
adb shell am start -n com.egyptguide.app/com.egyptguide.MainActivity
sleep 8
shot eg1-consent
dump consent
say "=== tick all three checkboxes by node text ==="
tapText "Terms of Use" && sleep 1
tapText "Privacy Policy" && sleep 1
tapText "data is transferred" && sleep 1
shot eg2-ticked
dump ticked
say "=== press agree ==="
tapText "I agree and start" && sleep 8
shot eg3-home
dump home
echo "=== home screen texts ==="; grep -oE 'text="[^"]+"' "$OUT/home.xml" | sort -u | head -40 | tee "$OUT/home-texts.txt"
say "=== look for a translate control ==="
tapText "ranslat" || say "no translate node on home"
sleep 6
shot eg4-translate
dump translate
echo "=== translate screen texts ==="; grep -oE 'text="[^"]+"' "$OUT/translate.xml" | sort -u | head -30
say "=== look for a map / places ==="
tapText "ap" >/dev/null 2>&1 || true
sleep 6
shot eg5-map
dump map
say "=== focus + crash + fatals ==="
adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus" | tee "$OUT/focus.txt"
adb logcat -d > "$OUT/logcat.txt"
grep -acE "FATAL EXCEPTION|AndroidRuntime.*FATAL" "$OUT/logcat.txt" | tee "$OUT/fatal-count.txt"
grep -aE "FATAL EXCEPTION|AndroidRuntime.*FATAL" "$OUT/logcat.txt" | head -20 | tee "$OUT/crash.txt"
md5sum "$OUT"/*.png | tee "$OUT/md5s.txt"
tar czf /tmp/egverify.tgz -C /tmp egverify
say DONE
