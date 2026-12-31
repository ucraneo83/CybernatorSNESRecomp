/* Widescreen: a wider view of the stage, not a stretched one. Settings menu, WIDESCREEN page. Off by default.
 *
 * The game only prepares the 256 dots of the original picture; what the video memory holds further out is old. But the
 * whole level is in work memory, so the sides of layer 1 are drawn from there (docs/WIDESCREEN.md). The engine's guard
 * compares that source with the real picture before every drawn frame: if they disagree, the picture keeps its
 * original shape. The same goes for the distant background, layer 2. Nothing here writes to the game's memory. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "widescreen_view.h"
#include "common_rtl.h"
#include "quintet_menu.h"
#include "desktop/config.h"
#include "desktop/display_aspect.h"
#include "snes/ppu.h"
#include "snes/ws_guard.h"
#include "snes/ws_shadow.h"
#include "widescreen.h"

extern Ppu *g_ppu;
extern int snes_frame_counter;

enum {
    kCameraX       = 0x01BC,
    kCameraY       = 0x01BE,
    kLevelScreens  = 0x1A36,    /* width in screens; also the row length of the block map, times 16 */
    kLevelWidth    = 0x1A52,    /* in blocks of 16 x 16 dots */
    kLevelHeight   = 0x1A54,
    kBlocks        = 0x12B92,   /* $7F2B92: low byte of each block's number */
    kBlocksHigh    = 0x11312,   /* $7F1312: ninth bit, highest bit first */
    kShapes        = 0x10112,   /* $7F0112: 4 tiles a block */
    kBlocksEnd     = 0x20000,
    kBack          = 0x1D26     /* the game's record of the distant background, layer 2; see BackTile */
};

static int s_on;
static WsGuard *s_guard, *s_back;
static int s_last_x = -1;       /* where the camera was at the last picture; -1: not in a stage */
static uint32_t s_loads;        /* states loaded so far: each begins a new scene for the guard */

static int Get(int a) { return g_ram[a] | g_ram[a + 1] << 8; }

/* The tile of layer 1 at a place of the stage, as the game itself would write it into the video memory. */
static WsShadowSource LevelTile(void *context, uint32_t tx, uint32_t ty, uint16_t *entry) {
    (void)context;
    const uint32_t x = tx >> 1, y = ty >> 1, row = (uint32_t)g_ram[kLevelScreens] * 16;
    if (x >= row || y >= (uint32_t)Get(kLevelHeight)) return kWsShadowMiss;
    const uint32_t n = y * row + x;
    if (kBlocks + n >= kBlocksEnd) return kWsShadowMiss;
    const int high = g_ram[kBlocksHigh + (n >> 3)] & (0x80 >> (n & 7));
    const uint32_t block = g_ram[kBlocks + n] | (high ? 256u : 0u);
    *entry = (uint16_t)Get(kShapes + (int)block * 8 + 2 * (int)((ty & 1) * 2 + (tx & 1)));
    return kWsShadowExact;
}

/* The tile of layer 2. Its map is a table of width x height tiles. One of the game's drawing routines ($00:CE51) repeats it
 * both ways, for a skyline; the others draw it once, for the carrier in the opening, with nothing around it. The game writes
 * a strip of 36 columns around the picture; the record says which map tile the strip begins with and where that is in video
 * memory. Places are given as in video memory, 64 x 32 tiles, plus kFar so that none is negative. */
enum { kFar = 128, kRepeats = 0xCE51 };
static int s_back_x, s_back_y;          /* the first tile on the screen, as in video memory */
static int BackIs(int offset) { return Get(kBack + offset); }
static WsShadowSource BackTile(void *context, uint32_t tx, uint32_t ty, uint16_t *entry) {
    (void)context;
    const int bank = BackIs(2) & 0xFF, w = BackIs(0x1C), h = BackIs(0x1E);
    if ((bank != 0x7E && bank != 0x7F) || w < 1 || h < 1 || w > 512 || h > 512) return kWsShadowMiss;
    /* Counted from the screen's corner, since video memory goes round; the strip begins a little before that. */
    int x = (((int)tx - kFar - s_back_x + 12) & 63) - 12 + ((s_back_x - BackIs(0x14) + 8) & 63) - 8 - (int16)BackIs(0x18);
    int y = (((int)ty - kFar - s_back_y + 1) & 31) - 1 + ((s_back_y - BackIs(0x16) + 8) & 31) - 8 - (int16)BackIs(0x1A);
    if (BackIs(8) == kRepeats) {
        x %= w;
        y %= h;
        if (x < 0) x += w;
        if (y < 0) y += h;
    } else if (x < 0 || y < 0 || x >= w || y >= h) {
        *entry = 0;
        return kWsShadowExact;
    }
    const int at = BackIs(0) + 2 * (2 + y * w + x);         /* two words stand before the table */
    if (at > 0xFFFE) return kWsShadowMiss;
    *entry = (uint16_t)(Get((bank - 0x7E) * 0x10000 + at) + BackIs(4));
    return kWsShadowExact;
}

