# Widescreen

Status, 2026-12-30: **runs in Stage 1, both scenery layers exact at the sides.** Off by default. Goes into build 3.

## What it will be

- An option in the settings menu (WIDESCREEN page) on Windows, Steam Deck and Android. The original picture shape
  stays available and stays exactly as it is.
- A real wider view: about 342 x 224 dots at 16:9 instead of 256 x 224, so 43 more on each side. Not stretched.
- Only while a mission is being played. Logos, title, briefings and other full-screen pictures keep their own shape,
  centred.

## What was measured

From saved states of Stages 1 and 3 (Snes9x core), without running the game:

| Part | Finding |
|---|---|
| Screen mode | Mode 1; layers 1 and 2 have maps 64 tiles (512 dots) wide, layer 3 is 32 tiles wide |
| Layer 1 (level) | Scrolls exactly with the camera, `$01BC` / `$01BE` |
| Layer 1 beyond the picture | The game keeps one tile a side ready. Further out the video memory holds old tiles: 25 to 61 % wrong on the right in Stage 1, 13 to 36 % in Stage 3. Opening the picture alone would show wrong scenery |
| Level data | The whole level is in work memory, also after walls are shot away |
| Level data against the picture | Stage 1: 1 tile of 224,388 different. Stage 3: 2,411 of 198,792, in 7 of 250 states, nearly all at the start of the mission. Stage 4: none of 226,245 |
| Layer 2 (background) | Scrolls slowly on its own; tiles beyond the picture are not ready either. Its source is a table the game keeps in work memory, see below |
| Layer 3 | Status display: weapon at top left, power at top right (rows 1 and 2), radio portrait from row 21 |

Level data: width in screens `$1A36` (x 16 = blocks), size in blocks `$1A52` x `$1A54`. Block number of block
(x, y), with `n = y * width + x`: low byte at `$7F2B92 + n`, ninth bit in `$7F1312 + n / 8` (highest bit first).
Block shapes: 8 bytes each from `$7F0112`: top left, top right, bottom left, bottom right tile. The game's own
routines are at `$00:A439` (load), `$00:A81B` (scroll) and `$00:A65B` (change a block).

Layer 2: the game's record at `$1D26` names the table (address and bank at +0 and +2, two words, then width x height tiles),
a number added to each tile (+4), the drawing routine (+8: `$CE51` repeats the table both ways, the others draw it once with
nothing around it), its size (+$1C, +$1E) and where it begins (video memory +$14, +$16; table, counted backwards, +$18, +$1A).
Checked: Stages 1 and 4 against about 550,000 tiles in saved scenes, and the opening of Stage 1 from the ship to the city,
none wrong but for one picture in the middle of a change.

## Order of work

1. Original shape: record pictures now, to prove that they do not change with the option off.
2. Layer 1 sides from the level data (`WsShadowSetWorldProvider`), checked each frame against the picture (`WsGuard`).
3. Status display: stays where it is first, then to the outer edges.
4. Layer 2 sides: from its copy in work memory, or repeated where the picture itself repeats.
5. Ends of a level: no scenery exists past them. Slide the view towards the open side instead of showing emptiness.
6. Things: draw them in the sides, and do not remove them there.
7. Things that appear: ordinary enemies earlier, everything that moves the mission forward at its original place.
8. Look at pictures of every stage, with the option on and off.

## What is hard

- **Enemies (6 and 7).** The code that creates, removes and draws them has to be found and changed, without changing
  timing, difficulty or mission events. Until then enemies can appear or vanish inside the picture near the edges.
- **Stage 2** scrolls by itself, and its map comes round every 2048 dots.
- **Boss rooms and level ends**, where the original never shows what lies beside them.

Method and checklist: `docs/WIDESCREEN_PATTERNS.md` in snesrecomp.

## What is written so far

`src/widescreen_view.c`, off by default (settings menu, WIDESCREEN page; shapes Auto, 4:3, 16:9, 16:10):

- Layer 1: the sides come from the level data through the engine's guard (`snes/ws_guard.h`), which compares the source
  with the real picture before each drawn frame and keeps the original shape when they disagree.
- Layer 2: the sides come from the game's own table, with a guard of its own.
- Layer 3, the status display, keeps its place for now.
- At the ends of a level the view slides, so that it stays full.
- Everything outside a mission is centred between black sides.

Runs of 2026-12-30 (4,100 pictures from the opening of Stage 1 on): with the option off the picture is that of the
build before, 421 of 421; the wide picture holds the original one dot for dot, 411 of 411; the view never jumps; tanks and
walkers come in at the edge of the wide picture, not at that of the old one. Four scenes loaded after one another: right.

Known: when the mech leaves the carrier in Stage 1, the game changes the distant background behind a wall. The wide view
reaches past that wall, so black turns into the city there in one picture.

Open: every stage after the first in this program; Stage 2, whose map goes round every 2048 dots, so its seam needs a rule of
its own; the status display at the outer edges; left and up and down scrolling in the test.

Order of proof: first the original 4:3 picture, option off, must equal the build before dot for dot. Then the wide picture
with television and with square pixels (342 and 398 dots fill 16:9), together with reduced flashing and no sprite limit.

After every change that reaches a build, the left and right edges are looked at in play, with the camera moving
(`tests/ws_compare.py` puts them on sheets): colours (palette, fades, colour effects and windows), sprites (popping,
wrapping round, cut in half) and background (old or empty columns, layers that stop short, layers fixed to the screen).

Scrolling is tested on consecutive pictures in every width the shapes give (308 and 342 dots for 16:10 and 16:9 with
television pixels, 358 and 398 with square ones): `tests/ws_scroll.py` moves each picture back by what the view moved and
counts what still differs at the sides and in the middle. Only movement to the right and jumps are in the first run; left
and a stage that scrolls up and down follow.

Pixels of equal size, in the original shape as well: without LinearFiltering the engine took the nearest dot, so on a
1280 x 800 screen some columns were 4 dots wide and others 5 (4:3), which shimmers while scrolling. Now
`patches/snesrecomp-sharp-scale.patch` enlarges by a whole number first and brings that to the screen's size smoothly
(method of Quintet Enhanced Recomp). `scripts/check_sharp_scale.sh` measures the columns: 1 dot of difference before, at
most 0.13 now, in all six shapes. Not yet seen in the game itself.

The engine has an OpenGL output of its own, which this does not cover. Until 2026-12-30 "Auto" took it on Windows and Steam
Deck, because the high-resolution Mode 7 was on. This game does not use Mode 7 (152 saved scenes of Stages 1 and 4: all
Mode 1), so that feature is off now and "Auto" goes through SDL. OpenGL can still be chosen by hand in the start window: there
the columns stay uneven until ActRaiser 2's version of the fix is taken over.
