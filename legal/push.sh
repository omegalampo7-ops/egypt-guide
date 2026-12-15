#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

set -e
cd /tmp/eg
TOKEN=$(cat /home/sandbox/.vault/github-omegalampo7-ops-token-87cc98/password)
AUTH="AUTHORIZATION: basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraheader="$AUTH" push origin HEAD:main 2>&1 | tail -2
