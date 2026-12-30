/* God mode, for quick test runs: settings menu, GAME OPTIONS. Off by default.
 *
 * Every way the player's mech can be destroyed goes through one routine
 * ($02:93D9). Just before it destroys the mech it looks at $1964, which no code
 * we found ever sets: a switch left over from the game's making. While God mode
 * is on that switch is set and the armour is kept full.
 *
 * It does not stop a failed mission: $02:AA4E (an object reaches a height) and
 * $04:F69E (a scene) end the stage without touching the mech.
 *
 * Off: nothing is written, except that a switch set by us (kOurs), for instance
 * inside a saved state, is taken back. */
#include <stdio.h>
#include <string.h>

#include "common_rtl.h"
#include "god_mode.h"

enum {
    kPlayerHandler = 0x14C2,   /* $8283 while the player's mech is active */
    kPlayerActive  = 0x8283,
    kArmour        = 0x14CA,   /* signed; 0 or less destroys the mech */
    kFullArmour    = 0x41E6,   /* what a stage starts with */
    kNoDestruction = 0x1964,
    kStageEnding   = 0x01FE,   /* countdowns; the armour is not ours to change then */
    kStageFailed   = 0x0202,
    kOurs          = 0x474D
};

static int s_on;
static int s_before;           /* armour one frame ago */

static int Get(int a) { return g_ram[a] | g_ram[a + 1] << 8; }
static void Put(int a, int v) { g_ram[a] = (uint8)v; g_ram[a + 1] = (uint8)(v >> 8); }

void GodMode_BeforeFrame(void) {
    if (!s_on) {
        if (Get(kNoDestruction) == kOurs) Put(kNoDestruction, 0);
        return;
    }
    if (Get(kPlayerHandler) != kPlayerActive || Get(kStageEnding) || Get(kStageFailed)) {
        s_before = 0;
        return;
    }
    const int full = Get(kFullArmour);
    int armour = (int16)Get(kArmour);
    Put(kNoDestruction, kOurs);
    /* Armour 0 is a hit only if there was some before; else the mech is not set up yet. */
    if (full > 0 && full < 0x8000 && armour < full && (armour > 0 || s_before > 0)) {
        Put(kArmour, full);
        armour = full;
    }
    s_before = armour;
}

static int IsOn(void *ud) { (void)ud; return s_on; }
static void SetOn(void *ud, int on) {
    (void)ud;
    s_on = on != 0;
    s_before = 0;
    fprintf(stderr, "[god mode] %s\n", s_on ? "on" : "off");
    Qm_Save();
}

const QmItem kGodModeItems[kGodModeItemCount] = {
    { .kind = kQm_Toggle, .label = "GOD MODE", .help = "FOR TESTING: NO DAMAGE", .get = IsOn, .set = SetOn },
};

int GodMode_IniKey(const char *key, int value) {
    if (strcmp(key, "godmode")) return 0;
    s_on = value == 1;
    if (s_on) fprintf(stderr, "[god mode] on\n");
    return 1;
}
void GodMode_IniWrite(FILE *f) { fprintf(f, "godmode=%d\n", s_on); }
