#!/usr/bin/env bash
# The game started from a zipped ROM, without a window. Uses the program of the last build. Needs a ticket (~5 min).
# Then the start window, drawn off the screen (slow without a graphics card): the ROM, a zip and a wrong zip are chosen
# there, and the game is started from the zip. LOOK at start_rom.png, start_zip.png and start_wrong.png: the cartridge, the
# colours, "ROM verified" for the first two and a reason for the third.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
ROM="$HOME/roms/Cybernator (USA).sfc"; V="$HOME/cyb-zip"; BIN="${BIN:-$ROOT/build/CybernatorSNESRecomp}"
python3 -I tests/rom_zip_test.py | tail -1
rm -rf "$V"; mkdir -p "$V/zips"; trap 'rm -rf "$V/zips" "$V/beside"' EXIT      # the ROM's copies go again
python3 - "$ROM" "$V/zips" <<'P'
import sys, zipfile
rom, out = open(sys.argv[1], "rb").read(), sys.argv[2]
def pack(name, *files):
    with zipfile.ZipFile(out + "/" + name, "w", zipfile.ZIP_DEFLATED) as z:
        for n, d in files: z.writestr(n, d)
pack("plain.zip", ("Cybernator (USA).sfc", rom))
pack("many.zip", ("readme.txt", b"hello"), ("other.sfc", bytes(0x8000)), ("folder/0001.bin", bytes(512) + rom))
pack("wrong.zip", ("other.sfc", bytes(range(256)) * 128))
P
bad=0
play () {   # label, program, more options...
  local l="$1" b="$2"; shift 2; mkdir -p "$V/$l/data" "$V/$l/out"; cp "$HOME/cyb-boot/test.ini" "$V/$l/data/config.ini"
  SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy nice -n 15 timeout 120 "$b" --no-launcher --unpaced --data-dir "$V/$l/data" \
    --config "$V/$l/data/config.ini" "$@" --input-script "$HOME/cyb-boot/in.txt" --capture-out "$V/$l/out" \
    --capture-size 256x224 --capture-from 1500 --capture-every 50 --exit-at-frame 1700 > "$V/$l/log.txt" 2>&1
}
play bare "$BIN" --rom "$ROM" || { echo "FAIL: the bare ROM"; tail -5 "$V/bare/log.txt"; exit 1; }
n=$(ls "$V/bare/out"/*.png | wc -l); [ "$n" -gt 2 ] || { echo "FAIL: no pictures"; exit 1; }
same () { diff -rq "$V/bare/out" "$V/$1/out" > /dev/null && echo "ok   $2: $n pictures as with the bare ROM" || { echo "FAIL $2"; tail -3 "$V/$1/log.txt"; bad=1; }; }
for z in plain many; do play $z "$BIN" --rom "$V/zips/$z.zip" || true; same $z "$z.zip"; done
if play wrong "$BIN" --rom "$V/zips/wrong.zip"; then echo "FAIL: a wrong ROM in a zip was taken"; bad=1
else echo "ok   a wrong ROM in a zip is refused: $(grep -iE "rom|crc|sha" "$V/wrong/log.txt" | tail -1 | cut -c1-160)"; fi
# a zip of the ROM's name in the player's folder, no ROM named
mkdir -p "$V/beside/data"; cp "$V/zips/plain.zip" "$V/beside/data/Cybernator (USA).zip"
play beside "$BIN" || true; same beside "the zip beside the program"
echo "== start window =="
mkdir -p "$V/start/data" "$V/hint"; cp "$HOME/cyb-boot/test.ini" "$V/start/data/config.ini"
SDL_VIDEO_DRIVER=offscreen SDL_VIDEODRIVER=offscreen SDL_AUDIO_DRIVER=dummy \
LNG_SCRIPT="wait:15;rom:$ROM;wait:8;shot:$V/start_rom.png;rom:$V/zips/wrong.zip;wait:8;shot:$V/start_wrong.png;rom:$V/zips/many.zip;wait:8;shot:$V/start_zip.png;play" \
SNESRECOMP_RUN_FRAMES=1700 SNESRECOMP_SCREENSHOT="$V/start_game.ppm" SNESRECOMP_SCREENSHOT_FRAME=1690 \
SNESRECOMP_SCREENSHOT_DIR="$V/hint" SNESRECOMP_SCREENSHOT_FROM=150 SNESRECOMP_SCREENSHOT_TO=150 \
  nice -n 15 timeout 400 "$BIN" --unpaced --data-dir "$V/start/data" --config "$V/start/data/config.ini" \
    > "$V/start/log.txt" 2>&1 || true
grep -q "many.zip" "$V/start/log.txt" && grep -qi "first frame presented" "$V/start/log.txt" && [ -s "$V/start_game.ppm" ] \
  && echo "ok   the game runs after a zip was chosen in the start window: look at start_game.ppm" \
  || { echo "FAIL started from a zip in the start window"; tail -5 "$V/start/log.txt"; bad=1; }
ls "$V"/start_*.png "$V"/hint/*.ppm      # hint: "Menu: hold Select + Start ..." must stand there
exit $bad
