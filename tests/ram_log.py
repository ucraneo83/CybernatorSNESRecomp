"""Record work RAM in Stage 1 in the Snes9x core, to find armour, lives and death.

python3 -I tests/ram_log.py ROM INPUT_SCRIPT OUT_DIR [START] [FRAMES] [HOLD]

Plays INPUT_SCRIPT (the recomp's own format) up to frame START, saves a state,
then runs FRAMES more with HOLD ("-" = nothing, or RIGHT+Y) held. Writes every
4th frame's work RAM (ram.npy), the frame numbers (frames.npy) and a picture
every 120 frames. Search the recording afterwards: that needs no emulator.
Uses FF4 Ultimate's retro.py.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.expanduser("~/ff4/test"))
from retro import BUTTONS, CORES, Retro  # noqa: E402


def buttons(text):
    return set() if text == "-" else {BUTTONS[b.lower()] for b in text.split("+")}


rom, script, out = sys.argv[1:4]
start = int(sys.argv[4]) if len(sys.argv) > 4 else 4500
frames = int(sys.argv[5]) if len(sys.argv) > 5 else 3600
hold = buttons(sys.argv[6]) if len(sys.argv) > 6 else set()

events = {}
for line in open(script):
    line = line.split("#")[0].split()
    if line:
        events[int(line[0])] = buttons(line[1])

os.makedirs(out, exist_ok=True)
g = Retro(CORES[".sfc"], rom, sysdir=out)
g.skip_film = g.flat = False            # both are for FF4 only
for f in range(start):
    if f in events:
        g.held = events[f]
    g.run()
g.save_state(os.path.join(out, "start.state"))
g.frame_png(os.path.join(out, "f%05d.png" % start))

g.held = hold
ram, at = [], []
for f in range(start, start + frames):
    g.run()
    if f % 4 == 0:
        ram.append(np.frombuffer(g.wram(), np.uint8))
        at.append(f)
    if f % 120 == 0:
        g.frame_png(os.path.join(out, "f%05d.png" % f))
np.save(os.path.join(out, "ram.npy"), np.array(ram))
np.save(os.path.join(out, "frames.npy"), np.array(at))
print("recorded", len(ram), "samples of", len(ram[0]), "bytes, frames", at[0], "to", at[-1])
