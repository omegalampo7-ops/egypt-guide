# Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
# This file is part of Egypt Guide (مرشد مصر), proprietary software.
# Copying, modification or distribution without written permission is prohibited.
# See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

import re, sys
# Prints "x y" for the centre of the first node whose text matches one of the wanted labels.
path, *wanted = sys.argv[1:]
try:
    xml = open(path, encoding='utf-8').read()
except Exception:
    sys.exit(0)
for m in re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    t = m.group(1)
    if any(w.lower() in t.lower() for w in wanted):
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        print((x1 + x2) // 2, (y1 + y2) // 2)
        sys.stderr.write("PICKED: " + t + "\n")
        break
