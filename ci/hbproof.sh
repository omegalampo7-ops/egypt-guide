#!/bin/bash
# Proof after the fix: the bot's tap no longer blocks its own main thread; the callback owns the answer.
# Every tap coordinate is read from the target's UI tree immediately before that tap. Screenshots retry once.
set +e
OUT=/tmp/pf; mkdir -p $OUT
ADB=$ANDROID_HOME/platform-tools/adb
SDKM=$ANDROID_HOME/cmdline-tools/latest/bin
START=$(date +%s); el(){ echo $(( $(date +%s)-START )); }
say(){ echo "$@" >> $OUT/proof.log; echo "$@" >&3; }
pushout(){ cd $GITHUB_WORKSPACE; git checkout --orphan hbproof-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1; cp $OUT/*.png $OUT/*.txt $OUT/*.xml $OUT/proof.log . 2>/dev/null; git add -A; git -c user.name=ci -c user.email=ci@local commit -qm hbproof-fixed >/dev/null 2>&1; git push -f origin hbproof-out > $OUT/push.log 2>&1; say "PUSH exit=$?"; }
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p $ANDROID_AVD_HOME
sudo apt-get install -y libpulse0 libnss3 libxkbfile1 libgl1 >/dev/null 2>&1
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules >/dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
yes | $SDKM/sdkmanager --licenses >/dev/null 2>&1
timeout 900 $SDKM/sdkmanager "emulator" "platform-tools" "system-images;android-34;google_apis;x86_64" > $OUT/sdk.log 2>&1
echo no | $SDKM/avdmanager create avd -n p -k "system-images;android-34;google_apis;x86_64" -d pixel_6 --force > $OUT/avd.log 2>&1
nohup $ANDROID_HOME/emulator/emulator -avd p -no-window -no-audio -gpu swiftshader_indirect -no-snapshot -no-boot-anim > $OUT/emu.log 2>&1 &
$ADB start-server >/dev/null 2>&1
timeout 300 $ADB wait-for-device >/dev/null 2>&1
BOOTED=0
for i in $(seq 1 180); do b=$(timeout 20 $ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r'); [ "$b" = "1" ] && { BOOTED=1; break; }; sleep 4; done
say "BOOT $BOOTED at $(el)s"
[ "$BOOTED" != "1" ] && { say "BOOT FAILED"; pushout; exit 0; }
curl -sL -o $OUT/game.apk "https://f-droid.org/repo/org.secuso.privacyfriendlyminesweeper_100.apk"
timeout 180 $ADB install -r $OUT/game.apk > $OUT/game-install.txt 2>&1
say "GAME INSTALL exit=$? $(tail -1 $OUT/game-install.txt | tr -d '\r')"

cd $GITHUB_WORKSPACE/ci/huntbot30
PANEL=app/src/main/java/com/omega/huntbot/Panel.kt
SVC=app/src/main/java/com/omega/huntbot/BotService.kt
python3 - "$PANEL" "$SVC" <<'PY'
import re,sys
p,s=sys.argv[1],sys.argv[2]
t=open(p,encoding='utf-8').read()
t=re.sub(r'WindowManager\.LayoutParams\.FLAG_SECURE\s*or\s*','',t)
t=re.sub(r'or\s*WindowManager\.LayoutParams\.FLAG_SECURE','',t)
open(p,'w',encoding='utf-8').write(t)
print('FLAG_SECURE left:', t.count('FLAG_SECURE'))
b=open(s,encoding='utf-8').read()
NEW='''override fun tapPx(x: Float, y: Float): Boolean {
        val path = Path().apply { moveTo(x, y) }
        val g = GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(path, 0, 60)).build()
        val ret = dispatchGesture(g, object : GestureResultCallback() {
            override fun onCompleted(d: GestureDescription?) { AppLog.d("PROOF callback=COMPLETED " + x.toInt() + "," + y.toInt()) }
            override fun onCancelled(d: GestureDescription?) { AppLog.d("PROOF callback=CANCELLED " + x.toInt() + "," + y.toInt()) }
        }, null)
        AppLog.d("PROOF dispatchGesture=" + ret + " " + x.toInt() + "," + y.toInt())
        return ret
    }
'''
m=re.search(r'override fun tapPx\(x: Float, y: Float\): Boolean \{.*?\n    \}\n', b, re.S)
assert m, 'tapPx not found'
b=b[:m.start()]+NEW+b[m.end():]
hook='''
    registerReceiver(object : BroadcastReceiver() {
      override fun onReceive(c: android.content.Context?, i: android.content.Intent?) {
        val x = i?.getFloatExtra("x", -1f) ?: -1f
        val y = i?.getFloatExtra("y", -1f) ?: -1f
        if (x >= 0f && y >= 0f) {
          val si = serviceInfo
          AppLog.d("PROOF caps=" + (si?.capabilities ?: -1) + " canPerformGestures=" + (si != null && (si.capabilities and android.accessibilityservice.AccessibilityServiceInfo.CAPABILITY_CAN_PERFORM_GESTURES) != 0))
          val ok = tapPx(x, y)
          AppLog.d("PROOF tap " + x.toInt() + "," + y.toInt() + " returned=" + ok)
        }
      }
    }, android.content.IntentFilter("com.omega.huntbot.PROOF_TAP"))
'''
assert 'super.onServiceConnected()' in b
b=b.replace('super.onServiceConnected()','super.onServiceConnected()\n'+hook,1)
open(s,'w',encoding='utf-8').write(b)
print('tapPx replaced, hook added')
PY
chmod +x ./gradlew
timeout 900 ./gradlew assembleDebug --offline -q > $OUT/bot-build.log 2>&1 || timeout 900 ./gradlew assembleDebug -q >> $OUT/bot-build.log 2>&1
BOTAPK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
say "BOT BUILD $BOTAPK $(stat -c%s $BOTAPK 2>/dev/null)"
cd $GITHUB_WORKSPACE
[ -z "$BOTAPK" ] && { say "BOT BUILD FAILED"; tail -30 $OUT/bot-build.log > $OUT/build-tail.txt; pushout; exit 0; }
timeout 180 $ADB install -r "$GITHUB_WORKSPACE/ci/huntbot30/$BOTAPK" > $OUT/bot-install.txt 2>&1
say "BOT INSTALL exit=$? $(tail -1 $OUT/bot-install.txt | tr -d '\r')"
$ADB shell pm grant com.omega.huntbot android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell settings put secure enabled_accessibility_services com.omega.huntbot/com.omega.huntbot.BotService >/dev/null 2>&1
$ADB shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
sleep 5
say "A11Y $($ADB shell settings get secure enabled_accessibility_services | tr -d '\r')"
shot() { for k in 1 2; do timeout 40 $ADB exec-out screencap -p > $OUT/$1; local n=$(stat -c%s $OUT/$1 2>/dev/null || echo 0); say "SHOT $1 $n bytes (try $k)"; [ "$n" -ge 1000 ] && return 0; sleep 3; done; return 1; }
dump() { timeout 60 $ADB shell uiautomator dump /sdcard/p.xml >/dev/null 2>&1; timeout 30 $ADB shell cat /sdcard/p.xml > $OUT/$1 2>/dev/null; }
pick() { dump now.xml; python3 - $OUT/now.xml "$1" "$2" <<'PY'
import re,sys,xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
want=sys.argv[2]; miny=int(sys.argv[3]) if len(sys.argv)>3 else 0
for n in root.iter('node'):
    txt=(n.get('text') or '').strip()
    if want and txt!=want: continue
    if not want and n.get('clickable')!='true': continue
    b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    cy=(b[1]+b[3])//2
    if cy<miny: continue
    print((b[0]+b[2])//2, cy, txt or n.get('class')); raise SystemExit
PY
}
tap() {  # name x y
  timeout 60 $ADB shell am broadcast -a com.omega.huntbot.PROOF_TAP --ef x "$2" --ef y "$3" > $OUT/bc-$1.txt 2>&1
  say "TAP $1 -> $2,$3 $(tail -1 $OUT/bc-$1.txt | tr -d '\r')"
  sleep 5
  timeout 30 $ADB shell cat /sdcard/Android/data/com.omega.huntbot/files/log.txt 2>/dev/null | grep 'PROOF' | tail -4 >> $OUT/proof.log
}
timeout 60 $ADB shell monkey -p org.secuso.privacyfriendlyminesweeper -c android.intent.category.LAUNCHER 1 > $OUT/game-launch.txt 2>&1
sleep 12
timeout 60 $ADB shell am start -n com.omega.huntbot/.MainActivity > $OUT/bot-start.txt 2>&1
sleep 5
$ADB shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 4
shot 10-game-before.png
C=$(pick SKIP 0);  say "PICK skip $C"; [ -n "$C" ] && { set -- $C; tap skip $1 $2; }
shot 15-after-skip.png
C=$(pick "NEW GAME" 0); say "PICK newgame $C"; [ -n "$C" ] && { set -- $C; tap newgame $1 $2; }
shot 20-after-newgame.png
C=$(pick "" 1250); say "PICK cell $C"; [ -n "$C" ] && { set -- $C; tap cell $1 $2; }
shot 30-after-cell.png
for p in "20-after-newgame.png 30-after-cell.png"; do set -- $p; say "DIFF $1 vs $2 md5 $(md5sum $OUT/$1 | cut -c1-8) $(md5sum $OUT/$2 | cut -c1-8) bytes $(stat -c%s $OUT/$2)"; done
timeout 30 $ADB shell cat /sdcard/Android/data/com.omega.huntbot/files/log.txt > $OUT/bot-log.txt 2>/dev/null
timeout 30 $ADB logcat -d -v time > $OUT/logcat-all.txt 2>&1
grep -iE 'MotionEventInjector|InputDispatcher|AccessibilityManagerService|gesture' $OUT/logcat-all.txt | tail -40 > $OUT/logcat-focus.txt
say "FRAMEWORK $(wc -l < $OUT/logcat-focus.txt) lines"
say "TOTAL $(el)s"
pushout
say DONE
