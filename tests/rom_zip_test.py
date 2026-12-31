"""Finding the ROM in a zip (rom_zip.h in the framework copies). Made-up ROMs, a few seconds, no ticket.

python3 -I tests/rom_zip_test.py        (from the project's folder, after scripts/framework.sh)
"""
import io
import os
import random
import subprocess
import sys
import tempfile
import zipfile
import zlib

rng = random.Random(1)
rom = bytes(rng.randrange(256) if i % 3 else i >> 8 & 255 for i in range(0x18000))    # packs a little, not much
other = bytes(rng.randrange(8) for _ in range(0x8000))
copier = bytes(512)
want = zlib.crc32(rom)


def pack(*files, method=zipfile.ZIP_DEFLATED, level=6, comment=b""):
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w", method, compresslevel=level) as z:
        for name, data in files:
            z.writestr(name, data)
        z.comment = comment
    return out.getvalue()


def streamed(name, data):
    """As programs write that do not know the size beforehand: the sizes only follow the data."""
    class Pipe(io.RawIOBase):
        def __init__(self): self.b = bytearray()
        def writable(self): return True
        def write(self, d): self.b += d; return len(d)
    p = Pipe()
    with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr(name, data)
    return bytes(p.b)


def damaged(z):
    b = bytearray(z)
    b[len(b) // 2] ^= 0x55
    return bytes(b)


plain = pack(("Game.sfc", rom))
locked = bytearray(plain)                          # says it is encrypted
locked[plain.rindex(b"PK\x01\x02") + 8] |= 1
cases = [   # what, file, what the program should then hold
    ("the bare ROM", rom, rom),
    ("a zip of it", plain, rom),
    ("stored, not packed", pack(("Game.sfc", rom), method=zipfile.ZIP_STORED), rom),
    ("packed hardest", pack(("Game.sfc", rom), level=9), rom),
    ("packed fastest", pack(("Game.sfc", rom), level=1), rom),
    ("sizes after the data", streamed("Game.sfc", rom), rom),
    ("in a folder, with a text", pack(("a/b/readme.txt", b"hello"), ("a/b/Game.SMC", rom)), rom),
    ("under a name that says nothing", pack(("x", rom)), rom),
    ("name with letters of other alphabets", pack(("\u30b2\u30fc\u30e0/\u00e1.bin", rom)), rom),
    ("with a copier's 512 bytes", pack(("Game.smc", copier + rom)), copier + rom),
    ("the same under another name", pack(("x.bin", copier + rom)), copier + rom),
    ("among other ROMs", pack(("a.sfc", other), ("b.sfc", rom), ("c.smc", other[::-1])), rom),
    ("copier's bytes, among other ROMs", pack(("a.sfc", other), ("b.smc", copier + rom)), copier + rom),
    ("with a comment", pack(("Game.sfc", rom), comment=b"PK hello" * 50), rom),
    ("only a wrong ROM: handed on, to be named", pack(("a.sfc", other)), other),
    ("two wrong ROMs: left alone", pack(("a.sfc", other), ("b.sfc", other[::-1])), None),
    ("no ROM: left alone", pack(("a.txt", b"hello")), None),
    ("an empty zip: left alone", pack(), None),
    ("damaged: left alone", damaged(plain), None),
    ("cut short: left alone", plain[:-30], None),
    ("locked: left alone", bytes(locked), None),
    ("an empty file", b"", None),
    ("two bytes", b"PK", None),
]
source = """#include <stdio.h>
#include "rom_zip.h"
int main(int argc, char **argv) {
  for (int i = 1; i < argc; i++) {
    FILE *f = fopen(argv[i], "rb");
    fseek(f, 0, SEEK_END);
    size_t n = (size_t)ftell(f);
    rewind(f);
    uint8_t *d = (uint8_t *)malloc(n + 1);
    if (fread(d, 1, n, f) != n) return 1;
    fclose(f);
    rom_zip_unwrap(&d, &n);
    printf("%zu %u\\n", n, rom_zip_crc(d, n));
    free(d);
  }
  return 0;
}
"""
bad = 0
copies = ["snesrecomp/runner/src", "recomp-ui/src/common"]
assert open(copies[0] + "/rom_zip.h").read() == open(copies[1] + "/rom_zip.h").read(), "the two copies differ"
with tempfile.TemporaryDirectory() as t:
    open(t + "/t.c", "w").write(source)
    subprocess.check_call(["gcc", "-g", "-O1", "-Wall", "-Wextra", "-fsanitize=address,undefined", "-fno-sanitize-recover",
                           "-DROM_ZIP_CRC32=%du" % want, "-I", copies[0], t + "/t.c", "-o", t + "/t"])
    names = []
    for i, (_, data, _) in enumerate(cases):
        names.append("%s/%02d" % (t, i))
        open(names[-1], "wb").write(data)
    got = subprocess.run([t + "/t"] + names, capture_output=True, text=True)
    if got.returncode:
        sys.exit("FAIL: the reader broke off\n" + got.stderr[-1500:])
    for (what, data, expect), line in zip(cases, got.stdout.splitlines()):
        expect = data if expect is None else expect
        ok = line == "%d %d" % (len(expect), zlib.crc32(expect))
        bad += not ok
        print("ok  " if ok else "FAIL", what)
    # nonsense must not break it: many damaged zips, under the address checker
    names = []
    base = pack(("a.sfc", other), ("b.smc", copier + rom[:0x8000]), ("c", b"x" * 300))
    for i in range(600):
        b = bytearray(base)
        for _ in range(rng.randint(1, 6)):
            at = rng.randrange(len(b)) if rng.random() < 0.5 else len(b) - 1 - rng.randrange(260)
            b[at] = rng.randrange(256)
        names.append("%s/n%03d" % (t, i))
        open(names[-1], "wb").write(bytes(b[:rng.randrange(len(b))]) if i % 5 == 0 else bytes(b))
    got = subprocess.run([t + "/t"] + names, capture_output=True, text=True)
    ok = got.returncode == 0 and len(got.stdout.splitlines()) == len(names)
    bad += not ok
    print("ok  " if ok else "FAIL", "600 damaged zips read without a fault", got.stderr[-800:])
print("%d of %d right" % (len(cases) + 1 - bad, len(cases) + 1))
sys.exit(bad != 0)
