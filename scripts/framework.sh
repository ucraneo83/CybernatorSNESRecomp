#!/usr/bin/env bash
# Prepare this project's own copies of snesrecomp and recomp-ui and link them into the project.
#
# They are cloned at the pinned commits into ~/cyb-engine (CYB_ENGINE changes that) and the patches go on the clones.
# The source is a local checkout, which is only read (SNESRECOMP_SOURCE, RECOMP_UI_SOURCE; by default U.N. Squadron
# Recomp's), or GitHub if there is none. Patches: snesrecomp-host (the settings menu's hooks, controllers), and the two
# safe-files ones (settings are written beside the old file and then take its place), and sharp-scale (pixels of equal
# size at any scale), no-hd-mode7 (a game may do without, then Auto need not be OpenGL) and
# state-panel (the save states can be worked with a controller);
# sdl3-android (the start window could not open on Android with SDL3);
# menu-tap (its lines can be tapped or clicked);
# menu-states (the save states are a page of our menu);
# start-window (the name on the cartridge; no change of size right after opening);
# on both: menu-accepts (which button says yes in our screens); on both: rom-zip (the ROM may be inside a zip). On recomp-ui:
# cartridge (the start window draws one), quit-button (it has one before the game, too) and
# windows-present (it is not black with old graphics drivers).
# Safe to run again; a changed patch is applied anew. Light: no ticket needed.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOME_ENGINE="${CYB_ENGINE:-$HOME/cyb-engine}"
mkdir -p "$HOME_ENGINE"

prepare () {   # name, source checkout, commit, patches...
  local name="$1" src="$2" pin="$3" dst="$HOME_ENGINE/$1" sum; shift 3
  if [ ! -e "$dst/.ready" ]; then
    [ ! -e "$dst" ] || { echo "$dst is incomplete: move it away and run again" >&2; exit 1; }
    if [ ! -d "$src" ]; then
      src="$HOME_ENGINE/$name-source"
      [ -d "$src" ] || git clone -q --no-checkout "https://github.com/RetroPortingToolKit/$name.git" "$src"
      git -C "$src" checkout -q --detach "$pin"
      git -C "$src" submodule --quiet update --init --recursive
    fi
    git clone -q --no-checkout "$src" "$dst"
    git -C "$dst" checkout -q --detach "$pin"
    # The nested submodules, as files (their .git pointers belong to the source).
    git -C "$src" submodule foreach -q --recursive 'echo "$displaypath"' | while read -r sub; do
      mkdir -p "$dst/$sub"
      tar -C "$src/$sub" --exclude=.git -cf - . | tar -C "$dst/$sub" -xf -
    done
    touch "$dst/.ready"
  fi
  [ "$(git -C "$dst" rev-parse HEAD)" = "$pin" ] || { echo "$dst is not at $pin" >&2; exit 1; }
  sum="$(cat "$@" | sha256sum | cut -d' ' -f1)"
  if [ "$(cat "$dst/.patched" 2>/dev/null)" = "$sum" ]; then
    echo "$name: patches already applied"
  else
    rm -f "$dst/.patched"
    # Back to the pinned files: these clones are ours alone.
    git -C "$dst" ls-files --modified | { grep -E '^(runner|src)/' || true; } | while read -r f; do git -C "$dst" checkout -q -- "$f"; done
    find "$dst/runner" "$dst/src" \( -name safe_file.h -o -name sharp_scale.h -o -name rom_zip.h \) -delete 2>/dev/null || true
    git -C "$dst" apply "$@"
    echo "$sum" > "$dst/.patched"
    echo "$name: patches applied"
  fi
  [ -L "$ROOT/$name" ] || [ ! -e "$ROOT/$name" ] || { echo "$ROOT/$name is not a link" >&2; exit 1; }
  ln -sfn "$dst" "$ROOT/$name"
}

prepare snesrecomp "${SNESRECOMP_SOURCE:-$HOME/UNSquadronSNESRecomp/snesrecomp}" \
  eab7bcb4238543b204abfd2b44640166001d0c20 \
  "$ROOT/patches/snesrecomp-host.patch" "$ROOT/patches/snesrecomp-safe-files.patch" \
  "$ROOT/patches/snesrecomp-sharp-scale.patch" "$ROOT/patches/snesrecomp-rom-zip.patch" \
  "$ROOT/patches/snesrecomp-no-hd-mode7.patch" "$ROOT/patches/snesrecomp-state-panel.patch" \
  "$ROOT/patches/snesrecomp-menu-accepts.patch" \
  "$ROOT/patches/snesrecomp-menu-states.patch" \
  "$ROOT/patches/snesrecomp-menu-tap.patch" \
  "$ROOT/patches/snesrecomp-android-fullscreen.patch"
prepare recomp-ui "${RECOMP_UI_SOURCE:-$HOME/UNSquadronSNESRecomp/recomp-ui}" \
  9814d6c9b40553306e7d27f23557a379813f375c \
  "$ROOT/patches/recomp-ui-safe-files.patch" "$ROOT/patches/recomp-ui-rom-zip.patch" "$ROOT/patches/recomp-ui-cartridge.patch" \
  "$ROOT/patches/recomp-ui-quit-button.patch" "$ROOT/patches/recomp-ui-windows-present.patch" \
  "$ROOT/patches/recomp-ui-menu-accepts.patch" \
  "$ROOT/patches/recomp-ui-start-window.patch" \
  "$ROOT/patches/recomp-ui-no-console-name.patch" \
  "$ROOT/patches/recomp-ui-sdl3-android.patch"
