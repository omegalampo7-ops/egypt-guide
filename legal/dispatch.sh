#!/bin/bash
set -e
TOKEN=$(cat /home/sandbox/.vault/github-omegalampo7-ops-token-87cc98/password)
curl -s -o /tmp/dispatch.json -w "dispatch_http=%{http_code}\n" -X POST \
  -H "Authorization: token $TOKEN" -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/omegalampo7-ops/egypt-guide/actions/workflows/1-release-apk.yml/dispatches" \
  -d '{"ref":"main"}'
