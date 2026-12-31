# Cybernator ReComp — project-standards check (Class B)

Tracks this project against the maintainer's checklist for recomps (2026-12-29). Class **B** — recomp shipping **Windows + Steam Deck** executables,
so the full Class B Essentials apply. Status as of the first boot milestone
(game reaches Stage 1 by script; later stages not played).

Legend: ✅ done · 🔶 framework-provided, verify once running · ⬜ TODO · ⚠ gap to build.

## Essential (must have before anything ships)
- ✅ Native executable, packed as Quintet does: `scripts/build_release.sh`, build 1 of 2026-12-29 (glibc 2.35, no ROM bytes, no user name inside). Pictures equal the local build, 421 of 421 on both.
- Native code: not needed. Releases are interpreter only by the agreed method, so that no code made from the ROM ships.
- 🔶 Playable out of the box with a sane default controller map — framework desktop host provides defaults; verify.
- 🔶 Controller remapping — framework host / recomp-ui; verify.
- 🔶 Platform controller support (SDL game-controller DB; Deck analog deadzone) — framework; verify.
- 🔶 Native resolution / correct aspect (1280×800 on Deck) — framework host; verify.
- 🔶 The ROM as it is or in a zip, found by checksum: Android done (build 2, tested on the desktop); Windows and Steam Deck
  in build 3 (`tests/rom_zip_test.py`, `scripts/verify_zip.sh`).
- 🔶 A cartridge on the start window, our own kind of drawing (Quintet's), label in the title's red, no official art: written,
  in build 3; `scripts/verify_zip.sh` takes pictures of it.
- 🔶 Every start says how to open the settings menu ("Menu: hold Select + Start, ..."): build 3.
- 🔶 Quit is easy to find: QUIT in the settings menu; in the start window, also before the game, a QUIT GAME button beside
  PLAY (build 3).
- ⬜ Windows, Steam Deck and Android are released together, from one commit and with one build number: from build 3 on.
- ⬜ Every new Windows build is opened once in a real window on Windows 11 before it is called current: `scripts/check_windows.ps1`.
- 🔶 Portable install (no admin, no system deps) — framework; verify (static/SDL bundled per BUILDS doc).
- 🔶 Save anywhere + state save — a page of the menu (slot, picture, date), also with Select + R; the framework's files; verify (Cybernator has no battery SRAM, so states matter). States across scenes: `scripts/verify_states.sh`, 24 of 24 right (2026-12-30).
- 🔶 Text legible at 1280×800 handheld — verify.
- ✅ **Reduced-flashing toggle**, off by default: `src/reduced_flashing.c`, on the launcher's Mods page. Measured by `scripts/verify_flashing.sh` on Stage 1 at maximum: largest rise 0.168 -> 0.125, worst second 5.0 -> 4.5 flashes. A mitigation, not "safe". Also a row in the settings menu.
- 🔶 **Testing mode with God mode**, off by default: `src/god_mode.c`, settings menu, GAME OPTIONS. `scripts/verify_godmode.sh`, Stage 1: destroyed when off, alive when on; 421 of 421 frames unchanged when off. Open: later stages, instant deaths, use with a real pad. Mission failures (`$02:AA4E`, `$04:F69E`) are not stopped.
- ✅ Documentation statement + base licences (snesrecomp PolyForm NC, recomp-ui MIT) respected — in README.
- ✅ Package README says what was checked and where: Windows by script on one Windows 11 PC, not by hand; Steam Deck program on Ubuntu only.
- 🔶 Suspend / resume (Essential on Deck) — framework; verify.
- 🔶 Android APK (Essential since 2026-12-29) — build 2 signed, no ROM data inside; controllers, remapping and ROM in a zip tested on the desktop; not run on a device yet (`ANDROID.md`).
- 🔶 Shared options UI (Quintet's `quintet_menu.{c,h}`, PolyForm NC; grown out of NineKain's `sb_menu.c`), with ACCESSIBILITY (reduced flashing) and GAME OPTIONS (God mode). Works by script; to be tried with a pad. Text speed, colour-blind and assist rows not added. One push moves one line, also when it arrives twice or the stick trembles: `scripts/check_menu.sh`.

## Always-required (process)
- ✅ One fixed output filename; README lists builds + CRC32 + date — ROM identity recorded; release-build naming TODO.
- ✅ No ROMs / game data to GitHub.
- ⬜ Tested as played, on the mandated target, test able to fail on a faulty build — boot capture harness exists; grow into as-played checks.

- ⬜ **Widescreen option**, original shape still available: runs, looked at in the first part of Stage 1. See `docs/WIDESCREEN.md`.
- ⬜ **Edges and scrolling of the wide picture, on every build** (Windows, Steam Deck, Android): `scripts/verify_widescreen.sh`.
  It ends with an error when a limit is passed; the sheets are still looked at. To do: `build_release.sh` and
  `build_android.sh` refuse to pack a commit it has not passed.

## Desirable / Optional (later)
- Adjustable text/game speed, colorblind modes, turbo/autofire + hold-instead-of-mash, assist mode, GPU renderer, low-power frame cap, achievements/profiles/cloud saves.

**Nearest work:** a scripted playthrough with God mode on, looking at the pictures. Metal Warriors
inherits this same checklist.
