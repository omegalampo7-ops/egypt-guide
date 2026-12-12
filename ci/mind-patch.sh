#!/bin/bash
# يستبدل سطر تعليمات عربي طويل (كان بيطلع بره حافة الشاشة) جوه بناء تعريب مايندستري،
# وبعدها يعيد توقيع الـAPK عشان يتثبت على الجهاز.
# الاستخدام: mind-patch.sh /tmp/in.apk /tmp/out.apk
set -uo pipefail
SRC=$(realpath "${1:?in.apk}")
OUT=$(realpath -m "${2:?out.apk}")
HERE=$(cd "$(dirname "$0")" && pwd)
ENTRY='assets/bundles/bundle_ar.properties'
WORK=$(mktemp -d)
mkdir -p "$WORK/assets/bundles"
python3 - "$SRC" "$WORK/$ENTRY" "$HERE/mind-ar-hint.txt" <<'PY'
import sys, zipfile
src, dst, hints = sys.argv[1], sys.argv[2], sys.argv[3]
ENTRY = 'assets/bundles/bundle_ar.properties'
new = {}
for line in open(hints, encoding='utf-8').read().split('\n'):
    if ' = ' in line:
        key, _ = line.split(' = ', 1)
        new[key.strip()] = line
with zipfile.ZipFile(src) as z:
    data = z.read(ENTRY).decode('utf-8')
out, hit = [], 0
for line in data.split('\n'):
    key = line.split(' = ', 1)[0].strip() if ' = ' in line else ''
    if key in new:
        out.append(new[key]); hit += 1
    else:
        out.append(line)
print('PATCH keys replaced:', hit)
open(dst, 'w', encoding='utf-8').write('\n'.join(out))
PY
cp "$SRC" "$OUT" || exit 1
( cd "$WORK" && zip -q "$OUT" "$ENTRY" ) || exit 1
zip -q -d "$OUT" 'META-INF/*' >/dev/null 2>&1 || true
SDK=${ANDROID_HOME:-/usr/local/lib/android/sdk}
BT=$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1)
[ -n "$BT" ] || { echo "PATCH: no build-tools"; exit 1; }
KS="${GITHUB_WORKSPACE:-$PWD}/debug.keystore"
[ -s "$KS" ] || KS="$HERE/../debug.keystore"
[ -s "$KS" ] || { echo "PATCH: no debug.keystore"; exit 1; }
"$BT/zipalign" -p -f 4 "$OUT" "$OUT.aligned" || exit 1
"$BT/apksigner" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android --out "$OUT.signed" "$OUT.aligned" || exit 1
mv "$OUT.signed" "$OUT" || exit 1
echo "PATCH out bytes=$(stat -c%s "$OUT")"
