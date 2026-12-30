#!/usr/bin/env bash
# Verify the reduced-flashing toggle on Cybernator (LOCAL / WSL, HEAVY -- needs a ticket).
#
# Builds (incremental -- picks up reduced_flashing.c), then captures the Stage-1
# explosion window with the toggle OFF and ON(maximum) and measures flashing with
# flash_count.py (from Vagrant Story). Enabling the feature headlessly is done
# exactly as U.N. Squadron does it: a mod state.toml in the data-dir.
set -euo pipefail
ROOT="$HOME/CybernatorSNESRecomp"
ROM="$HOME/roms/Cybernator (USA).sfc"
V="$HOME/cyb-verify"
FROM="${FROM:-4380}"; TO="${TO:-4800}"
JOBS="${JOBS:-2}"
cd "$ROOT"

echo "== [0] framework links =="
bash scripts/framework.sh
if [ ! -d "$ROOT/src/gen" ] || [ -z "$(ls -A "$ROOT/src/gen" 2>/dev/null)" ]; then
  echo "== regen (ROM -> src/gen) =="; bash tools/regen.sh --rom "$ROM"
fi

echo "== [1] configure + build (new sources) =="
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DSDL_X11_XTEST=OFF
nice -n 15 cmake --build build -j"$JOBS"
BIN="$ROOT/build/CybernatorSNESRecomp"; ls -la "$BIN" || { echo "NO BINARY"; exit 2; }

rm -rf "$V"; mkdir -p "$V"
cat > "$V/state_off.toml" <<'OFF'
format_version = 1

[[package]]
id = "cybernator.accessibility"
version = "1.0.0"

[[feature]]
package_id = "cybernator.accessibility"
id = "reduced-flashing"
enabled = false
OFF
cat > "$V/state_on.toml" <<'ON'
format_version = 1

[[package]]
id = "cybernator.accessibility"
version = "1.0.0"

[[feature]]
package_id = "cybernator.accessibility"
id = "reduced-flashing"
enabled = true

[feature.values]
strength = "maximum"
ON

run_capture () {   # $1=label  $2=statefile  [$3=extra args]
  local label="$1"; shift
  local state="$1"; shift
  local d="$V/$label"
  rm -rf "$d"; mkdir -p "$d/data/mods/preloaded" "$d/out"
  cp "$state" "$d/data/mods/preloaded/state.toml"
  SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy nice -n 15 "$BIN" \
    --no-launcher --unpaced \
    --data-dir "$d/data" --config "$HOME/cyb-boot/test.ini" \
    --rom "$ROM" --input-script "$HOME/cyb-boot/in.txt" \
    --capture-out "$d/out" --capture-size 256x224 \
    --capture-from "$FROM" --capture-every 1 --exit-at-frame "$TO" "$@" 2>&1 | tee "$d/log.txt"
  echo "[$label] reduced-flashing log line:"; grep -i "reduced flashing" "$d/log.txt" || echo "   (no activation line)"
  python3 - "$d/out" <<'PY'
import sys, glob, os
from PIL import Image
n = 0
for f in sorted(glob.glob(os.path.join(sys.argv[1], "frame_*.png"))):
    Image.open(f).convert("RGB").save(f[:-4] + ".ppm"); n += 1
print(f"   converted {n} frames to PPM")
PY
}

echo "== [2] OFF capture (explosion window $FROM-$TO, every frame) =="
run_capture off "$V/state_off.toml"
echo "== [3] ON(maximum) capture =="
run_capture on "$V/state_on.toml"

echo "== [4] flashing: OFF vs ON =="
python3 "${FLASH_COUNT:-$HOME/flash_count.py}" "$V/off/out" "$V/on/out" least=0.15 || true

echo "== DONE. OFF=$V/off/out  ON=$V/on/out =="
