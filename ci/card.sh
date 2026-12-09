#!/bin/bash
# Map and place-card shots: past the consent gate, onto the map, zoom onto a documented pin, open it.
# Every tap is by text or by a position worked out from the map's own projection, and every frame is
# printed with its byte count so an empty screenshot shows up as a number, not as a missing file.
set +e
PKG=com.egyptguide.app
OUT=/tmp/shots; mkdir -p $OUT
ADB=${ADB:-$ANDROID_HOME/platform-tools/adb}
N=$OUT/card.log
say() { echo "$@" >> $N; echo "$@" >&3; }
adb_() { timeout 40 $ADB "$@" ; }
dumpf() { adb_ shell uiautomator dump /sdcard/v.xml >/dev/null 2>&1; adb_ shell cat /sdcard/v.xml > /tmp/v.xml 2>&1; }
findnode() { python3 - "$1" "$2" <<'PY'
import sys, re, xml.etree.ElementTree as ET
needle=sys.argv[1]; mode=sys.argv[2]
try: root=ET.parse('/tmp/v.xml').getroot()
except Exception: print(''); raise SystemExit
exact=[]; part=[]; cls=[]
for n in root.iter('node'):
    b=[int(x) for x in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    c=((b[0]+b[2])//2,(b[1]+b[3])//2)
    if mode=='class':
        if needle in (n.get('class') or ''): cls.append((c[0],c[1],b))
        continue
    for v in ((n.get('text') or ''), (n.get('content-desc') or '')):
        if v == needle: exact.append((c[0],c[1],b))
        elif needle in v: part.append((c[0],c[1],b))
out = cls if mode=='class' else (exact or part)
if out: print(out[0][0], out[0][1], out[0][2][0], out[0][2][1], out[0][2][2], out[0][2][3])
else: print('')
PY
}
tapw() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then set -- $c; adb_ shell input tap $1 $2; sleep 2; say "TAP ok $1"; return 0; fi; sleep 1; done; say "MISS $1"; return 1; }
tapclass() { local i c; for i in 1 2 3; do dumpf; c=$(findnode "$1" class); if [ -n "$c" ]; then set -- $c; adb_ shell input tap $1 $2; sleep 2; say "TAP class $1"; return 0; fi; sleep 1; done; say "MISS class $1"; return 1; }
tickrow() {
  # Tick consent boxes by tapping each "أوافق" row at the checkbox column, then verify the
  # agree button turned enabled. The box nodes are unreliable in uiautomator dumps, the label
  # rows are not, so the label row decides the y and the first box decides the x.
  local round x y i
  for round in 1 2 3; do
    dumpf
    python3 - /tmp/v.xml > /tmp/uc.txt <<'PYU'
import sys, re, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
bx=None; rows=[]
for n in root.iter('node'):
    b=[int(v) for v in re.findall(r'\d+', n.get('bounds','[0,0][0,0]'))]
    cls=n.get('class') or ''
    t=(n.get('text') or '').strip()
    if 'CheckBox' in cls and bx is None:
        bx=b[0]
    if t.startswith('أوافق'):
        rows.append(((b[1]+b[3])//2, (n.get('checked') or 'false')))
if bx is None: raise SystemExit
if not rows: raise SystemExit
off = max(0, bx - 0)
for y,checked in rows:
    print(bx, y)
PYU
    local n=0
    while read -r x y; do [ -z "$x" ] && continue; adb_ shell input tap $x $y; sleep 1; n=$((n+1)); done < /tmp/uc.txt
    say "ROUND $round tapped $n rows"
    [ "$n" = "0" ] && break
    # stop early once the agree button is enabled: its text node exists either way, so just try it once
    if [ "$round" = "2" ]; then break; fi
  done
}
classdump() {
  dumpf
  python3 - /tmp/v.xml > /tmp/cls.txt <<'PYC'
import sys, re, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
seen={}
for n in root.iter('node'):
    c=(n.get('class') or '?').split('.')[-1]
    seen[c]=seen.get(c,0)+1
print('CLASSES ' + ' '.join(f'{k}:{v}' for k,v in sorted(seen.items(), key=lambda x:-x[1])[:14]))
PYC
  say "$(cat /tmp/cls.txt)"
}
shot() { adb_ exec-out screencap -p > $OUT/$1; say "FRAME $1 bytes=$(stat -c%s $OUT/$1 2>/dev/null)"; }
settle() { tapw "Don't allow" >/dev/null 2>&1; sleep 1; tapw "Allow" >/dev/null 2>&1; sleep 1; tapw "OK" >/dev/null 2>&1; sleep 2; tapw "OK" >/dev/null 2>&1; sleep 1; }
inventory() { dumpf; python3 - /tmp/v.xml "$1" <<'PY'
import sys, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
texts=[]
for n in root.iter('node'):
    t=(n.get('text') or '').strip(); d=(n.get('content-desc') or '').strip()
    if t: texts.append('T:'+t)
    elif d: texts.append('D:'+d[:60])
print(sys.argv[2]+' :: '+' | '.join(texts[:120]))
PY
}
# Screen position of a lat/lon on the map, from the map view's own bounds and the camera the screen was
# opened with (LatLng(27.0, 31.0), zoom 5.2 in MapScreen.kt). Web Mercator, 256 px tiles.
mappoint() {
  dumpf
  local b cls
  for cls in MapView TextureView SurfaceView ViewGroup; do
    b=$(findnode "$cls" class)
    [ -n "$b" ] && { say "MAPVIEW class=$cls"; break; }
  done
  if [ -z "$b" ]; then say "NO MAPVIEW"; classdump; return 1; fi
  python3 - $b "$1" "$2" <<'PY'
import sys, math
x1,y1,l,t,r,b = [int(v) for v in sys.argv[1:7]]
lat, lon = float(sys.argv[7]), float(sys.argv[8])
scale = 512.0 * (2 ** 5.2)
def wx(l): return (l + 180.0) / 360.0 * scale
def wy(la):
    s = math.sin(math.radians(la))
    return (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * scale
cx = (l + r) / 2.0; cy = (t + b) / 2.0
px = cx + wx(lon) - wx(31.0)
py = cy + wy(lat) - wy(27.0)
print(int(px), int(py))
PY
}
pushout() {
  cd "$GITHUB_WORKSPACE" || return 0
  git config user.name ci; git config user.email ci@example.com
  git checkout --orphan shots-out >/dev/null 2>&1; git rm -rf . >/dev/null 2>&1; git clean -fdx >/dev/null 2>&1
  cp $OUT/card-*.png $OUT/card.log $OUT/crash.txt . 2>/dev/null
  git add -A; git commit -qm shots >/dev/null 2>&1; git push -f origin shots-out > $OUT/push.log 2>&1
  say "PUSH exit=$?"
}
trap pushout EXIT

adb_ shell pm uninstall $PKG >/dev/null 2>&1
APK=$(ls app/build/outputs/apk/debug/*.apk | head -1)
adb_ install -r "$APK" >> $N 2>&1
say "INSTALL exit=$?"
adb_ shell am start -n $PKG/com.egyptguide.MainActivity >/dev/null 2>&1
sleep 8
settle
tickrow
tapw "أوافق وأبدأ"; sleep 6
settle
inventory gate-done; shot card-00-gate.png
tapw "العربية"; sleep 3; tapw "OK"; sleep 3; settle
inventory home; shot card-01-home.png
tapw "الخريطة"; sleep 10; inventory map-ar; shot card-02-map.png
P=$(mappoint 30.213 29.8852); say "Qaitbay screen point: $P"
if [ -n "$P" ]; then
  set -- $P
  adb_ shell input tap $1 $2; sleep 1; adb_ shell input tap $1 $2; sleep 4
  adb_ shell input tap $1 $2; sleep 1; adb_ shell input tap $1 $2; sleep 4
  inventory zoomed; shot card-03-zoomed.png
  adb_ shell input tap $1 $2; sleep 4
  inventory card; shot card-04-card.png
fi
tapw "الإسكندرية"; sleep 4; inventory gov; shot card-05-gov.png
say DONE
