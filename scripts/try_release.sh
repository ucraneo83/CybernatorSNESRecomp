#!/usr/bin/env bash
# Unpack the finished packages and play both without a window. Needs a ticket (~4 min).
#
# The Steam Deck program runs in WSL, the Windows program on the Windows that
# hosts WSL. Both must give the pictures of the earlier local build
# (~/cyb-verify/off/out, frames 4380-4800, all options off).
set -euo pipefail
OUT="$1"; OLD="$HOME/cyb-verify/off/out"
ROM="$HOME/roms/Cybernator (USA).sfc"
E=CybernatorSNESRecomp
FLAGS=(--no-launcher --unpaced --capture-size 256x224 --capture-from 4380 --capture-every 1 --exit-at-frame 4800)
[ -d "$OLD" ] || { echo "no reference pictures in $OLD" >&2; exit 1; }
total=$(ls "$OLD"/frame_*.png | wc -l)

compare () {   # label, folder
  local bad=0 f
  for f in "$OLD"/frame_*.png; do cmp -s "$f" "$2/$(basename "$f")" || bad=$((bad+1)); done
  echo "$1: $total frames, $bad different"
  [ "$bad" = 0 ]
}
prepare () { mkdir -p "$1/data" "$1/shots"; cp "$HOME/cyb-boot/test.ini" "$1/data/config.ini"; cp "$HOME/cyb-boot/in.txt" "$1/"; }
ok=0

D="$HOME/cyb-release/try"; rm -rf "$D"; prepare "$D"
tar -C "$D" -xzf "$OUT/Cybernator-SteamDeck.tar.gz"
SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy nice -n 15 "$D/Cybernator-SteamDeck/$E" "${FLAGS[@]}" \
  --data-dir "$D/data" --config "$D/data/config.ini" --rom "$ROM" --input-script "$D/in.txt" \
  --capture-out "$D/shots" > "$D/log.txt" 2>&1 || { echo "Steam Deck program: exit $?"; tail -5 "$D/log.txt"; ok=1; }
compare "Steam Deck program (run on Ubuntu)" "$D/shots" || ok=1
grep -ohE '"(dispatch_misses|interp_step_cap_bails)":[0-9]+' "$D/log.txt" | sort -u || true

WIN="$(wslpath "$(cmd.exe /c 'echo %TEMP%' 2>/dev/null | tr -d '\r')")/cyb-try"
rm -rf "$WIN"; prepare "$WIN"
(cd "$WIN" && unzip -q "$OUT/Cybernator-Windows.zip"); cp "$ROM" "$WIN/game.sfc"
w () { wslpath -w "$1"; }
export SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy WSLENV="SDL_VIDEO_DRIVER:SDL_AUDIO_DRIVER"
(cd "$WIN" && timeout 400 "./Cybernator-Windows/$E.exe" "${FLAGS[@]}" --data-dir "$(w "$WIN/data")" \
  --config "$(w "$WIN/data/config.ini")" --rom "$(w "$WIN/game.sfc")" --input-script "$(w "$WIN/in.txt")" \
  --capture-out "$(w "$WIN/shots")" > "$WIN/log.txt" 2>&1) || { echo "Windows program: exit $?"; tail -5 "$WIN/log.txt"; ok=1; }
compare "Windows program (run on Windows 11)" "$WIN/shots" || ok=1
rm -f "$WIN/game.sfc"
[ "$ok" = 0 ] && { rm -rf "$WIN"; echo "both packages PASS"; } || { echo "FAIL (left for a look: $D, $WIN)"; exit 1; }
