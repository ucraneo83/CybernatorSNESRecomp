#!/usr/bin/env bash
# First build + windowless boot capture for CybernatorSNESRecomp (LOCAL / WSL).
# HEAVY on a small machine. scripts/framework.sh links a patched
# copy of snesrecomp (eab7bcb4) and the shared recomp-ui into the project.
#
# Why symlinks and not just -D flags (learned from the first cloud build):
#   * CMakeLists FORCEs RECOMP_UI_ROOT to <project>/recomp-ui, so -DRECOMP_UI_ROOT
#     is ignored — recomp-ui must physically live inside the project.
#   * snesrecomp needs its nested submodule external/shared-cores populated.
set -euo pipefail
ROOT="$HOME/CybernatorSNESRecomp"
ROM="$HOME/roms/Cybernator (USA).sfc"
BOOT="$HOME/cyb-boot"
JOBS="${JOBS:-2}"
FRAMES="${FRAMES:-1200}"
cd "$ROOT"

echo "== [0] framework links + nested cores =="
bash scripts/framework.sh

echo "== [1] regen (ROM -> src/gen) =="
bash tools/regen.sh --rom "$ROM"

echo "== [2] cmake configure =="
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DSDL_X11_XTEST=OFF

echo "== [3] build (-j$JOBS, nice) =="
nice -n 15 cmake --build build -j"$JOBS"

BIN="$ROOT/build/CybernatorSNESRecomp"
ls -la "$BIN" || { echo "NO BINARY PRODUCED"; exit 2; }

echo "== [4] windowless boot capture (exit-at-frame $FRAMES) =="
rm -rf "$BOOT/out" "$BOOT/data"; mkdir -p "$BOOT/out" "$BOOT/data"
set +e
SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy nice -n 15 "$BIN" \
  --no-launcher --unpaced \
  --data-dir "$BOOT/data" --config "$BOOT/test.ini" \
  --rom "$ROM" --input-script "$BOOT/in.txt" \
  --capture-out "$BOOT/out" --capture-wav "$BOOT/out.wav" \
  --capture-size 512x448 --capture-every 60 --exit-at-frame "$FRAMES" 2>&1 | tee "$BOOT/boot.log"
rc=${PIPESTATUS[0]}
set -e
echo "== boot exit code: $rc ; frames: $(ls "$BOOT/out" 2>/dev/null | wc -l) =="
echo "== missing-code / dispatch flags in log: =="
grep -niE 'missing|unresolved|dispatch|abort|fatal|assert' "$BOOT/boot.log" | head -30 || echo "(none)"
