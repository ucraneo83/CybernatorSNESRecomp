#!/usr/bin/env bash
# Pictures of every page of the settings menu, from the finished packages, at the size of a Steam Deck. Needs a ticket (~4 min).
#   bash scripts/ui_pictures.sh NEW_FOLDER [OUT_DIR]          OUT_DIR: where the packages are, default ~/cyb-release/out
# deck_*.png from the Steam Deck program (run on Ubuntu), win_*.png from the Windows program (run on the Windows that hosts
# WSL), both without a window; deck_start.png off the screen; layout_*.png: the app's
# buttons as its own layout places them (the app itself: scripts/test_android.sh). ONLY=win or ONLY=deck: one of the two.
# The start window of Windows and the line at the start come from check_windows.ps1.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
N="$1"; OUT="${2:-$HOME/cyb-release/out}"; E=CybernatorSNESRecomp; ROM="$HOME/roms/Cybernator (USA).sfc"
[ ! -e "$N" ] || { echo "$N exists" >&2; exit 1; }
mkdir -p "$N"; T="$(mktemp -d)"
WIN="$(wslpath "$(cmd.exe /c 'echo %TEMP%' 2>/dev/null | tr -d '\r')")/cyb-ui"; rm -rf "$WIN"; mkdir -p "$WIN"
trap 'rm -rf "$T" "$WIN"' EXIT
tar -C "$T" -xzf "$OUT/Cybernator-SteamDeck.tar.gz"; (cd "$WIN" && unzip -q "$OUT/Cybernator-Windows.zip"); cp "$ROM" "$WIN/game.sfc"
export SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy QM_OPEN QM_SCRIPT WSLENV="SDL_VIDEO_DRIVER:SDL_AUDIO_DRIVER:QM_OPEN:QM_SCRIPT"
run () {   # deck or win, folder, seconds at most, options...
  local p="$1" d="$2" t="$3"; shift 3; mkdir -p "$d/data" "$d/out"; [ -e "$d/data/config.ini" ] || cp "$HOME/cyb-boot/test.ini" "$d/data/config.ini"
  if [ "$p" = deck ]; then
    timeout "$t" nice -n 15 "$T/Cybernator-SteamDeck/$E" --no-launcher --unpaced --data-dir "$d/data" --config "$d/data/config.ini" \
      --rom "$ROM" --capture-out "$d/out" "$@" < /dev/null > "$d/log.txt" 2>&1 || true
  else
    timeout "$t" "$WIN/Cybernator-Windows/$E.exe" --no-launcher --unpaced --data-dir "$(wslpath -w "$d/data")" \
      --config "$(wslpath -w "$d/data/config.ini")" --rom "$(wslpath -w "$WIN/game.sfc")" --capture-out "$(wslpath -w "$d/out")" "$@" < /dev/null > "$d/log.txt" 2>&1 || true
  fi
}
path () { if [ "$1" = deck ]; then echo "$2"; else wslpath -w "$2"; fi; }
for p in ${ONLY:-deck win}; do
  B="$T"; [ "$p" = deck ] || B="$WIN"
  # Into Stage 1 once, a state there; every page then starts from it.
  cp "$HOME/cyb-boot/in.txt" "$B/in.txt"; printf 'wait 4700\nsavestate 1\n' > "$B/save.txt"
  QM_OPEN=-1 QM_SCRIPT="" run $p "$B/first" 200 --input-script "$(path $p "$B/in.txt")" --script "$(path $p "$B/save.txt")" --capture-from 4800 --exit-at-frame 4720
  state="$(find "$B/first/data" -type f \( -name '*.sav' -o -name '*.state' \) | head -1)"
  [ -n "$state" ] || { echo "FAIL: $p: no state was saved"; find "$B/first" | head; exit 1; }
  while read -r name keys; do
    d="$B/$name"; QM_OPEN=20 QM_SCRIPT="$keys" run $p "$d" 25 --load-state "$(path $p "$state")" --capture-size 1280x800 --capture-from 15 --exit-at-frame 24
    f="$d/out/frame_000021.png"          # the menu stands over the 20th picture; its last look is kept as the 21st
    if [ -s "$f" ] && grep -q "game menu OPEN" "$d/log.txt"; then cp "$f" "$N/${p}_$name.png"; else echo "FAIL: ${p}_$name"; tail -2 "$d/log.txt"; fi
  done <<'L'
settings ........
picture A.......
widescreen DA.......
accessibility DDA.......
controls DDDDA.......
controller DDDDA.DA.......
gameoptions DDDDDA.......
savestates DDDDDDA.A.....
L
done
LNG_FORCE_USABLE_BOUNDS=1280x800 SDL_VIDEO_DRIVER=offscreen SDL_VIDEODRIVER=offscreen LNG_SCRIPT="wait:15;rom:$ROM;wait:8;shot:$N/deck_start.png;quit" \
  timeout 200 nice -n 15 "$T/Cybernator-SteamDeck/$E" --data-dir "$T/s" > "$T/s.txt" 2>&1 || true
bash "$ROOT/scripts/check_pad_layout.sh" 1080x2340 "$N/layout_upright.png" 2340x1080 "$N/layout_sideways.png"
ls -la "$N"
