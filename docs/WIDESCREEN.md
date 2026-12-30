# Widescreen (planned)

Status, 2026-12-30: **in scope, measured, not built.** Nothing here is in a release yet.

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
| Level data against the picture | Stage 1: 1 tile of 224,388 different. Stage 3: 2,411 of 198,792, in 7 of 250 states, nearly all at the start of the mission |
| Layer 2 (background) | Scrolls slowly on its own; tiles beyond the picture are not ready either. Copies are at `$7E2000`-`$7E3FFF`; layout still to be worked out |
| Layer 3 | Status display: weapon at top left, power at top right (rows 1 and 2), radio portrait from row 21 |

Level data: width in screens `$1A36` (x 16 = blocks), size in blocks `$1A52` x `$1A54`. Block number of block
(x, y), with `n = y * width + x`: low byte at `$7F2B92 + n`, ninth bit in `$7F1312 + n / 8` (highest bit first).
Block shapes: 8 bytes each from `$7F0112`: top left, top right, bottom left, bottom right tile. The game's own
routines are at `$00:A439` (load), `$00:A81B` (scroll) and `$00:A65B` (change a block).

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
