#include "pad_extras.h"

#include <stdbool.h>

#include "common_cpu_infra.h"
#include "desktop/config.h"
#include "host_api.h"
#include "snes/snes.h"
#include "snes_overlay_draw.h"

void PadExtras_BeforeControllers(struct SDL_Window *window)
{
    (void)window;
#if defined(__ANDROID__) || defined(CYB_PAD_TEST)
    /* Two seats, so that a handheld's own buttons and a controller connected to it both play. In a one-player game the
     * host lets both seats play player 1 (OnePlayer in patches/snesrecomp-host.patch). */
    for (int seat = 0; seat < 2; seat++) {
        g_config.enable_gamepad[seat] = true;
        g_config.player_guid[seat][0] = 0;
    }
#endif
}

void PadExtras_Frame(void)
{
    static int frames;
    const unsigned want = SNES_PAD_SELECT | SNES_PAD_START;
    if (!g_snes || (g_snes->input1_currentState & want) != want) frames = 0;
    else if (++frames == 60) snesrecomp_open_game_menu();   /* once, until they are let go */
}
