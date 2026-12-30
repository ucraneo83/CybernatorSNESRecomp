"""Look for pieces of the ROM and this machine's user name in a finished APK: python3 -I tools/check_apk.py FILE.apk"""
import getpass, os, sys, zipfile, zlib

rom = open(os.path.expanduser("~/roms/Cybernator (USA).sfc"), "rb").read()
assert zlib.crc32(rom) == 0x4DFA05B3
STEP = 32


def plain(c):
    """filler and counting tables occur in any program"""
    return len(set(c)) <= 12 or len({(b - a) & 255 for a, b in zip(c, c[1:])}) <= 2


chunks = {c for c in (rom[i:i + STEP] for i in range(0, len(rom) - STEP + 1, STEP)) if not plain(c)}
assert len(chunks) > 5000
heads = {c[:4] for c in chunks}
name = getpass.getuser().encode()
bad = 0
with zipfile.ZipFile(sys.argv[1]) as z:
    names = z.namelist()
    assert "lib/arm64-v8a/libmain.so" in names and "classes.dex" in names
    # what must not be forgotten: the option's package, and the licences of the start window's fonts and flags
    for need in ("mods/preloaded/packages/cybernator.accessibility/1.0.0/manifest.toml", "assets/fonts/NOTICE.md",
                 "assets/img/NOTICE.md", "licenses/Lato-OFL.txt", "licenses/NotoSansSymbols2-OFL.txt",
                 "licenses/NotoColorEmoji-OFL.txt"):
        assert "assets/" + need in names, "missing: " + need
    for n in names:
        d = z.read(n)
        hits = sum(d[i:i + 4] in heads and d[i:i + STEP] in chunks for i in range(len(d) - STEP + 1))
        if hits or name in d or n.lower().endswith((".sfc", ".smc", ".srm")):
            bad += 1
            print("BAD", n, "rom pieces:", hits, "user name:", name in d)
print(len(names), "files,", "clean" if not bad else f"{bad} bad")
print("CRC32 %08X" % zlib.crc32(open(sys.argv[1], "rb").read()))
sys.exit(bool(bad))
