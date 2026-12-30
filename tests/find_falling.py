"""Work RAM values that only fall during a ram_log.py recording (armour, ammunition, timers).

python3 -I tests/find_falling.py DIR [FIRST_FRAME] [LAST_FRAME]     (no emulator, no ticket)
"""
import os
import sys

import numpy as np

d = sys.argv[1]
ram = np.load(os.path.join(d, "ram.npy"), mmap_mode="r")
at = np.load(os.path.join(d, "frames.npy"))
first = int(sys.argv[2]) if len(sys.argv) > 2 else at[0]
last = int(sys.argv[3]) if len(sys.argv) > 3 else at[-1]
sel = (at >= first) & (at <= last)
r, t = np.array(ram[sel]), at[sel]

for name, v in (("byte", r.astype(np.int32)),
                ("word", r[:, :-1].astype(np.int32) | r[:, 1:].astype(np.int32) << 8)):
    step = np.diff(v, axis=0)
    drops = (step < 0).sum(0)
    ok = (step <= 0).all(0) & (drops >= 5) & (drops < len(t) // 3)
    print(name, "candidates:", int(ok.sum()))
    for a in np.flatnonzero(ok)[:60]:
        where = np.flatnonzero(step[:, a])
        print("  $%06X  %5d -> %5d  drops %3d, sizes %s, first at frames %s" % (
            0x7E0000 + a, v[0, a], v[-1, a], drops[a],
            sorted(set((-step[where, a]).tolist()))[:8], t[where + 1][:8].tolist()))
