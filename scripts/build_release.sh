#!/usr/bin/env bash
# Build, check and pack the Steam Deck and Windows versions in WSL. Needs a ticket (~25 min).
#
#   bash scripts/build_release.sh [OUT_DIR]        default ~/cyb-release/out
#
# Interpreter only: the programs hold no code made from the ROM. Built from a
# clean clone of the last commit in ~/cyb-release/src. Method: Quintet Enhanced
# Recomp and U.N. Squadron Recomp.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
W="$HOME/cyb-release"; S="$W/src"; OUT="${1:-$W/out}"
SDL="$HOME/uns-roms/sdl3-src"
TC="$HOME/quintet/tools/win/toolchain.cmake"
JOBS="${JOBS:-2}"
E=CybernatorSNESRecomp

[ -z "$(git -C "$ROOT" status --porcelain)" ] || { echo "commit first: the release is built from the last commit" >&2; exit 1; }
bash "$ROOT/scripts/framework.sh"
mkdir -p "$W"; rm -rf "$S"
git clone -q "$ROOT" "$S"
ln -s "$(readlink -f "$ROOT/snesrecomp")" "$S/snesrecomp"
ln -s "$(readlink -f "$ROOT/recomp-ui")" "$S/recomp-ui"
[ ! -e "$S/src/gen" ] || { echo "the clean clone has generated code" >&2; exit 1; }
cd "$S"

COMMON=(-S . -G Ninja -DCMAKE_BUILD_TYPE=Release -DSNESRECOMP_INTERPRETER_ONLY=ON "-DFETCHCONTENT_SOURCE_DIR_SDL3=$SDL")
MAP="-ffile-prefix-map=$HOME=."
echo "== Steam Deck =="
cmake "${COMMON[@]}" -B build-deck -DSDL_X11_XTEST=OFF \
  -DLIBC_HAS_STRLCPY= -DLIBC_HAS_STRLCAT= -DLIBC_HAS_WCSLCPY= -DLIBC_HAS_WCSLCAT= \
  "-DCMAKE_C_FLAGS=-include $S/patches/glibc_compat.h $MAP" \
  "-DCMAKE_CXX_FLAGS=-include $S/patches/glibc_compat.h $MAP" \
  -DCMAKE_EXE_LINKER_FLAGS=-static-libgcc > "$W/cfg-deck.log" 2>&1 || { tail -20 "$W/cfg-deck.log"; exit 1; }
grep "INTERPRETER ONLY" "$W/cfg-deck.log"
nice -n 15 ninja -C build-deck -j"$JOBS" "$E" > "$W/bld-deck.log" 2>&1 || { grep -E "error|FAILED" "$W/bld-deck.log" | head -20; exit 1; }
echo "== Windows =="
cmake "${COMMON[@]}" -B build-win "-DCMAKE_TOOLCHAIN_FILE=$TC" "-DCMAKE_C_FLAGS=$MAP" "-DCMAKE_CXX_FLAGS=$MAP" \
  -DCMAKE_EXE_LINKER_FLAGS=-static > "$W/cfg-win.log" 2>&1 || { tail -20 "$W/cfg-win.log"; exit 1; }
grep "INTERPRETER ONLY" "$W/cfg-win.log"
nice -n 15 ninja -C build-win -j"$JOBS" "$E" > "$W/bld-win.log" 2>&1 || { grep -E "error|FAILED" "$W/bld-win.log" | head -20; exit 1; }

echo "== pack =="
python3 -I tools/pack.py "$S" "$SDL" "$OUT"
echo "== try both packages =="
bash scripts/try_release.sh "$OUT"
# then, with ~/cyb-god of verify_godmode.sh in place: bash scripts/try_options.sh "$OUT"
