# Android APK

Status: build 2 (2026-12-30), signed; arm64, Android 7.0 or newer. **Not run on Android yet**, neither on a device nor
on an emulator. Checked: entry points, signature, no ROM pieces and no user name inside; with virtual controllers on the
desktop: seats, menu, remapping and that it is kept; the search for the ROM, also in zip files.

It is practical: the framework (snesrecomp at our pin) and the start window (recomp-ui) both have Android code, and
the engine needs no further patch.

| Part | Where |
|---|---|
| Game as `libmain.so` (arm64, SDL3 inside, interpreter only) | `CMakeLists.txt`, `if(ANDROID)` |
| App: installs the start window's files, opens Android's document picker for the ROM | `android/.../GameActivity.java` |
| The ROM bare, with a copier header or in a zip, found by CRC32 (Quintet's approach) | `android/.../RomFile.java`, `scripts/verify_rom_picker.sh` |
| Any connected controller plays; menu shortcut without stick buttons | `src/pad_extras.c` |
| Remapping (12 buttons, controller and keyboard, L2/R2 too), saved in `config.ini` | `src/quintet_menu.c`, CONTROLS |
| Test with a virtual controller | `scripts/verify_controller.sh` |
| On-screen pad, hidden while a controller is connected; MENU opens the settings menu | `android/.../TouchPad.java` |
| Places of its buttons, the one layout of all these ports, from ActRaiser 2 Enhanced: beside the picture; upright, below it; tested for 1869 screen sizes | `android/.../PadLayout.java`, `scripts/check_pad_layout.sh` |
| Native half: picker, pad, "is the game running / the menu open" | `src/android_shell.c` |
| No "Generate & rebuild" on Android | `src/android_no_codegen.c` |
| Build, sign, check for ROM pieces and the user name | `scripts/build_android.sh`, `tools/check_apk.py` |

SDL's own Java files are copied from the SDL source at build time and are not in this repository. The APK holds no ROM
and asks for no internet permission. The player's ROM is copied into the app's private folder.

## Checked in the emulator

`scripts/test_android.sh` starts the x86_64 app in an Android 14 emulator, plays, opens every menu page by touch, turns the
screen and comes back from the home screen, with pictures (30 Dec 2026: all as wanted). The emulator has no graphics chip and
draws about five pictures a second, so it says nothing about the speed on a phone. One picture takes 8 to 10 ms of computing on
the PC used (Core i5-10300H); 16.6 ms is the limit for full speed.

## Still to do

1. On a device: choosing the ROM; picture shape and speed; sound; pad and touch; settings menu (MENU, Select + L3); God
   mode and Reduced flashing; save states; leaving the app and coming back, also after Android has ended it.
2. Keep the game in progress when Android ends the app in the background. Today only save states the player made
   survive that (neither game has a battery save). Idea: write a state when the app leaves the screen and offer it at
   the next start. Trap found by ActRaiser 2: the start window calls `SDL_Quit` when it closes, which drops every
   `SDL_AddEventWatch`; add such a watch at the first game frame, not before. Found by Quintet: SDL reports
   "foreground" once more while the app is closed for good, so do not delete the saved state on that event after
   `SDL_APP_TERMINATING`. This project has none so far.
3. The same shell for Metal Warriors: only the application id, the name and the icon change.
