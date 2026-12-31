#!/usr/bin/env bash
# Build, then check the settings menu and God mode without a window. Needs a ticket (~12 min).
#
#   menu  opened by QM_OPEN and worked by QM_SCRIPT; God mode is switched on there
#         and must be in menu.ini afterwards
#   off   Stage 1 standing still: the mech must be destroyed (Game Over picture)
#   on    the same with the menu.ini the menu wrote: it must still stand there
#   same  with everything off, frames 4380-4800 equal those of the build before the
#         menu (~/cyb-verify/off/out), if they are there
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
ROM="$HOME/roms/Cybernator (USA).sfc"
V="$HOME/cyb-god"; OLD="$HOME/cyb-verify/off/out"
END=12600

echo "== build =="
bash scripts/framework.sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DSDL_X11_XTEST=OFF > /dev/null
nice -n 15 cmake --build build -j"${JOBS:-2}" 2>&1 | grep -E "error|warning: .*(god_mode|quintet|reduced|main\.c)|Built target Cyb" || true
BIN="$ROOT/build/CybernatorSNESRecomp"
[ "$BIN" -nt src/god_mode.c ] || { echo "FAIL: the build did not finish"; exit 1; }

rm -rf "$V"
play () {   # label, first frame, every, last frame
  mkdir -p "$V/$1/data" "$V/$1/out"
  SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy SNESRECOMP_DUMP_DIR="$V/$1" nice -n 15 "$BIN" \
    --no-launcher --unpaced --data-dir "$V/$1/data" --config "$V/$1/data/config.ini" \
    --rom "$ROM" --input-script "$HOME/cyb-boot/in.txt" --capture-out "$V/$1/out" \
    --capture-size 256x224 --capture-from "$2" --capture-every "$3" --exit-at-frame "$4" > "$V/$1/log.txt" 2>&1 \
    || { echo "FAIL: $1 ended with an error"; tail -5 "$V/$1/log.txt"; exit 1; }
}
for l in menu off on; do mkdir -p "$V/$l/data"; cp "$HOME/cyb-boot/test.ini" "$V/$l/data/config.ini"; done

echo "== menu =="
QM_OPEN=4600 QM_SCRIPT=".sDDA.sBDDDA.sA.sB." play menu 4590 10 4700
grep "god mode" "$V/menu/log.txt" || echo "(no god mode line)"
find "$V/menu" -name menu.ini -exec cat {} +
ls "$V/menu"

echo "== off =="
play off 4380 1 4800
n=0; bad=0
if [ -d "$OLD" ]; then
  for f in "$OLD"/frame_*.png; do n=$((n+1)); cmp -s "$f" "$V/off/out/$(basename "$f")" || bad=$((bad+1)); done
  echo "against the build before the menu: $n frames, $bad different"
fi
rm -rf "$V/off/out"
play off 10800 600 "$END"
echo "== on =="
find "$V/menu" -name menu.ini -exec cp {} "$V/on/data/menu.ini" \;
play on 10800 600 "$END"
grep "god mode" "$V/on/log.txt" || echo "FAIL: God mode was not on"
echo "off: $(grep -c "god mode" "$V/off/log.txt" || true) god mode lines"
grep -ohE '"native_percent":[0-9.]+' "$V/on/log.txt" | head -1
echo DONE
