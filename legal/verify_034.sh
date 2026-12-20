#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com

set -e
cd /tmp
curl -sL -o /tmp/eg-0.3.4.apk "https://github.com/omegalampo7-ops/egypt-guide/releases/download/store-apk/egypt-guide-release.apk"
ls -l /tmp/eg-0.3.4.apk
sha256sum /tmp/eg-0.3.4.apk
BT=/tmp/bt/android-14
$BT/aapt2 dump badging /tmp/eg-0.3.4.apk | head -1 | cut -c1-90
$BT/apksigner verify --print-certs /tmp/eg-0.3.4.apk | sed -n '2,3p'
echo -n "classes.dex at root: "
unzip -l /tmp/eg-0.3.4.apk | awk 'NF>=4{print $4}' | grep -cx classes.dex
for s in "أوافق وأبدأ" "غير موافق" "خدمة استضافة"; do
  echo -n "dex has [$s]: "
  unzip -p /tmp/eg-0.3.4.apk classes2.dex | grep -c "$s" || true
done
