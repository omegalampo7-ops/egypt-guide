#!/bin/bash
# Photograph the map screen of the debug build and show the count line is no longer covered by a pin.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
exec > $OUT/mapcounter.log 2>&1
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
$ADB shell wm dismiss-keyguard >/dev/null 2>&1
$ADB shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
$ADB shell svc power stayon true >/dev/null 2>&1
echo "SIZE $($ADB shell wm size | tr -d '\r')"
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
findtextx(){ python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if v.strip()==needle:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
}
tapx(){ local i c; for i in 1 2 3; do dumpf; c=$(findtextx "$1"); if [ -n "$c" ]; then echo "TAPX $1 -> $c"; $ADB shell input tap $c; sleep 3; return 0; fi; sleep 2; done; echo "MISSX $1"; return 1; }
APK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
echo "APK $APK $(stat -c%s "$APK" 2>/dev/null)"
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r "$APK" || { echo "::error::install failed"; exit 1; }
$ADB logcat -c
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 16
shot mc-01-first
for xy in "116 760" "116 910" "116 1064"; do $ADB shell input tap $xy; sleep 1; done
shot mc-02-consent
tap "أوافق وأبدأ" || $ADB shell input tap 540 1214
sleep 6
shot mc-03-after-consent
for k in 1 2 3 4 5; do
  echo "FOCUS $($ADB shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r')"
  tapx "OK" && continue
  tapx "Allow" && continue
  break
done
sleep 6
shot mc-04-main
tapx "Map" || tap "Map" || true
sleep 12
shot mc-05-map
dumpf; echo "MAP $(grep -o 'text="[^"]*"' /tmp/v.xml | head -20 | tr '\n' ' ')"
echo "MAP-DESC $(grep -o 'content-desc="[^"]*"' /tmp/v.xml | head -5 | tr '\n' ' ')"
echo "CRASH fatals=$($ADB logcat -d | grep -c 'FATAL EXCEPTION')"
echo DONE

# publish the frames to a branch (the workflow has no artifact step)
cd "$GITHUB_WORKSPACE" || exit 0
git config user.name ci; git config user.email ci@example.com
: > /tmp/entries.txt
for f in $OUT/mc-*.png $OUT/*.log; do
  [ -f "$f" ] || continue
  H=$(git hash-object -w "$f") || continue
  printf '100644 blob %s\t%s\n' "$H" "$(basename "$f")" >> /tmp/entries.txt
done
TREE=$(git mktree < /tmp/entries.txt) || exit 0
COMMIT=$(git commit-tree "$TREE" -m "map counter frames") || exit 0
git push -f origin "$COMMIT:refs/heads/mc-out" > $OUT/push.log 2>&1
echo "PUBLISH $(tail -2 $OUT/push.log | tr '\n' ' ')"
exit 0
