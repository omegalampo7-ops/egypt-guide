#!/bin/bash
# Screenshots of قسّم الفاتورة on a real emulator, for its itch.io page. Nothing here is mocked: the
# numbers are typed into the app's own fields and the result line is the app's own output.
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
timeout 60 $ADB shell monkey -p com.qassem.fatoura -c android.intent.category.LAUNCHER 1 > $OUT/launch.txt 2>&1
sleep 12
shot() { timeout 40 $ADB exec-out screencap -p > $OUT/$1; say "SHOT $1 $(stat -c%s $OUT/$1 2>/dev/null)"; }
dump() { timeout 60 $ADB shell uiautomator dump /sdcard/q.xml >/dev/null 2>&1; timeout 30 $ADB shell cat /sdcard/q.xml > $OUT/$1 2>/dev/null; }
findn() { python3 - "$OUT/$1" "$2" "$3" <<'PY'
import re,sys,xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
want=sys.argv[2].lower(); exact=len(sys.argv)>3 and sys.argv[3]=='exact'
part=None
for n in root.iter('node'):
    for a in ('text','content-desc'):
        v=(n.get(a) or '')
        if not v: continue
        hit = (v.strip()==sys.argv[2]) if exact else (want in v.lower())
        if hit:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
PY
}
tapw() { local c; for i in 1 2 3; do dump t.xml; c=$(findn t.xml "$1" "${2:-part}"); [ -n "$c" ] && { timeout 30 $ADB shell input tap $c >/dev/null 2>&1; say "TAP $1 -> $c"; return 0; }; sleep 2; done; say "MISS $1"; return 1; }
shot 1-empty-ar.png
dump s1.xml
say "SCREEN1 $(python3 - $OUT/s1.xml <<'PY'
import sys,xml.etree.ElementTree as ET
try: r=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
print(' | '.join([ (n.get('text') or '') for n in r.iter('node') if (n.get('text') or '').strip() ])[:300])
PY
)"
tapw "إجمالي الفاتورة" && { timeout 30 $ADB shell input text 850 >/dev/null 2>&1; sleep 2; }
$ADB shell input keyevent 4 >/dev/null 2>&1; sleep 1
tapw "خصم" && { timeout 30 $ADB shell input text 50 >/dev/null 2>&1; sleep 2; }
$ADB shell input keyevent 4 >/dev/null 2>&1; sleep 1
tapw "+" exact; tapw "+" exact
tapw "١٢" 
$ADB shell input keyevent 4 >/dev/null 2>&1; sleep 2
shot 2-filled-ar.png
dump s2.xml
say "SCREEN2 $(python3 - $OUT/s2.xml <<'PY'
import sys,xml.etree.ElementTree as ET
try: r=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
print(' | '.join([ (n.get('text') or '') for n in r.iter('node') if (n.get('text') or '').strip() ])[:400])
PY
)"
tapw "EN" exact; sleep 3
shot 3-filled-en.png
dump s3.xml
say "TOTAL $(el)s"
pushout
say DONE
