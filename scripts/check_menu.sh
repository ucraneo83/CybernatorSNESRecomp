#!/usr/bin/env bash
# The settings menu without a game: one push moves one line, held directions, saving on a full disk (tests/menu_unit.c).
# A few seconds, no window, no ticket. Uses the libraries of a finished build. MENU=<file>: another quintet_menu.c.
# MENU_PICTURES=<folder>: a picture of every page (the pages a game fills have two sample lines).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
B=""; for b in build-padtest build; do [ -n "$B" ] || { [ -f "$b/_deps/sdl3-build/libSDL3.a" ] && B="$ROOT/$b"; } || true; done
[ -n "$B" ] || { echo "build the game first: no libSDL3.a" >&2; exit 2; }
INC="$ROOT/build/_deps/sdl3-src/include"; [ -d "$INC" ] || INC="$HOME/uns-roms/sdl3-src/include"
R="$ROOT/snesrecomp/runner/src"; W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
O=(-O1 -w -DSNESRECOMP_SDL3=1 -DSDL_MAIN_HANDLED -DSNESRECOMP_INTERPRETER_ONLY=1 "-DQUINTET_MENU=\"$(realpath "${MENU:-src/quintet_menu.c}")\"" -I src -I "$R" -I "$R/desktop"
   -I "$R/snes" -I "$INC" -I snesrecomp/third_party $(find -L snesrecomp/external/shared-cores -maxdepth 2 -name include -printf '-I %p '))
gcc "${O[@]}" -c tests/menu_unit.c -o "$W/t.o"
for f in desktop/config.c util.c keybinds.c snes_overlay_draw.c; do gcc "${O[@]}" -c "$R/$f" -o "$W/$(basename "$f" .c).o"; done
gcc "${O[@]}" -c snesrecomp/external/shared-cores/recomp-persistence-core/src/atomic_file.c -o "$W/atomic.o"   # the real one
L=("$W"/*.o $(find "$B" -maxdepth 1 -name 'lib*cores*.a') "$B/_deps/sdl3-build/libSDL3.a" -lm -ldl -lpthread -lstdc++)
# Everything else of the host does nothing.
g++ "${L[@]}" -o "$W/x" 2>&1 | grep -oE "undefined reference to \`[A-Za-z_0-9]+" | sed 's/.*`//' | sort -u | awk '{print "long " $1 "(void){return 0;}"}' > "$W/s.c" || true
gcc -w -c "$W/s.c" -o "$W/s.o"; g++ "$W/s.o" "${L[@]}" -o "$W/x"
cd "$W"; ./x 2> /dev/null
