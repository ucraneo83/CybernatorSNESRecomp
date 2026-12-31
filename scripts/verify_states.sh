#!/usr/bin/env bash
# Save states across scenes, without a window. Uses the program of the last build. Needs a ticket (~2 min).
# States are saved in the intro, on the title, in the story before the mission and in Stage 1. Then each is loaded after a
# different scene, in one run: what follows must look as it did after the save. Once in the original shape, once wide.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
ROM="$HOME/roms/Cybernator (USA).sfc"; V="$HOME/cyb-states"; BIN="${BIN:-$ROOT/build/CybernatorSNESRecomp}"
rm -rf "$V"; mkdir -p "$V"
python3 - "$V/states.txt" "$V/plan.txt" <<'P'
import sys
saved = {1: 1000, 2: 1650, 3: 4000, 4: 4700}              # slot: frame, each with no button for a while after it
loads = [1, 4, 2, 3, 1, 2, 4, 3, 2, 1, 3, 4]              # every scene after every other
plan, extra = [], [(f, "savestate %d" % s) for s, f in saved.items()]
at = 4800
for s in loads:
    extra.append((at, "loadstate %d" % s))
    plan.append("%d %d" % (at, saved[s]))
    at += 40
with open(sys.argv[1], "w") as f:             # the host's own script: a command takes two frames of its own
    before = -2
    for frame, command in sorted(extra):
        f.write("wait %d\n%s\n" % (frame - before - 2, command))
        before = frame
open(sys.argv[2], "w").write("\n".join(plan) + "\n")
P
bad=0
for x in 0 43; do
  d="$V/$x"; mkdir -p "$d/data" "$d/out"; { cat "$HOME/cyb-boot/test.ini"; echo "DisplayAspect = 8:7"; } > "$d/data/config.ini"
  SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy SNESRECOMP_WS_EXTRA=$x nice -n 15 timeout 300 "$BIN" --no-launcher --unpaced \
    --data-dir "$d/data" --config "$d/data/config.ini" --rom "$ROM" --input-script "$HOME/cyb-boot/in.txt" --script "$V/states.txt" --capture-out "$d/out" \
    --capture-size $((256 + 2 * x))x224 --capture-from 1000 --capture-every 1 --exit-at-frame 5290 > "$d/log.txt" 2>&1 \
    || { echo "FAIL: ended with an error"; tail -5 "$d/log.txt"; exit 1; }
  [ "$(grep -c "Saving slot" "$d/log.txt")" = 4 ] || { echo "FAIL: not four states saved"; exit 1; }
  echo "$((256 + 2 * x)) dots wide:"
  python3 - "$d/out" "$V/plan.txt" "$V/sheet_$x.png" <<'P' || bad=1
import os, sys
import numpy as np
from PIL import Image, ImageDraw
out, plan, sheet = sys.argv[1:4]
def load(n):
    p = os.path.join(out, "frame_%06d.png" % n)
    return np.asarray(Image.open(p).convert("RGB")).astype(int) if os.path.exists(p) else None
bad, show = 0, []
for line in open(plan):
    at, was = map(int, line.split())
    best = None
    for shift in range(-3, 4):                    # the first picture after a load may come one earlier or later
        n = []
        for k in range(4, 32):
            a, b = load(at + k), load(was + k + shift)
            if a is not None and b is not None: n.append(int(np.any(a != b, axis=2).sum()))
        if n and (best is None or sum(n) < sum(best[1])): best = (shift, n)
    if best is None: sys.exit("FAIL: no pictures")
    ok = not any(best[1])
    bad += not ok
    print("%s loaded at %d, saved at %d: %d of %d pictures the same, at most %d dots different (shift %+d)" % (
        "ok  " if ok else "FAIL", at, was, best[1].count(0), len(best[1]), max(best[1]), best[0]))
    show += [(was + 12 + best[0], "saved"), (at + 12, "loaded")]
ims = [Image.open(os.path.join(out, "frame_%06d.png" % n)).convert("RGB") for n, _ in show]
w, h = ims[0].size
s = Image.new("RGB", (6 * (w + 4), 4 * (h + 14)))
d = ImageDraw.Draw(s)
for i, ((n, what), im) in enumerate(zip(show, ims)):
    s.paste(im, (i % 6 * (w + 4), i // 6 * (h + 14) + 12))
    d.text((i % 6 * (w + 4), i // 6 * (h + 14)), "%s %d" % (what, n), fill=(255, 255, 0))
s.save(sheet)
sys.exit(bad != 0)
P
  rm -rf "$d/out"
done
exit $bad
