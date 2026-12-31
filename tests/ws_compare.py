"""Do the wide pictures hold the narrow ones?

python3 -I tests/ws_compare.py NARROW_DIR WIDE_DIR SHEET_PREFIX      (no emulator, no ticket)
The view slides at the ends of a level, so the narrow picture may lie anywhere across the wide one: the best place is
looked for. Prints how many pictures hold it dot for dot, the worst ones, how many have something at both sides, and
pictures whose sides do not follow a fade; writes labelled sheets to be looked at: whole pictures (1-3) and the edges
(edges1, 2, ...), in order of time. A thin line above each edge marks the added part. Look for
colours that differ from the middle, sprites that pop up, wrap round or are cut in half, and wrong or empty columns.
"""
import collections
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

narrow, wide, prefix = sys.argv[1:4]
names = sorted(set(os.listdir(narrow)) & set(os.listdir(wide)))
assert names, "no pictures to compare"
places, bad, shots, fades = collections.Counter(), [], [], []
for name in names:
    a = np.asarray(Image.open(os.path.join(narrow, name)).convert("RGB")).astype(np.int16)
    im = Image.open(os.path.join(wide, name)).convert("RGB")
    b = np.asarray(im).astype(np.int16)
    room = b.shape[1] - a.shape[1]
    assert room > 0 and a.shape[0] == b.shape[0], (a.shape, b.shape)
    best = min(((int(np.any(b[:, x:x + a.shape[1]] != a, axis=2).sum()), abs(x - room // 2), x) for x in range(room + 1)))
    sides = [bool(b[:, :best[2]].any()), bool(b[:, best[2] + a.shape[1]:].any())]
    places[best[2], tuple(sides)] += 1
    if best[0]:
        bad.append((best[0], name, best[2]))
    shots.append((name, im, best))
    middle = b[:, best[2]:best[2] + a.shape[1]].max()
    side = max([part.max() for part in (b[:, :best[2]], b[:, best[2] + a.shape[1]:]) if part.size])
    if side > middle + 60:
        fades.append((name, int(middle), int(side)))
print("%d pictures, %d hold the narrow one dot for dot" % (len(names), len(names) - len(bad)))
print("place of the narrow picture, something at the left / right side:", dict(places))
for n, name, x in sorted(bad, reverse=True)[:12]:
    print("  %s: %d dots different (place %d)" % (name, n, x))
print("sides much brighter than the middle (a fade they do not follow?):", len(fades), fades[:8])
w, h = shots[0][1].size
for part in range(0, 3):
    some = shots[part::3][::max(1, len(shots) // 60)][:20]
    sheet = Image.new("RGB", (4 * (w + 4), 5 * (h + 14)))
    d = ImageDraw.Draw(sheet)
    for i, (name, im, best) in enumerate(some):
        x, y = i % 4 * (w + 4), i // 4 * (h + 14)
        sheet.paste(im, (x, y + 12))
        d.text((x, y), "%s  place %d  diff %d" % (name[6:-4], best[2], best[0]), fill=(255, 255, 0))
    sheet.save("%s%d.png" % (prefix, part + 1))
KEEP = 28                                   # dots of the original picture shown beside the added part
most = 0                                    # the widest added part: the view may slide to one side
for _, _, best in shots:
    most = max(most, best[2], w - best[2] - 256)
cell, across, down = 2 * (min(most, 71) + KEEP) + 10, 8, 6
for part in range(0, len(shots), across * down):
    sheet = Image.new("RGB", (across * cell, down * (h + 14)), (40, 40, 60))
    d = ImageDraw.Draw(sheet)
    for i, (name, im, best) in enumerate(shots[part:part + across * down]):
        x, y = i % across * cell, i // across * (h + 14)
        left, right = best[2], w - best[2] - 256
        l, r = min(left, 71), min(right, 71)
        sheet.paste(im.crop((left - l, 0, left + KEEP, h)), (x, y + 13))
        at = x + l + KEEP + 2
        sheet.paste(im.crop((w - right - KEEP, 0, w - right + r, h)), (at, y + 13))
        for a, n in ((x, l), (at + KEEP, r)):
            if n:
                d.line((a, y + 12, a + n - 1, y + 12), fill=(0, 255, 0))
        d.text((x, y), "%s  %d / %d" % (name[6:-4], left, right), fill=(255, 255, 0))
    sheet.save("%sedges%d.png" % (prefix, part // (across * down) + 1))
sys.exit(bool(bad or fades))
