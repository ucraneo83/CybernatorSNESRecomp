#!/usr/bin/env bash
# Widescreen, without a window. QUICK=1: only same, off and wide (~5 min). Needs a ticket (~25 min with the build).
#
#   same  option off: frames 4380-4800 equal those of the build before (~/cyb-verify/off/out), if they are there
#   off   Stage 1 with God mode, walking right, 256 dots wide
#   wide  the same buttons, 342 dots wide: every picture must hold the narrow one (tests/ws_compare.py), and the
#         guard's numbers are printed. LOOK at the sheets, above all the edges: colours, sprites, background.
#   roll  every picture while the view moves, in all four widths (16:10 and 16:9, television and square pixels): the
#         sides must scroll as evenly as the middle (tests/ws_scroll.py)
#   mix   original and wide shape, each with television and with square pixels, reduced flashing at maximum and no
#         sprite limit: LOOK at the sheet mix.png
#   menu  the shape chosen in the settings menu: the picture is wide, and the choice is in menu.ini
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
ROM="$HOME/roms/Cybernator (USA).sfc"
V="$HOME/cyb-wide"; OLD="$HOME/cyb-verify/off/out"; END="${END:-8400}"

echo "== build =="
bash scripts/framework.sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DSDL_X11_XTEST=OFF > /dev/null
nice -n 15 cmake --build build -j"${JOBS:-2}" 2>&1 | grep -E "error|warning: .*src/|Built target Cyb" || true
BIN="$ROOT/build/CybernatorSNESRecomp"
[ "$BIN" -nt src/widescreen_view.c ] || { echo "FAIL: the build did not finish"; exit 1; }

rm -rf "$V"; wrong=0
play () {   # label, size, first frame, every, last frame
  mkdir -p "$V/$1/data" "$V/$1/out"
  SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy CYB_WS_STATS=1 nice -n 15 "$BIN" \
    --no-launcher --unpaced --data-dir "$V/$1/data" --config "$V/$1/data/config.ini" \
    --rom "$ROM" --input-script "$V/in.txt" --capture-out "$V/$1/out" \
    --capture-size "$2" --capture-from "$3" --capture-every "$4" --exit-at-frame "$5" > "$V/$1/log.txt" 2>&1 \
    || { echo "FAIL: $1 ended with an error"; tail -5 "$V/$1/log.txt"; exit 1; }
}
for l in same off wide menu; do mkdir -p "$V/$l/data"; cp "$HOME/cyb-boot/test.ini" "$V/$l/data/config.ini"; done
cp "$HOME/cyb-boot/in.txt" "$V/in.txt"

echo "== same =="
play same 256x224 4380 1 4800
n=0; bad=0
for f in "$OLD"/frame_*.png; do [ -e "$f" ] || continue; n=$((n+1)); cmp -s "$f" "$V/same/out/$(basename "$f")" || bad=$((bad+1)); done
echo "option off against the build before: $n frames, $bad different"
[ "$n" -gt 0 ] && [ "$bad" = 0 ] || { echo "FAIL: the original picture has changed"; wrong=1; }
rm -rf "$V/same/out"

echo "== off, wide =="
# One dot of the picture is one dot of the capture.
for l in off wide; do printf 'DisplayAspect = 8:7\n' >> "$V/$l/data/config.ini"; echo "godmode=1" > "$V/$l/data/menu.ini"; done
python3 - "$V/in.txt" "$END" <<'P'
import sys
with open(sys.argv[1], "a") as f:
    at = 4500
    while at < int(sys.argv[2]):          # walk and fire, jump, stand and fire upwards, step back
        for n, b in ((150, "RIGHT+Y"), (30, "RIGHT+B"), (40, "RIGHT"), (40, "UP+RIGHT+Y"), (90, "RIGHT+Y"), (30, "LEFT+Y"), (6, "A")):
            f.write("%d %s\n" % (at, b))
            at += n
P
play off 256x224 4300 10 "$END"
SNESRECOMP_WS_EXTRA=43 play wide 342x224 4300 10 "$END"
grep -h "widescreen\]" "$V/wide/log.txt" || { wrong=1; echo "FAIL: no numbers from the guard"; }
grep -h "god mode" "$V/wide/log.txt" || { wrong=1; echo "FAIL: God mode was not on"; }
python3 -I tests/ws_compare.py "$V/off/out" "$V/wide/out" "$V/sheet" || { echo "FAIL: the wide picture"; wrong=1; }

[ "${QUICK:-0}" = 0 ] || { echo "QUICK: the rest was left out"; exit "$wrong"; }

echo "== roll =="
for x in 26 43 51 71; do
  l="roll_$x"; mkdir -p "$V/$l/data"; cp "$V/wide/data/config.ini" "$V/wide/data/menu.ini" "$V/$l/data/"
  CYB_WS_LOG="$V/$l/view.txt" SNESRECOMP_WS_EXTRA=$x play "$l" $((256 + 2 * x))x224 4900 1 5600
  echo "$((256 + 2 * x)) dots wide:"
  python3 -I tests/ws_scroll.py "$V/$l/out" "$V/$l/view.txt" "$V/$l.png" || wrong=1
done

echo "== mix =="
cat > "$V/flashing.toml" <<'T'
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
T
for p in 4:3 8:7; do for w in 0 1; do
  l="mix_${p/:/x}_$w"; mkdir -p "$V/$l/data/mods/preloaded"
  { cat "$HOME/cyb-boot/test.ini"; echo "DisplayAspect = $p"; echo "NoSpriteLimits = 1"; } > "$V/$l/data/config.ini"
  printf 'godmode=1\nwidescreen=%s\n' "$w" > "$V/$l/data/menu.ini"
  cp "$V/flashing.toml" "$V/$l/data/mods/preloaded/state.toml"
  play "$l" 640x360 4600 300 6400
  grep -hq "reduced flashing\] active" "$V/$l/log.txt" || { wrong=1; echo "FAIL: $l without reduced flashing"; }
done; done
python3 - "$V" <<'P'
import glob, os, sys
from PIL import Image, ImageDraw
v = sys.argv[1]
runs = sorted(glob.glob(v + "/mix_*"))
names = sorted(os.listdir(runs[0] + "/out"))[:7]
sheet = Image.new("RGB", (4 * 324, len(names) * 194))
d = ImageDraw.Draw(sheet)
for x, r in enumerate(runs):
    for y, n in enumerate(names):
        im = Image.open(os.path.join(r, "out", n)).convert("RGB")
        if y == 3:
            print(os.path.basename(r), "picture", im.size, "in use", im.getbbox())
        sheet.paste(im.resize((320, 180)), (x * 324, y * 194 + 12))
        d.text((x * 324, y * 194), os.path.basename(r) + " " + n[6:-4], fill=(255, 255, 0))
sheet.save(v + "/mix.png")
P

echo "== menu =="
QM_OPEN=4600 QM_SCRIPT="${MENU:-.sDA.sR.sB.}" play menu 640x360 4590 10 4720
grep -h widescreen "$(find "$V/menu" -name menu.ini | head -1)" || { wrong=1; echo "FAIL: not in menu.ini"; }
[ "$wrong" = 0 ] && echo "ALL RIGHT (now look at the sheets)" || echo "SOMETHING FAILED"
exit "$wrong"
