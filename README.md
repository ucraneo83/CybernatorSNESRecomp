# Cybernator Recomp

A native recompilation of **Cybernator** (USA), built on
[snesrecomp](https://github.com/RetroPortingToolKit/snesrecomp).

The SNES mech action game, known in Japan as Assault Suits Valken, as a program for Windows, the Steam Deck and Android.

> **You must legally own a copy of the game.** No ROM data is distributed with
> this project, in the repository or in any release. C code made from the ROM is
> only ever generated on your own computer and is never committed.

## AI disclosure

What this project adds was written with Claude, an AI model from Anthropic, under the maintainer's supervision.

## Status

**In development, estimated at about 40 % (30 Dec 2026). No public release yet.** Checked by script, without a window:

- **Runs** on Linux up to Stage 1 with picture, sound and input (4800 frames).
- **The game itself**, played by script on the Snes9x emulator with God mode's rules: Stages 1 to 3 to the end and
  part of Stage 4, looking at the pictures. This prepares the same run in this program.
- **Interpreter only:** the test builds hold no code made from the ROM; snesrecomp's interpreter runs your own copy.
- **Settings menu** (Select + L3, Select + Start held for a second, Escape or Insert) and **controllers**, tested with
  virtual ones: seats, all twelve buttons, remapping, kept after a restart. Not yet tried by hand.
- **Reduced flashing** (settings menu; off by default) softens flashes. It does not remove them and is not a medical
  safeguard. In the Stage 1 explosions at the maximum setting, the largest brightness jump fell from 0.168 to 0.125 and
  the worst second from 5.0 to 4.5 flashes.
- **God mode** (settings menu, GAME OPTIONS; off by default), for quick test runs: no damage and no destruction. A failed
  mission still ends the stage. In this program checked in Stage 1 only. With every option off the picture is the same as
  before these were added (421 frames compared).
- **Widescreen** (settings menu; off by default): a wider view of the stage, not stretched. First version, looked at in the
  first part of Stage 1 ([docs/WIDESCREEN.md](docs/WIDESCREEN.md)).
- **Steam Deck and Windows:** test build 3 was checked by script up to Stage 1, on Ubuntu and on one Windows 11 PC, where it
  also opens in real windows at 60 pictures a second. Not run on a Steam Deck.
- **Android:** test build 3 (64-bit ARM, Android 7 or later; touch buttons, controllers, ROM as it is or in a zip) starts and
  opens every menu page in an Android 14 emulator. Not run on a real device; its speed there is not known
  ([docs/ANDROID.md](docs/ANDROID.md)).

## ROM identity

| | |
|---|---|
| File | `Cybernator (USA).sfc` |
| Publisher | Konami |
| Developer | NCS |
| Year | 1993 |
| Mapping | lorom |
| Region | USA (North America) |
| Coprocessor | none |
| CRC32 | `4dfa05b3` |
| SHA-256 | `ad31b94ce928ecff605e2b89082154671691509e95d38370ed381437f2c36698` |

`tools/regen.sh` refuses to run against anything else, so a mismatched
revision fails immediately instead of producing subtly wrong output.

## Build

On Linux, with CMake, Ninja, a C and C++ compiler and Python 3:

```sh
bash scripts/framework.sh       # snesrecomp and recomp-ui at the pinned commits, with patches/ applied
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DSDL_X11_XTEST=OFF -DSNESRECOMP_INTERPRETER_ONLY=ON
cmake --build build
```

This is how the test builds are made: no code from the ROM is inside. For development, snesrecomp can also turn your ROM into
C code first: run `bash tools/regen.sh --rom "/path/to/Cybernator (USA).sfc"` and leave out
`-DSNESRECOMP_INTERPRETER_ONLY=ON`. `tools/regen.sh` checks the ROM and writes `src/gen/*.c`; `.gitignore` keeps those files
and ROMs out of the repository. So far only one routine is compiled this way.

The scripts that pack releases and run the tests (`scripts/`, `tests/`) expect the maintainer's tools and folders and will
need changes elsewhere.

## Run

```sh
./build/CybernatorSNESRecomp                     # launcher picks the ROM
./build/CybernatorSNESRecomp "/path/to/Cybernator (USA).sfc" # or name it and skip the launcher
```

With no ROM on the command line the build opens the recomp-ui launcher: a ROM
picker with a verification badge, plus display / audio / input settings. Your
choice is cached in `rom.cfg` beside the executable, so the next launch opens
on it and "Skip launcher on boot" makes it immediate.

The ROM may be inside a zip, under any name and among other files; it is found by its checksum.

Either way the ROM is checked against the digests above before anything boots
— a dump that could not have produced this build is refused at the door rather
than mis-executing ten frames in.

## Layout

| Path | What lives there |
|---|---|
| `src/` | This project's own code; `src/gen/` (generated C) is never committed |
| `patches/` | Changes to the framework, applied by `scripts/framework.sh` |
| `android/` | The Android app around the game |
| `recomp/` | Analysis input for the recompiler |
| `rom_identity.txt` | ROM digests, read by the build and `tools/regen.sh` |
| `launcher_assets/` | The start window's colours and sign |
| `mods/` | The reduced-flashing option for the start window |
| `scripts/`, `tests/`, `tools/` | Building, packing and test scripts |
| `docs/` | Android, widescreen plan, checklist |
| `framework_pins.txt` | Exact framework commits |

## License

This project's own source is under the license in `LICENSE` (PolyForm
Noncommercial 1.0.0). The framework carries its own terms — see
`snesrecomp/LICENSE`, `snesrecomp/THIRD_PARTY_ATTRIBUTION.md` and, for the start
window (MIT), `recomp-ui/LICENSE`. None of them covers the game data, which
is not distributed here.

## Credits

- [snesrecomp](https://github.com/RetroPortingToolKit/snesrecomp) and
  [recomp-ui](https://github.com/RetroPortingToolKit/recomp-ui) by their authors: the recompiler, the SNES runtime, the start
  window with its flash filter, and this project's template. snesrecomp is under PolyForm Noncommercial 1.0.0, with parts
  under MIT; recomp-ui is under MIT.
- The settings menu (`src/quintet_menu.*`), its hooks in `patches/snesrecomp-host.patch`, the flicker detector
  (`src/flash_flicker.h`), the safe writing of settings (`patches/*-safe-files.patch`), the method of even pixels
  (`patches/snesrecomp-sharp-scale.patch`), `patches/glibc_compat.h` and
  reading the ROM from a zip (`patches/*-rom-zip.patch` and the Android app) and the start window's cartridge
  (`patches/recomp-ui-cartridge.patch`) come from the Quintet Enhanced Recomp project. The menu grew out of Soul Blazer's
  `sb_menu.c` by NineKain. PolyForm Noncommercial 1.0.0.
- The host patch and the reduced-flashing glue are taken from
  [U.N. Squadron ReComp](https://github.com/ucraneo83/UNSquadronSNESRecomp).
- The way the start window reaches the screen on Windows (`patches/recomp-ui-windows-present.patch`) and the test of the Android
  buttons and the emulator test come from ActRaiser 2 Enhanced, PolyForm Noncommercial 1.0.0; the save-state fix in `src/game_rtl.c` from the
  Demon's Crest port.
- [SDL3](https://libsdl.org) by its authors (zlib licence).
- The stage explorer (`tests/explore.py`) follows the Go-Explore method (Ecoffet et al.).
- What this project adds to them was built with Claude, from Anthropic, under the maintainer's supervision.
- Cybernator belongs to its rights holders. No claim is made over the game, and its data is not distributed here.

Code by others that is quoted or followed here, with its notices: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
