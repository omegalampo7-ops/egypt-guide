#!/bin/bash
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
exec 3>&1
exec > $OUT/script.log 2>&1
sudo apt-get install -y libpulse0 libnss3 libxkbfile1 libgl1 >/dev/null 2>&1
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
export ANDROID_SDK_ROOT=$ANDROID_HOME
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p $ANDROID_AVD_HOME
SDKM=$ANDROID_HOME/cmdline-tools/latest/bin
yes | $SDKM/sdkmanager --licenses >/dev/null 2>&1
timeout 600 $SDKM/sdkmanager "emulator" "platform-tools" "system-images;android-34;google_apis;x86_64" 2>&1 | tail -2
echo no | $SDKM/avdmanager create avd -n t -k "system-images;android-34;google_apis;x86_64" -d pixel_6 --force
nohup $ANDROID_HOME/emulator/emulator -avd t -no-window -no-audio -gpu swiftshader_indirect -no-snapshot -no-boot-anim > $OUT/emu.log 2>&1 &
ADB=$ANDROID_HOME/platform-tools/adb
timeout 120 $ADB wait-for-device
for i in $(seq 1 60); do [ "$($ADB shell getprop sys.boot_completed | tr -d '\r')" = "1" ] && break; sleep 4; done
sleep 5
(NO_ADS=1 ./gradlew assembleDebug -q --console=plain) >> $OUT/rebuild.log 2>&1
$ADB install -r app/build/outputs/apk/debug/*.apk
$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 20
dump() { rm -f /tmp/ui.xml; for i in 1 2 3; do $ADB shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; $ADB pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1; [ -s /tmp/ui.xml ] && break; sleep 2; done; }
tapText() {
  dump
  local coords
  coords=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1].lower()
try: root = ET.parse('/tmp/ui.xml').getroot()
except Exception:
    print(''); raise SystemExit
for node in root.iter('node'):
    for attr in ('text', 'content-desc'):
        if needle in (node.get(attr) or '').lower():
            b = [int(x) for x in re.findall(r'\d+', node.get('bounds', '[0,0][0,0]'))]
            print((b[0] + b[2]) // 2, (b[1] + b[3]) // 2); raise SystemExit
print('')
PY
)
  if [ -z "$coords" ]; then echo "MISS $1" >> $OUT/tour.log; return 1; fi
  echo "TAP $1 -> $coords" >> $OUT/tour.log
  $ADB shell input tap $coords; sleep ${2:-4}
}
shot() { $ADB exec-out screencap -p > $OUT/$1.png; echo "SHOT $1" >> $OUT/tour.log; }
# first launch shows the language picker dialog - pick English so the tour starts clean
dump
if grep -q "Language /" /tmp/ui.xml; then tapText "English" 5; sleep 2; fi
shot 01-guides-list
tapText "Luxor" 4; shot 02-city-filter-empty
tapText "All" 4
if tapText "Demo Guide" 4; then
  shot 03-guide-detail
  $ADB shell input swipe 540 1800 540 600 400; sleep 2; shot 04-booking-form
  $ADB shell input keyevent KEYCODE_BACK; sleep 2
else
  shot 03-guide-list-empty
fi
tapText "Map" 12; shot 11-map
$ADB shell input tap 577 735; sleep 3; shot 12-map-selected
tapText "Community" 6; shot 13-community
tapText "My trips" 4; shot 05-my-trips
tapText "I am a guide" 4; shot 06-guide-register
$ADB shell input swipe 540 1800 540 600 400; sleep 2; shot 07-guide-register-bottom
tapText "Guides" 3; sleep 1
$ADB shell input tap 990 213; sleep 3; shot 08-language-picker
tapText "Deutsch" 40; shot 09-german-ui
$ADB shell input tap 990 213; sleep 3
if ! tapText "العربية" 5; then $ADB shell input tap 990 213; sleep 3; tapText "العربية" 5; fi
shot 10-arabic-guides
# --- 0.3 release-readiness additions ---
# switch to English for unambiguous taps in the new steps
$ADB shell input tap 990 213; sleep 3
tapText "English" 5; sleep 2
# legal footer at the bottom of the guides screen
$ADB shell input swipe 540 1800 540 800 400; sleep 2
$ADB shell input swipe 540 1800 540 800 400; sleep 2
shot 14-about-footer
tapText "Licenses" 6; shot 15-licenses
$ADB shell input keyevent KEYCODE_BACK; sleep 2
# offline behavior: cut connectivity, change city (forces a server load), expect the friendly error
$ADB shell cmd connectivity airplane-mode enable >/dev/null 2>&1
$ADB shell svc wifi disable >/dev/null 2>&1; $ADB shell svc data disable >/dev/null 2>&1; sleep 3
echo "NET CHECK (expect fail): $($ADB shell ping -c 1 -W 2 1.1.1.1 2>&1 | tail -1)" >> $OUT/tour.log
tapText "Luxor" 8; shot 16-offline-error
$ADB shell cmd connectivity airplane-mode disable >/dev/null 2>&1
$ADB shell svc wifi enable >/dev/null 2>&1; $ADB shell svc data enable >/dev/null 2>&1; sleep 10
if ! tapText "Try again" 8; then $ADB shell input swipe 540 1000 540 1400 300; sleep 1; tapText "Try again" 8; fi
shot 17-back-online
# e2e.sh is NOT run here: it writes test guides, bookings and posts into the LIVE database. Never run it against production.
$ADB logcat -d | grep -iE "AndroidRuntime|egyptguide" | tail -30 > $OUT/log.txt
$ADB logcat -d | grep -iE "gads|admob|adrequest|adview|6428022870" | tail -25 > $OUT/ads.log
echo "=== TOUR LOG ===" >&3; cat $OUT/tour.log >&3 2>&1
cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan shots-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/* . ; git add -A; git commit -qm shots
git push -f origin shots-out > $OUT/push.log 2>&1
echo "PUSH EXIT $?" >&3; cat $OUT/push.log >&3
