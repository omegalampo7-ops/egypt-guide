#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

# Builds another of the owner's apps from its own repo on this runner, because the token used here has no
# workflow scope and cannot add a workflow file to that repo. The release APK comes out unsigned; it is
# signed outside with the app's own key and published to its release.
set +e
OUT=/tmp/shots; mkdir -p $OUT
say() { echo "$@" >> $OUT/qf.log; echo "$@" >&3; }
rm -rf /tmp/qfbuild
git clone --depth 1 https://github.com/omegalampo7-ops/qassem-fatoura /tmp/qfbuild >> $OUT/qf.log 2>&1
say "CLONE exit=$?"
cd /tmp/qfbuild || { say "no checkout"; exit 1; }
chmod +x ./gradlew
./gradlew assembleRelease --stacktrace >> $OUT/qf.log 2>&1
say "BUILD exit=$?"
APK=$(ls app/build/outputs/apk/release/*.apk 2>/dev/null | head -1)
say "APK $APK"
[ -n "$APK" ] && cp "$APK" $OUT/qf-unsigned.apk && say "SIZE $(stat -c%s $OUT/qf-unsigned.apk)"
cd "$GITHUB_WORKSPACE" || exit 1
git config user.name ci; git config user.email ci@example.com
git checkout --orphan qf-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
cp $OUT/qf-unsigned.apk $OUT/qf.log . 2>/dev/null
git add -A; git commit -qm qf >/dev/null 2>&1; git push -f origin qf-out > $OUT/push.log 2>&1
say "PUSH exit=$?"
