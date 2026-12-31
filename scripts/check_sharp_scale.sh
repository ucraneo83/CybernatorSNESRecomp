#!/usr/bin/env bash
# Are the picture's pixels equally large at the sizes of a 1280 x 800 screen? A few seconds, no game, no window, no ticket.
# Uses the SDL3 that a build of the game made (build-padtest or build). RENDERER=opengles2 or opengl; software cannot tell.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
L=""; for b in build-padtest build; do [ -n "$L" ] || { [ -f "$b/_deps/sdl3-build/libSDL3.a" ] && L="$b/_deps/sdl3-build/libSDL3.a"; } || true; done
[ -n "$L" ] || { echo "build the game first: no libSDL3.a" >&2; exit 2; }
INC="$ROOT/build/_deps/sdl3-src/include"; [ -d "$INC" ] || INC="$HOME/uns-roms/sdl3-src/include"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
gcc -O1 -Wall -DSNESRECOMP_SDL3=1 -I "$INC" -I snesrecomp/runner/src tests/sharp_check.c "$L" -lm -ldl -lpthread -o "$T/check"
SDL_VIDEO_DRIVER="${DRIVER:-offscreen}" RENDERER="${RENDERER:-opengles2}" timeout 100 nice -n 15 "$T/check"
