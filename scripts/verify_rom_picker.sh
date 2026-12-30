#!/usr/bin/env bash
# The app's search for the ROM (bare, with a copier header, in a zip) on the desktop's Java. A few seconds, no ticket.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
. "$HOME/android/env.sh"
CRC="$(sed -n 's/.*name="rom_crc">\([0-9A-F]*\)<.*/\1/p' android/app/src/main/res/values/values.xml)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
javac -d "$T" android/app/src/main/java/recomp/host/RomFile.java tests/RomFileTest.java
java -cp "$T" recomp.host.RomFileTest "${1:-$HOME/roms/Cybernator (USA).sfc}" "$CRC"
