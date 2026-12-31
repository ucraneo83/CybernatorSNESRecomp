"""Pack build-deck and build-win: python3 tools/pack.py SOURCE_CLONE SDL3_SOURCE OUT_DIR

Called by scripts/build_release.sh. Adapted from U.N. Squadron Recomp's
tools/pack.py. Stops when a file holds bytes of the ROM or the name of this
computer's user, or when the Steam Deck program needs a glibc above 2.35.
"""
import datetime
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile
import zlib

HOME = os.path.expanduser("~")
S, SDL, O = (os.path.abspath(a) for a in sys.argv[1:4])
E = "CybernatorSNESRecomp"
NAMES = {"Windows": "Cybernator-Windows", "SteamDeck": "Cybernator-SteamDeck"}
def read(p):
    with open(p, "rb") as f:
        return f.read()


BUILD, DATE = int(read(S + "/BUILD")), datetime.date.today().isoformat()    # one number for all three platforms


def crc(p):
    return "%08X" % zlib.crc32(read(p))


def counting(c):
    """evenly rising bytes or 16-bit words: found in any program"""
    def steps(v, m):
        return len({(b - a) % m for a, b in zip(v, v[1:])}) == 1
    return steps(c, 256) or any(steps([int.from_bytes(c[i:i + 2], o) for i in range(s, 31, 2)], 65536)
                                for s in (0, 1) for o in ("big", "little"))


rom = read(HOME + "/roms/Cybernator (USA).sfc")
assert zlib.crc32(rom) == 0x4DFA05B3
chunks = {c for c in (rom[i:i + 32] for i in range(0, len(rom) - 31, 32)) if len(set(c)) > 12 and not counting(c)}
assert len(chunks) > 5000, len(chunks)

T = tempfile.mkdtemp(prefix="cyb-pack-")
os.makedirs(O, exist_ok=True)
progs = {}
for plat, build, exe in (("Windows", "build-win", E + ".exe"), ("SteamDeck", "build-deck", E)):
    d = f"{T}/{NAMES[plat]}"
    os.makedirs(d + "/licenses")
    for sub in ("assets", "mods"):
        shutil.copytree(f"{S}/{build}/{sub}", f"{d}/{sub}")
    assert not os.path.exists(d + "/assets/img/brand_mark.tga"), "the console's logo is in the package"
    assert open(d + "/assets/img/pad.tga", "rb").read() == open(S + "/launcher_assets/img/pad.tga", "rb").read(), "the pad picture is not ours"
    q = shutil.copy(f"{S}/{build}/{exe}", d)
    if plat == "SteamDeck":
        subprocess.run(["strip", q], check=True)
        os.chmod(q, 0o755)
        syms = subprocess.run(["objdump", "-T", q], check=True, capture_output=True, text=True).stdout
        top = max(tuple(map(int, v.split("."))) for v in re.findall(r"GLIBC_([0-9.]+)", syms))
        print("glibc needed:", ".".join(map(str, top)))
        assert top <= (2, 35), "needs a glibc above 2.35"
    for a, t in ((S + "/LICENSE", "LICENSE.txt"), (S + "/snesrecomp/LICENSE", "LICENSE-snesrecomp.txt"),
                 (S + "/recomp-ui/LICENSE", "LICENSE-recomp-ui.txt"),
                 (S + "/snesrecomp/THIRD_PARTY_ATTRIBUTION.md", "THIRD_PARTY_ATTRIBUTION.txt"),
                 (SDL + "/LICENSE.txt", "LICENSE-SDL3.txt")):
        shutil.copy(a, f"{d}/licenses/{t}")
    # The start window's fonts and flags: the licence texts have to go wherever they go.
    for n in sorted(os.listdir(S + "/recomp-ui/licenses")):
        shutil.copy(f"{S}/recomp-ui/licenses/{n}", f"{d}/licenses/{n}")
    for sub in ("fonts", "img"):
        shutil.copy(f"{S}/recomp-ui/assets/common/{sub}/NOTICE.md", f"{d}/assets/{sub}/NOTICE.md")
    progs[plat] = crc(q)

