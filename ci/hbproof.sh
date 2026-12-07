#!/bin/bash
# HuntBot's mechanism on a game that runs on this emulator.
# What this proves: the bot's floating panel drawn over another app, its own accessibility tap path
# taking a real action, and the game reacting to that action. What it does not prove: the target game
# (بوت انتقام السلاطين) itself, which is arm64-only and cannot start on an x86_64 emulator at all.
# The proof build differs from the shipped one in exactly two ways, both needed to see anything:
# the panel's FLAG_SECURE is removed so it appears in a screenshot, and a broadcast calls the bot's own
# tapPx so the action comes from the bot and not from adb input.
set +e
OUT=/tmp/hbp; mkdir -p $OUT
ADB=$ANDROID_HOME/platform-tools/adb
SDKM=$ANDROID_HOME/cmdline-tools/latest/bin
START=$(date +%s)
el() { echo $(( $(date +%s) - START )); }
say() { echo "$@" >> $OUT/proof.log; echo "$@" >&3; }
shot() { $ADB exec-out screencap -p > "$OUT/$1" 2>/dev/null; }
say "START $(date -u +%H:%M:%S)Z"

# ---- 1. an x86_64 emulator
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p $ANDROID_AVD_HOME
# The host has to hand /dev/kvm to the runner user. Without it the emulator falls back to software
# emulation and never reaches boot_completed, which is exactly what the last run did (BOOT 0 at 1059s).
# The Egypt Guide tour script sets this up and boots the same image on the same runner.
sudo apt-get install -y libpulse0 libnss3 libxkbfile1 libgl1 >/dev/null 2>&1
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules >/dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
say "KVM $(ls -l /dev/kvm 2>&1 | tr '\n' ' ')"
say "ACCEL $($ANDROID_HOME/emulator/emulator -accel-check 2>&1 | tr '\n' ' ')"
yes | $SDKM/sdkmanager --licenses >/dev/null 2>&1
timeout 900 $SDKM/sdkmanager "emulator" "platform-tools" "system-images;android-34;google_apis;x86_64" > $OUT/sdk.log 2>&1
echo no | $SDKM/avdmanager create avd -n p -k "system-images;android-34;google_apis;x86_64" -d pixel_6 --force > $OUT/avd.log 2>&1
nohup $ANDROID_HOME/emulator/emulator -avd p -no-window -no-audio -gpu swiftshader_indirect -no-snapshot -no-boot-anim > $OUT/emu.log 2>&1 &
$ADB start-server >/dev/null 2>&1
timeout 300 $ADB wait-for-device >/dev/null 2>&1
BOOTED=0
for i in $(seq 1 180); do
  b=$(timeout 20 $ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$b" = "1" ] && { BOOTED=1; break; }
  kill -0 %1 2>/dev/null || { say "EMULATOR DIED at $(el)s: $(tail -3 $OUT/emu.log | tr '\n' ' ')"; break; }
  sleep 4
done
say "BOOT $BOOTED at $(el)s"
if [ "$BOOTED" != "1" ]; then
  say "BOOT FAILED, stopping before anything else"
  say "EMULOG $(tail -5 $OUT/emu.log 2>/dev/null | tr '\n' ' ')"
  say "DEVICES $($ADB devices 2>/dev/null | tr '\n' ' ')"
  pkill -f qemu-system >/dev/null 2>&1
  cp $OUT/proof.log $GITHUB_WORKSPACE/ 2>/dev/null
  cd $GITHUB_WORKSPACE; git checkout --orphan hbproof-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1; cp $OUT/proof.log .; git add -A; git -c user.name=ci -c user.email=ci@local commit -qm hbproof-bootfail >/dev/null 2>&1; git push -f origin hbproof-out >/dev/null 2>&1
  say "PUSH $?"; say DONE; exit 0
fi
say "ABI $($ADB shell getprop ro.product.cpu.abi | tr -d '\r') abilist $($ADB shell getprop ro.product.cpu.abilist | tr -d '\r')"
$ADB shell settings put system show_touches 1 >/dev/null 2>&1
$ADB shell wm dismiss-keyguard >/dev/null 2>&1

# ---- 2. a real game with x86_64 libraries: Privacy Friendly Minesweeper, free, from F-Droid
curl -sL -o $OUT/game.apk "https://f-droid.org/repo/org.secuso.privacyfriendlyminesweeper_100.apk"
say "GAME $(stat -c%s $OUT/game.apk) bytes"
timeout 180 $ADB install -r $OUT/game.apk > $OUT/game-install.txt 2>&1
say "GAME INSTALL exit=$? $(tail -1 $OUT/game-install.txt | tr -d '\r')"

# ---- 3. the bot, built here for this emulator, with the two proof-only changes
cd $GITHUB_WORKSPACE/ci/huntbot30
PANEL=app/src/main/java/com/omega/huntbot/Panel.kt
SVC=app/src/main/java/com/omega/huntbot/BotService.kt
python3 - "$PANEL" "$SVC" <<'PY'
import re,sys
p=sys.argv[1]; s=sys.argv[2]
t=open(p,encoding='utf-8').read()
t2=re.sub(r'WindowManager\.LayoutParams\.FLAG_SECURE\s*or\s*','',t)
t2=re.sub(r'or\s*WindowManager\.LayoutParams\.FLAG_SECURE','',t2)
open(p,'w',encoding='utf-8').write(t2)
print('FLAG_SECURE left in Panel.kt:', t2.count('FLAG_SECURE'))
b=open(s,encoding='utf-8').read()
hook='''
    registerReceiver(object : BroadcastReceiver() {
      override fun onReceive(c: android.content.Context?, i: android.content.Intent?) {
        val x = i?.getFloatExtra("x", -1f) ?: -1f
        val y = i?.getFloatExtra("y", -1f) ?: -1f
        if (x >= 0f && y >= 0f) {
          val ok = tapPx(x, y)
          AppLog.d("PROOF tap " + x.toInt() + "," + y.toInt() + " ok=" + ok)
        }
      }
    }, android.content.IntentFilter("com.omega.huntbot.PROOF_TAP"))
'''
assert 'super.onServiceConnected()' in b
b=b.replace('super.onServiceConnected()','super.onServiceConnected()\n'+hook,1)
open(s,'w',encoding='utf-8').write(b)
print('proof hook added')
PY
chmod +x ./gradlew
timeout 900 ./gradlew assembleDebug --offline -q > $OUT/bot-build.log 2>&1 || timeout 900 ./gradlew assembleDebug -q >> $OUT/bot-build.log 2>&1
BOTAPK=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
say "BOT BUILD $BOTAPK $(stat -c%s $BOTAPK 2>/dev/null) bytes"
cd $GITHUB_WORKSPACE
if [ -z "$BOTAPK" ]; then say "BOT BUILD FAILED"; say DONE; exit 0; fi
timeout 180 $ADB install -r "$GITHUB_WORKSPACE/ci/huntbot30/$BOTAPK" > $OUT/bot-install.txt 2>&1
say "BOT INSTALL exit=$? $(tail -1 $OUT/bot-install.txt | tr -d '\r')"

# ---- 4. the bot's accessibility service on, then the game in front
$ADB shell pm grant com.omega.huntbot android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB shell settings put secure enabled_accessibility_services com.omega.huntbot/com.omega.huntbot.BotService >/dev/null 2>&1
$ADB shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
sleep 4
say "A11Y $($ADB shell settings get secure enabled_accessibility_services | tr -d '\r')"
$ADB logcat -c >/dev/null 2>&1
timeout 60 $ADB shell monkey -p org.secuso.privacyfriendlyminesweeper -c android.intent.category.LAUNCHER 1 > $OUT/game-launch.txt 2>&1
sleep 12
shot 10-game-before.png
timeout 60 $ADB shell uiautomator dump /sdcard/g.xml >/dev/null 2>&1
timeout 30 $ADB shell cat /sdcard/g.xml > $OUT/game-ui-before.xml 2>&1
say "GAME SCREEN $(stat -c%s $OUT/10-game-before.png 2>/dev/null) bytes; ui $(stat -c%s $OUT/game-ui-before.xml 2>/dev/null) bytes"

# ---- 5. the panel over the game
timeout 60 $ADB shell am start -n com.omega.huntbot/.MainActivity > $OUT/bot-start.txt 2>&1
sleep 5
$ADB shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 4
shot 20-panel-over-game.png
say "PANEL FRAME $(stat -c%s $OUT/20-panel-over-game.png 2>/dev/null) bytes"

# ---- 6. real actions, every one of them through the bot's own tapPx
# The game opens on a tutorial page, then its menu, then the board. Each step taps what the previous
# screen's own UI tree named, so the coordinates are read from the game, not written here by hand.
dump() { timeout 60 $ADB shell uiautomator dump /sdcard/$1 >/dev/null 2>&1; timeout 30 $ADB shell cat /sdcard/$1 > $OUT/$1 2>/dev/null; }
find_text() {  # xml file, text to look for -> "x y"
  python3 - "$OUT/$1" "$2" <<'PYT'
import re,sys,xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
want=sys.argv[2].strip().lower()
for n in root.iter('node'):
    t=((n.get('text') or '')+' '+(n.get('content-desc') or '')).strip().lower()
    if want in t:
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2,(b[1]+b[3])//2); break
PYT
}
bot_tap() {  # x y  -> the tap is made by the bot's accessibility service, not by adb input
  timeout 60 $ADB shell am broadcast -a com.omega.huntbot.PROOF_TAP --ef x "$1" --ef y "$2" > $OUT/broadcast.txt 2>&1
  say "BROADCAST tap $1,$2 $(tail -1 $OUT/broadcast.txt | tr -d '\r')"
}
# the tutorial page: SKIP is the game's own button
dump t1.xml
C=$(find_text t1.xml SKIP)
say "TUTORIAL SKIP ${C:-none}"
if [ -n "$C" ]; then set -- $C; bot_tap $1 $2; sleep 4; fi
# the menu: NEW GAME
dump t2.xml
C=$(find_text t2.xml "NEW GAME")
say "MENU NEW GAME ${C:-none}"
if [ -n "$C" ]; then set -- $C; bot_tap $1 $2; sleep 5; fi
shot 25-board.png
dump t3.xml
say "BOARD $(stat -c%s $OUT/25-board.png 2>/dev/null) bytes; ui $(stat -c%s $OUT/t3.xml 2>/dev/null) bytes"
# the board: the largest square-ish clickable node on it, else the middle of the board view
TARGET=$(python3 - "$OUT/t3.xml" <<'PYB'
import re,sys,xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: sys.exit()
best=None; board=None
for n in root.iter('node'):
    b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    if len(b)<4: continue
    x1,y1,x2,y2=b; w,h=x2-x1,y2-y1
    if w>500 and h>500 and (board is None or w*h>board[0]): board=(w*h,(x1+x2)//2,(y1+y2)//2)
    cy=(y1+y2)//2
    # Only cells below the bot's own panel: the panel is a real window over the game, and a tap at a
    # cell behind it lands on the panel, which is exactly what the last run did (PROOF tap ok=false,
    # "gesture cancelled", no cell uncovered).
    if n.get('clickable')=='true' and 40<w<400 and 40<h<400 and cy>1150:
        if best is None or w*h>best[0]: best=(w*h,(x1+x2)//2,cy)
if best: print(best[1],best[2])
elif board: print(board[1],max(board[2],1300))
PYB
)
say "TARGET ${TARGET:-none}"
if [ -n "$TARGET" ]; then
  set -- $TARGET
  bot_tap $1 $2
  sleep 4
  shot 30-after-bot-tap.png
  dump t4.xml
  BEFORE=$(sha256sum $OUT/25-board.png | cut -c1-16)
  AFTER=$(sha256sum $OUT/30-after-bot-tap.png | cut -c1-16)
  say "SCREEN CHANGED $([ "$BEFORE" != "$AFTER" ] && echo yes || echo no) before=$BEFORE after=$AFTER"
  say "UI CHANGED $([ "$(sha256sum $OUT/t3.xml | cut -c1-16)" != "$(sha256sum $OUT/t4.xml | cut -c1-16)" ] && echo yes || echo no)"
fi
timeout 30 $ADB shell cat /sdcard/Android/data/com.omega.huntbot/files/log.txt 2>/dev/null | tail -20 > $OUT/bot-log.txt
say "BOTLOG $(tail -3 $OUT/bot-log.txt | tr '\n' ' | ')"
timeout 60 $ADB logcat -d | grep -iE "huntbot|PROOF" | tail -20 > $OUT/logcat.txt 2>&1
say "TOTAL $(el)s"

# ---- 7. the evidence leaves the runner
cp $OUT/*.png $OUT/*.xml $OUT/proof.log $OUT/bot-log.txt $GITHUB_WORKSPACE/ 2>/dev/null
cd $GITHUB_WORKSPACE
git checkout --orphan hbproof-out >/dev/null 2>&1
git rm -rf . >/dev/null 2>&1
git clean -fdx >/dev/null 2>&1
cp $OUT/*.png $OUT/*.xml $OUT/proof.log $OUT/bot-log.txt . 2>/dev/null
git add -A
git -c user.name=ci -c user.email=ci@local commit -qm hbproof >/dev/null 2>&1
git push -f origin hbproof-out > $OUT/push.log 2>&1
say "PUSH exit=$?"
say DONE
