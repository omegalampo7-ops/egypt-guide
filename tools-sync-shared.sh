#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com

# Copies the one shared component into every app. Run after changing anything under shared/.
set -e
cd "$(dirname "$0")"
cp shared/updatecheck/AppUpdate.kt app/src/main/java/com/shared/updatecheck/AppUpdate.kt
echo "synced AppUpdate.kt"
