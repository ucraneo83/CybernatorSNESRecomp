#!/usr/bin/env bash
# The settings menu and God mode in the finished packages. Needs a ticket (~5 min).
# The pictures must equal those of scripts/verify_godmode.sh (~/cyb-god/on/out).
set -euo pipefail
OUT="${1:-$HOME/cyb-release/out}"; REF="$HOME/cyb-god/on/out"
ROM="$HOME/roms/Cybernator (USA).sfc"; E=CybernatorSNESRecomp
D="$HOME/cyb-release/opt"; rm -rf "$D"; mkdir -p "$D/data" "$D/menu" "$D/shots"
WIN="$(wslpath "$(cmd.exe /c 'echo %TEMP%' 2>/dev/null | tr -d '\r')")/cyb-opt"
rm -rf "$WIN"; mkdir -p "$WIN/data" "$WIN/menu" "$WIN/shots"
trap 'rm -f "$WIN/game.sfc"' EXIT
for x in "$D" "$WIN"; do cp "$HOME/cyb-boot/test.ini" "$x/data/config.ini"; cp "$HOME/cyb-boot/in.txt" "$x/"; done
tar -C "$D" -xzf "$OUT/Cybernator-SteamDeck.tar.gz"
(cd "$WIN" && unzip -q "$OUT/Cybernator-Windows.zip"); cp "$ROM" "$WIN/game.sfc"
w () { wslpath -w "$1"; }
export SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy
MENU=(--capture-from 4590 --capture-every 10 --exit-at-frame 4700)
PLAY=(--capture-from 10800 --capture-every 600 --exit-at-frame 12600)
deck () { "$D/Cybernator-SteamDeck/$E" --no-launcher --unpaced --capture-size 256x224 --data-dir "$D/data" \
  --config "$D/data/config.ini" --rom "$ROM" --input-script "$D/in.txt" "$@" > "$D/log.txt" 2>&1; }
windows () { (cd "$WIN" && "./Cybernator-Windows/$E.exe" --no-launcher --unpaced --capture-size 256x224 \
  --data-dir "$(w "$WIN/data")" --config "$(w "$WIN/data/config.ini")" --rom "$(w "$WIN/game.sfc")" \
  --input-script "$(w "$WIN/in.txt")" "$@" > "$WIN/log.txt" 2>&1); }
export QM_OPEN=4600 QM_SCRIPT=".sDDA.sBDDDA.sA.sB."
SNESRECOMP_DUMP_DIR="$D/menu" deck "${MENU[@]}" --capture-out "$D/menu"
WSLENV="SDL_VIDEO_DRIVER:SDL_AUDIO_DRIVER:QM_OPEN:QM_SCRIPT:SNESRECOMP_DUMP_DIR" SNESRECOMP_DUMP_DIR="$(w "$WIN/menu")" \
  windows "${MENU[@]}" --capture-out "$(w "$WIN/menu")"
unset QM_OPEN QM_SCRIPT
ok=0
for p in "Steam Deck:$D" "Windows:$WIN"; do
  x="${p#*:}"; n=0
  for f in "$HOME"/cyb-god/menu/menu_*.ppm; do cmp -s "$f" "$x/menu/$(basename "$f")" || n=$((n+1)); done
  echo "${p%%:*} menu: $(ls "$x"/menu/menu_*.ppm | wc -l) pictures, $n different; $(tr -d '\r' < "$x/data/menu.ini" | grep godmode)"
  [ "$n" = 0 ] || ok=1
  grep -q "godmode=1" "$x/data/menu.ini" || ok=1
done
deck "${PLAY[@]}" --capture-out "$D/shots"
WSLENV="SDL_VIDEO_DRIVER:SDL_AUDIO_DRIVER" windows "${PLAY[@]}" --capture-out "$(w "$WIN/shots")"
for p in "Steam Deck:$D" "Windows:$WIN"; do
  x="${p#*:}"; n=0; t=0
  for f in "$REF"/frame_*.png; do t=$((t+1)); cmp -s "$f" "$x/shots/$(basename "$f")" || n=$((n+1)); done
  echo "${p%%:*} God mode on: $t pictures to frame 12600, $n different; log: $(grep -m1 'god mode' "$x/log.txt" | tr -d '\r')"
  [ "$n" = 0 ] || ok=1
  grep "frame service" "$x/log.txt" | grep -oE "fps=[0-9.]+" || true
done
[ "$ok" = 0 ] && { rm -rf "$WIN"; echo PASS; } || { echo "FAIL ($D, $WIN)"; exit 1; }
