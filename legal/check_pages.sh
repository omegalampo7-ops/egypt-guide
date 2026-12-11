#!/bin/bash
Z=$(date +%s)
B="https://omegalampo7-ops.github.io/egypt-guide"
idx=$(curl -s "$B/index.html?z=$Z")
gd=$(curl -s "$B/guides.html?z=$Z")
ver=$(curl -s "$B/version.json?z=$Z")
echo "index colloquial markers: $(printf '%s' "$idx" | grep -o 'اللي\|إيه\|عشان\|بتاع\|مفيش' | wc -l)"
echo "index MSA heading present: $(printf '%s' "$idx" | grep -c 'ما يوجد داخل التطبيق')"
echo "guides colloquial markers: $(printf '%s' "$gd" | grep -o 'مفيش\|لسه\|مش ' | wc -l)"
echo "version.json: $(printf '%s' "$ver" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["versionName"], d["versionCode"], d["sha256"][:12])')"
