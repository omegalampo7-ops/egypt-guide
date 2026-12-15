#!/bin/bash

# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

set -e
TOKEN=$(cat /home/sandbox/.vault/github-omegalampo7-ops-token-87cc98/password)
curl -s -o /tmp/dispatch.json -w "dispatch_http=%{http_code}\n" -X POST \
  -H "Authorization: token $TOKEN" -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/omegalampo7-ops/egypt-guide/actions/workflows/1-release-apk.yml/dispatches" \
  -d '{"ref":"main"}'