README = f"""CYBERNATOR - PC AND STEAM DECK PORT
===================================

An early test version. In this program only the first part of Stage 1 has been
checked, by script.

Builds (CRC32 of the program)
  Build {BUILD}, {DATE}: Windows {progs['Windows']}, Steam Deck {progs['SteamDeck']}
    New: the ROM may be in a zip; a cartridge and a QUIT GAME button in the
    start window; every start says how to open the settings menu; one push
    moves one line in the menu; pixels of equal size on every screen; a wide
    picture, as an option; loading a state from another scene. Corrected:
    controllers and their dead zone, settings kept on a full disk, black
    window with old graphics drivers on Windows.
  Build 1, 2026-12-29: first version.

WHAT YOU NEED
  Your own ROM: Cybernator (USA).sfc, 1 MB, CRC32 4DFA05B3.
  It may be inside a zip, under any name. Any other version is refused.

STEAM DECK
  1. In Desktop Mode, unpack {NAMES['SteamDeck']}.tar.gz into your home folder.
  2. Put the ROM in the same folder.
  3. Start {E} once and choose the ROM in the start window.
  4. In Steam: Games > Add a Non-Steam Game > Browse, and choose the program.
     Do not turn on Proton: this is a Linux program.
  5. Play it from Gaming Mode.

WINDOWS
  Unpack the zip, start {E}.exe and choose the ROM. Windows may
  warn about an unknown program.

CONTROLS
  Settings menu: Select + L3, hold Select + Start for a second, or Esc or
  Insert. The game pauses behind it.
  Buttons and keys can be changed there under CONTROLS, and save states are
  there too. Controller: same places as on the Super Nintendo. In menus the
  lower button (A, Cross) accepts and the right one (B, Circle) goes back;
  CONTROLS > MENU ACCEPTS swaps them.

GOD MODE (FOR TESTING)
  Settings menu > GAME OPTIONS. Off by default. The mech takes no damage and
  cannot be destroyed. A failed mission still ends the stage.

WIDESCREEN
  Settings menu > WIDESCREEN. Off by default: the picture is then exactly the
  original one. A wider view of the stage, not a stretched one. First version:
  looked at in the first part of Stage 1 only. Where the program does not know
  the scenery at the sides, the picture keeps its original shape. The status
  display stays in the middle.

REDUCED FLASHING
  Settings menu > ACCESSIBILITY, or the Mods page of the start window. Off by
  default. It softens sudden flashes of the whole screen a little. It is no
  guarantee for people with photosensitive epilepsy. Small flashes stay.

HOW IT WORKS
  The program holds no code or data from the game. It reads your ROM and runs
  the game's code in an interpreter.

CHECKED (by script, on Ubuntu unless it says otherwise)
  From the start to the first part of Stage 1: original shape the same as in
  build 1, dot for dot; the wide picture holds the original one unchanged;
  four scenes saved and each loaded after every other; the ROM from a zip; the
  start window; the settings menu, God mode, controllers (simulated ones) and
  their buttons after a restart. The Windows program: the same first part, on
  one Windows 11 PC.

NOT CHECKED YET
  A real Steam Deck, a real controller, sound by ear, rewind, and everything
  after the first part of Stage 1.

AI DISCLOSURE
  What this project adds was written with Claude, an AI model from Anthropic,
  under the maintainer's supervision.

CREDITS AND LICENCE
  Built on the work of others, under their own licences: snesrecomp (PolyForm
  Noncommercial 1.0.0, with parts under MIT), recomp-ui (MIT) and SDL3 (zlib
  licence). The settings menu, the flicker detector and the library fix for the
  Steam Deck come from the Quintet Enhanced Recomp project; the menu grew out of
  Soul Blazer's by NineKain (PolyForm Noncommercial 1.0.0). Parts of the setup
  come from U.N. Squadron Recomp. See the "licenses" folder.
  What this project adds is under PolyForm Noncommercial 1.0.0.
  Cybernator belongs to its rights holders. No claim is made over the game.
"""
TESTING = f"""# Cybernator, build {BUILD}: what to try

1. The start window: does it find your ROM and start the game?
2. The controller: move, jump, fire, change weapon. Is anything on the wrong button?
3. Hold Select + Start (or Select + L3): does the settings menu open, and does one push of the
   stick move one line?
4. GAME OPTIONS > GOD MODE on, then play as far as you can. Please note the stage
   when anything still destroys the mech or stops you, and any wrong picture,
   sound or freeze.
5. Does the sound have clicks, gaps or wrong notes?
6. Save a state, play on, load it.
7. On the Deck: sleep and wake during play.
8. While the picture scrolls: do patterns shimmer, or do some columns look wider than others?
9. WIDESCREEN > 16:9 or 16:10: look at the left and right edges. Anything missing, cut off or popping up?
"""


def text(path, s):
    with open(path, "w", encoding="ascii", newline="") as f:
        f.write(s.replace("\n", "\r\n"))


text(O + "/Cybernator-README.txt", README)
text(O + "/Cybernator-TESTING.md", TESTING)
user = os.path.basename(HOME).lower().encode()
for plat, name in NAMES.items():
    shutil.copy(O + "/Cybernator-README.txt", f"{T}/{name}/README.txt")
    for r, _, files in os.walk(f"{T}/{name}"):
        for f in files:
            p = os.path.join(r, f)
            data = read(p)
            assert not f.lower().endswith((".sfc", ".smc", ".srm", ".cfg")), p
            assert user not in data.lower(), ("user name inside", p)
            hits = [i for i in range(len(data) - 31) if data[i:i + 32] in chunks]
            assert not hits, ("ROM bytes inside", p, len(hits), hits[:3])


def nobody(t):
    t.uid = t.gid = 0
    t.uname = t.gname = ""
    return t


a, b = f"{O}/{NAMES['SteamDeck']}.tar.gz", f"{O}/{NAMES['Windows']}.zip"
with tarfile.open(a, "w:gz") as t:
    t.add(f"{T}/{NAMES['SteamDeck']}", NAMES["SteamDeck"], filter=nobody)
with zipfile.ZipFile(b, "w", zipfile.ZIP_DEFLATED) as z:
    for r, _, files in os.walk(f"{T}/{NAMES['Windows']}"):
        for f in sorted(files):
            p = os.path.join(r, f)
            z.write(p, os.path.relpath(p, T))
with tarfile.open(a) as t:
    m = t.getmember(f"{NAMES['SteamDeck']}/{E}")
    assert m.mode & 0o111 and "%08X" % zlib.crc32(t.extractfile(m).read()) == progs["SteamDeck"]
with zipfile.ZipFile(b) as z:
    assert z.testzip() is None
    assert "%08X" % zlib.crc32(z.read(f"{NAMES['Windows']}/{E}.exe")) == progs["Windows"]
shutil.rmtree(T)
print("package checks passed; ROM pieces looked for:", len(chunks))
for f in sorted(os.listdir(O)):
    print(f, os.path.getsize(f"{O}/{f}"), crc(f"{O}/{f}"))
