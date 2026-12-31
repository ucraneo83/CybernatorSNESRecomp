CYBERNATOR - ANDROID PORT
=========================
Build @BUILD@, @DATE@. File: Cybernator-Android.apk, CRC32 @CRC@.
Android 7.0 or newer, 64-bit ARM.

NOT YET RUN ON A REAL ANDROID DEVICE. HOW FAST IT RUNS ON A PHONE IS NOT KNOWN: the game runs in an interpreter, and a
slower phone may not reach full speed. The same app for a PC's processor was run in an Android 14 emulator: it starts,
plays the opening logo, opens every page of the menu by touch, turns between upright and sideways and comes back from the
home screen. The phone's file chooser and sound were not tried there. On a PC, scripts with virtual controllers checked
playing the first part of Stage 1, the menu and changing the buttons, the search for the ROM in zip files, save states,
and the places of the buttons on the screen for 1869 screen sizes.

New in build 3: the app opens (earlier builds very likely closed at once: the start window asked for a PC's graphics); a
cartridge and a QUIT GAME button in the start window; every start says how to open the settings menu; one push moves one
line in the menu; save states as a page of the menu; the button layout shared by all these ports, sideways and upright;
menu lines can be tapped; pixels of equal size on every screen; a wide picture as an option (WIDESCREEN; first version,
looked at in the first part of Stage 1 only); loading a state from another scene.

No game data is included. You need your own ROM: Cybernator (USA), .sfc, 1 MB, CRC32 4DFA05B3. It may be inside a
zip file, under any name.

INSTALL
1. Copy the APK and your ROM (or the zip with it) to the phone.
2. Open the APK and allow installing from this source when Android asks.
3. Start Cybernator, choose the ROM in the start window, and play. The app keeps its own copy of the ROM.

CONTROLS
- Any controller Android knows works, also one you connect during play. Settings menu: Select + L3, hold
  Select + Start for a second, or Android's Back.
- To change the buttons: settings menu > CONTROLS > CONTROLLER (or KEYBOARD). L2 and R2 can be used too. It is saved.
- In menus the lower button of a controller (A, Cross) accepts and the right one (B, Circle) goes back; CONTROLS > MENU
  ACCEPTS swaps them.
- Without a controller, a pad is shown on the screen. MENU (top left; upright in the middle) opens the settings; there the
  cross moves, A selects and B goes back. The lines can also be tapped.
- God mode (GAME OPTIONS), Reduced flashing (ACCESSIBILITY) and the wide picture (WIDESCREEN) are off by default.

GOOD TO KNOW
- Uninstalling the app deletes its settings and saves. Install a newer build over the old one instead.
- The app asks for no internet access.

PLEASE CHECK FIRST
1. Does it start, and does choosing the ROM work?
2. Picture shape, speed and sound in Stage 1.
3. Pad on the screen, and a controller if you have one.
4. MENU, God mode on, and back to the game.
5. Go to the home screen and come back.
6. The buttons with the phone upright and sideways.

AI DISCLOSURE
What this project adds was written with Claude, an AI model from Anthropic, under the maintainer's supervision.

CREDITS AND LICENCES
What this project adds is under PolyForm Noncommercial 1.0.0. It builds on the work of others, under their own licences:
- snesrecomp (runs the game): PolyForm Noncommercial 1.0.0, with parts under MIT
- recomp-ui (start window, flash filter): MIT
- the settings menu, from Quintet Enhanced Recomp, grown out of Soul Blazer's by NineKain: PolyForm Noncommercial 1.0.0
- SDL3: zlib licence
All licence texts are inside the APK. The game belongs to its owners.
