"""Try the God mode rule in the Snes9x core before it goes into the recomp.

python3 -I tests/god_poke.py ROM START_STATE START_FRAME END_FRAME OUT.png
Runs twice from START_STATE with no buttons held: rule off, then on. Off must die
(armour 0) and on must not, or the test proves nothing. Needs a ticket.
"""
import os
import sys

sys.path.insert(0, os.path.expanduser("~/ff4/test"))
from retro import CORES, Retro  # noqa: E402

ARMOUR, HANDLER, FULL = 0x14CA, 0x14C2, 0x41E6      # work RAM offsets
PLAYER = 0x8283                                     # $14C2 while the player's mech is active

rom, state, start, end, out = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]


def run(god):
    g = Retro(CORES[".sfc"], rom, sysdir="/tmp")
    g.skip_film = g.flat = False
    g.run(2)
    g.load_state(state)
    word = lambda m, a: m[a] | m[a + 1] << 8
    seen, died, refills, low = False, None, 0, 9999
    for f in range(start, end):
        g.run()
        m = g.wram()
        if word(m, HANDLER) != PLAYER:
            continue
        armour, full = word(m, ARMOUR), word(m, FULL)
        seen = seen or armour == full > 0
        if not seen:
            continue
        low = min(low, armour)
        if armour == 0 and died is None:
            died = f
        if god and 0 < armour < full:
            g.poke(ARMOUR, full.to_bytes(2, "little"))
            refills += 1
    g.frame_png(out.replace(".png", "_on.png" if god else "_off.png"))
    print("rule %-3s  full %d, lowest %d, refills %d, destroyed: %s" % (
        "on" if god else "off", word(g.wram(), FULL), low, refills, died))
    return died


off = run(False)
on = run(True)
ok = off is not None and on is None
print("PASS" if ok else "FAIL")
sys.exit(not ok)
