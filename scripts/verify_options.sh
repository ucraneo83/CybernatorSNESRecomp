#!/usr/bin/env bash
# Reduced flashing and its strength, chosen in the settings menu, after a restart. Needs a ticket (~3 min).
# Uses the build of verify_controller.sh.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
V="$HOME/cyb-opt"; BIN="$ROOT/build-padtest/CybernatorSNESRecomp"
[ -x "$BIN" ] || { echo "run verify_controller.sh first" >&2; exit 1; }
rm -rf "$V"; mkdir -p "$V/data" "$V/1" "$V/2"; cp "$HOME/cyb-boot/test.ini" "$V/data/config.ini"
play () {   # run, menu script
  SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy SNESRECOMP_DUMP_DIR="$V/$1" QM_OPEN=4600 QM_SCRIPT="$2" nice -n 15 "$BIN" \
    --no-launcher --unpaced --data-dir "$V/data" --config "$V/data/config.ini" --rom "$HOME/roms/Cybernator (USA).sfc" \
    --input-script "$HOME/cyb-boot/in.txt" --exit-at-frame 4700 > "$V/$1/log.txt" 2>&1 || { tail -5 "$V/$1/log.txt"; exit 1; }
}
play 1 ".DDA.sA.DR.s"      # ACCESSIBILITY: as it comes; on, strength to the right
play 2 ".DDA.s"            # a second start, only looking
find "$V/data" -name state.toml -exec cat {} +
cmp -s "$V/1/menu_00.ppm" "$V/1/menu_01.ppm" && { echo "FAIL: the menu changed nothing"; exit 1; }
echo "look at $V/1/menu_00.ppm (before), $V/1/menu_01.ppm (chosen), $V/2/menu_00.ppm (after the restart)"
