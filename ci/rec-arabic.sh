
# --- Arabic screen recording of Egypt Guide, portrait 1080x1920 ---
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
sudo apt-get install -y libpulse0 libnss3 libxkbfile1 libgl1 >/dev/null 2>&1
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules >/dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
export ANDROID_SDK_ROOT=$ANDROID_HOME
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p $ANDROID_AVD_HOME
SDKM=$ANDROID_HOME/cmdline-tools/latest/bin
yes | $SDKM/sdkmanager --licenses >/dev/null 2>&1
timeout 600 $SDKM/sdkmanager "emulator" "platform-tools" "system-images;android-34;google_apis;x86_64" 2>&1 | tail -1
echo no | $SDKM/avdmanager create avd -n t -k "system-images;android-34;google_apis;x86_64" -d pixel_6 --force
nohup $ANDROID_HOME/emulator/emulator -avd t -no-window -no-audio -gpu swiftshader_indirect -no-snapshot -no-boot-anim > $OUT/emu.log 2>&1 &
ADB=$ANDROID_HOME/platform-tools/adb
timeout 180 $ADB wait-for-device
for i in $(seq 1 90); do [ "$($ADB shell getprop sys.boot_completed | tr -d '\r')" = "1" ] && break; sleep 4; done
sleep 6
SER=$($ADB devices | awk '/emulator-/{print $1; exit}'); [ -n "$SER" ] && ADB="$ADB -s $SER"
$ADB root >/dev/null 2>&1; sleep 3
$ADB shell wm size 1080x1920 >/dev/null 2>&1
$ADB shell wm density 420 >/dev/null 2>&1
sleep 4
$ADB shell wm dismiss-keyguard >/dev/null 2>&1
$ADB shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
$ADB shell svc power stayon true >/dev/null 2>&1
echo "SIZE $($ADB shell wm size | tr -d '\r') DENSITY $($ADB shell wm density | tr -d '\r')"
shot(){ $ADB exec-out screencap -p > "$OUT/$1.png" 2>/dev/null; echo "FRAME $1 bytes=$(stat -c%s "$OUT/$1.png" 2>/dev/null)"; }
dumpf(){ $ADB shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; $ADB shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findtext(){ python3 - "$1" <<'PY'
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
tap(){ local i c; for i in 1 2 3; do dumpf; c=$(findtext "$1"); if [ -n "$c" ]; then echo "TAP $1 -> $c"; $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; echo "MISS $1"; return 1; }
tab(){ python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
want=int(sys.argv[1])
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
h=0; items=[]
for n in root.iter('node'):
    b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    if len(b)<4: continue
    h=max(h,b[3])
for n in root.iter('node'):
    t=(n.get('text') or '') or (n.get('content-desc') or '')
    b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    if len(b)<4 or not t.strip(): continue
    if b[1] > h*0.88:
        items.append(((b[0]+b[2])//2,(b[1]+b[3])//2,t[:20]))
items=sorted(set(items))
if len(items)<=want: print(''); raise SystemExit
print(items[want][0], items[want][1], items[want][2])
PY
}
APK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
echo "APK $APK"
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" || { echo "::error::install failed"; exit 1; }
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 16
for xy in "116 760" "116 910" "116 1064"; do $ADB shell input tap $xy; sleep 1; done
tap "أوافق وأبدأ" || $ADB shell input tap 540 1000
sleep 6
for k in 1 2 3 4 5; do dumpf; tap "OK" && continue; tap "Allow" && continue; break; done
sleep 5
shot r-01-main
# switch the app's own language to Arabic: the globe chip in the header
tap "EN" || tap "Language" || true
sleep 3
tap "العربية" || true
sleep 2
tap "OK" || true
sleep 6
shot r-02-arabic
dumpf; echo "ARABIC $(grep -o 'text="[^"]*"' /tmp/v.xml | head -12 | tr '\n' ' ')"
# the recording: map, a slow pan, a pin, the place card, two other tabs
$ADB shell rm -f /sdcard/rec.mp4
t=$(tab 1); set -- $t; echo "MAPTAB $t"
$ADB shell input tap ${1:-324} ${2:-1740}; sleep 6
shot r-03-map
dumpf; echo "MAPDESC $(grep -o 'content-desc="[^"]*"' /tmp/v.xml | grep -m1 'p1=' | cut -c1-160)"
PIN=$(python3 - <<'PY'
import re
try: x=open('/tmp/v.xml',encoding='utf-8',errors='replace').read()
except Exception: print(''); raise SystemExit
m=re.search(r'p1=(\d+),(\d+)', x)
print(f"{m.group(1)} {m.group(2)}" if m else "")
PY
)
echo "PIN $PIN"
$ADB shell screenrecord --size 1080x1920 --bit-rate 3000000 --time-limit 45 /sdcard/rec.mp4 >/dev/null 2>&1 &
RECPID=$!
sleep 3
$ADB shell input swipe 540 1250 540 950 900; sleep 2
$ADB shell input swipe 540 950 700 1150 900; sleep 3
if [ -n "$PIN" ]; then set -- $PIN; $ADB shell input tap "$1" "$2"; else $ADB shell input tap 540 1100; fi
sleep 5
shot r-04-place
$ADB shell input keyevent KEYCODE_BACK; sleep 2
t=$(tab 0); set -- $t; $ADB shell input tap ${1:-108} ${2:-1740}; sleep 4
t=$(tab 2); set -- $t; $ADB shell input tap ${1:-540} ${2:-1740}; sleep 4
t=$(tab 3); set -- $t; $ADB shell input tap ${1:-756} ${2:-1740}; sleep 3
t=$(tab 1); set -- $t; $ADB shell input tap ${1:-324} ${2:-1740}; sleep 4
wait $RECPID
$ADB pull /sdcard/rec.mp4 $OUT/egypt-guide-ar.mp4 >/dev/null 2>&1
echo "VIDEO $(stat -c%s $OUT/egypt-guide-ar.mp4 2>/dev/null)"
ffprobe -v error -show_entries format=duration,size -show_entries stream=width,height,codec_name -of default=noprint_wrappers=1 $OUT/egypt-guide-ar.mp4 2>&1 | head -12
# publish the video and the frames to a branch so they can be collected without an artifact
cd "$GITHUB_WORKSPACE" || exit 0
git config user.name ci; git config user.email ci@example.com
: > /tmp/entries.txt
for f in $OUT/egypt-guide-ar.mp4 $OUT/r-0*.png $OUT/mapcounter.log; do
  [ -f "$f" ] || continue
  H=$(git hash-object -w "$f") || continue
  printf '100644 blob %s\t%s\n' "$H" "$(basename "$f")" >> /tmp/entries.txt
done
TREE=$(git mktree < /tmp/entries.txt) || exit 0
COMMIT=$(git commit-tree "$TREE" -m "egypt guide arabic screen recording") || exit 0
git push -f origin "$COMMIT:refs/heads/video-out" > $OUT/push.log 2>&1
echo "PUBLISH $(tail -2 $OUT/push.log | tr '\n' ' ')"
exit 0
