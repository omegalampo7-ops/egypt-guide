#!/bin/bash
# بوت انتقام السلاطين on an arm64 image under the emulator's own TCG. Hard budget: two hours of wall
# clock for the whole thing, one image, one boot. Whatever it does by then is the answer.
set +e
OUT=/tmp/hbarm; mkdir -p $OUT
export ANDROID_SDK_ROOT=$ANDROID_HOME
ADB=$ANDROID_HOME/platform-tools/adb
SDKM=$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager
AVDM=$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager
START=$(date +%s)
elapsed() { echo $(( $(date +%s) - START )); }
say() { echo "$@" >> $OUT/hbarm.log; echo "$@" >&3; }
UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36"

say "START $(date -u +%H:%M:%S)Z"
say "TOOLS sdkmanager=$([ -x $SDKM ] && echo yes || echo no) avdmanager=$([ -x $AVDM ] && echo yes || echo no)"
say "QEMU $(ls $ANDROID_HOME/emulator/qemu/linux-x86_64/ 2>/dev/null | tr '\n' ' ')"

# 1. the game package itself, straight from the same public page
curl -sL -A "$UA" -e "https://apkpure.net/" --max-time 1500 -o $OUT/game.xapk \
  "https://d.apkpure.net/b/XAPK/and.onemt.war.ar?version=latest"
say "XAPK bytes=$(stat -c%s $OUT/game.xapk 2>/dev/null) at $(elapsed)s"
mkdir -p $OUT/pkg
cd $OUT && unzip -o -q game.xapk -d pkg 2>>$OUT/hbarm.log
say "PKG $(ls $OUT/pkg | tr '\n' ' ')"
cd $GITHUB_WORKSPACE

# 2. one arm64 image. Lighter AOSP image first: it boots faster under TCG than a Google APIs one.
export ANDROID_AVD_HOME=$HOME/.android/avd
mkdir -p $ANDROID_AVD_HOME
IMG=""
for cand in "system-images;android-30;default;arm64-v8a" "system-images;android-30;google_apis;arm64-v8a" "system-images;android-34;default;arm64-v8a"; do
  yes | $SDKM --licenses >/dev/null 2>&1
  if timeout 1200 $SDKM "$cand" "emulator" "platform-tools" >$OUT/sdk.log 2>&1 && \
     [ -d "$ANDROID_HOME/${cand//;//}" ]; then
    if echo no | $AVDM create avd -n arm -k "$cand" -d pixel_2 --force >$OUT/avd.log 2>&1; then
      IMG="$cand"; say "IMAGE $cand at $(elapsed)s"
      say "AVDLIST $(ls $ANDROID_AVD_HOME | tr '\n' ' ') ini=$(find / -name 'arm.ini' -maxdepth 6 2>/dev/null | head -1)"
      break
    else
      say "AVD failed for $cand: $(tail -3 $OUT/avd.log | tr '\n' ' ')"
    fi
  else
    say "IMAGE unavailable via sdkmanager: $cand ($(tail -2 $OUT/sdk.log | tr '\n' ' '))"
  fi
done
if [ -z "$IMG" ]; then say "NO ARM64 IMAGE AVAILABLE"; say DONE; exit 0; fi

# 3. one boot, under TCG, with the clock watched
nohup $ANDROID_HOME/emulator/emulator -avd arm -no-window -no-audio -no-snapshot -no-boot-anim \
  -gpu swiftshader_indirect -accel off -memory 3072 -partition-size 6144 \
  > $OUT/emu.log 2>&1 &
EMUPID=$!
sleep 20
say "EMU $(tail -3 $OUT/emu.log | tr '\n' ' ')"
timeout 120 $ADB start-server >/dev/null 2>&1
# wait for the device, but stop the moment the emulator process dies
for i in $(seq 1 60); do
  timeout 30 $ADB wait-for-device
  $ADB shell true >/dev/null 2>&1 && { say "DEVICE answered at $(elapsed)s"; break; }
  kill -0 $EMUPID 2>/dev/null || { say "EMULATOR EXITED at $(elapsed)s: $(tail -3 $OUT/emu.log | tr '\n' ' ')"; break; }
  sleep 20
done
BOOTED=0
for i in $(seq 1 90); do
  b=$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$b" = "1" ] && { BOOTED=1; say "BOOT completed at $(elapsed)s"; break; }
  sleep 30
  if [ "$(elapsed)" -gt 4200 ]; then say "BOOT not completed at $(elapsed)s, stopping"; break; fi
  kill -0 $EMUPID 2>/dev/null || { say "EMULATOR EXITED at $(elapsed)s: $(tail -5 $OUT/emu.log | tr '\n' ' ')"; break; }
done
say "ABI $($ADB shell getprop ro.product.cpu.abi 2>/dev/null | tr -d '\r')"
$ADB exec-out screencap -p > $OUT/hbarm-00-boot.png 2>/dev/null
say "FRAME 00 bytes=$(stat -c%s $OUT/hbarm-00-boot.png 2>/dev/null)"

if [ "$BOOTED" = "1" ]; then
  # 4. the three pieces of the package, then one launch
  $ADB install-multiple -r -t $OUT/pkg/and.onemt.war.ar.apk $OUT/pkg/config.arm64_v8a.apk $OUT/pkg/UnityDataAssetPack.apk >> $OUT/hbarm.log 2>&1
  say "INSTALL exit=$? at $(elapsed)s"
  $ADB shell monkey -p and.onemt.war.ar -c android.intent.category.LAUNCHER 1 >> $OUT/hbarm.log 2>&1
  say "LAUNCH at $(elapsed)s"
  sleep 90
  $ADB exec-out screencap -p > $OUT/hbarm-01-launch.png 2>/dev/null
  say "FRAME 01 bytes=$(stat -c%s $OUT/hbarm-01-launch.png 2>/dev/null) at $(elapsed)s"
  sleep 180
  $ADB exec-out screencap -p > $OUT/hbarm-02-title.png 2>/dev/null
  say "FRAME 02 bytes=$(stat -c%s $OUT/hbarm-02-title.png 2>/dev/null) at $(elapsed)s"
  $ADB logcat -d | grep -iE "and.onemt.war|FATAL|Unity|emulator" | tail -40 >> $OUT/hbarm.log 2>&1
fi

say "TOTAL $(elapsed)s"
# 5. the frames leave the runner the same way the gate frames do
cp $OUT/*.png $OUT/hbarm.log $GITHUB_WORKSPACE/ 2>/dev/null
cd $GITHUB_WORKSPACE
git checkout --orphan hbarm-out >/dev/null 2>&1
git rm -rf . >/dev/null 2>&1
git clean -fdx >/dev/null 2>&1
cp $OUT/*.png $OUT/hbarm.log . 2>/dev/null
git add -A
git -c user.name=ci -c user.email=ci@local commit -qm hbarm >/dev/null 2>&1
git push -f origin hbarm-out > $OUT/push.log 2>&1
say "PUSH exit=$?"
say DONE