/* Is layer 2 what BackTile says? A plain surface proves nothing to the guard, but if nothing differs it is right, too. */
static int BackFits(uint32_t scene) {
    if (!((g_ppu->screenEnabled[0] | g_ppu->screenEnabled[1]) & 2)) return 1;       /* not shown */
    if (PPU_bgTilemapAdr(g_ppu, 1) != BackIs(0x30)) return 0;
    const uint32_t x = kFar * 8 + (g_ppu->hScroll[1] & 511), y = kFar * 8 + (g_ppu->vScroll[1] & 255);
    s_back_x = (g_ppu->hScroll[1] & 511) >> 3;
    s_back_y = (g_ppu->vScroll[1] & 255) >> 3;
    if (!WsGuardCheck(s_back, g_ppu, 1, x, y, scene ^ (uint32_t)BackIs(0), BackTile, NULL)) {
        WsGuardStats now;
        WsGuardGetStats(s_back, &now);
        if (now.misses) return 0;
    }
    WsShadowSetWorld(1, x, y);
    WsShadowSetScroll(1, g_ppu->hScroll[1], g_ppu->vScroll[1]);
    WsShadowSetWorldProvider(1, WsGuardProvide, s_back, false);
    return 1;
}

/* The camera's full position from the game, its low bits from the picture that is being drawn: the game may already
 * have moved the camera for the next one. The map in video memory repeats every 512 x 256 dots. */
static int World(int camera, int scroll, int repeat) {
    int d = (scroll - camera) & (repeat - 1);
    return camera + (d >= repeat / 2 ? d - repeat : d);
}

/* A stage is loaded; whether it is what is on the screen, the guards decide. */
static int Stage(void) {
    return (g_ppu->bgmode & 7) == 1 && g_ram[kLevelScreens] &&
           Get(kLevelHeight) && Get(kLevelWidth) <= g_ram[kLevelScreens] * 16;
}

/* Black where nothing will be drawn: the buffer still holds the picture before. */
static void ClearField(void) {
    if (!g_ppu->renderBuffer) return;
    for (int y = 0; y < 224; y++)
        memset(g_ppu->renderBuffer + (size_t)y * g_ppu->renderPitch, 0, (size_t)(256 + 2 * g_ws_extra) * 4);
}

/* For tests, in the environment. CYB_WS_STATS=1: what the guard saw, at the end. CYB_WS_LOG=<file>: one line for each
 * drawn picture: its number, the camera (-1 -1 outside a stage), the dots added at the left and right. */
static void Log(int x, int y, int left, int right) {
    static FILE *f;
    static int asked;
    if (!asked) {
        const char *name = getenv("CYB_WS_LOG");
        asked = 1;
        if (name) f = fopen(name, "w");
    }
    if (f) {
        fprintf(f, "%d %d %d %d %d\n", snes_frame_counter, x, y, left, right);
        fflush(f);
    }
}

static void PrintOne(const char *what, const WsGuard *guard) {
    WsGuardStats g;
    if (!guard) return;
    WsGuardGetStats(guard, &g);
    fprintf(stderr, "[widescreen] %s: stage pictures %llu, right %llu, given up %llu times; last check: %d of %d tiles differ\n", what,
            (unsigned long long)g.frames, (unsigned long long)g.accepted, (unsigned long long)g.refusals, g.misses, g.cells);
}
static void PrintStats(void) {
    PrintOne("layer 1", s_guard);
    PrintOne("layer 2", s_back);
}

