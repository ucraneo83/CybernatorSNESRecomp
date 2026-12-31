"""Play Cybernator by exploring, in the Snes9x core, with God mode on.

python3 -I tests/explore.py ROM START_STATE WORK_DIR SECONDS [SEED]

Keeps a state for every place the mech has reached (a square of the stage), goes
back to the least tried ones and tries random moves from there, until the stage
ends; then presses through what follows and goes on in the next stage. Where a
boss is, less health of the boss counts as new, too. Run it
again with the same WORK_DIR to continue. In WORK_DIR:
  save.pkl       everything needed to continue
  NN_*.png       pictures, by stage: new places, scenes, the end. LOOK at them.
  stageNN.txt    the buttons from the start state to the stage's end, one line per
                 frame range, for a replay
God mode here does what src/god_mode.c does. Uses FF4 Ultimate's retro.py. One
core; needs a ticket. The method is known as Go-Explore (Ecoffet et al.).
"""
import ctypes as C
import math
import os
import pickle
import random
import sys
import time
import zlib

sys.path.insert(0, os.path.expanduser("~/ff4/test"))
from retro import BUTTONS, CORES, Retro  # noqa: E402

HANDLER, PLAYER = 0x14C2, 0x8283
ARMOUR, FULL, NO_DESTRUCTION = 0x14CA, 0x41E6, 0x1964
CLEARED, FAILED = 0x01FE, 0x0202
TIMER = 0x14D2                      # of what the mech does; stands still while a radio message stops the game
X, Y = 0x14E2, 0x14E6               # on the screen
CAMERA_X, CAMERA_Y = 0x01BC, 0x01BE  # of the screen in the stage
SQUARE_X, SQUARE_Y = 48, 48
# Objects lie 58 bytes apart, from the player's block on; health is at +10 in all of them.
OBJECTS, OBJECT, HEALTH = range(0x14C0 + 3 * 58, 0x1760, 58), 0x8283, 10
SCENERY = 4000                      # health from which it cannot be destroyed (8192 in Stage 2)
BOSS, STEP = 300, 16                # health from which it is a boss, and what counts as progress
LAP = 2048                          # width of a map that repeats
PACE = 0.6                          # damage per frame that is wanted: Stage 1's boss gets away after 3640 frames
FIGHT = [m.split("+") for m in (    # the shot can be held down
    "y y y up+y up+y up+right+y up+left+y right+y right+y left+y left+y down+y down+right+y down+left+y b+y "
    "right+b+y left+b+y up+b+y up+right+b+y up+left+b+y right+b left+b a x").split()]
MOVES = [m.split("+") if m else [] for m in (
    "right right right right+b right+b right+y right+b+y right+x left left+b left+y left+b+y up+b up+y down down+y "
    "b b+y y up+right+y up+right+b down+right+y up+left+b up+left+y down+left+y a r l").split()]

rom, start, work, seconds = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
rng = random.Random(int(sys.argv[5]) if len(sys.argv) > 5 else 1)
os.makedirs(work, exist_ok=True)
SAVE = os.path.join(work, "save.pkl")

g = Retro(CORES[".sfc"], rom, sysdir=work)
g.skip_film = g.flat = False
lib = g.lib
lib.retro_serialize_size.restype = C.c_size_t
size = lib.retro_serialize_size()
lib.retro_get_memory_data.restype = C.c_void_p
ram = (C.c_uint8 * 0x20000).from_address(lib.retro_get_memory_data(2))


def word(a):
    return ram[a] | ram[a + 1] << 8


def put(a, v):
    ram[a], ram[a + 1] = v & 255, v >> 8


def get_state():
    b = C.create_string_buffer(size)
    assert lib.retro_serialize(b, C.c_size_t(size))
    return zlib.compress(b.raw, 1)


def set_state(z):
    b = C.create_string_buffer(zlib.decompress(z), size)
    assert lib.retro_unserialize(b, C.c_size_t(size))


def playing():
    return word(HANDLER) == PLAYER and not word(CLEARED) and not word(FAILED)


still = 0


def hold(buttons, frames):
    """Frames with these buttons; stops early when play stops or starts."""
    global still
    g.held = {BUTTONS[b] for b in buttons}
    was = playing()
    for n in range(frames):
        if playing():
            put(NO_DESTRUCTION, 0x474D)
            full = word(FULL)
            if 0 < full < 0x8000 and 0 < word(ARMOUR) < full:
                put(ARMOUR, full)
        before = word(TIMER)
        g.run()
        still = still + 1 if word(TIMER) == before else 0
        if playing() != was:
            return n + 1
    return frames


def shot(name):
    g.frame_png(os.path.join(work, "%02d_%s.png" % (S["stage"], name)))


