"""Does the wide picture scroll as evenly as the original one?

python3 -I tests/ws_scroll.py PICTURE_DIR LOG SHEET.png      (no emulator, no ticket)
PICTURE_DIR holds one picture for every frame, one dot of the game a dot; LOG is what CYB_WS_LOG wrote. For each pair of
pictures the second is moved back by what the view moved, and the dots that still differ are counted at the left, in the
middle and at the right. What comes late, shimmers or jumps at a side makes that side differ much more than the middle,
where the game itself draws. Also: the view may never move further than the camera did. LOOK at the sheet: the worst
pairs, and pictures in order of time.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

folder, log, out = sys.argv[1:4]
view = {}
for line in open(log):
    n, x, y, left, right = map(int, line.split())
    view[n] = (x, y, left, right)
names = sorted(n for n in os.listdir(folder) if n.endswith(".png"))
assert len(names) > 1, "no pictures"


def load(name):
    return np.asarray(Image.open(os.path.join(folder, name)).convert("RGB")).astype(np.int32)


number = [int(n[6:-4]) for n in names]


def misfit(shift):
    """How badly the middles of a few pairs fit when picture n belongs to line n + shift of the log."""
    total = tried = 0
    for i in range(1, len(names)):
        u, v = view.get(number[i - 1] + shift), view.get(number[i] + shift)
        if not u or not v or u[0] < 0 or v[0] < 0 or u[:2] == v[:2] or max(abs(v[0] - u[0]), abs(v[1] - u[1])) > 16:
            continue
        dx, dy = v[0] - u[0], v[1] - u[1]
        a = load(names[i])[24:200, v[2] + 24:v[2] + 232]
        b = load(names[i - 1])[24 + dy:200 + dy, u[2] + 24 + dx:u[2] + 232 + dx]
        total += float(np.any(a != b, axis=2).mean())
        tried += 1
        if tried == 40:
            break
    return total / tried if tried else 9.0


# The program may count one more or less than the capture does.
fits = {k: misfit(k) for k in range(-3, 4)}
shift = min(fits, key=fits.get)
print("picture n is line n%+d of the log (misfit %.3f; the others %s)" % (
    shift, fits[shift], " ".join("%+d: %.3f" % (k, f) for k, f in fits.items() if k != shift)))
view = {n - shift: v for n, v in view.items()}
pairs, jumps, moved, share = [], [], 0, {"left": [], "middle": [], "right": []}
before = None
for name, n in zip(names, number):
    now, v = load(name), view.get(n)
    if v is None or v[0] < 0:
        before = None
        continue
    if before:
        old, u, old_name = before
        dx, dy = v[0] - u[0], v[1] - u[1]
        slide = (v[0] - v[2]) - (u[0] - u[2])           # of the picture's left edge in the stage
        if abs(slide) > abs(dx) or abs(dx) > 16:
            jumps.append((name, dx, slide))
        elif dx or dy:
            moved += 1
            h, w = now.shape[:2]
            ys = slice(max(0, -dy), min(h, h - dy))
            xs = slice(max(0, -slide), min(w, w - slide))
            a = now[ys, xs]
            b = old[ys.start + dy:ys.stop + dy, xs.start + slide:xs.stop + slide]
            diff = np.any(a != b, axis=2)
            l, m = max(0, v[2] - xs.start), min(diff.shape[1], v[2] + 256 - xs.start)
            parts = {"left": diff[:, :l], "middle": diff[:, l:m], "right": diff[:, m:]}
            got = {k: float(p.mean()) for k, p in parts.items() if p.shape[1] >= 8}
            for k, s in got.items():
                share[k].append(s)
            pairs.append((max(got.get("left", 0), got.get("right", 0)) - got["middle"], old_name, name, got))
    before = (now, v, name)
print("%d pictures, %d pairs in which the view moved, %d jumps" % (len(names), moved, len(jumps)), jumps[:6])
for k, s in share.items():
    if s:
        print("  %-6s differs on average in %4.1f %%, at worst in %4.1f %%" % (k, 100 * sum(s) / len(s), 100 * max(s)))
pairs.sort(key=lambda p: p[0], reverse=True)
for p in pairs[:5]:
    print("  %s -> %s:" % (p[1][6:-4], p[2][6:-4]), " ".join("%s %.1f%%" % (k, 100 * s) for k, s in p[3].items()))
if pairs:
    show = [n for p in pairs[:4] for n in p[1:3]] + names[len(names) // 2:][:8]
    ims = [Image.open(os.path.join(folder, n)).convert("RGB") for n in show]
    w, h = ims[0].size
    sheet = Image.new("RGB", (4 * (w + 4), 4 * (h + 14)))
    d = ImageDraw.Draw(sheet)
    for i, (n, im) in enumerate(zip(show, ims)):
        sheet.paste(im, (i % 4 * (w + 4), i // 4 * (h + 14) + 12))
        d.text((i % 4 * (w + 4), i // 4 * (h + 14)), n[6:-4], fill=(255, 255, 0))
    sheet.save(out)
# On average a side may not differ more than the middle does (first runs: 7 to 10 % beside 14 %).
mean = {k: sum(s) / len(s) for k, s in share.items() if s}
if jumps or any(mean.get(k, 0) > mean["middle"] * 1.15 + 0.01 for k in ("left", "right")):
    print("FAIL: the sides do not scroll like the middle")
    sys.exit(1)
