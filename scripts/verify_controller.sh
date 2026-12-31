#!/usr/bin/env bash
# Controller and remapping, with a virtual controller and without a window. Needs a ticket (~5 min).
#
# The config.ini says what a phone could hold: player 1 on the keyboard and tied to another controller.
#   1  connects a controller during play, opens the menu both ways, puts SNES A on the right trigger
#   2  a second start: the new button must still count; the save states, chosen in the menu, saved and loaded
# Builds into build-padtest (never a release).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
V="$HOME/cyb-pad"; B="$ROOT/build-padtest"
bash scripts/framework.sh
cmake -S . -B "$B" -G Ninja -DCMAKE_BUILD_TYPE=Release -DSDL_X11_XTEST=OFF -DSNESRECOMP_INTERPRETER_ONLY=ON \
  -DCYB_PAD_TEST=ON "-DFETCHCONTENT_SOURCE_DIR_SDL3=$HOME/uns-roms/sdl3-src" > "$HOME/cyb-pad-cfg.log" 2>&1 \
  || { tail -20 "$HOME/cyb-pad-cfg.log"; exit 1; }
nice -n 15 ninja -C "$B" -j"${JOBS:-2}" CybernatorSNESRecomp > "$HOME/cyb-pad-bld.log" 2>&1 \
  || { grep -E "error|FAILED" "$HOME/cyb-pad-bld.log" | head; exit 1; }
rm -rf "$V"; mkdir -p "$V/data"
cp "$HOME/cyb-boot/test.ini" "$V/data/config.ini"
printf '\n[Controller]\nSourceP1 = 1\nGuidP1 = 030000005e0400008e02000010010000\n' >> "$V/data/config.ini"
bad=0
for n in 1 2; do
  mkdir -p "$V/$n"
  SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy SNESRECOMP_DUMP_DIR="$V/$n" PAD_TEST=$n nice -n 15 \
    "$B/CybernatorSNESRecomp" --no-launcher --unpaced --data-dir "$V/data" --config "$V/data/config.ini" \
    --rom "$HOME/roms/Cybernator (USA).sfc" --input-script "$HOME/cyb-boot/in.txt" --exit-at-frame 9000 \
    > "$V/$n/log.txt" 2>&1 || { echo "run $n ended with an error"; tail -5 "$V/$n/log.txt"; bad=1; }
  grep "pad test\|Found controller" "$V/$n/log.txt" || true
  grep -q "\[pad test\] PASSED" "$V/$n/log.txt" || bad=1
done
grep -q "Saving slot" "$V/2/log.txt" && echo "a state was saved from the menu" || { echo "FAIL: no state was saved from the menu"; bad=1; }
grep -q "Loading slot" "$V/2/log.txt" && ! grep -q "Loading slot.*\(refused\|no state\)" "$V/2/log.txt" && echo "and loaded" || { echo "FAIL: the state was not loaded"; bad=1; }
grep -n "^Controls\|^SourceP1\|^GuidP1\|^EnableGamepad1" "$V/data/config.ini" || true
[ "$bad" = 0 ] && echo "PASS" || { echo "FAIL"; exit 1; }