def where():
    return (word(CAMERA_X) + word(X)) & 0xFFFF, (word(CAMERA_Y) + word(Y)) & 0xFFFF


def strongest():
    """(health, object) of the strongest object."""
    return max([(h, o) for h, o in ((word(o + HEALTH), o) for o in OBJECTS if word(o + 2) == OBJECT) if h < SCENERY]
               + [(0, 0)])


class Fight:
    """Along one line of play: how many bosses (or phases) are beaten, and which object is the boss now, with its health."""
    left, place = False, None       # the last boss is out of sight and more than a screen behind; where the mech last saw it

    def __init__(self):
        self.beaten = self.health = self.most = self.at = self.kind = self.age = self.dealt = self.lap = 0
        self.camera = word(CAMERA_X)

    def look(self, frames=0):
        self.age += frames                              # since the first boss came: some get away in the end
        moved, self.camera = word(CAMERA_X) - self.camera, word(CAMERA_X)
        self.lap += (moved < -LAP // 2) - (moved > LAP // 2)    # a stage that scrolls by itself comes round again
        x, y = where()
        x += self.lap * LAP
        beaten = self.beaten
        if self.health:
            self.place = x, y
            h = word(self.at + HEALTH)
            if word(self.at + 2) == OBJECT and word(self.at + 4) == self.kind and 0 < h < SCENERY:
                if h > self.health + BOSS:              # the next phase: full again
                    self.beaten += 1
                    self.left = False
                    self.dealt += self.health
                else:
                    self.dealt += self.health - h
                self.health = h
                return
            self.beaten += self.health * 4 < self.most  # gone: beaten, or only out of sight
            self.health = 0
        if self.beaten > beaten:
            self.left = False
        elif self.place and max(abs(x - self.place[0]), abs(y - self.place[1])) > 256:
            self.left = True
        h, at = strongest()
        if h >= BOSS:
            self.health = self.most = h
            self.at, self.kind = at, word(at + 4)
            if not self.beaten:
                self.age = self.dealt = 0

    def key(self):
        x, y = where()
        x += self.lap * LAP
        far = 2 * self.beaten + self.left
        if self.health:                                 # coarser places, finer health
            return x // (2 * SQUARE_X), y // (2 * SQUARE_Y), far, 1 + self.health // STEP
        return x // SQUARE_X, y // SQUARE_Y, far, 0

    def copy(self):
        f = Fight()
        f.__dict__.update(self.__dict__)
        return f


def choose(cells):
    """In a fight mostly the lines that deal damage fastest, otherwise the least tried of the furthest places."""
    last = max(k[2] for k in cells)                     # a boss that some line of play is past, is left alone
    fights = {k: c["fight"].dealt - PACE * c["fight"].age for k, c in cells.items() if k[3] and k[2] == last}
    if fights and rng.random() < 0.9:
        best = max(fights.values())
        keys = list(fights)
        return rng.choices(keys, [math.exp((fights[k] - best) / 40) / (1 + cells[k]["tries"]) for k in keys])[0]
    keys = list(cells)
    far = max(k[2] for k in keys)
    keys = [k for k in keys if k[2] == far] if rng.random() < 0.9 else keys
    if any(cells[k]["fight"].lap for k in keys):        # scrolls by itself: only ahead is new
        ahead = max(k[0] for k in keys)
        return rng.choices(keys, [math.exp((k[0] - ahead) * SQUARE_X / 300) / (1 + cells[k]["tries"]) for k in keys])[0]
    if rng.random() < 0.3:                              # the newest places are where it goes on
        keys = keys[-30:]
    return rng.choices(keys, [1 / (1 + cells[k]["tries"]) for k in keys])[0]


def add(parent, buttons, frames):
    S["nodes"].append((parent, "+".join(buttons) or "-", frames))
    return len(S["nodes"]) - 1


def new_stage(node):
    fight = Fight()
    fight.look()
    S["cells"] = {fight.key(): dict(state=get_state(), node=node, tries=0, fight=fight)}
    S["since"] = time.time()
    shot("start")
    print("stage", S["stage"], "starts at", *where(), "camera", word(CAMERA_X), word(CAMERA_Y), "$0200 =", word(0x200), flush=True)


def listen(node):
    """A radio message stops the game: press through its pages."""
    global still
    if still < 40 or not playing():
        return node
    S["messages"] = S.get("messages", 0) + 1
    if S["messages"] <= 40:
        shot("message%02d" % S["messages"])
    for _ in range(80):
        node = add(node, ["a"], hold(["a"], 6))
        node = add(node, [], hold([], 24))
        if still < 6 or not playing():
            break
    still = 0
    return node


def write_buttons(node):
    chain = []
    while node >= 0:
        node, b, n = S["nodes"][node]
        chain.append((b, n))
    with open(os.path.join(work, "stage%02d.txt" % S["stage"]), "w") as f:
        at = 0
        for b, n in reversed(chain):
            f.write("%d %s\n" % (at, b.upper()))
            at += n
        f.write("%d -\n" % at)
    return at


def between(node):
    """After a stage: wait and press through scenes and menus until play starts again."""
    quiet = 0
    for i in range(400):
        b = [["a"], [], ["start"], [], ["a"], []][i % 6]
        node = add(node, b, hold(b, 6 if b else 34))
        if i % 6 == 1:
            shot("then%03d" % i)
        quiet = quiet + 1 if playing() else 0
        if quiet >= 1:
            node = add(node, [], hold([], 120))
            if playing():
                return node
            quiet = 0
    return None


if os.path.exists(SAVE):
    S = pickle.load(open(SAVE, "rb"))
else:
    S = dict(stage=1, nodes=[], cells={}, frames=0)
    g.run(2)
    g.load_state(start)
    node = -1
    for _ in range(60):
        if playing():
            break
        node = add(node, [], hold([], 60))
    assert playing(), "the start state does not lead to play"
    node = add(node, [], hold([], 240))
    new_stage(node)

t0, told, stop = time.time(), time.time(), None
while time.time() - t0 < seconds and not stop:
    cells = S["cells"]
    c = cells[choose(cells)]
    c["tries"] += 1
    set_state(c["state"])
    node, still, fight = c["node"], 0, c["fight"].copy()
    steady = rng.random() < 0.25 and rng.choice([m for m in MOVES if "y" in m])   # what blocks the way takes long fire
    for _ in range(rng.randint(4, 14)):
        b = steady or rng.choice(FIGHT if fight.health else MOVES)
        n = hold(b, 48 if steady else rng.choice((6, 12, 20, 32, 48)))
        node = add(node, b, n)
        S["frames"] += n
        node = listen(node)
        if word(FAILED):
            c["tries"] += 2
            S["failed"] = S.get("failed", 0) + 1
            if S["failed"] <= 5:
                shot("failed%d" % S["failed"])
            break
        if word(CLEARED):
            shot("cleared")
            length = write_buttons(node)
            print("stage %d CLEARED: %d frames of buttons, %d places, %.0f s" % (
                S["stage"], length, len(cells), time.time() - S["since"]), flush=True)
            node = between(node)
            if node is None:
                stop = "no play after the stage: look at the 'then' pictures"
                break
            S["stage"] += 1
            new_stage(node)
            break
        if not playing():                       # a scene inside the stage
            node = add(node, [], hold([], 600))
            if not playing():
                S["scene"] = S.get("scene", 0) + 1
                if S["scene"] <= 20:
                    shot("scene%02d" % S["scene"])
                break
        beaten = fight.beaten
        fight.look(n)
        if fight.beaten > beaten:
            shot("beaten%d" % fight.beaten)
        p = fight.key()
        if p in cells and p[3] and fight.age < cells[p]["fight"].age - 10:   # the same, but sooner
            cells[p] = dict(state=get_state(), node=node, tries=cells[p]["tries"] // 2, fight=fight.copy())
        if p not in cells:
            cells[p] = dict(state=get_state(), node=node, tries=0, fight=fight.copy())
            if len(cells) % 8 == 0:
                shot("place%04d" % len(cells))
    if time.time() - told > 60 or seconds < 20 and time.time() - told > 4:
        told = time.time()
        xs, ys = [k[0] for k in S["cells"] if not k[3]], [k[1] for k in S["cells"] if not k[3]]
        far = max(k[2] for k in S["cells"])
        fights = [c["fight"] for k, c in S["cells"].items() if k[3]]
        if fights:
            f = max(fights, key=lambda f: (f.dealt, -f.age))
            print("      bosses beaten %d; most damage %d in %d frames; best rate %.2f" % (
                far // 2, f.dealt, f.age, max([f.dealt / f.age for f in fights if f.age > 600], default=0)))
        print("%4.0f s, stage %d: %d places, x %d-%d, y %d-%d, %d frames, states %.0f MB, failed %d, scenes %d, messages %d" % (
            time.time() - t0, S["stage"], len(S["cells"]), min(xs) * SQUARE_X, max(xs) * SQUARE_X, min(ys) * SQUARE_Y,
            max(ys) * SQUARE_Y, S["frames"], sum(len(c["state"]) for c in S["cells"].values()) / 1e6,
            S.get("failed", 0), S.get("scene", 0), S.get("messages", 0)), flush=True)
with open(SAVE + ".new", "wb") as f:
    pickle.dump(S, f)
os.replace(SAVE + ".new", SAVE)
print("stopped:", stop or "time is up", "- stage", S["stage"], "- places", len(S["cells"]))