/* Before the frame is drawn. */
void Widescreen_BeforeDraw(void) {
    if (g_ws_extra <= 0) return;             /* original shape: nothing is touched */
    ClearField();
    int left = 0, right = 0, at_x = -1, at_y = -1;
    if (!s_guard) {
        /* The limits of the engine, but one picture that fits is enough: with two, every loaded state would show the
         * original shape for a moment. */
        static const WsGuardConfig kLimits = { 23, 46, 1, false };
        s_guard = WsGuardCreate(&kLimits);
        s_back = WsGuardCreate(&kLimits);
        if (getenv("CYB_WS_STATS")) atexit(PrintStats);
    }
    if (s_guard && s_back && Stage()) {
        const int x = World(Get(kCameraX), g_ppu->hScroll[0], 512), y = World(Get(kCameraY), g_ppu->vScroll[0], 256);
        const int width = g_ram[kLevelScreens] * 256;
        const uint32_t scene = ((uint32_t)Get(kLevelWidth) << 16 | (uint32_t)Get(kLevelHeight)) ^ s_loads << 24;
        if (x >= 0 && y >= 0 && x + 256 <= width &&
            WsGuardCheck(s_guard, g_ppu, 0, (uint32_t)x, (uint32_t)y, scene, LevelTile, NULL) &&
            BackFits(scene)) {
            WsShadowSetWorld(0, (uint32_t)x, (uint32_t)y);
            WsShadowSetScroll(0, g_ppu->hScroll[0], g_ppu->vScroll[0]);
            WsShadowSetWorldProvider(0, WsGuardProvide, s_guard, false);
            /* The engine draws the field before this one, so at the ends of a level only what both places have counts. */
            const int old = s_last_x >= 0 && abs(x - s_last_x) <= 16 ? s_last_x : x;
            left = x < old ? x : old;
            right = width - 256 - (x > old ? x : old);
            at_x = x;
            at_y = y;
        }
    } else if (s_guard && s_back) {
        WsGuardReset(s_guard);
        WsGuardReset(s_back);
    }
    s_last_x = at_x;
    const int wide = left > 0 || right > 0;
    static int was_wide;
    if (!wide && was_wide) WsShadowReset();
    was_wide = wide;
    /* At an end of the level the view slides, so that it stays full. */
    PpuSetWidescreenViewAnchor(g_ppu, wide != 0);
    const int most = 2 * g_ws_extra, half = g_ws_extra;
    if (left > most) left = most;
    if (right > most) right = most;
    if (left > half && right > half) left = right = half;
    else if (left > half) left = left < most - right ? left : most - right;
    else if (right > half) right = right < most - left ? right : most - left;
    PpuSetExtraSideSpace(g_ppu, left, right, 0);
    Log(at_x, at_y, left, right);
    PpuSetWidescreenLayerClamp(g_ppu, wide ? 1u << 2 : 0x0F);   /* the status display stays where it is for now */
    WsShadowFrame(g_ppu);
}

void Widescreen_Forget(void) {
    s_loads++;
    s_last_x = -1;
    WsShadowReset();
}

/* The field's width: the shape chosen in the menu, or the screen's own, up to 16:9. Square dots are narrower than a
 * television's, so it takes more of them to fill the same shape: 398 instead of 342. */
void Widescreen_PrepareFrame(int drawable_w, int drawable_h, int *frame_w, int *frame_h) {
    (void)frame_h;
    const int fixed = PpuWsExtraOverride();  /* tests: SNESRECOMP_WS_EXTRA */
    if (fixed >= 0) { *frame_w = 256 + 2 * fixed; return; }
    if (Qm_Shape() == kQmShape_4x3) return;
    const double widest = 16.0 / 9.0;
    int num, den;
    double shape = Qm_ShapeAspect();         /* 0: as the screen */
    if (shape <= 0) shape = drawable_w > 0 && drawable_h > 0 ? (double)drawable_w / drawable_h : widest;
    if (shape > widest) shape = widest;
    SnesDisplayAspect_GetPixelAspect((SnesDisplayAspect)g_config.display_aspect, &num, &den);
    const int w = ((int)(224.0 * shape * den / num) + 1) & ~1;
    *frame_w = w < 256 ? 256 : w;
}

int Widescreen_WindowBaseWidth(int frame_w) {
    if (Qm_Shape() == kQmShape_4x3) return (frame_w * 5 + 2) / 4;   /* as without this file */
    const double shape = Qm_ShapeAspect();
    return (int)(240.0 * (shape > 0 ? shape : 16.0 / 9.0) + 0.5);
}

int Widescreen_Get(void) { return s_on; }
void Widescreen_Set(int on) {
    s_on = on != 0;
    Qm_Save();
}
int Widescreen_IniKey(const char *key, int value) {
    if (strcmp(key, "widescreen")) return 0;
    s_on = value == 1;
    return 1;
}
void Widescreen_IniWrite(FILE *f) { fprintf(f, "widescreen=%d\n", s_on); }
