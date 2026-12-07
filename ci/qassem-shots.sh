#!/bin/bash
# Screenshots of قسّم الفاتورة on a real emulator, for its itch.io page. Numbers are typed into the
# app's own fields with adb input text; the result line is the app's own output. The soft keyboard is
# disabled so nothing covers the result and no BACK press is needed (BACK with no keyboard exits the app).
set +e
OUT=/tmp/qs; mkdir -p $OUT
ADB=$ANDROID_HOME/platform-tools/adb
SDKM=$ANDROID_HOME/cmdline-tools/latest/bin
START=$(date +%s)
el() { echo $(( $(date +%s) - START )); }
say() { echo "$@" >> $OUT/qs.log; echo "$@" >&3; }
pushout() {
  cd $GITHUB_WORKSPACE
  git checkout --orphan qassem-out >/dev/null 2>&1
  git rm -rf . >/dev/null 2>&1
  git clean -fdx >/dev/null 2>&1
  cp $OUT/*.png $OUT/*.xml $OUT/qs.log . 2>/dev/null
  git add -A
  git -c user.name=ci -c user.email=ci@local commit -qm qassem >/dev/null 2>&1
  git push -f origin qassem-out > $OUT/push.log 2>&1
  say "PUSH exit=$?"
}
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p $ANDROID_AVD_HOME
sudo apt-get install -y libpulse0 libnss3 libxkbfile1 libgl1 >/dev/null 2>&1
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules >/dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
yes | $SDKM/sdkmanager --licenses >/dev/null 2>&1
timeout 900 $SDKM/sdkmanager "emulator" "platform-tools" "system-images;android-34;google_apis;x86_64" > $OUT/sdk.log 2>&1
echo no | $SDKM/avdmanager create avd -n q -k "system-images;android-34;google_apis;x86_64" -d pixel_6 --force > $OUT/avd.log 2>&1
nohup $ANDROID_HOME/emulator/emulator -avd q -no-window -no-audio -gpu swiftshader_indirect -no-snapshot -no-boot-anim > $OUT/emu.log 2>&1 &
$ADB start-server >/dev/null 2>&1
timeout 300 $ADB wait-for-device >/dev/null 2>&1
BOOTED=0
for i in $(seq 1 180); do
  b=$(timeout 20 $ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$b" = "1" ] && { BOOTED=1; break; }
  sleep 4
done
say "BOOT $BOOTED at $(el)s"
if [ "$BOOTED" != "1" ]; then say "BOOT FAILED"; pushout; exit 0; fi
curl -sL -o $OUT/q.apk "https://github.com/omegalampo7-ops/qassem-fatoura/releases/download/apk/qassem-fatoura.apk"
say "APK $(stat -c%s $OUT/q.apk 2>/dev/null) bytes"
timeout 180 $ADB install -r $OUT/q.apk > $OUT/install.txt 2>&1
say "INSTALL exit=$? $(tail -1 $OUT/install.txt | tr -d '\r')"
$ADB shell settings put system show_touches 0 >/dev/null 2>&1
$ADB shell wm dismiss-keyguard >/dev/null 2>&1
for ime in $(timeout 30 $ADB shell ime list -s 2>/dev/null | tr -d '\r'); do
  timeout 20 $ADB shell ime disable "$ime" >/dev/null 2>&1; say "IME off $ime"
done
timeout 60 $ADB shell monkey -p com.qassem.fatoura -c android.intent.category.LAUNCHER 1 > $OUT/launch.txt 2>&1
sleep 12
shot() { timeout 40 $ADB exec-out screencap -p > $OUT/$1; say "SHOT $1 $(stat -c%s $OUT/$1 2>/dev/null)"; }
dump() { timeout 60 $ADB shell uiautomator dump /sdcard/q.xml >/dev/null 2>&1; timeout 30 $ADB shell cat /sdcard/q.xml > $OUT/$1 2>/dev/null; }
txts() { python3 - "$OUT/$1" <<'PY'
import sys,xml.etree.ElementTree as ET
try: r=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
print(' | '.join([(n.get('text') or '') for n in r.iter('node') if (n.get('text') or '').strip()])[:500])
PY
}
tapw() { local c; for i in 1 2 3; do dump t.xml; c=$(python3 - "$OUT/t.xml" "$1" <<'PY'
import re,sys,xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
for n in root.iter('node'):
    if (n.get('text') or '').strip()==sys.argv[2]:
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
PY
); [ -n "$c" ] && { timeout 30 $ADB shell input tap $c >/dev/null 2>&1; say "TAP $1 -> $c"; return 0; }; sleep 2; done; say "MISS $1"; return 1; }
tapet() { local c; dump e.xml; c=$(python3 - "$OUT/e.xml" "$1" <<'PY'
import re,sys,xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
es=[]
for n in root.iter('node'):
    if 'EditText' in (n.get('class') or ''):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        es.append(((b[0]+b[2])//2,(b[1]+b[3])//2))
i=int(sys.argv[2])
if len(es)>i: print(*es[i])
PY
); [ -n "$c" ] && { timeout 30 $ADB shell input tap $c >/dev/null 2>&1; say "TAPEDIT $1 -> $c"; return 0; }; say "MISSEDIT $1"; return 1; }
hidekb() {  # hide the keyboard only when it is actually up: BACK with no keyboard exits the app
  if timeout 30 $ADB shell dumpsys input_method 2>/dev/null | grep -q 'mInputShown=true'; then
    $ADB shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
    say "KB hidden; focus $(timeout 30 $ADB shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  else say "KB not shown"; fi
}
shot 1-empty-ar.png
dump s1.xml
say "SCREEN1 $(txts s1.xml)"
tapet 0; sleep 2; timeout 30 $ADB shell input text 850 >/dev/null 2>&1; sleep 2
dump f1.xml; say "FIELD1 $(txts f1.xml)"
tapet 1; sleep 2; timeout 30 $ADB shell input text 50 >/dev/null 2>&1; sleep 2
dump f2.xml; say "FIELD2 $(txts f2.xml)"
tapw "+"; tapw "+"; tapw "١٢٪"
sleep 3
hidekb
shot 2-filled-ar.png
dump s2.xml
say "SCREEN2 $(txts s2.xml)"
tapw "EN"; sleep 4
hidekb
shot 3-filled-en.png
dump s3.xml
say "SCREEN3 $(txts s3.xml)"
say "TOTAL $(el)s"
pushout
say DONE
