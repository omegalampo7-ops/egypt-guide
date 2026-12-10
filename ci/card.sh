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
out = sorted(cls, key=lambda t: -((t[5]-t[3])*(t[4]-t[2]))) if mode=='class' else (exact or part)
if out: print(out[0][0], out[0][1], out[0][2][0], out[0][2][1], out[0][2][2], out[0][2][3])
else: print('')
PY
}
tapw() { local i c; for i in 1 2 3 4; do dumpf; c=$(findnode "$1" text); if [ -n "$c" ]; then set -- $c; adb_ shell input tap $1 $2; sleep 2; say "TAP ok $1"; return 0; fi; sleep 1; done; say "MISS $1"; return 1; }
tapclass() { local i c; for i in 1 2 3 4 5; do dumpf; c=$(findnode "$1" class); if [ -n "$c" ]; then set -- $c; adb_ shell input tap $1 $2; sleep 2; say "TAP class $1"; return 0; fi; sleep 1; done; say "MISS class $1"; return 1; }
tickgate() {
  # The consent rows are the same three rows every build, and the dump only ever lists one of them
  # (the others carry an RTL mark the text match misses), so the boxes are pressed at the positions
  # they hold on the screen: the checkbox column at 11.1% of the width, the three rows at 31.8%,
  # 38.0% and 44.3% of the height, and the agree button at the middle of the screen.
  local W H x y fy
  W=$(adb_ shell wm size | tr -d '\r' | sed -n 's/.*: \([0-9]*\)x\([0-9]*\)/\1/p')
  H=$(adb_ shell wm size | tr -d '\r' | sed -n 's/.*: \([0-9]*\)x\([0-9]*\)/\2/p')
  [ -z "$W" ] && { say "NO WM SIZE"; return 1; }
  x=$(python3 -c "print(int($W*0.111))")
  for fy in 0.318 0.380 0.443; do
    y=$(python3 -c "print(int($H*$fy))")
    adb_ shell input tap $x $y; sleep 1
  done
  say "TICKED three rows at x=$x W=$W H=$H"
  y=$(python3 -c "print(int($H*0.507))")
  x=$(python3 -c "print(int($W*0.5))")
  adb_ shell input tap $x $y; sleep 2
  say "AGREE tap $x $y"
}
mapdesc() {
  # The map view writes its own state into its contentDescription: zoom, size, pins, clusters, drawn.
  # Printing it after every frame turns "the markers are missing" into numbers in the log.
  dumpf
  python3 - /tmp/v.xml > /tmp/md.txt <<'PYD'
import sys, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: raise SystemExit
for n in root.iter('node'):
    d=n.get('content-desc') or ''
    if d.startswith('zoom='):
        print('MAPDESC ' + d); break
PYD
  say "$(grep MAPDESC /tmp/md.txt | tail -1)"
}
nexttap() {
  # The map's own description names the biggest cluster (c0=x,y) and the nearest single pin (p1=x,y|name).
  # Pressing a guessed coordinate missed both, so the tour presses what the map says is there.
  mapdesc
  python3 - <<'PYN'
import re
line=''
try:
    for l in open('/tmp/md.txt'):
        if l.startswith('MAPDESC'): line=l
except Exception: raise SystemExit
if not line: print(''); raise SystemExit
cl=int((re.search(r'clusters=(\d+)', line) or [0,0])[1] or 0)
pn=int((re.search(r'pins=(\d+)', line) or [0,0])[1] or 0)
c0=re.search(r'c0=(-?\d+),(-?\d+)', line)
p1=re.search(r'p1=(-?\d+),(-?\d+)', line)
if cl>0 and c0: print(c0.group(1), c0.group(2))
elif pn>0 and p1: print(p1.group(1), p1.group(2))
else: print('')
PYN
}
notchrome() {
  # The older build lays its consent screen out slightly differently, so a fraction-based tap can land on
  # the terms link and open the browser. Whatever opened, come back to the app before the next step.
  local f
  f=$(adb_ shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)
  case "$f" in
    *chrome*|*browser*|*Chrome*) adb_ shell input keyevent 4; sleep 3; say "BACK from browser";;
  esac
}
zoomtill0() {
  # The map only zooms when a press lands within 40 px of a cluster bubble's centre; a tap on empty map
  # does nothing and the map has no double-tap zoom. When the only bubble sits at the very top edge of
  # the map band (Alexandria at country zoom reports c0 y=815, the map starts around y=800), presses
  # there do not zoom. So drag the map down first to bring the bubble into the middle, then press it.
  local n=${1:-6} i cl t z z2 y d
  for i in $(seq 1 $n); do
    mapdesc
    cl=$(grep -o 'clusters=[0-9]*' /tmp/md.txt | tail -1 | cut -d= -f2)
    z=$(grep -o 'zoom=[0-9.]*' /tmp/md.txt | tail -1 | cut -d= -f2)
    say "clusters=$cl zoom=$z try=$i"
    [ "$cl" = "0" ] && return 0
    if [ -n "$z" ] && [ "$(python3 -c "print(1 if float('$z')>=15.0 else 0)")" = "1" ]; then
      say "zoom $z is too deep, shooting what is there"; return 0
    fi
    t=$(nexttap); say "zoom tap: $t"
    [ -z "$t" ] && return 1
    set -- $t
    y=$2
    if [ "$y" -lt 1050 ]; then
      d=$((1200 - y))
      say "bubble at y=$y is too close to the band, dragging the map down by $d"
      adb_ shell input swipe 540 900 540 $((900 + d)) 500; sleep 3
      t=$(nexttap); say "zoom tap after drag: $t"
      [ -z "$t" ] && return 1
      set -- $t
    fi
    adb_ shell input tap $1 $2; sleep 4
    mapdesc
    z2=$(grep -o 'zoom=[0-9.]*' /tmp/md.txt | tail -1 | cut -d= -f2)
    [ "$z2" = "$z" ] && say "press at $1,$2 did not move the zoom"
  done
  return 1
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
pinpoint() {
  # The map view writes its own state into its contentDescription (zoom, w, h, counts). Read that node
  # for the map's real bounds and zoom, then project the place with Web Mercator, 512px world tiles.
  dumpf
  python3 - /tmp/v.xml "$1" "$2" <<'PYP'
import sys, re, math, xml.etree.ElementTree as ET
try: root=ET.parse(sys.argv[1]).getroot()
except Exception: print(''); raise SystemExit
lat=float(sys.argv[2]); lon=float(sys.argv[3])
box=None; zoom=None
for n in root.iter('node'):
    d=n.get('content-desc') or ''
    if d.startswith('zoom='):
        m=re.search(r'zoom=([0-9.]+)', d)
        w=re.search(r'w=([0-9]+)', d); h=re.search(r'h=([0-9]+)', d)
        b=[int(v) for v in re.findall(r'-?\d+', n.get('bounds','[0,0][0,0]'))]
        if m and w and h:
            zoom=float(m.group(1)); box=(b[0], b[1], b[2], b[3], int(w.group(1)), int(h.group(1)))
            break
if box is None:
    print(''); raise SystemExit
left, top, right, bottom, w, h = box
scale = 512.0 * (2 ** zoom)
def wx(l): return (l + 180.0) / 360.0 * scale
def wy(la):
    s=math.sin(math.radians(la))
    return (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * scale
px = left + w / 2.0 + wx(lon) - wx(31.0)
py = top + h / 2.0 + wy(lat) - wy(27.0)
print(int(px), int(py))
PYP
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
tickgate; sleep 8; notchrome
settle
inventory gate-done; shot card-00-gate.png
tapw "العربية"; sleep 3; tapw "OK"; sleep 3; settle
inventory home; shot card-01-home.png
notchrome
tapw "الخريطة" || tapw "Map"; sleep 16; inventory map-ar; shot card-02-map.png; mapdesc
tapw "الإسكندرية" || tapw "Alexandria"; sleep 4; inventory gov; shot card-05-gov.png; mapdesc
# Alexandria carries no hand-written place, so a press on a documented pin cannot fall through to an
# old card: it opens the documented place with its hours, both ticket prices and its source.
P=$(pinpoint 30.213 29.8852); say "Qaitbay screen point: $P"
if [ -n "$P" ]; then
  set -- $P
  # First press zooms the cluster under the point, the second opens the documented place it belongs to.
  adb_ shell input tap $1 $2; sleep 4
  adb_ shell input tap $1 $2; sleep 5
  inventory card; shot card-06-card.png; mapdesc
fi
# The map view is not always in the uiautomator dump, so the zoom is done where the documented
# Alexandria pins sit on a 1080x2400 screen: two double taps, then a press on the same spot.
# Gold beside grey, clean: the whole extract is too dense to read (Cairo shows 699 markers in one
# view), so the clean frame narrows to one category and one governorate first, then zooms onto the city.
# Alexandria's cluster sits at the top edge of the map, under the counter band, which is why zooming
# there never moved the camera.
# Giza + Ancient sites holds 23 points, which crowds the gold pins inside clusters. Alexandria + Museums
# holds four points, three of them documented, spread a few km apart: zoomed in, three gold pins stand
# alone among the plain dots, which is the frame the owner asked for.
tapw "Museums"; sleep 3
# The tour taps الإسكندرية earlier on, and a chip tapped a second time turns itself off, which left
# this block showing all 66 museums in the country. Clear the row, then pick the governorate.
tapw "All governorates"; sleep 3
tapw "الإسكندرية" || tapw "Alexandria"; sleep 4
inventory filtered; shot card-07-filtered.png; mapdesc
zoomtill0 6
inventory clean; shot card-08-clean.png; mapdesc
T=$(nexttap); say "card tap: $T"
if [ -n "$T" ]; then
  set -- $T
  adb_ shell input tap $1 $2; sleep 5
fi
inventory cleancard; shot card-09-clean-card.png; mapdesc
# The owner asked for the same check on a governorate with many more pins. Cairo is the dense one:
# 12 documented places packed into the city, which is where a count that disagrees with the screen
# shows up first. Clear the row, pick Cairo, zoom until nothing is clustered, then shoot it.
tapw "All governorates"; sleep 3
tapw "القاهرة" || tapw "Cairo"; sleep 5
inventory cairo; shot card-10-cairo.png; mapdesc
zoomtill0 6
inventory cairoclean; shot card-11-cairo-clean.png; mapdesc
say DONE
