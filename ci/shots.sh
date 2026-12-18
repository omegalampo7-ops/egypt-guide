#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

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
# Play services only when a run asks for them (ci/playstore-image): the published APK carries the real
# AdMob unit ids, and an ad request from an emulator is invalid traffic against the owner account.
IMG=google_apis; [ -f ci/playstore-image ] && IMG=google_apis_playstore
# A 3D game needs a lower bar than the default AVD gives it: ci/emu-api-35 picks the API level and the
# memory below matches what the game's own CI uses.
API_LEVEL=34; [ -f ci/emu-api-35 ] && API_LEVEL=35; [ -f ci/emu-api-30 ] && API_LEVEL=30
timeout 600 $SDKM/sdkmanager "emulator" "platform-tools" "system-images;android-$API_LEVEL;$IMG;x86_64" 2>&1 | tail -2
echo no | $SDKM/avdmanager create avd -n t -k "system-images;android-$API_LEVEL;$IMG;x86_64" -d pixel_6 --force
nohup $ANDROID_HOME/emulator/emulator -avd t -no-window -no-audio -gpu ${EMU_GPU:-swiftshader_indirect} -no-snapshot -no-boot-anim -memory 3072 > $OUT/emu.log 2>&1 &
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

# ci/lampbook-26: 2.9.4 theme + background music, on the emulator.
if [ -f ci/lb-three-record ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-three-record.sh; echo "REC DONE" >&3; exit 0; fi
if [ -f ci/lb-boot-timing ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-boot-timing.sh; echo "LB-BOOTTIME DONE" >&3; exit 0; fi
if [ -f ci/lb-ab ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-ab.sh; echo "LB-AB DONE" >&3; exit 0; fi
if [ -f ci/lb-boot ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-boot.sh; echo "LB-BOOT DONE" >&3; exit 0; fi
if [ -f ci/lb-treasure-link ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-treasure-link.sh; echo "LB-LINK DONE" >&3; exit 0; fi
if [ -f ci/lb-demo-video ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-demo-video.sh; echo "LB-DEMO DONE" >&3; exit 0; fi
if [ -f ci/lb-flat-card ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-flat-card.sh; echo "LB-FLAT DONE" >&3; exit 0; fi
if [ -f ci/lb-treasure-link ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-treasure-link.sh; echo "LB-LINK DONE" >&3; exit 0; fi
if [ -f ci/lb-demo-video ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-demo-video.sh; echo "LB-DEMO DONE" >&3; exit 0; fi
if [ -f ci/lb-candle-check ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lb-candle-check.sh; echo "LB-CANDLE DONE" >&3; exit 0; fi
if [ -f ci/ln-ads-check ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/ln-ads-check.sh; echo "LN-ADS-CHECK DONE" >&3; exit 0; fi
if [ -f ci/lampbook-check ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/lampbook-check.sh; echo "LAMPBOOK-CHECK DONE" >&3; exit 0; fi
if [ -f ci/page-shots ]; then ADB="$ADB" GITHUB_WORKSPACE="$GITHUB_WORKSPACE" bash ci/page-shots.sh; echo "PAGE-SHOTS DONE" >&3; exit 0; fi
if [ -f ci/eg-tour ]; then ADB="$ADB" bash ci/eg-tour.sh; echo "EG-TOUR DONE" >&3; exit 0; fi
if [ -f ci/lb-test ]; then ADB="$ADB" bash ci/lb-test.sh; echo "LB-TEST DONE" >&3; exit 0; fi
if [ -f ci/lb-shots ]; then ADB="$ADB" bash ci/lb-shots.sh; echo "LB-SHOTS DONE" >&3; exit 0; fi
if [ -f ci/lb-perf2 ]; then ADB="$ADB" bash ci/lb-perf2.sh; echo "LB-PERF2 DONE" >&3; exit 0; fi
if [ -f ci/lb-perf ]; then ADB="$ADB" bash ci/lb-perf.sh; echo "LB-PERF DONE" >&3; exit 0; fi
if [ -f ci/lb-fix ]; then ADB="$ADB" bash ci/lb-fix.sh; echo "LB-FIX DONE" >&3; exit 0; fi
if [ -f ci/lb-diag ]; then ADB="$ADB" bash ci/lb-diag.sh; echo "DIAG DONE" >&3; exit 0; fi
if [ -f ci/lb-chest ]; then ADB="$ADB" bash ci/lb-chest.sh; echo "CHEST DONE" >&3; exit 0; fi
if [ -f ci/qest11 ]; then ADB="$ADB" bash ci/qest11.sh; echo "QEST11 DONE" >&3; exit 0; fi
if [ -f ci/qest-run ]; then ADB="$ADB" bash ci/qest.sh; echo "QEST DONE" >&3; exit 0; fi
if [ -f ci/lampbook-notif ]; then ADB="$ADB" bash ci/lampbook-notif.sh; echo "LAMPBOOK-NOTIF DONE" >&3; exit 0; fi
if [ -f ci/lampbook-27 ]; then ADB="$ADB" bash ci/lampbook-26.sh; echo "LB27 DONE" >&3; exit 0; fi

# ci/lampbook-31: the octopus / mercury / moon treasures and the player fallback panel.
if [ -f ci/lampbook-31 ]; then ADB="$ADB" bash ci/lampbook-31.sh; echo "LAMPBOOK-31 DONE" >&3; exit 0; fi

# ci/mind-bundle-proof: our Arabic bundle built into the stock game, on the emulator.
if [ -f ci/mind-bundle-proof ]; then
  ADB="$ADB" bash ci/mind-bundle-proof.sh
  echo "MIND-BUNDLE DONE" >&3
  exit 0
fi

# ci/mind-lang-proof: the in-game language list, scrolled to the end.
if [ -f ci/mind-lang-proof ]; then
  ADB="$ADB" bash ci/mind-lang.sh
  echo "MIND-LANG DONE" >&3
  exit 0
fi

# ci/lampbook-proof: does a target="_blank" link leave the LampBook WebView?
if [ -f ci/lampbook-proof ]; then
  ADB="$ADB" bash ci/lampbook-webview.sh
  echo "LAMPBOOK-PROOF DONE" >&3
  exit 0
fi

# ci/copy-proof: the empty-guides copy and the banner slot, on a Play-services emulator.
if [ -f ci/copy-proof ]; then
  ADB="$ADB" bash ci/copy-proof.sh
  echo "COPY-PROOF DONE" >&3
  exit 0
fi

# Verify the PUBLISHED release APK on the booted emulator (installs, opens, shows an ad, no crash).
# It runs here, not at the top of the file, because $ADB only exists once platform-tools are installed
# and the device is up: the first attempt called a bare adb and died with "adb: command not found".
ADB="$ADB" bash ci/verify-release-apk.sh >&3

# ci/ENABLE_AD_PROOF: the emulator is up, so the ad-request proof can use it instead of the tour.
if [ -f ci/ENABLE_AD_PROOF ]; then
  exec bash "$(dirname "$0")/ad-request-proof.sh"
fi

# ci/ENABLE_GATE_SHOT: the consent gate only exists on a first launch, and the tour above always runs
# after it was accepted. This branch clears the app data and shoots the first screen in both
# languages, then publishes only those frames.
if [ -f ci/ENABLE_GATE_SHOT ]; then
  APK_DBG=$(ls app/build/outputs/apk/debug/*.apk 2>/dev/null | head -1)
  [ -s "$APK_DBG" ] || { echo "GATE no debug APK to install" >&3; exit 1; }
  # $ADB, not a bare adb: on this runner adb is not on PATH here, and a bare call returned nothing,
  # which is how the first attempt produced four zero-byte files and still reported success.
  "$ADB" install -r "$APK_DBG" >/dev/null 2>&1 || { echo "GATE install failed" >&3; exit 1; }
  grab_shot() { # $1 = label, $2 = wait seconds, $3 = suffix
    sleep "$2"
    "$ADB" exec-out screencap -p > "/tmp/shots/gate-$1-$3.png" 2>/dev/null
    local n; n=$(stat -c%s "/tmp/shots/gate-$1-$3.png" 2>/dev/null || echo 0)
    if [ "$n" -lt 50000 ]; then
      sleep 4
      "$ADB" exec-out screencap -p > "/tmp/shots/gate-$1-$3.png" 2>/dev/null
      n=$(stat -c%s "/tmp/shots/gate-$1-$3.png" 2>/dev/null || echo 0)
    fi
    echo "GATE $1 $3 bytes=$n" >&3
  }
  grab_gate() { # $1 = label
    "$ADB" shell pm clear $PKG >/dev/null 2>&1
    sleep 2
    "$ADB" shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
    grab_shot "$1" 12 12s
    grab_shot "$1" 6 18s
  }
  # Run 48760617586 captured the "ar" frames in English: `settings put system system_locales ar-EG`
  # alone does not change what the app resolves at launch. Set the persisted system locale and
  # restart zygote instead, then wait for boot before capturing.
  set_locale() { # $1 = ar-EG | en-US
    "$ADB" root >/dev/null 2>&1 || true; sleep 2
    "$ADB" shell settings put system system_locales "$1" >/dev/null 2>&1
    "$ADB" shell setprop persist.sys.locale "$1" >/dev/null 2>&1
    "$ADB" shell 'setprop ctl.restart zygote' >/dev/null 2>&1
    for i in $(seq 1 40); do [ "$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break; sleep 3; done
    sleep 12
    echo "GATE locale=$("$ADB" shell getprop persist.sys.locale | tr -d '\r') system_locales=$("$ADB" shell settings get system system_locales | tr -d '\r')" >&3
  }
  set_locale ar-EG
  grab_gate ar
  set_locale en-US
  grab_gate en
  BIG=$(ls -l /tmp/shots/gate-*.png 2>/dev/null | awk '$5>50000' | wc -l)
  echo "GATE usable frames=$BIG of 4" >&3
  [ "$BIG" -ge 1 ] || { echo "GATE all frames empty" >&3; exit 1; }
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan gate-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp /tmp/shots/gate-*.png . 2>/dev/null
  # The release-APK frames too: they are the proof that the published build opens and shows an ad.
  cp /tmp/shots/release-0*.png /tmp/shots/release-01b-*.png /tmp/shots/release-01c-*.png /tmp/shots/release-01d-*.png . 2>/dev/null
  git add -A; git commit -qm gate; git push -f origin gate-out > /tmp/shots/push-gate.log 2>&1
  echo "PUSH GATE exit=$?" >&3
  exit 0
fi

# Lampo Note: install the APK a visitor downloads from itch and look at its first screen.
if [ -f ci/lampo-check ]; then
  bash ci/lampo-check.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan lampo-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp /tmp/shots/lampo-*.png /tmp/shots/lampo.log . 2>/dev/null
  git add -A; git commit -qm lampo; git push -f origin lampo-out > /tmp/shots/push.log 2>&1
  echo "LAMPO CHECK DONE" >&3
  exit 0
fi
# The four 21 KB itch "apps": install each, open it, record the screen.
if [ -f ci/tiny-apps ]; then
  bash ci/tinyapps.sh
  echo "TINY RUN DONE" >&3
  exit 0
fi
# The Mindustry Arabic menu pass: install, open, read the menu, one frame.
if [ -f ci/mind-only ]; then
  bash ci/mind.sh
  echo "MIND RUN DONE" >&3
  exit 0
fi
# صنايع registration: send the code, and confirm it when the code is supplied.
if [ -f ci/s3code-only ]; then
  bash ci/s3code.sh
  echo "S3CODE RUN DONE" >&3
  exit 0
fi
# صنايع: build the app from sanaye3/ and drive it end to end on this emulator.
if [ -f ci/s3app-only ]; then
  bash ci/s3build.sh
  echo "S3APP RUN DONE" >&3
  exit 0
fi
# A recording pass: one short clip of the release build, nothing else in it.
if [ -f ci/record-only ]; then
  bash ci/record.sh
  echo "RECORD RUN DONE" >&3
  # the launch check for صنايع rides along on the emulator this run already booted
  if [ -f ci/fixtures/sanaye3-1.1.4-test.apk ]; then bash ci/sanaye3.sh; else echo "sanaye3 fixture missing" >&3; fi
  exit 0
fi
# Can we run the game ourselves? This run answers that and nothing else.
if [ -f ci/game-only ]; then
  bash ci/gametest.sh
  echo "GAME RUN DONE" >&3
  exit 0
fi
# A HuntBot proof run: that APK comes from outside this repo, so this skips the Egypt Guide build.
if [ -f ci/hb30-only ]; then
  bash ci/hb30.sh
  echo "HB30 RUN DONE" >&3
  exit 0
fi
if [ -f ci/hb29h-only ]; then
  bash ci/hb29h.sh
  echo "HB29H RUN DONE" >&3
  exit 0
fi
if [ -f ci/hb29g-only ]; then
  bash ci/hb29g.sh
  echo "HB29G RUN DONE" >&3
  exit 0
fi
if [ -f ci/hb28g-only ]; then
  bash ci/hb28g.sh
  echo "HB28G RUN DONE" >&3
  exit 0
fi
if [ -f ci/hb28-only ]; then
  bash ci/hb28.sh
  echo "HB28 RUN DONE" >&3
  exit 0
fi
if [ -f ci/hb27d-only ]; then
  bash ci/hb27d.sh
  echo "HB27D RUN DONE" >&3
  exit 0
fi
if [ -f ci/hb27-only ]; then
  bash ci/hb27.sh
  echo "HB27 RUN DONE" >&3
  exit 0
fi
if [ -f ci/hb26-only ]; then
  bash ci/hb26.sh
  echo "HB26 RUN DONE" >&3
  exit 0
fi
if [ -f ci/hb25-only ]; then
  bash ci/hb25.sh
  echo "HB25 RUN DONE" >&3
  exit 0
fi
if [ -f ci/huntbot-cycle-only ]; then
  bash ci/huntbot-cycle.sh
  echo "HUNTBOT-CYCLE RUN DONE" >&3
  exit 0
fi
if [ -f ci/huntbot-only ]; then
  bash ci/huntbot-proof.sh
  echo "HUNTBOT-ONLY RUN DONE" >&3
  exit 0
fi

# The release build type, ads on (NO_ADS unset), signed with the CI debug key only so it can install
# here. Same variant as the store APK apart from ABI and signing key, neither of which changes code.
# Google test units only: an emulator impression on a real unit is invalid traffic against the
# owner AdMob account, so every emulator build here carries test ids.
BANNER_UNIT=ca-app-pub-3940256099942544/6300978111 INTERSTITIAL_UNIT=ca-app-pub-3940256099942544/1033173712 REWARDED_UNIT=ca-app-pub-3940256099942544/5224354917 ABI_ALL=1 ./gradlew assembleRelease --console=plain \
  -Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore \
  -Pandroid.injected.signing.store.password=android \
  -Pandroid.injected.signing.key.alias=androiddebugkey \
  -Pandroid.injected.signing.key.password=android > $OUT/rebuild.log 2>&1
echo "BUILD EXIT $?" >&3
APK=$(ls app/build/outputs/apk/release/*.apk 2>/dev/null | head -1)
echo "APK $APK" >&3
ls -l $APK >> $OUT/rebuild.log 2>&1

$ADB uninstall $PKG >/dev/null 2>&1
$ADB install -r $APK
echo "INSTALL EXIT $?" >&3
$ADB shell pm grant $PKG android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
$ADB logcat -c >/dev/null 2>&1
$ADB shell am start -W -n $PKG/com.egyptguide.MainActivity > $OUT/launch.txt 2>&1
echo "START EXIT $?" >&3
sleep 15
$ADB exec-out screencap -p > $OUT/01-first-launch.png
$ADB shell uiautomator dump /sdcard/s1.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s1.xml > $OUT/screen-01-first-launch.xml 2>&1
$ADB logcat -d > $OUT/logcat-launch.txt 2>&1
$ADB logcat -d | grep -iE "FATAL EXCEPTION|AndroidRuntime" | tail -60 > $OUT/crash.txt
echo "CRASH LINES $(grep -c . $OUT/crash.txt)" >&3

# The night's two proofs in one run: the audit of every screen, then the map measured before and after.
if [ -f ci/qf-build ]; then
  bash ci/qf.sh
  echo "QF DONE" >&3
  exit 0
fi
if [ -f ci/qf-shots ]; then bash ci/qfshots.sh; exit 0; fi
# One frame of the map header only: the counters read off the loaded data. Cheapest way to see them.
if [ -f ci/counter ]; then bash ci/counter-check.sh; exit 0; fi
if [ -f ci/cards ]; then
  bash ci/cards.sh
  echo "CARDS DONE" >&3
  exit 0
fi
if [ -f ci/audit ] || [ -f ci/audit2 ] || [ -f ci/audit3 ] || [ -f ci/map-perf ]; then
  [ -f ci/audit ] && bash ci/audit.sh
  [ -f ci/audit2 ] && bash ci/audit2.sh
  [ -f ci/audit3 ] && bash ci/audit3.sh
  [ -f ci/map-perf ] && bash ci/map-perf.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan shots-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/audit-*.png $OUT/audit2-*.png $OUT/audit3-*.png $OUT/audit2.log $OUT/audit3.log $OUT/audit.log $OUT/crash.txt $OUT/map-*.png $OUT/before.mp4 $OUT/after.mp4 $OUT/map-perf.log . 2>/dev/null
  git add -A; git commit -qm shots; git push -f origin shots-out > $OUT/push.log 2>&1
  echo "SHOTS DONE" >&3
  exit 0
fi

# The map measured before and after.
if [ -f ci/map-perf ]; then
  bash ci/map-perf.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan map-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/map-*.png $OUT/before.mp4 $OUT/after.mp4 $OUT/map-perf.log . 2>/dev/null
  git add -A; git commit -qm map-perf; git push -f origin map-out > $OUT/push.log 2>&1
  echo "MAP PERF DONE" >&3
  exit 0
fi

# The update bar, on a real version step.
if [ -f ci/update-check ]; then
  bash ci/update-check.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan update-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/update-*.png $OUT/update.log . 2>/dev/null
  git add -A; git commit -qm update; git push -f origin update-out > $OUT/push.log 2>&1
  echo "UPDATE CHECK DONE" >&3
  exit 0
fi

# Two proofs, one run: a notification for a status change, and the licence field's Arabic refusal.
if [ -f ci/final-check ]; then
  bash ci/final-check.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan final-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/gate-en.png $OUT/privacy-en.png $OUT/lampo-home.png $OUT/final.log . 2>/dev/null
  git add -A; git commit -qm final; git push -f origin final-out > $OUT/push.log 2>&1
  echo "FINAL CHECK DONE" >&3
  exit 0
fi


if [ -f ci/gate-check ]; then
  bash ci/release-gate.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan gate-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp /tmp/gate/*.png /tmp/gate/gate.log . 2>/dev/null
  git add -A; git commit -qm gate; git push -f origin gate-out > $OUT/push.log 2>&1
  echo "GATE CHECK DONE" >&3
  exit 0
fi

if [ -f ci/appcheck ]; then
  bash ci/appcheck.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan app-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/app-*.png $OUT/appcheck.log . 2>/dev/null
  git add -A; git commit -qm appcheck; git push -f origin app-out > $OUT/push.log 2>&1
  echo "APP CHECK DONE" >&3
  exit 0
fi

if [ -f ci/notify-check ] || [ -f ci/place-check ] || [ -f ci/consent-check ]; then
  [ -f ci/notify-check ] && bash ci/proof-check.sh
  [ -f ci/place-check ] && bash ci/place-check.sh
  [ -f ci/consent-check ] && bash ci/consent-check.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan notify-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/notify-*.png $OUT/place-*.png $OUT/help-*.png $OUT/consent-*.png $OUT/notify.log $OUT/place.log $OUT/consent.log . 2>/dev/null
  git add -A; git commit -qm proof; git push -f origin notify-out > $OUT/push.log 2>&1
  echo "PROOF RUN DONE" >&3
  exit 0
fi

if [ -f ci/notify-check ]; then
  bash ci/proof-check.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan notify-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/notify-*.png $OUT/notify.log . 2>/dev/null
  git add -A; git commit -qm notify; git push -f origin notify-out > $OUT/push.log 2>&1
  echo "NOTIFY CHECK DONE" >&3
  exit 0
fi

# One card, one frame: the place whose card used to head with a bare English word.
if [ -f ci/card-check ]; then
  bash ci/card-check.sh
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan card-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/card-*.png $OUT/card.log . 2>/dev/null
  git add -A; git commit -qm card; git push -f origin card-out > $OUT/push.log 2>&1
  echo "CARD CHECK DONE" >&3
  exit 0
fi

# Promo footage: no tour, no rows, no keys. See ci/video.sh.
if [ -f ci/video-only ] || [ -f ci/map-promo ]; then
  if [ -f ci/map-promo ]; then bash ci/map-promo.sh; else bash ci/video.sh; fi
  if [ ! -s $OUT/tour.mp4 ]; then
    echo "VIDEO-ONLY RUN FAILED: no mp4 was recorded, see the log" >&3
    exit 1
  fi
  cd $GITHUB_WORKSPACE
  git config user.name "ci"; git config user.email "ci@example.com"
  git checkout --orphan video-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/tour.mp4 $OUT/video.log $OUT/v-*.png . 2>/dev/null
  git add -A; git commit -qm video; git push -f origin video-out > $OUT/push.log 2>&1
  echo "VIDEO-ONLY RUN DONE" >&3
  exit 0
fi

# A proof-only run: the interstitial check needs the installed build and nothing else, so a run
# with this flag skips the whole tour. The flag is deleted from the repo as soon as the proof lands.
if [ -f ci/interstitial-only ]; then
  bash ci/interstitial-check.sh

  echo "INTERSTITIAL-ONLY RUN DONE" >&3
  exit 0
fi

tap() {
  $ADB shell uiautomator dump /sdcard/s.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/s.xml > /tmp/s.xml 2>&1
  local c
  c=$(python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1].lower()
try: root = ET.parse('/tmp/s.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PY
)
  [ -z "$c" ] && { echo "MISS $1" >> $OUT/tour.log; return 1; }
  echo "TAP $1 -> $c" >> $OUT/tour.log
  $ADB shell input tap $c; sleep 4
}

# ---- proofs after a press -----------------------------------------------------------------------
# A tap that lands and a tap that does nothing read the same in a log, so the step that actually broke
# gets reported three screens later. These helpers check the screen after every press that a later
# assertion depends on, and stop the tour at the real fault instead of letting the failures cascade.

# Exact node text, for a label that is also a substring of other labels.
tapx() {
  $ADB shell uiautomator dump /sdcard/sx.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/sx.xml > /tmp/sx.xml 2>&1
  local c
  c=$(python3 - "$1" <<'PYX'
import sys, re, xml.etree.ElementTree as ET
want = sys.argv[1].strip().lower()
try: root = ET.parse('/tmp/sx.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if (n.get(a) or '').strip().lower() == want:
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PYX
)
  [ -z "$c" ] && { echo "MISS exact $1" >> $OUT/tour.log; return 1; }
  echo "TAP exact $1 -> $c" >> $OUT/tour.log
  $ADB shell input tap $c; sleep 4
}

# The keyboard covers the lower half of the form. A tap on a control that sits under it lands on the
# keyboard, which is what happened to the date button: the picker never opened, and every step after it
# failed on screens that had nothing to do with the real fault. This puts the keyboard away and proves
# it is gone before the next tap.
ime_down() {
  local i p
  for i in 1 2 3; do
    $ADB shell uiautomator dump /sdcard/im.xml >/dev/null 2>&1
    $ADB shell cat /sdcard/im.xml > /tmp/im.xml 2>&1
    p=$(grep -c 'inputmethod' /tmp/im.xml 2>/dev/null || true)
    [ "${p:-0}" = "0" ] && { echo "IME down" >> $OUT/tour.log; return 0; }
    $ADB shell input keyevent 4; sleep 2
  done
  echo "IME STILL UP after three BACKs" >> $OUT/tour.log
  return 1
}

# A fingerprint of what the screen is showing.
screen_sig() {
  $ADB shell uiautomator dump /sdcard/sg.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/sg.xml > /tmp/sg.xml 2>&1
  python3 - <<'PYS'
import xml.etree.ElementTree as ET, hashlib
try: root = ET.parse('/tmp/sg.xml').getroot()
except Exception: print('nosig'); raise SystemExit
s = '|'.join(sorted((n.get('text') or '') + '~' + (n.get('content-desc') or '') for n in root.iter('node')))
print(hashlib.md5(s.encode()).hexdigest()[:12])
PYS
}

# tap, then prove the screen changed. A control can be found in the dump and still not be pressable,
# because it is disabled or under the keyboard.
tapv() {  # label
  local before after i
  ime_down || true
  before=$(screen_sig)
  for i in 1 2 3; do
    if tap "$1"; then
      sleep 2; after=$(screen_sig)
      if [ -n "$after" ] && [ "$after" != "nosig" ] && [ "$after" != "$before" ]; then
        echo "TAPV $1 changed the screen" >> $OUT/tour.log; return 0
      fi
      echo "TAPV $1 landed but the screen did not change" >> $OUT/tour.log
      before=$after
    fi
    $ADB shell input swipe 540 1600 540 900 400; sleep 2
  done
  echo "TAPV MISS $1" >> $OUT/tour.log
  return 1
}

# A named assertion run before a press that matters. It stops the tour with the real reason instead of
# letting a dozen failures follow on screens that only broke because this one did. The EXIT trap still
# deletes the test guide and retires the key, so stopping early cannot leave a row behind.
precheck() {  # label command...
  local label=$1; shift
  if "$@"; then
    echo "PRECHECK ok: $label" >> $OUT/tour.log
  else
    fail "precheck failed: $label"
    echo "TOUR STOPPED AT THIS STEP" >> $OUT/tour.log
    exit 1
  fi
}

# The form shows a date: the button no longer says "pick a start date" and a date is printed in its
# place. This is exactly the state the send button's enabled rule depends on.
date_shown() {
  $ADB shell uiautomator dump /sdcard/ds.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/ds.xml > /tmp/ds.xml 2>&1
  local r rc
  r=$(python3 - <<'PYD'
import re, xml.etree.ElementTree as ET
tr = str.maketrans('٠١٢٣٤٥٦٧٨٩', '0123456789')
try: root = ET.parse('/tmp/ds.xml').getroot()
except Exception: print('no dump'); raise SystemExit(1)
texts = [((n.get('text') or '') + ' ' + (n.get('content-desc') or '')).translate(tr) for n in root.iter('node')]
for t in texts:
    if 'اختار تاريخ البداية' in t or 'Pick start date' in t:
        print('the date button still says pick a start date'); raise SystemExit(1)
for t in texts:
    m = re.search(r'\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4}', t)
    if m:
        print('date on the form: ' + m.group(0)); raise SystemExit(0)
print('no date printed on the form'); raise SystemExit(1)
PYD
)
  rc=$?
  echo "DATE $r" >> $OUT/tour.log
  return $rc
}

# Same lookup as tap, but it only reports where the control sits. Used where pressing it would change
# the owner's real data.
findb() {
  $ADB shell uiautomator dump /sdcard/sb.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/sb.xml > /tmp/sb.xml 2>&1
  python3 - "$1" <<'PYB'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1].lower()
try: root = ET.parse('/tmp/sb.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            print(n.get('bounds','')); raise SystemExit
print('')
PYB
}

# The map states its own numbers in its content description: zoom, how many kilometres wide the view
# is, the size of the box it searched, how many pins and clusters it is drawing, where its biggest
# cluster sits on screen, and how many places it holds. The tour reads that line instead of guessing
# from a screenshot, and taps the cluster the map says is there instead of a fixed coordinate.
dump_ui() {  # $1 = local file; retried, because a dump fails while the map is still moving
  local f=$1 i
  for i in 1 2 3 4; do
    $ADB shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    $ADB shell cat /sdcard/ui.xml > "$f" 2>/dev/null
    [ "$(stat -c%s "$f" 2>/dev/null || echo 0)" -gt 500 ] && return 0
    sleep 2
  done
  return 1
}
mapstat() {
  dump_ui /tmp/map_ui.xml || true
  grep -o 'zoom=[^"]*' /tmp/map_ui.xml 2>/dev/null | head -1
}
mapzoom() { echo "$1" | sed -n 's/.*zoom=\([0-9.]*\).*/\1/p'; }
mapc0()   { echo "$1" | sed -n 's/.*c0=\([0-9]*,[0-9]*\).*/\1/p'; }
zoom_to() {  # target-zoom label shot-name
  local target=$1 label=$2 name=$3 i line z pt z0 zend
  z0=$(mapzoom "$(mapstat)")
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    line=$(mapstat); z=$(mapzoom "$line")
    [ -z "$z" ] && { echo "MAP $label NO READING" >> $OUT/tour.log; break; }
    awk -v z="$z" -v t="$target" 'BEGIN{exit !(z+0 >= t+0)}' && break
    pt=$(mapc0 "$line")
    [ -z "$pt" ] && { echo "MAP $label STOPPED at zoom=$z, no cluster on screen" >> $OUT/tour.log; break; }
    echo "MAP $label TAP CLUSTER $pt from zoom=$z" >> $OUT/tour.log
    $ADB shell input tap ${pt%,*} ${pt#*,}; sleep 5
  done
  sleep 2
  shot $OUT/$name
  dump_ui $OUT/screen-$name.xml || true
  zend=$(mapzoom "$(mapstat)")
  echo "MAP $label $(mapstat)" >> $OUT/tour.log
  echo "ZOOM $label start=${z0:-none} end=${zend:-none} target=$target" >> $OUT/tour.log
  # The assertion, from the same reading the taps used: the camera has to have moved, and it has to have
  # reached the level the shot claims to show.
  if [ -z "$zend" ] || [ -z "$z0" ]; then
    fail "zoom $label: no zoom reading"
  elif awk -v a="$zend" -v b="$z0" 'BEGIN{exit !(a+0 > b+0)}'; then
    awk -v a="$zend" -v t="$target" 'BEGIN{exit !(a+0 >= t+0)}' || fail "zoom $label: reached only $zend of $target"
  else
    fail "zoom $label: cluster taps did not move the camera (stayed at $z0)"
  fi
}

# The markers are drawn by Compose now, so "it draws" and "it still taps right" are two separate
# claims. The map names one single marker near its middle; this taps exactly that point and checks that
# the card which opens carries the same name. A sheet appearing is not evidence; the name is.
pin_tap() {  # label
  local label=$1 line p xy name
  line=$(mapstat)
  p=$(printf '%s' "$line" | sed -n 's/.*p1=//p')
  case "$p" in
    ""|none) echo "PIN $label NONE (map named no single marker)" >> $OUT/tour.log; return 1 ;;
  esac
  xy=${p%%|*}; name=${p#*|}
  echo "PIN $label tap $xy for '$name'" >> $OUT/tour.log
  $ADB shell input tap ${xy%,*} ${xy#*,}; sleep 5
  # dump_ui retries: a single uiautomator dump fails while the map is still moving, and a failed dump
  # used to be reported as "the card does not show that name", which is a false failure.
  dump_ui /tmp/pin_ui.xml || true
  if grep -qF "$name" /tmp/pin_ui.xml 2>/dev/null; then
    echo "STEP pin tap $label ok (card shows '$name')" >> $OUT/tour.log
  else
    echo "STEP pin tap $label FAILED (tapped '$name', card does not show that name)" >> $OUT/tour.log
  fi
  shot $OUT/pin-$label.png
  tap "إغلاق" || tap "Close" || true
  sleep 3
}

# The evidence sheet's text field: tapping its label does not always focus it, so the typed text went
# nowhere and the confirm button stayed grey. This taps the field itself, by its own bounds.
tap_edit() {
  $ADB shell uiautomator dump /sdcard/se.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/se.xml > /tmp/se.xml 2>&1
  local c
  c=$(python3 - <<'PYE'
import re, xml.etree.ElementTree as ET
try: root = ET.parse('/tmp/se.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    if n.get('class','').endswith('EditText'):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PYE
)
  [ -z "$c" ] && { echo "MISS-EDIT" >> $OUT/tour.log; return 1; }
  echo "TAP-EDIT -> $c" >> $OUT/tour.log
  $ADB shell input tap $c; sleep 2
}

# The nth text field on screen, in top-to-bottom order. The register form has four, and `input text`
# goes to whatever has focus, so the field has to be tapped by name rather than assumed.
tap_edit_n() {
  $ADB shell uiautomator dump /sdcard/sen.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/sen.xml > /tmp/sen.xml 2>&1
  local c
  c=$(python3 - "$1" <<'PYN'
import sys, re, xml.etree.ElementTree as ET
want = int(sys.argv[1])
try: root = ET.parse('/tmp/sen.xml').getroot()
except Exception: print(''); raise SystemExit
fields = []
for n in root.iter('node'):
    if n.get('class','').endswith('EditText'):
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
        fields.append(((b[1], b[0]), ((b[0]+b[2])//2, (b[1]+b[3])//2)))
fields.sort()
if want < len(fields): print(fields[want][1][0], fields[want][1][1])
else: print('')
PYN
)
  [ -z "$c" ] && { echo "MISS-EDIT-$1" >> $OUT/tour.log; return 1; }
  echo "TAP-EDIT-$1 -> $c" >> $OUT/tour.log
  $ADB shell input tap $c; sleep 2
}

# Whether the sheet's confirm button is actually pressable, read from the node the tap would land on.
confirm_enabled() {
  $ADB shell uiautomator dump /sdcard/sf.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/sf.xml > /tmp/sf.xml 2>&1
  python3 - <<'PYF'
import xml.etree.ElementTree as ET
try: root = ET.parse('/tmp/sf.xml').getroot()
except Exception: print('unknown'); raise SystemExit
last=None
for n in root.iter('node'):
    t=(n.get('text') or '')+(n.get('content-desc') or '')
    if 'اعتماد' in t or 'Approve' in t: last=n.get('enabled')
print(last or 'not-found')
PYF
}

# A step that failed on its own evidence goes here, and the run ends red. A screenshot nobody looks at is
# not an assertion: twelve cluster taps that all left the zoom at 5.20 have to fail the run by themselves.
FAILS="$OUT/failures.txt"
fail() { echo "$1" >> "$FAILS"; echo "STEP FAILED: $1" >> $OUT/tour.log; }

# A tap that retries: after a cold start the app can take seconds to draw the control, and a single
# missed tap used to skip the whole admin path and still print a clean-looking log.
tapr() {
  local i
  for i in 1 2 3 4 5; do tap "$@" && return 0; sleep 3; done
  return 1
}

# A dialog's confirm button repeats the label of the card button underneath it, and the dialog is
# later in the tree, so the last match is the one on top.
tap_last() {
  $ADB shell uiautomator dump /sdcard/st.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/st.xml > /tmp/st.xml 2>&1
  local c
  c=$(python3 - "$1" <<'PYT'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1].lower()
try: root = ET.parse('/tmp/st.xml').getroot()
except Exception: print(''); raise SystemExit
last = None
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            last = ((b[0]+b[2])//2, (b[1]+b[3])//2)
if last: print(last[0], last[1])
else: print('')
PYT
)
  [ -z "$c" ] && { echo "MISS-LAST $1" >> $OUT/tour.log; return 1; }
  echo "TAP-LAST $1 -> $c" >> $OUT/tour.log
  $ADB shell input tap $c; sleep 4
}

# The tour once drifted into the Google search app and typed the admin key there. Check which app
# has focus before anything is typed or captured, and bring Egypt Guide back if it is not on top.
ensure_app() {
  local f
  f=$($ADB shell dumpsys window | grep -E "mCurrentFocus" | head -1)
  case "$f" in
    *$PKG*) return 0 ;;
  esac
  echo "FOCUS LOST ($f) -> relaunch" >> $OUT/tour.log
  $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 6
}

ensure_app; sleep 5; tapr "العربية" || tapr "English"
sleep 5
$ADB exec-out screencap -p > $OUT/02-after-language.png
$ADB shell uiautomator dump /sdcard/s2.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s2.xml > $OUT/screen-02-after-language.xml 2>&1
tap "While using" || tap "أثناء استخدام" || tap "Allow" || tap "السماح"
sleep 6
$ADB exec-out screencap -p > $OUT/03-after-location.png
$ADB shell uiautomator dump /sdcard/s3.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s3.xml > $OUT/screen-03-after-location.xml 2>&1
# ---- hidden owner admin screen: long-press the title, key in, approve a pending guide ----
# The key is never in this repo. CI derives it from the run id and the owner inserts the matching
# row in public.admin_keys for the length of the run, then deletes it.
API=https://wzntzpqnxgckuoortmze.supabase.co
ANONKEY=$(grep -o 'const val KEY = "[^"]*"' app/src/main/java/com/egyptguide/Api.kt | head -1 | sed 's/.*"\([^"]*\)"/\1/')
ADMIN_KEY="${ADMIN_KEY:-}"
if [ -z "$ADMIN_KEY" ] && [ -n "$GITHUB_RUN_ID" ]; then
  ADMIN_KEY=$(printf 'eg-admin-ci:%s:%s' "$GITHUB_REPOSITORY" "$GITHUB_RUN_ID" | sha256sum | cut -d' ' -f1)
fi
echo "ADMIN KEY LEN ${#ADMIN_KEY}" >> $OUT/tour.log
for i in $(seq 1 40); do
  code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API/rest/v1/rpc/admin_pending_guides" -H "apikey: $ANONKEY" -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" -d "{\"p_key\":\"$ADMIN_KEY\"}")
  echo "admin key check $i -> $code" >> $OUT/tour.log
  [ "$code" = "200" ] && break
  sleep 15
done

longpress() {
  $ADB shell uiautomator dump /sdcard/s.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/s.xml > /tmp/s.xml 2>&1
  local c
  c=$(python3 - "$1" <<'PYS'
import sys, re, xml.etree.ElementTree as ET
needle = sys.argv[1].lower()
try: root = ET.parse('/tmp/s.xml').getroot()
except Exception: print(''); raise SystemExit
for n in root.iter('node'):
    for a in ('text','content-desc'):
        if needle in (n.get(a) or '').lower():
            b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
            print((b[0]+b[2])//2,(b[1]+b[3])//2); raise SystemExit
print('')
PYS
)
  [ -z "$c" ] && { echo "MISS-LONG $1" >> $OUT/tour.log; return 1; }
  echo "LONG $1 -> $c" >> $OUT/tour.log
  set -- $c
  $ADB shell input swipe $1 $2 $1 $2 900; sleep 5
}

# The approve button that belongs to one named card, not the first one on screen. The owner's pending
# list is ordered oldest first, so a second fixture made before the row under test sits above it, and a
# positional tap approves the wrong guide. That is the one thing this tour must make impossible.
tap_approve_in_card() {
  $ADB shell uiautomator dump /sdcard/sc.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/sc.xml > /tmp/sc.xml 2>&1
  local c
  c=$(python3 - "$1" <<'PYC'
import sys, re, xml.etree.ElementTree as ET
name = sys.argv[1]
try: root = ET.parse('/tmp/sc.xml').getroot()
except Exception: print(''); raise SystemExit
def box(n):
    return [int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
namey = None
for n in root.iter('node'):
    if (n.get('text') or '').strip() == name:
        namey = box(n)[1]; break
if namey is None: print(''); raise SystemExit
best = None
for n in root.iter('node'):
    t = (n.get('text') or '') + (n.get('content-desc') or '')
    if '\u0627\u0639\u062a\u0645\u0627\u062f' in t or 'Approve' in t:
        b = box(n); cy = (b[1] + b[3]) // 2
        if cy > namey and (best is None or cy < best[0]):
            best = (cy, (b[0] + b[2]) // 2)
if best: print(best[1], best[0])
else: print('')
PYC
)
  [ -z "$c" ] && { echo "MISS-APPROVE-IN-CARD $1" >> $OUT/tour.log; return 1; }
  echo "APPROVE-IN-CARD $1 -> $c" >> $OUT/tour.log
  $ADB shell input tap $c; sleep 5
}

# ---- the approve path, on a row this run creates and deletes ----
# The panel opens on Reports; the pending guides live on the guides tab, which is why this tap always
# missed. The row it approves belongs to this run: registered through the same endpoint a guide signs up
# with, approved through the real button and its evidence sheet, then deleted. Nothing the tour makes
# can reach a real user, and the assertion reads the row's own status rather than the screen.
TESTNAME="CI TEST - DELETE ME"
TESTKEY="citest-$GITHUB_RUN_ID"
testguide_del() {
  # One function, pinned names inside its own body: it can only remove a row named CI TEST - DELETE ME
  # or CITEST-GUIDE, plus bookings whose contact is exactly CITEST-CI.
  curl -s -o /dev/null -X POST "$API/rest/v1/rpc/admin_delete_test_data" -H "apikey: $ANONKEY" \
    -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" \
    -d "{\"p_key\":\"$ADMIN_KEY\"}"
}
testguide_status() {
  # Read the CI rows and pick this one by id. admin_guide_status pins the old fixture name inside its
  # body, so it answered "none" for a row named CITEST-GUIDE that really was approved.
  curl -s -X POST "$API/rest/v1/rpc/admin_test_guides" -H "apikey: $ANONKEY" \
    -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" \
    -d "{\"p_key\":\"$ADMIN_KEY\"}" \
  | python3 -c "import sys,json
try: a=json.load(sys.stdin)
except Exception: a=[]
print(next((r.get('status','none') for r in a if r.get('id')=='$1'), 'none'))"
}
# The delete function has the test name pinned inside its own body, so the key alone can only ever remove
# a row named exactly $TESTNAME - never a real guide, whatever name it is handed.
# A run that died between registering and deleting leaves its row behind, so sweep before making a new
# one and sweep again however this script ends.
testguide_del
# A full-screen interstitial can land on top of the tap that opens a guide, and then every step after it
# reads an ad view: that is what made the request form look like it never opened. It is dismissed by its
# own Close control, and only when the ad markers are actually on screen, so an app dialog is never
# closed by mistake.
dismiss_ad() {
  local i c
  for i in 1 2 3; do
    $ADB shell uiautomator dump /sdcard/sad.xml >/dev/null 2>&1
    $ADB shell cat /sdcard/sad.xml > /tmp/sad.xml 2>&1
    c=$(python3 - <<'PYA'
import re, xml.etree.ElementTree as ET
try: root = ET.parse('/tmp/sad.xml').getroot()
except Exception: print(''); raise SystemExit
nodes = list(root.iter('node'))
blob = " ".join(((n.get('text') or '') + (n.get('content-desc') or '')) for n in nodes).lower()
if 'test ad' not in blob and 'gclid' not in blob:
    print(''); raise SystemExit
for n in nodes:
    t = ((n.get('text') or '') + (n.get('content-desc') or '')).strip().lower()
    if t in ('close', 'إغلاق', '×', 'x'):
        b = [int(x) for x in re.findall(r'\d+', n.get('bounds', '[0,0][0,0]'))]
        print((b[0] + b[2]) // 2, (b[1] + b[3]) // 2); raise SystemExit
print('')
PYA
)
    [ -z "$c" ] && return 0
    echo "DISMISS AD -> $c" >> $OUT/tour.log
    $ADB shell input tap $c; sleep 5
  done
  return 0
}

# Open a guide's detail screen by name, retried and scrolled: the request button sits below the fold on
# some layouts, and a tap that landed on an interstitial used to fail six assertions downstream.
open_guide_detail() {
  local i j
  for i in 1 2 3; do
    tap "$1" || true; sleep 6
    dismiss_ad
    for j in 1 2 3; do
      $ADB shell uiautomator dump /sdcard/sgd.xml >/dev/null 2>&1
      $ADB shell cat /sdcard/sgd.xml > /tmp/sgd.xml 2>&1
      if grep -q 'اطلب المرشد ده' /tmp/sgd.xml 2>/dev/null; then
        echo "GUIDE DETAIL open for $1 (attempt $i)" >> $OUT/tour.log; return 0
      fi
      $ADB shell input swipe 540 1500 540 900 400; sleep 2
    done
    echo "GUIDE DETAIL retry $i for $1" >> $OUT/tour.log
  done
  return 1
}

# The registration form only appears when no guide profile is open. After the marketplace half, the guide
# this run registered is still signed in on this install, so the guide button opens that dashboard.
open_register_form() {
  tap "أنا مرشد" || tap "I am a guide"; sleep 7
  dismiss_ad
  $ADB shell uiautomator dump /sdcard/srf.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/srf.xml > /tmp/srf.xml 2>&1
  if grep -q 'اخرج من ملف المرشد' /tmp/srf.xml 2>/dev/null; then
    echo "GUIDE PROFILE already open -> leaving it" >> $OUT/tour.log
    tap "اخرج من ملف المرشد" || tap "Exit guide profile" || true; sleep 5
    tap "أنا مرشد" || tap "I am a guide"; sleep 7
    dismiss_ad
  fi
}

pick_date() {
  ime_down || true
  tap "اختار تاريخ البداية" || tap "Pick start date" || { echo "PICKER the date button was not found" >> $OUT/tour.log; return 1; }
  sleep 3
  $ADB shell uiautomator dump /sdcard/spd.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/spd.xml > $OUT/screen-date-dialog.xml 2>&1
  # Is the dialog really up? The confirm button is the app's own literal "OK" (MainActivity).
  if ! grep -q 'text="OK"' $OUT/screen-date-dialog.xml 2>/dev/null; then
    echo "PICKER the dialog did not open: no OK button on screen" >> $OUT/tour.log
    picker_texts
    return 1
  fi
  echo "PICKER dialog open" >> $OUT/tour.log
  # Candidate days, most likely first. A day cell is usually a node whose text is the day number; when
  # Compose exposes the calendar as unlabelled buttons instead, the cells are the largest group of
  # same-sized pressable boxes, and any of them sets a date the app accepts.
  local cands
  cands=$(python3 - "$OUT/screen-date-dialog.xml" <<'PYG'
import re, sys, xml.etree.ElementTree as ET
tr = str.maketrans('٠١٢٣٤٥٦٧٨٩', '0123456789')
try: root = ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
def box(n):
    b = [int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    if len(b) < 4 or b[2] <= b[0] or b[3] <= b[1]: return None
    return b
cells = []
for n in root.iter('node'):
    b = box(n)
    if not b: continue
    for a in ('text','content-desc'):
        v = (n.get(a) or '').strip().translate(tr)
        m = re.match(r'^(\d{1,2})$', v) or re.search(r'(\d{1,2})\s*(?:/|-|\s)', v)
        if m and 1 <= int(m.group(1)) <= 31:
            cells.append((int(m.group(1)), (b[0]+b[2])//2, (b[1]+b[3])//2, 'label'))
            break
rows = {}
for c in cells: rows.setdefault(c[2] // 12, []).append(c)
grid = [c for r in rows.values() if len(r) >= 5 for c in r]
if len(grid) >= 14:
    cells = grid
method = 'label'
if not cells:
    groups = {}
    for n in root.iter('node'):
        if n.get('clickable') != 'true': continue
        b = box(n)
        if not b: continue
        groups.setdefault((b[2]-b[0], b[3]-b[1]), []).append(((b[0]+b[2])//2, (b[1]+b[3])//2))
    if groups:
        size, pts = max(groups.items(), key=lambda kv: len(kv[1]))
        if len(pts) >= 20:
            pts.sort(key=lambda p: (p[1] // 40, p[0]))
            cells = [(0, p[0], p[1], 'grid') for p in pts]
            method = 'grid'
if not cells: raise SystemExit
print('CELLS %d method=%s' % (len(cells), method))
prefer = [c for c in cells if c[0] == 20]
rest = [c for c in cells if c[0] != 20]
mid = rest[len(rest)//2:len(rest)//2+1]
out = prefer + mid + rest[:6]
for c in out[:4]:
    print('%d %d %s' % (c[1], c[2], c[0] if c[0] else 'unlabelled'))
PYG
)
  if [ -z "$cands" ]; then
    echo "PICKER no day cell found in the dialog" >> $OUT/tour.log
    picker_texts
    return 1
  fi
  echo "PICKER $cands" >> $OUT/tour.log
  local before after line cx cy label ok
  before=$(screen_sig)
  ok=0
  while read -r cx cy label; do
    case "$cx" in ''|CELLS) continue ;; esac
    echo "PICKER tapping $label at $cx,$cy" >> $OUT/tour.log
    $ADB shell input tap $cx $cy; sleep 2
    after=$(screen_sig)
    if [ -n "$after" ] && [ "$after" != "nosig" ] && [ "$after" != "$before" ]; then
      echo "PICKER the calendar answered the tap" >> $OUT/tour.log; ok=1; break
    fi
    echo "PICKER that cell did not take" >> $OUT/tour.log
  done <<< "$cands"
  [ "$ok" = "1" ] || { echo "PICKER no day cell accepted the tap" >> $OUT/tour.log; return 1; }
  $ADB shell uiautomator dump /sdcard/spd2.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/spd2.xml > $OUT/screen-date-picked.xml 2>&1
  tapx "OK" || tap "OK" || { echo "PICKER the OK button was not found" >> $OUT/tour.log; return 1; }
  sleep 3
  date_shown
}

# What the dialog was actually showing, so a miss is diagnosable from the log alone.
picker_texts() {
  python3 - "$OUT/screen-date-dialog.xml" >> $OUT/tour.log <<'PYT'
import sys, xml.etree.ElementTree as ET
try: root = ET.parse(sys.argv[1]).getroot()
except Exception: print('PICKER dump unreadable'); raise SystemExit
seen = []
for n in root.iter('node'):
    t = (n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if t and t not in seen: seen.append(t)
print('PICKER visible texts: ' + ' | '.join(seen[:40]))
PYT
}

# ---- the guide registers through the app's own form ----
# The name has no spaces because `adb shell input text` stops at the first one, and the app stores the
# guide key in its own preferences, which is the only way the guide side of the app can be reached.
GUNAME="CITEST-GUIDE"
GUPHONE="01000000000"
GUCONTACT="CITEST-CI"
open_register_form
# A second pending row, made before the one under test so it sits first in the owner's pending list.
# The approve step below takes the row this run registered, by name, and leaves this one pending.
FIXB=$(curl -s -X POST "$API/rest/v1/rpc/admin_add_test_pending" -H "apikey: $ANONKEY" \
  -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" \
  -d "{\"p_key\":\"$ADMIN_KEY\",\"p_name\":\"CITEST-GUIDE-B\"}" | python3 -c "import sys,json
try: print(json.load(sys.stdin).get('id',''))
except Exception: print('')")
echo "FIXTURE B id=${FIXB:-none}" >> $OUT/tour.log
[ -z "$FIXB" ] && fail "the second pending fixture was not created, so the wrong-row proof cannot run"

$ADB exec-out screencap -p > $OUT/20-guide-register.png
dump_ui $OUT/screen-20-guide-register.xml || true
# Occurrences, not lines: uiautomator writes the whole tree on one line, so `grep -c` answered 1 for a
# form with four fields and the tour declared a correct screen broken. Same bug in the owner form below.
REG_FIELDS=$(grep -o 'android.widget.EditText' $OUT/screen-20-guide-register.xml 2>/dev/null | wc -l)
echo "GUIDE REGISTER fields=${REG_FIELDS:-0}" >> $OUT/tour.log
if [ "${REG_FIELDS:-0}" -ge 3 ]; then
  # Typed by label, one field at a time, with the keyboard dismissed after each. With the keyboard up the
  # form re-lays out and only the focused field is left in the dump, so indexing the text fields by
  # position put all three values into the name field and the form never became sendable.
  regfill() { tap "$1" || return 1; $ADB shell input text "$2"; sleep 1; $ADB shell input keyevent 4; sleep 2; }
  regfill "الاسم بالكامل" "$GUNAME"
  regfill "رقم رخصة المرشد" "99999"
  regfill "واتساب" "$GUPHONE"
  # The price has to be at least 100 or the send button stays disabled. The picker's manual mode is the
  # only way in without scrolling a list, so: open it, switch to يدوي, type, تمام.
  tap "السعر في اليوم" || tap "Price per day"; sleep 3
  tap "يدوي" || tap "Manual"; sleep 2
  tap_edit; $ADB shell input text "100"; sleep 1
  tap "تمام" || tap "Done"; sleep 3
  # The send button sits under the last field, so the form is scrolled to it before the tap. A button
  # that was never on screen reads exactly like a broken form in the log, and the two need to differ.
  for i in 1 2 3; do
    $ADB shell uiautomator dump /sdcard/s20b.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s20b.xml > $OUT/screen-20b-guide-filled.xml 2>&1
    grep -q 'ابعت للمراجعة' $OUT/screen-20b-guide-filled.xml && break
    $ADB shell input swipe 540 1700 540 900 400; sleep 2
  done
  echo "GUIDE REGISTER send present: $(grep -c 'ابعت للمراجعة' $OUT/screen-20b-guide-filled.xml 2>/dev/null)" >> $OUT/tour.log
  if tap "ابعت للمراجعة" || tap "Send for review"; then echo "STEP guide registered through the form" >> $OUT/tour.log; else fail "the send button was not found on the registration form"; fi
  sleep 10
else
  fail "the guide registration form did not open (only ${REG_FIELDS:-0} text fields on screen)"
fi
$ADB exec-out screencap -p > $OUT/20b-guide-registered.png
# The id comes from the owner's own pending list, so the assertion later names the row the app created.
TID=$(curl -s -X POST "$API/rest/v1/rpc/admin_pending_guides" -H "apikey: $ANONKEY" -H "Authorization: Bearer $ANONKEY" \
  -H "Content-Type: application/json" -d "{\"p_key\":\"$ADMIN_KEY\"}" \
  | python3 -c "import sys,json
try: rows=json.load(sys.stdin)
except Exception: rows=[]
for r in rows:
    if r.get('name')=='CITEST-GUIDE': print(r.get('id','')); break")
echo "TEST GUIDE registered id=${TID:-none}" >> $OUT/tour.log
# Without a row there is nothing to approve and nothing to request, and every assertion after this one
# would be true for the wrong reason. It ends the marketplace half here, red.
[ -z "$TID" ] && fail "the registration produced no guide row, so the marketplace steps cannot run"

# A guide nobody has approved must not be bookable, so the strongest form of that is: it is not in the
# tourist's list at all. Asserted from the list itself, before the approval below.
tap "المرشدين" || tap "Guides"; sleep 6
$ADB exec-out screencap -p > $OUT/21-pending-not-listed.png
dump_ui $OUT/screen-21-pending-not-listed.xml || true
if grep -qF "$GUNAME" $OUT/screen-21-pending-not-listed.xml 2>/dev/null; then
  fail "a pending guide appears in the tourist list and can be requested"
elif [ -z "$TID" ]; then
  echo "STEP pending-not-listed NOT ASSERTED (no guide row was registered)" >> $OUT/tour.log
else
  echo "STEP pending guide is not in the tourist list" >> $OUT/tour.log
fi

longpress "مرشد مصر" || longpress "Egypt Guide"
$ADB exec-out screencap -p > $OUT/04-admin-gate.png
$ADB shell uiautomator dump /sdcard/s4.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s4.xml > $OUT/screen-04-admin-gate.xml 2>&1
ensure_app
if grep -q 'android.widget.EditText' $OUT/screen-04-admin-gate.xml 2>/dev/null; then
  $ADB shell input text "$ADMIN_KEY"; sleep 2
else
  echo "NO ADMIN FIELD, key not typed" >> $OUT/tour.log
fi
# Every step says whether it happened, from the same evidence the step itself uses, so a MISS can never
# sit next to a clean-looking report.
if tapr "فتح" || tapr "Open"; then echo "STEP admin_panel open_ok" >> $OUT/tour.log; else echo "STEP admin_panel FAILED" >> $OUT/tour.log; fi
sleep 8
$ADB exec-out screencap -p > $OUT/05-admin-pending.png
$ADB shell uiautomator dump /sdcard/s5.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s5.xml > $OUT/screen-05-admin-pending.xml 2>&1
if tapr "المرشدين" || tapr "Guides"; then echo "STEP guides_tab ok" >> $OUT/tour.log; else echo "STEP guides_tab FAILED" >> $OUT/tour.log; fi
sleep 8
$ADB exec-out screencap -p > $OUT/05b-guides-tab.png
$ADB shell uiautomator dump /sdcard/s5b.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s5b.xml > $OUT/screen-05b-guides-tab.xml 2>&1
echo "PENDING LIST shows test row: $(grep -c "$TESTNAME" $OUT/screen-05b-guides-tab.xml 2>/dev/null)" >> $OUT/tour.log
APPROVED_BTN=0
for i in 1 2 3 4 5; do tap_approve_in_card "$GUNAME" && { APPROVED_BTN=1; break; }; sleep 3; done
if [ "$APPROVED_BTN" = "1" ]; then echo "STEP approve button on the $GUNAME card tapped, not the first button on the tab" >> $OUT/tour.log; else fail "no approve button was found on the $GUNAME card"; fi
sleep 5
$ADB exec-out screencap -p > $OUT/06a-approve-sheet.png
$ADB shell uiautomator dump /sdcard/s6a.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s6a.xml > $OUT/screen-06a-approve-sheet.xml 2>&1
# The sheet names the guide it will approve, read from the sheet itself: an approve that opened on the
# other fixture fails here, before anything reaches the server.
python3 - "$OUT/screen-06a-approve-sheet.xml" <<'PYN' >> $OUT/tour.log
import sys, xml.etree.ElementTree as ET
try: root = ET.parse(sys.argv[1]).getroot()
except Exception: print("APPROVE SHEET unreadable"); raise SystemExit
txt = " ".join((n.get('text') or '') for n in root.iter('node'))
if 'CITEST-GUIDE' in txt and 'CITEST-GUIDE-B' not in txt: print("STEP approve sheet names the row under test")
else: print("STEP approve sheet names the WRONG ROW")
PYN
grep -q "STEP approve sheet names the WRONG ROW" $OUT/tour.log && fail "the approve sheet opened on a row that was not under test"

# The evidence sheet: the server refuses an approval without a kind and a line saying what was seen.
# Both are filled before the confirm is pressed, and the button's own enabled state is logged, because a
# greyed-out confirm looks exactly like a tap that missed.
tap_edit
# No spaces: `adb shell input text` stops at the first one, which is why the field only ever received
# "CI" and the confirm stayed grey while the log claimed it was pressable.
$ADB shell input text "CITEST-nocheck-made"
sleep 2
# Re-read the screen after typing. The first version of this line read the dump taken before the text
# was typed, so it printed an empty field while the approval actually worked.
$ADB shell uiautomator dump /sdcard/se2.xml >/dev/null 2>&1; $ADB shell cat /sdcard/se2.xml > /tmp/se.xml 2>&1
echo "APPROVE SHEET field now: $(python3 - <<'PYE'
import xml.etree.ElementTree as ET
try: root = ET.parse('/tmp/se.xml').getroot()
except Exception: print('unreadable'); raise SystemExit
for n in root.iter('node'):
    if n.get('class','').endswith('EditText'): print(repr(n.get('text') or '')); raise SystemExit
print('no-field')
PYE
)" >> $OUT/tour.log
tap "السجل" || tap "Registry"
sleep 2
echo "APPROVE SHEET confirm enabled before press: $(confirm_enabled)" >> $OUT/tour.log
# Close the keyboard by tapping the dialog's own title. The escape key used to be sent here, which on
# some builds dismisses the whole dialog and then the confirm button is gone for a reason that has
# nothing to do with the approval.
tap "اعتماد المرشد" || true
sleep 2
$ADB shell uiautomator dump /sdcard/s6b.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s6b.xml > $OUT/screen-06b-approve-filled.xml 2>&1
CF=$(findb "اعتماد")
echo "APPROVE SHEET confirm button at ${CF:-MISSING}" >> $OUT/tour.log
if tap_last "اعتماد" || tap_last "Approve"; then echo "STEP approve confirmed" >> $OUT/tour.log; else echo "STEP approve confirm button not found" >> $OUT/tour.log; fi
sleep 8
$ADB exec-out screencap -p > $OUT/06-admin-approved.png
$ADB shell uiautomator dump /sdcard/s6.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s6.xml > $OUT/screen-06-admin-approved.xml 2>&1
ST=$(testguide_status "$TID")
echo "TEST GUIDE status after approve: $ST" >> $OUT/tour.log
case "$ST" in approved) echo "STEP approve ok (row $TID is approved)" >> $OUT/tour.log ;; *) fail "the approved row $TID reads as $ST in the table" ;; esac
# The delete waits for the end of the run on purpose. admin_delete_test_data removes every row it can
# name, CITEST-GUIDE included, and the guide this run just approved is the one the tourist requests two
# steps below. Deleting here removed the guide the marketplace loop needs and the loop then failed on a
# screen that was correct. The sweep and its proof live at the end of the tour instead.

# ---- the marketplace loop: tourist requests the guide, the guide accepts, both sides show it ----
# Back from the panel can land on any tab, and one tap that misses leaves the next three assertions
# reading a screen that is not the list. Retried, and the app is brought forward first.
$ADB shell input keyevent 4; sleep 3          # close the owner panel
ensure_app; tapr "المرشدين" || tapr "Guides"; sleep 7; dismiss_ad
$ADB exec-out screencap -p > $OUT/22-guide-listed.png
dump_ui $OUT/screen-22-guide-listed.xml || true
# Exact node text, not a substring: CITEST-GUIDE is inside CITEST-GUIDE-B, so a grep for the name finds
# the other fixture and reports a list that never showed the guide.
LISTED=$(python3 - "$OUT/screen-22-guide-listed.xml" "$GUNAME" <<'PYL'
import sys, xml.etree.ElementTree as ET
try: root = ET.parse(sys.argv[1]).getroot()
except Exception: print(0); raise SystemExit
want = sys.argv[2]
print(1 if any((n.get('text') or '').strip() == want for n in root.iter('node')) else 0)
PYL
)
echo "TOURIST LIST exact match for $GUNAME: $LISTED" >> $OUT/tour.log
if [ "$LISTED" = "1" ]; then
  echo "STEP approved guide is in the tourist list" >> $OUT/tour.log
else
  fail "the approved guide never appears in the tourist list"
fi
open_guide_detail "$GUNAME" || true
$ADB exec-out screencap -p > $OUT/23-guide-detail.png
dump_ui $OUT/screen-23-guide-detail.xml || true
if tap "اطلب المرشد ده" || tap "Request this guide"; then echo "STEP request form opened" >> $OUT/tour.log; else fail "the request form did not open"; fi
sleep 4
# By label with the keyboard dismissed after each: with the keyboard up the dump holds only the focused
# field, so indexing fields by position put both values in the first one.
reqfill() { ime_down || true; tap "$1" || return 1; $ADB shell input text "$2"; sleep 1; $ADB shell input keyevent 4; sleep 2; }
reqfill "اسمك" "$GUCONTACT" || fail "the request name field was not found"
reqfill "واتساب أو تليفون" "$GUPHONE" || fail "the request phone field was not found"
# The send button stays disabled until a start date is chosen (MainActivity: date.isNotBlank()), so the
# date picker is part of the flow. A day in the middle of the month is picked and OK confirms it.
pick_date || fail "the start date could not be picked, so the send button stays disabled"
precheck "the start date is set on the form" date_shown
# The send button sits below the notes field, off screen at this size. Scroll until it is in the dump.
for i in 1 2 3 4; do
  $ADB shell uiautomator dump /sdcard/s23b.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s23b.xml > $OUT/screen-23b-request-filled.xml 2>&1
  grep -q 'ابعت الطلب' $OUT/screen-23b-request-filled.xml && break
  $ADB shell input swipe 540 1700 540 700 400; sleep 2
done
$ADB shell uiautomator dump /sdcard/s23b.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s23b.xml > $OUT/screen-23b-request-filled.xml 2>&1
echo "REQUEST FORM send present: $(grep -c 'ابعت الطلب' $OUT/screen-23b-request-filled.xml 2>/dev/null)" >> $OUT/tour.log
if tapv "ابعت الطلب" || tapv "Send request"; then echo "STEP tourist request sent" >> $OUT/tour.log; else fail "the request was not sent"; fi
sleep 8
$ADB exec-out screencap -p > $OUT/24-request-sent.png
dump_ui $OUT/screen-24-request-sent.xml || true
# The guide side: same app, the profile the form created.
tap "أنا مرشد" || tap "I am a guide"; sleep 8
$ADB exec-out screencap -p > $OUT/25-guide-dashboard.png
dump_ui $OUT/screen-25-guide-dashboard.xml || true
echo "GUIDE DASHBOARD sees the request: $(grep -cF "$GUCONTACT" $OUT/screen-25-guide-dashboard.xml 2>/dev/null)" >> $OUT/tour.log
if tapv "اقبل" || tapv "Accept"; then echo "STEP guide accepted the request" >> $OUT/tour.log; else fail "the accept button was not found on the guide dashboard"; fi
sleep 8
$ADB exec-out screencap -p > $OUT/26-guide-accepted.png
dump_ui $OUT/screen-26-guide-accepted.xml || true
if grep -q 'اتقبل\|Accepted' $OUT/screen-26-guide-accepted.xml 2>/dev/null; then
  echo "STEP guide dashboard shows the trip as accepted" >> $OUT/tour.log
else
  fail "the guide dashboard does not show the accepted state"
fi
# The tourist side: the same trip, now accepted, with the guide's contact.
tap "رحلاتي" || tap "My trips"; sleep 7
$ADB exec-out screencap -p > $OUT/27-tourist-trips.png
dump_ui $OUT/screen-27-tourist-trips.xml || true
if grep -q 'اتقبل\|Accepted' $OUT/screen-27-tourist-trips.xml 2>/dev/null; then
  echo "STEP tourist trips shows the trip as accepted" >> $OUT/tour.log
else
  fail "the tourist side does not show the accepted trip"
fi

# ---- the reject path: a second request the guide turns down ----
# A refusal must stay on the tourist's screen with the next step, and must leave the guide's list of
# things to act on. Both are asserted from the data as well as the screen.
tap "المرشدين" || tap "Guides"; sleep 7
open_guide_detail "$GUNAME" || { fail "precheck failed: the guide detail did not open for the second request"; echo "TOUR STOPPED AT THIS STEP" >> $OUT/tour.log; exit 1; }
if tapv "اطلب المرشد ده" || tapv "Request this guide"; then echo "STEP second request form opened" >> $OUT/tour.log; else fail "the second request form did not open"; fi
sleep 4
# By label with the keyboard dismissed after each: with the keyboard up the dump holds only the focused
# field, so indexing fields by position put both values in the first one.
reqfill() { ime_down || true; tap "$1" || return 1; $ADB shell input text "$2"; sleep 1; $ADB shell input keyevent 4; sleep 2; }
reqfill "اسمك" "$GUCONTACT" || fail "the request name field was not found"
reqfill "واتساب أو تليفون" "$GUPHONE" || fail "the request phone field was not found"
# The send button stays disabled until a start date is chosen (MainActivity: date.isNotBlank()), so the
# date picker is part of the flow. A day in the middle of the month is picked and OK confirms it.
pick_date || fail "the start date could not be picked, so the send button stays disabled"
precheck "the start date is set on the form" date_shown
# The send button sits below the notes field, off screen at this size. Scroll until it is in the dump.
for i in 1 2 3 4; do
  $ADB shell uiautomator dump /sdcard/s23b.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s23b.xml > $OUT/screen-23b-request-filled.xml 2>&1
  grep -q 'ابعت الطلب' $OUT/screen-23b-request-filled.xml && break
  $ADB shell input swipe 540 1700 540 700 400; sleep 2
done
if tapv "ابعت الطلب" || tapv "Send request"; then echo "STEP second request sent" >> $OUT/tour.log; else fail "the second request was not sent"; fi
sleep 8
tap "أنا مرشد" || tap "I am a guide"; sleep 8
if tapv "ارفض" || tapv "Decline"; then echo "STEP guide declined the second request" >> $OUT/tour.log; else fail "the decline button was not found"; fi
sleep 8
$ADB exec-out screencap -p > $OUT/28-guide-declined.png
dump_ui $OUT/screen-28-guide-declined.xml || true
# The guide side: it must be in history, not among the bookings he still has to act on.
if grep -q 'طلبات رفضتها\|Declined requests' $OUT/screen-28-guide-declined.xml 2>/dev/null; then
  echo "STEP guide dashboard keeps the declined request in history only" >> $OUT/tour.log
else
  fail "the declined request is not shown as history on the guide dashboard"
fi
# The tourist side: the row stays, with the chip and the next step.
tap "رحلاتي" || tap "My trips"; sleep 7
$ADB exec-out screencap -p > $OUT/29-tourist-declined.png
dump_ui $OUT/screen-29-tourist-declined.xml || true
if grep -q 'مرفوض\|Declined' $OUT/screen-29-tourist-declined.xml 2>/dev/null; then
  echo "STEP tourist trips shows the declined request" >> $OUT/tour.log
else
  fail "the declined request vanished from the tourist trips screen"
fi
if grep -q 'دوّر على مرشد تاني\|Find another guide' $OUT/screen-29-tourist-declined.xml 2>/dev/null; then
  echo "STEP declined trip offers the next step" >> $OUT/tour.log
else
  fail "the declined trip leaves the tourist with no next step"
fi
# The data, from the owner's own key, not from the screen.
BOOKINGS=$(curl -s -X POST "$API/rest/v1/rpc/admin_test_bookings" -H "apikey: $ANONKEY" -H "Authorization: Bearer $ANONKEY" \
  -H "Content-Type: application/json" -d "{\"p_key\":\"$ADMIN_KEY\",\"p_contact\":\"$GUCONTACT\"}")
echo "CI BOOKINGS $BOOKINGS" >> $OUT/tour.log
# An RPC that errors answers with a code and no rows, which is indistinguishable from an empty list if
# only the status fields are looked for. The error is its own failure.
case "$BOOKINGS" in *'"code"'*) fail "admin_test_bookings returned an error: $BOOKINGS" ;; esac
echo "$BOOKINGS" | grep -q '"status" : "declined"\|"status":"declined"' && echo "STEP data: the declined booking exists with status declined" >> $OUT/tour.log || fail "no declined booking in the data"
echo "$BOOKINGS" | grep -q '"status" : "accepted"\|"status":"accepted"' && echo "STEP data: the accepted booking is separate from the declined one" >> $OUT/tour.log || fail "the accepted booking is missing from the data"

# ---- the owner's one-screen add-a-guide form ----
# Already on the guides tab from the approve step; tapping the tab again would log a miss.
sleep 3
$ADB exec-out screencap -p > $OUT/07-owner-guides-tab.png
$ADB shell uiautomator dump /sdcard/s7.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s7.xml > $OUT/screen-07-owner-guides-tab.xml 2>&1
echo "GUIDES TAB FIELDS $(grep -o 'android.widget.EditText' $OUT/screen-07-owner-guides-tab.xml 2>/dev/null | wc -l) BUTTON $(grep -c 'أضف مرشد' $OUT/screen-07-owner-guides-tab.xml 2>/dev/null)" >> $OUT/tour.log
tapr "أضف مرشد" || tapr "Add a guide"
sleep 5
$ADB exec-out screencap -p > $OUT/07-owner-add-guide.png
$ADB shell uiautomator dump /sdcard/s7b.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s7b.xml > $OUT/screen-07-owner-add-guide.xml 2>&1
OWNER_FIELDS=$(grep -o 'android.widget.EditText' $OUT/screen-07-owner-add-guide.xml 2>/dev/null | wc -l)
echo "OWNER FORM FIELDS $OWNER_FIELDS" >> $OUT/tour.log
[ "${OWNER_FIELDS:-0}" -gt 0 ] && echo "STEP owner_form ok fields=$OWNER_FIELDS" >> $OUT/tour.log || echo "STEP owner_form FAILED fields=0" >> $OUT/tour.log
# The bottom of the form: scrolled to its end, so the bio field and the save button are photographed
# clear of the bottom bar rather than under it.
for i in 1 2 3 4; do $ADB shell input swipe 540 1700 540 700 400; sleep 2; done
shot $OUT/07b-owner-form-bottom.png
dump_ui $OUT/screen-07b-owner-form-bottom.xml || true
SAVE=$(grep -o '<node[^>]*text="احفظ وانشر"[^>]*>' $OUT/screen-07b-owner-form-bottom.xml 2>/dev/null | head -1 | grep -o 'bounds="[^"]*"')
echo "OWNER FORM BOTTOM save_button=$([ -n "$SAVE" ] && echo "$SAVE" || echo MISSING)" >> $OUT/tour.log
for i in 1 2 3 4; do $ADB shell input swipe 540 700 540 1700 400; sleep 1; done
tap "إلغاء" || tap "Cancel"
sleep 3

# ---- moderation queue: the reports tab, the decision sheet, and the required reason ----
$ADB exec-out screencap -p > $OUT/12-admin-reports.png
$ADB shell uiautomator dump /sdcard/s12.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s12.xml > $OUT/screen-12-admin-reports.xml 2>&1
tap "إخفاء" || tap "Hide"
sleep 4
$ADB exec-out screencap -p > $OUT/13-admin-hide-reason.png
$ADB shell uiautomator dump /sdcard/s13.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s13.xml > $OUT/screen-13-admin-hide-reason.xml 2>&1
tap "إلغاء" || tap "Cancel"
sleep 3
tap "إبقاء" || tap "Keep"
sleep 4
$ADB exec-out screencap -p > $OUT/14-admin-keep-reason.png
tap "إلغاء" || tap "Cancel"
sleep 2

# The admin work is over: retire the run's key now rather than waiting for the exit trap, so the
# window in which it exists is minutes, not the whole run. The trap still covers a failure above.
retire_key || true
echo "KEY RETIRED AFTER ADMIN SECTION" >> $OUT/tour.log

# ---- clean screens for the social package: no test names, no phone numbers on screen ----
# leave the owner panel first: the hidden admin screen must never appear behind a social asset
tap "إغلاق" || tap "Close" || true
sleep 2
tap "المرشدين" || tap "Guides"
sleep 3
tap "🌐"
sleep 3
ensure_app; $ADB exec-out screencap -p > $OUT/10-language-dialog.png
$ADB shell uiautomator dump /sdcard/s10.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s10.xml > $OUT/screen-10-language-dialog.xml 2>&1
tap "العربية" || tap "Arabic"
sleep 3
tap "إغلاق" || tap "Close" || true
tap "المرشدين" || tap "Guides"
sleep 5
ensure_app; $ADB exec-out screencap -p > $OUT/11-home-ar.png
$ADB shell uiautomator dump /sdcard/s11.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s11.xml > $OUT/screen-11-home-ar.xml 2>&1
open_register_form
sleep 4
ensure_app; $ADB exec-out screencap -p > $OUT/07-guide-form.png
$ADB shell uiautomator dump /sdcard/s7.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s7.xml > $OUT/screen-07-guide-form.xml 2>&1

# registration flow, recorded
$ADB shell screenrecord --size 720x1280 --time-limit 90 /sdcard/reg.mp4 >/dev/null 2>&1 &
# the keyboard covers the lower half of this scrollable form, so hide it before every scroll
hidekb() { $ADB shell input keyevent 4; sleep 1; }
scrollf() { $ADB shell input swipe 540 1250 540 450 400; sleep 2; }
fill() {
  tap "$1" || return 1
  $ADB shell input text "$2"; sleep 1; hidekb
  $ADB shell uiautomator dump /sdcard/sf.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/sf.xml >> $OUT/form-steps.xml 2>&1
  echo "FILLED $1" >> $OUT/tour.log
}
fill "الاسم بالكامل" "CITEST-EXAMPLE"
# languages: a scrolling list, two picked, then done
tap "اللغات" || true; sleep 3; shot $OUT/raw-picker-langs.png
$ADB shell uiautomator dump /sdcard/pl.xml >/dev/null 2>&1; $ADB shell cat /sdcard/pl.xml > $OUT/screen-picker-langs.xml 2>&1
tap "عربي" || true; sleep 1
tap "انجليزي" || true; sleep 1; shot $OUT/raw-picker-langs-picked.png
tap "تمام" || true; sleep 2
scrollf
# price: a wheel of amounts, turned to ٥٠٠
tap "السعر في اليوم" || true; sleep 3; shot $OUT/raw-picker-price.png
$ADB shell uiautomator dump /sdcard/pp.xml >/dev/null 2>&1; $ADB shell cat /sdcard/pp.xml > $OUT/screen-picker-price.xml 2>&1
$ADB shell input swipe 540 1250 540 900 250; sleep 1; $ADB shell input swipe 540 1250 540 900 250; sleep 2
shot $OUT/raw-picker-price-turned.png
tap "تمام" || true; sleep 2
PRICE_SHOWN=$($ADB shell uiautomator dump /sdcard/pr.xml >/dev/null 2>&1; $ADB shell cat /sdcard/pr.xml | grep -o 'text="[^"]*"' | head -20 | tr '\n' ' ')
echo "PRICE AFTER PICK: $PRICE_SHOWN" >> $OUT/tour.log
fill "رقم رخصة المرشد" "CITEST-LIC"
fill "واتساب" "01000000000"
scrollf
fill "نبذة" "Placeholder"
scrollf
$ADB shell uiautomator dump /sdcard/sb.xml >/dev/null 2>&1; $ADB shell cat /sdcard/sb.xml > $OUT/screen-08-before-submit.xml 2>&1
tap "ابعت للمراجعة" || tap "Send for review"
sleep 10
$ADB exec-out screencap -p > $OUT/08-guide-dashboard-pending.png

# approve the demo guide from inside the run with the same derived admin key, so the
# open-requests section (approved guides only) renders
# The fixture this section registers is approved by its own id, read back by its name. The old code took
# the last row of the pending list, which approves whatever a real applicant happens to be waiting there.
GID_DEMO=$(curl -s -X POST "$API/rest/v1/rpc/admin_test_guides" -H "apikey: $ANONKEY" \
  -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" -d "{\"p_key\":\"$ADMIN_KEY\"}" \
  | python3 -c "import sys,json
try: a=json.load(sys.stdin)
except Exception: a=[]
print(next((r.get('id','') for r in a if r.get('name')=='CITEST-EXAMPLE'), ''))")
echo "DEMO GUIDE id=${GID_DEMO:-none}" >> $OUT/tour.log
if [ -n "$GID_DEMO" ]; then
  curl -s -o /dev/null -X POST "$API/rest/v1/rpc/admin_set_guide_status" -H "apikey: $ANONKEY" \
    -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" \
    -d "{\"p_key\":\"$ADMIN_KEY\",\"p_guide\":\"$GID_DEMO\",\"p_status\":\"approved\"}"
else
  fail "the owner-form fixture was not registered, so nothing could be approved by id"
fi
tap "تحديث" || tap "Refresh"
sleep 8
$ADB shell input swipe 540 1500 540 600 400; sleep 2
$ADB shell input swipe 540 1500 540 600 400; sleep 2
ensure_app; $ADB exec-out screencap -p > $OUT/09-open-requests.png
$ADB shell uiautomator dump /sdcard/s9.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s9.xml > $OUT/screen-09-open-requests.xml 2>&1
$ADB shell pkill -INT screenrecord >/dev/null 2>&1; sleep 2
$ADB pull /sdcard/reg.mp4 $OUT/reg.mp4 >/dev/null 2>&1
echo "DEMO GID $GID_DEMO" >&3

$ADB logcat -d > $OUT/logcat-full.txt 2>&1
$ADB logcat -d | grep -iE "FATAL EXCEPTION" -A 20 | tail -80 > $OUT/crash-full.txt
$ADB shell dumpsys activity processes | grep -i "$PKG" | head -5 > $OUT/process.txt 2>&1
echo "=== TOUR LOG ===" >&3; cat $OUT/tour.log >&3
# ---- APKPure store assets: real screens, 1080x1920 PNG24, no alpha ----
# APKPure wants JPEG or 24-bit PNG without alpha, min side 320, max side 3840, and the long side
# at most twice the short side. 1080x1920 (9:16) meets all three.
STORE=$OUT/store; mkdir -p $STORE
command -v convert >/dev/null 2>&1 || sudo apt-get install -y imagemagick >/dev/null 2>&1
# Store shots must not contain an AdMob "Test Ad" banner, so this pass rebuilds with NO_ADS=1 (the
# same flag the screenshot builds already use) and reinstalls before capturing anything.
NO_ADS=1 BANNER_UNIT=ca-app-pub-3940256099942544/6300978111 INTERSTITIAL_UNIT=ca-app-pub-3940256099942544/1033173712 REWARDED_UNIT=ca-app-pub-3940256099942544/5224354917 ABI_ALL=1 ./gradlew assembleRelease --console=plain \
  -Pandroid.injected.signing.store.file=$GITHUB_WORKSPACE/debug.keystore \
  -Pandroid.injected.signing.store.password=android \
  -Pandroid.injected.signing.key.alias=androiddebugkey \
  -Pandroid.injected.signing.key.password=android > $OUT/store-rebuild.log 2>&1
SAPK=$(ls app/build/outputs/apk/release/*.apk | head -1)
$ADB install -r "$SAPK" >> $OUT/store-rebuild.log 2>&1
echo "STORE BUILD EXIT $? ($SAPK)" >> $OUT/tour.log
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 8
mk() {
  [ -s "$1" ] || { echo "STORE MISSING $1" >> $OUT/tour.log; return 0; }
  convert "$1" -resize 1080x -gravity north -crop 1080x1920+0+0 +repage -alpha off -depth 8 -strip "PNG24:$STORE/$2" 2>>$OUT/tour.log \
    || cp "$1" "$STORE/$2"
  echo "STORE $2 bytes=$(stat -c%s "$STORE/$2" 2>/dev/null)" >> $OUT/tour.log
}

# ---- the tour deletes what it created ----
# Every run registers a demo guide and publishes a demo post. Left behind, they accumulate in the live
# app and a tourist sees them. Both are removed here through the app's own buttons, so the cleanup uses
# exactly the permission a real owner would: the profile's own key, and the post's author.
# tap_bottom matches the text exactly and takes the lowest match on screen, because a dialog's confirm
# button sits below its title ("Delete this profile?" would otherwise swallow a tap meant for "Delete").
tap_bottom() {
  $ADB shell uiautomator dump /sdcard/c.xml >/dev/null 2>&1
  $ADB shell cat /sdcard/c.xml > /tmp/c.xml 2>&1
  local c
  c=$(python3 - "$1" "$2" <<'PYB'
import sys, re, xml.etree.ElementTree as ET
needles = [n.strip().lower() for n in sys.argv[1:]]
try: root = ET.parse('/tmp/c.xml').getroot()
except Exception: print(''); raise SystemExit
best = None
for n in root.iter('node'):
    for a in ('text', 'content-desc'):
        v = (n.get(a) or '').strip().lower()
        if v and v in needles:
            b = [int(x) for x in re.findall(r'\d+', n.get('bounds', '[0,0][0,0]'))]
            cy = (b[1] + b[3]) // 2
            if best is None or cy > best[1]: best = ((b[0] + b[2]) // 2, cy)
print(('%d %d' % best) if best else '')
PYB
)
  [ -z "$c" ] && { echo "MISS-BOTTOM $1" >> $OUT/tour.log; return 1; }
  echo "BOTTOM $1 -> $c" >> $OUT/tour.log
  $ADB shell input tap $c; sleep 4
}
cleanup_tour() {
  $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 8
  # the post this run published: the delete button only appears on your own posts
  tap "المجتمع" || tap "Community"; sleep 4
  tap_bottom "امسح" "Delete"
  echo "CLEANUP: post delete tapped" >> $OUT/tour.log
  # the demo guide profile; its posts go with it
  tap "أنا مرشد" || tap "I am a guide"; sleep 5
  for i in 1 2 3; do $ADB shell input swipe 540 1500 540 600 400; sleep 2; done
  tap "امسح ملف المرشد" || tap "Delete my guide profile"; sleep 3
  tap_bottom "امسح" "Delete"
  sleep 3
  $ADB exec-out screencap -p > $OUT/15-cleanup.png
  $ADB shell uiautomator dump /sdcard/s15.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s15.xml > $OUT/screen-15-cleanup.xml 2>&1
}

CLEANED=0
# A per-run admin key must not outlive its run, whatever happened in it: this sits on the same EXIT
# trap as the UI cleanup, so a crash, a timeout or a failed step still retires it.
retire_key() {
  [ -z "$ADMIN_KEY" ] && return 0
  [ -z "$API" ] && return 0
  local code
  code=$(curl -s -o /tmp/retire.json -w '%{http_code}' -X POST "$API/rest/v1/rpc/admin_key_retire" \
    -H "apikey: $ANONKEY" -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" \
    -d "{\"p_key\":\"$ADMIN_KEY\"}")
  echo "KEY RETIRE $code $(cat /tmp/retire.json 2>/dev/null)" >> $OUT/tour.log
}
trap 'testguide_del || true; if [ "$CLEANED" = "0" ]; then CLEANED=1; cleanup_tour || true; fi; retire_key || true' EXIT


# A recorded walkthrough of the Arabic pass, only when ci/video-on exists, so a proof run pays nothing
# for it: no screenrecord, no extra sleeps, identical assertions.
pause_for_view() { [ -f ci/video-on ] && sleep 3; return 0; }
if [ -f ci/video-on ]; then
  $ADB shell rm -f /sdcard/tour.mp4 >/dev/null 2>&1
  $ADB shell screenrecord --size 1080x1920 --bit-rate 6000000 --time-limit 180 /sdcard/tour.mp4 >/dev/null 2>&1 &
  echo "VIDEO started" >> $OUT/tour.log
fi
# Arabic pass (the tour leaves the app in Arabic)
tap "المرشدين" || true; sleep 4; shot $OUT/raw-guides-ar.png
# Open the guide by name, not by a fixed y. The partner card above the list pushed the first card down
# and a blind tap landed on that card, which leaves the app for a browser.
tap "CITEST-EXAMPLE" || true; sleep 5; shot $OUT/raw-detail-ar.png; pause_for_view
$ADB shell input swipe 540 1400 540 600 400; sleep 2
tap "اطلب المرشد ده" || true; sleep 5; shot $OUT/raw-request-ar.png; pause_for_view
$ADB shell uiautomator dump /sdcard/srq.xml >/dev/null 2>&1; $ADB shell cat /sdcard/srq.xml > $OUT/screen-raw-request-ar.xml 2>&1

# The wheels themselves: each picker open on screen, then turned one step so the value shown is a
# chosen one and not the default.
tap "الأيام" || true; sleep 3; shot $OUT/raw-picker-days.png
$ADB shell uiautomator dump /sdcard/pd.xml >/dev/null 2>&1; $ADB shell cat /sdcard/pd.xml > $OUT/screen-picker-days.xml 2>&1
# Turn the wheel: one long drag up through the highlighted row, slow enough for the pager to move.
# The old 130px flick in 250ms left the value where it started, which is why the two shots were identical.
$ADB shell input swipe 540 1200 540 780 500; sleep 3; shot $OUT/raw-picker-days-turned.png
$ADB shell uiautomator dump /sdcard/pdt.xml >/dev/null 2>&1; $ADB shell cat /sdcard/pdt.xml > $OUT/screen-picker-days-turned.xml 2>&1
echo "WHEEL BEFORE $($ADB shell cat /sdcard/pd.xml | grep -o 'text="[^"]*"' | tr '\n' ' ')" >> $OUT/tour.log
echo "WHEEL AFTER $($ADB shell cat /sdcard/pdt.xml | grep -o 'text="[^"]*"' | tr '\n' ' ')" >> $OUT/tour.log
# يدوي on the same wheel: it must open a field you can type a number into.
tap "يدوي" || true; sleep 3; shot $OUT/raw-picker-days-manual.png
$ADB shell uiautomator dump /sdcard/pdm.xml >/dev/null 2>&1; $ADB shell cat /sdcard/pdm.xml > $OUT/screen-picker-days-manual.xml 2>&1
echo "MANUAL FIELDS $(grep -o 'android.widget.EditText' $OUT/screen-picker-days-manual.xml 2>/dev/null | wc -l)" >> $OUT/tour.log
$ADB shell input keyevent 4; sleep 2
tap "إلغاء" || true; sleep 2
tap "تمام" || true; sleep 2
tap "الأشخاص" || true; sleep 3; shot $OUT/raw-picker-people.png
tap "تمام" || true; sleep 2
tap "المدينة" || true; sleep 3; shot $OUT/raw-picker-city.png
$ADB shell uiautomator dump /sdcard/pc.xml >/dev/null 2>&1; $ADB shell cat /sdcard/pc.xml > $OUT/screen-picker-city.xml 2>&1
$ADB shell input keyevent 4; sleep 2
$ADB shell input keyevent 4; sleep 3

# The request form again at a large system font size. A label that wraps inside the field crosses the
# field's own outline and draws over the next line, so the proof is the same screen at 1.3 and 2.0.
for FS in 1.3 2.0; do
  $ADB shell settings put system font_scale $FS; sleep 2
  $ADB shell am force-stop $PKG; sleep 1
  $ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 8
  tap "المرشدين" || true; sleep 4
  $ADB shell input tap 540 1000; sleep 5
  $ADB shell input swipe 540 1400 540 600 400; sleep 2
  tap "اطلب المرشد ده" || true; sleep 5; shot $OUT/raw-request-font-$FS.png
  $ADB shell uiautomator dump /sdcard/sf.xml >/dev/null 2>&1; $ADB shell cat /sdcard/sf.xml > $OUT/screen-request-font-$FS.xml 2>&1
  # and again scrolled, so the channel card and the travel-offer card are both fully on screen
  $ADB shell input swipe 540 1300 540 800 400; sleep 2; shot $OUT/raw-request-font-$FS-scrolled.png
  echo "FONT $FS shot=$(stat -c%s $OUT/raw-request-font-$FS.png 2>/dev/null)" >> $OUT/tour.log
  $ADB shell input keyevent 4; sleep 2
  $ADB shell input keyevent 4; sleep 3
done
$ADB shell settings put system font_scale 1.0; sleep 2
$ADB shell am force-stop $PKG; sleep 1
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1; sleep 8

tap "الخريطة" || tap "Map" || true; sleep 14; shot $OUT/raw-map-ar.png
$ADB shell uiautomator dump /sdcard/smap.xml >/dev/null 2>&1; $ADB shell cat /sdcard/smap.xml > $OUT/screen-map-ar.xml 2>&1
echo "MAP TEXTS $($ADB shell cat /sdcard/smap.xml | grep -o 'text="[^"]*"' | head -12 | tr '\n' ' ')" >> $OUT/tour.log
# three zoom levels, for the map review: the whole country, a region, and a city. A double-tap keeps
# the tapped point under the finger, so repeating it on the Luxor cluster walks the camera down onto
# Luxor instead of wherever a blind tap happened to land.
shot $OUT/map-zoom-country.png
dump_ui $OUT/screen-map-zoom-country.xml || true
echo "MAP COUNTRY $(mapstat)" >> $OUT/tour.log
pause_for_view
zoom_to 9.0 REGION map-zoom-region.png
pin_tap REGION
zoom_to 12.5 CITY map-zoom-city.png
pin_tap CITY
tap "المجتمع" || true; sleep 6; shot $OUT/raw-community-ar.png; pause_for_view
# Deleting a guide profile must not take other people's replies with it
# (db/20261217-soft-delete-posts.sql). The tombstone post is the newest in the feed.
dump_ui $OUT/community-softdelete-ar.xml || true
if grep -qF "المنشور ده اتمسح" $OUT/community-softdelete-ar.xml 2>/dev/null; then
  echo "PASS ar deleted post shows the tombstone" >> $OUT/tour.log
else
  echo "FAIL ar deleted post shows the tombstone" >> $OUT/tour.log
fi
tap "الردود" || true; sleep 4; shot $OUT/community-softdelete-replies-ar.png
dump_ui $OUT/community-softdelete-replies-ar.xml || true
if grep -qF "TEST reply by someone else" $OUT/community-softdelete-replies-ar.xml 2>/dev/null; then
  echo "PASS ar the other person's reply is still visible" >> $OUT/tour.log
else
  echo "FAIL ar the other person's reply is still visible" >> $OUT/tour.log
fi
$ADB shell input keyevent 4; sleep 2
tap "منشور جديد" || true; sleep 4; shot $OUT/raw-composer-ar.png
$ADB shell uiautomator dump /sdcard/scp.xml >/dev/null 2>&1; $ADB shell cat /sdcard/scp.xml > $OUT/screen-raw-composer-ar.xml 2>&1
$ADB shell input keyevent 4; sleep 2
mk $OUT/raw-guides-ar.png 01-guides-ar.png
mk $OUT/raw-detail-ar.png 02-guide-detail-ar.png
mk $OUT/raw-map-ar.png 03-map-ar.png
mk $OUT/raw-community-ar.png 04-community-ar.png

if [ -f ci/video-on ]; then
  sleep 2; $ADB shell pkill -INT screenrecord >/dev/null 2>&1; sleep 5
  $ADB pull /sdcard/tour.mp4 $OUT/tour.mp4 >/dev/null 2>&1
  echo "VIDEO bytes $(stat -c%s $OUT/tour.mp4 2>/dev/null || echo 0)" >> $OUT/tour.log
fi

# English pass
tap "🌐" || true; sleep 3
tap "English" || true; sleep 4
tap "Guides" || true; sleep 5; shot $OUT/raw-guides-en.png
$ADB shell input tap 540 1000; sleep 5; shot $OUT/raw-detail-en.png
$ADB shell input keyevent 4; sleep 3
tap "Map" || true; sleep 6; shot $OUT/raw-map-en.png
tap "Community" || true; sleep 6; shot $OUT/raw-community-en.png
mk $OUT/raw-guides-en.png 05-guides-en.png
mk $OUT/raw-detail-en.png 06-guide-detail-en.png
mk $OUT/raw-map-en.png 07-map-en.png
mk $OUT/raw-community-en.png 08-community-en.png
echo "STORE FILES:" >> $OUT/tour.log; ls -l $STORE >> $OUT/tour.log 2>&1

# Interstitial placement proof: publish a post and check the ad activity comes to the front.
bash ci/interstitial-check.sh

cleanup_tour
CLEANED=1

# ---- Release APK check: the exact bytes a store or an in-app update would receive ----
# The file is downloaded from the public Pages site and its hash is compared with version.json, so a
# stale or half-published APK fails here instead of on someone's phone.
REL=$OUT/release.apk
curl -sL -o "$REL" "https://omegalampo7-ops.github.io/egypt-guide/egypt-guide-release.apk?cb=$RANDOM"
curl -sL -o "$OUT/version.json" "https://omegalampo7-ops.github.io/egypt-guide/version.json?cb=$RANDOM"
echo "RELEASE bytes=$(stat -c%s "$REL")" >> $OUT/release.txt
sha256sum "$REL" >> $OUT/release.txt
python3 - "$REL" "$OUT/version.json" >> $OUT/release.txt 2>&1 <<'PYR'
import json, hashlib, sys
apk, vj = sys.argv[1], sys.argv[2]
h = hashlib.sha256(open(apk, 'rb').read()).hexdigest()
try:
    v = json.load(open(vj))
except Exception as e:
    print("version.json unreadable:", e); raise SystemExit
print("version.json versionCode", v.get("versionCode"), "versionName", v.get("versionName"))
print("sha256", h)
print("sha matches version.json:", h == v.get("sha256"))
PYR
BT=$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
$ANDROID_HOME/build-tools/$BT/apksigner verify --print-certs "$REL" > $OUT/release-cert.txt 2>&1
$ANDROID_HOME/build-tools/$BT/aapt2 dump badging "$REL" 2>/dev/null | head -4 > $OUT/release-badging.txt
$ADB uninstall $PKG >/dev/null 2>&1
$ADB install "$REL" >> $OUT/release.txt 2>&1; echo "INSTALL EXIT $?" >> $OUT/release.txt
$ADB shell am start -n $PKG/com.egyptguide.MainActivity >> $OUT/release.txt 2>&1
sleep 15
ensure_app; $ADB exec-out screencap -p > $OUT/16-release-cold-start.png
$ADB logcat -d | grep -iE "FATAL EXCEPTION" -A 20 | tail -40 > $OUT/release-crash.txt
$ADB shell dumpsys package $PKG | grep -iE "versionCode|versionName|debuggable" | head -4 >> $OUT/release.txt

# The partner link: the card has to be on the first screen, and one tap has to leave the app for the
# phone's own browser. Nothing here fires on its own, so the tap is the only thing that opens it.
tap "English" || tap "العربية"; sleep 5
tap "Allow" || tap "أثناء استخدام" || true; sleep 5
ensure_app; $ADB exec-out screencap -p > $OUT/17-smartlink-card.png
$ADB shell uiautomator dump /sdcard/s17.xml >/dev/null 2>&1; $ADB shell cat /sdcard/s17.xml > $OUT/screen-17-smartlink-card.xml 2>&1
tap "Open" || tap "افتح"; sleep 8
$ADB shell dumpsys window | grep -E "mCurrentFocus" | head -1 > $OUT/smartlink-tap-focus.txt
$ADB exec-out screencap -p > $OUT/18-smartlink-opened.png

# The row that was not under test is still pending, read from the table and not from the screen.
STB=$(curl -s -X POST "$API/rest/v1/rpc/admin_test_guides" -H "apikey: $ANONKEY" \
  -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" -d "{\"p_key\":\"$ADMIN_KEY\"}" \
  | python3 -c "import sys,json
try: a=json.load(sys.stdin)
except Exception: a=[]
print(next((r.get('status','') for r in a if r.get('name')=='CITEST-GUIDE-B'), 'missing'))")
echo "FIXTURE B status after approving the other row: $STB" >> $OUT/tour.log
case "$STB" in
  pending) echo "STEP the row that was not under test is untouched (CITEST-GUIDE-B still pending)" >> $OUT/tour.log ;;
  missing) fail "the second fixture vanished, so the isolation proof is not a proof" ;;
  *) fail "approving one row changed the other: CITEST-GUIDE-B is $STB" ;;
esac

# ---- the rows this run made are gone before it reports ----
# Deleting by the ids the run itself reads back, not by name and not by position. The function also keeps
# a name pin inside its body, so even a wrong id list can only ever remove a CITEST- row.
CLEAN_IDS=$(curl -s -X POST "$API/rest/v1/rpc/admin_test_guides" -H "apikey: $ANONKEY" \
  -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" -d "{\"p_key\":\"$ADMIN_KEY\"}" \
  | python3 -c "import sys,json
try: a=json.load(sys.stdin)
except Exception: a=[]
print(json.dumps([r['id'] for r in a]))")
echo "CLEAN IDS $CLEAN_IDS" >> $OUT/tour.log
DEL=$(curl -s -X POST "$API/rest/v1/rpc/admin_delete_test_ids" -H "apikey: $ANONKEY" \
  -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" \
  -d "{\"p_key\":\"$ADMIN_KEY\",\"p_ids\":$CLEAN_IDS}")
echo "DELETE BY ID $DEL" >> $OUT/tour.log
case "$DEL" in *'"ok" : true'*|*'"ok":true'*) echo "STEP test rows deleted by id ($DEL)" >> $OUT/tour.log ;; *) fail "the delete by id failed: $DEL" ;; esac
LEFTG=$(curl -s -X POST "$API/rest/v1/rpc/admin_test_guides" -H "apikey: $ANONKEY" \
  -H "Authorization: Bearer $ANONKEY" -H "Content-Type: application/json" -d "{\"p_key\":\"$ADMIN_KEY\"}" \
  | python3 -c "import sys,json
try: a=json.load(sys.stdin)
except Exception: a=[]
print(len(a) if isinstance(a,list) else 'error')")
echo "CITEST ROWS LEFT $LEFTG" >> $OUT/tour.log
case "$LEFTG" in 0) echo "STEP no CITEST- guide row is left in the table" >> $OUT/tour.log ;; *) fail "$LEFTG CITEST- guide rows survived the delete" ;; esac
LEFT=$(curl -s -X POST "$API/rest/v1/rpc/admin_test_bookings" -H "apikey: $ANONKEY" -H "Authorization: Bearer $ANONKEY" \
  -H "Content-Type: application/json" -d "{\"p_key\":\"$ADMIN_KEY\",\"p_contact\":\"$GUCONTACT\"}")
echo "CI BOOKINGS after delete: $LEFT" >> $OUT/tour.log
case "$LEFT" in *'"code"'*) fail "the post-delete booking read returned an error: $LEFT" ;; *'"status"'*) fail "a CI booking survived the delete: $LEFT" ;; *) echo "STEP test bookings gone (contact $GUCONTACT has no row)" >> $OUT/tour.log ;; esac

# The consent gate only exists on a first launch: everything above runs after it was accepted, so the
# one screen a new person actually meets was never captured. Clear the app data, launch, and shoot the
# first frame before anything can be tapped.
adb shell pm clear $PKG >/dev/null 2>&1
sleep 2
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 12
shot gate-01-first-launch
sleep 4
shot gate-02-settled
echo "GATE-CAPTURED $(ls $OUT/gate-*.png 2>/dev/null | wc -l) files" >> $OUT/tour.log

cd $GITHUB_WORKSPACE
git config user.name "ci"; git config user.email "ci@example.com"
git checkout --orphan shots-out; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/*.png $OUT/*.xml $OUT/*.txt $OUT/tour.log . 2>/dev/null
cp $OUT/tour.mp4 . 2>/dev/null
mkdir -p store-assets/apkpure && cp $STORE/*.png store-assets/apkpure/ 2>/dev/null
git add -A; git commit -qm shots
git push -f origin shots-out > $OUT/push.log 2>&1
echo "PUSH EXIT $?" >&3; cat $OUT/push.log >&3

# Screenshots are pushed either way, so a red run still leaves its evidence behind. Then the run itself
# fails, which is the only thing that makes anyone look.
if [ -s "$FAILS" ]; then
  echo "FAILED STEPS:" >&3; cat "$FAILS" >&3
  exit 1
fi

