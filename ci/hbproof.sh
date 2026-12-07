#!/bin/bash
# DIAGNOSTIC ONLY. Question: why does the bot's dispatchGesture come back cancelled?
# It prints the cause (service capabilities, dispatchGesture's own return value, its callback, the
# windows and their bounds at tap time, and the framework's own cancellation lines from logcat) and
# makes exactly one tap, at a coordinate read from the target's UI tree at that moment.
set +e
OUT=/tmp/dg; mkdir -p $OUT
ADB=$ANDROID_HOME/platform-tools/adb
SDKM=$ANDROID_HOME/cmdline-tools/latest/bin
START=$(date +%s); el(){ echo $(( $(date +%s)-START )); }
say(){ echo "$@" >> $OUT/diag.log; echo "$@" >&3; }
pushout(){ cd $GITHUB_WORKSPACE; git checkout --orphan hbdiag-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1; cp $OUT/* . 2>/dev/null; git add -A; git -c user.name=ci -c user.email=ci@local commit -qm hbdiag >/dev/null 2>&1; git push -f origin hbdiag-out > $OUT/push.log 2>&1; say "PUSH exit=$?"; }
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p $ANDROID_AVD_HOME
sudo apt-get install -y libpulse0 libnss3 libxkbfile1 libgl1 >/dev/null 2>&1
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules >/dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
say "KVM $(ls -l /dev/kvm 2>&1)"
yes | $SDKM/sdkmanager --licenses >/dev/null 2>&1
timeout 900 $SDKM/sdkmanager "emulator" "platform-tools" "system-images;android-34;google_apis;x86_64" > $OUT/sdk.log 2>&1
echo no | $SDKM/avdmanager create avd -n d -k "system-images;android-34;google_apis;x86_64" -d pixel_6 --force > $OUT/avd.log 2>&1
nohup $ANDROID_HOME/emulator/emulator -avd d -no-window -no-audio -gpu swiftshader_indirect -no-snapshot -no-boot-anim > $OUT/emu.log 2>&1 &
$ADB start-server >/dev/null 2>&1
timeout 300 $ADB wait-for-device >/dev/null 2>&1
BOOTED=0
for i in $(seq 1 180); do b=$(timeout 20 $ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r'); [ "$b" = "1" ] && { BOOTED=1; break; }; sleep 4; done
say "BOOT $BOOTED at $(el)s"
[ "$BOOTED" != "1" ] && { say "BOOT FAILED"; pushout; exit 0; }
say "ABI $($ADB shell getprop ro.product.cpu.abilist | tr -d '\r')  SDK $($ADB shell getprop ro.build.version.sdk | tr -d '\r')"
curl -sL -o $OUT/game.apk "https://f-droid.org/repo/org.secuso.privacyfriendlyminesweeper_100.apk"
timeout 180 $ADB install -r $OUT/game.apk > $OUT/game-install.txt 2>&1
say "GAME INSTALL exit=$? $(tail -1 $OUT/game-install.txt | tr -d '\r')"

cd $GITHUB_WORKSPACE/ci/huntbot30
SVC=app/src/main/java/com/omega/huntbot/BotService.kt
python3 - "$SVC" <<'PY'
import sys
p=sys.argv[1]; b=open(p,encoding='utf-8').read()
hook='''
    registerReceiver(object : BroadcastReceiver() {
      override fun onReceive(c: android.content.Context?, i: android.content.Intent?) {
        val x = i?.getFloatExtra("x", -1f) ?: -1f
        val y = i?.getFloatExtra("y", -1f) ?: -1f
        val si = serviceInfo
        val caps = si?.capabilities ?: -1
        val gcap = si != null && (si.capabilities and android.accessibilityservice.AccessibilityServiceInfo.CAPABILITY_CAN_PERFORM_GESTURES) != 0
        AppLog.d("DIAG caps=" + caps + " canPerformGestures=" + gcap + " flags=" + (si?.flags ?: -1))
        try {
          val ws = windows
          AppLog.d("DIAG windows=" + (ws?.size ?: -1))
          ws?.forEach { w ->
            val r = android.graphics.Rect()
            try { w.root?.getBoundsInScreen(r) } catch (t: Throwable) {}
            AppLog.d("DIAG win type=" + w.type + " layer=" + w.layer + " active=" + w.isActive + " focused=" + w.isFocused + " bounds=" + r.toString() + " title=" + w.title)
          }
        } catch (t: Throwable) { AppLog.d("DIAG windows-err " + t) }
        val path = Path().apply { moveTo(x, y) }
        val g = GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(path, 0, 60)).build()
        val ret = dispatchGesture(g, object : GestureResultCallback() {
          override fun onCompleted(d: GestureDescription?) { AppLog.d("DIAG callback=COMPLETED") }
          override fun onCancelled(d: GestureDescription?) { AppLog.d("DIAG callback=CANCELLED") }
        }, null)
        AppLog.d("DIAG return=" + ret + " coord=" + x.toInt() + "," + y.toInt())
      }
    }, android.content.IntentFilter("com.omega.huntbot.DIAG_TAP"))
'''
assert 'super.onServiceConnected()' in b
b=b.replace('super.onServiceConnected()','super.onServiceConnected()\n'+hook,1)
open(p,'w',encoding='utf-8').write(b)
print('diag hook added')
PY
chmod +x ./gradlew
timeout 900 ./gradlew assembleDebug --offline -q > $OUT/bot-build.log 2>&1 || timeout 900 ./gradlew assembleDebug -q >> $OUT/bot-build.log 2>&1
BOTAPK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
say "BOT BUILD $BOTAPK $(stat -c%s $BOTAPK 2>/dev/null)"
cd $GITHUB_WORKSPACE
[ -z "$BOTAPK" ] && { say "BOT BUILD FAILED"; tail -40 $OUT/bot-build.log > $OUT/build-tail.txt; pushout; exit 0; }
timeout 180 $ADB install -r "$GITHUB_WORKSPACE/ci/huntbot30/$BOTAPK" > $OUT/bot-install.txt 2>&1
say "BOT INSTALL exit=$? $(tail -1 $OUT/bot-install.txt | tr -d '\r')"
$ADB shell pm grant com.omega.huntbot android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell settings put secure enabled_accessibility_services com.omega.huntbot/com.omega.huntbot.BotService >/dev/null 2>&1
$ADB shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
sleep 5
say "A11Y-ENABLED $($ADB shell settings get secure enabled_accessibility_services | tr -d '\r')"
timeout 60 $ADB shell monkey -p org.secuso.privacyfriendlyminesweeper -c android.intent.category.LAUNCHER 1 > $OUT/game-launch.txt 2>&1
sleep 12
timeout 60 $ADB shell uiautomator dump /sdcard/g.xml >/dev/null 2>&1
timeout 30 $ADB shell cat /sdcard/g.xml > $OUT/game-ui.xml 2>&1
say "GAME UI $(stat -c%s $OUT/game-ui.xml) bytes"
# one coordinate, read from the target's tree right now: the lowest clickable node below the panel
COORD=$(python3 - $OUT/game-ui.xml <<'PY'
import re,sys,xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
best=None
for n in root.iter('node'):
    if n.get('clickable')!='true': continue
    b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    cy=(b[1]+b[3])//2
    if cy<1250: continue
    if best is None or cy<best[1]: best=((b[0]+b[2])//2, cy, (n.get('text') or n.get('content-desc') or n.get('class')))
if best: print(best[0], best[1], best[2])
PY
)
say "TARGET $COORD"
# the panel, over the game
timeout 60 $ADB shell am start -n com.omega.huntbot/.MainActivity > $OUT/bot-start.txt 2>&1
sleep 5
$ADB shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 4
# what the system thinks is on screen and focused, at tap time
timeout 60 $ADB shell dumpsys window windows > $OUT/dumpsys-window.txt 2>&1
grep -E 'Window #|mCurrentFocus|mFocusedApp|mAttrs|flags=' $OUT/dumpsys-window.txt | head -60 > $OUT/windows-focus.txt
timeout 60 $ADB shell dumpsys accessibility > $OUT/dumpsys-a11y.txt 2>&1
grep -iE 'huntbot|capabilit|gesture' $OUT/dumpsys-a11y.txt | head -40 > $OUT/a11y-focus.txt
say "FOCUS $(grep -m1 'mCurrentFocus' $OUT/dumpsys-window.txt | tr -d '\r')"
say "A11Y-CAPS $(grep -m2 -i 'capabilit' $OUT/a11y-focus.txt | tr -d '\r' | head -c 300)"
$ADB logcat -c >/dev/null 2>&1
if [ -n "$COORD" ]; then set -- $COORD
  timeout 60 $ADB shell am broadcast -a com.omega.huntbot.DIAG_TAP --ef x "$1" --ef y "$2" > $OUT/broadcast.txt 2>&1
  say "BROADCAST $(tail -1 $OUT/broadcast.txt | tr -d '\r')"
else say "NO TARGET COORD"; fi
sleep 4
timeout 30 $ADB logcat -d -v time > $OUT/logcat-all.txt 2>&1
grep -iE 'MotionEventInjector|InputDispatcher|AccessibilityManagerService|Gesture|huntbot' $OUT/logcat-all.txt | tail -150 > $OUT/logcat-focus.txt
say "LOGCAT-LINES $(wc -l < $OUT/logcat-focus.txt)"
timeout 30 $ADB shell cat /sdcard/Android/data/com.omega.huntbot/files/log.txt > $OUT/bot-log.txt 2>/dev/null
grep -E 'DIAG' $OUT/bot-log.txt > $OUT/bot-diag.txt 2>/dev/null
say "BOTLOG-DIAG $(wc -l < $OUT/bot-diag.txt 2>/dev/null)"
timeout 40 $ADB exec-out screencap -p > $OUT/after.png
say "AFTER $(stat -c%s $OUT/after.png) bytes"
say "TOTAL $(el)s"
pushout
say DONE
