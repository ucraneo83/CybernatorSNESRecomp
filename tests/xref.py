"""Instructions of a LoROM game that name a work-RAM address, with the code around them.

python3 -I xref.py ROM CONTEXT ADDR [ADDR ...]    (hex; static, no emulator)
A byte scan: a hit can be data. Disassembly uses Quintet Recomp's dis65.py.
"""
import os
import sys

sys.path.insert(0, os.path.expanduser(os.environ.get("QUINTET_PLAY", "~/quintet/tests/play")))
from dis65 import T, dis  # noqa: E402

rom = open(sys.argv[1], "rb").read()
context = int(sys.argv[2])
for arg in sys.argv[3:]:
    addr = int(arg, 16)
    print("==== $%04X" % addr)
    for i in range(1, len(rom) - 3):
        if rom[i] != addr & 255 or rom[i + 1] != addr >> 8:
            continue
        form = T[rom[i - 1]].split(" ", 1)
        if len(form) < 2 or form[0] in ("JSR", "JMP", "PEA", "MVN", "MVP"):
            continue
        kind = form[1].strip("()[]").split(",")[0]
        if kind == "a" or (kind == "l" and rom[i + 2] in (0x7E, 0x00)):
            off = i - 1
            print("%02X:%04X  %s" % (off >> 15, 0x8000 | off & 0x7FFF, " ".join(form)))
            if context:
                for line in dis(rom, off, context, 0, 0):
                    print("      " + line)
