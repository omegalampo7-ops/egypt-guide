#!/bin/bash
# Launch check for the RELEASE build type: build it for the emulator's ABI, install it fresh,
# cold start it, and watch first launch through the language picker and the location prompt.
set +e
# The update proof runs first and on its own: it needs a clean install of the previous version, and
# the tour that follows leaves the app in a state that would confuse it.
if [ -f ci/run-update-test ]; then bash ci/update-test.sh; echo "UPDATE TEST DONE" >&3; exit 0; fi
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
# Defined here, before anything uses it: a function defined further down the file is not there yet when
# the tour needs it, and the call fails silently in the middle of a run.
shot() {  # a screenshot that came back empty is retried: a 14-byte file is a failure, not a shot
  ensure_app; $ADB exec-out screencap -p > "$1"
  if [ "$(stat -c%s "$1" 2>/dev/null || echo 0)" -lt 1000 ]; then
    echo "SHOT RETRY $1" >> $OUT/tour.log; sleep 3
    $ADB shell screencap -p /sdcard/shot.png >/dev/null 2>&1
    $ADB pull /sdcard/shot.png "$1" >/dev/null 2>&1
    echo "SHOT RETRY BYTES $(stat -c%s "$1" 2>/dev/null || echo 0)" >> $OUT/tour.log
  fi
}
timeout 120 $ADB wait-for-device
for i in $(seq 1 60); do [ "$($ADB shell getprop sys.boot_completed | tr -d '\r')" = "1" ] && break; sleep 4; done
sleep 5

# Can we run the game ourselves? This run answers that and nothing else.
if [ -f ci/game-only ]; then
  bash ci/gametest.sh
bash ci/hebenu.sh
