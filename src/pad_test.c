/* The virtual controller is connected while the game runs, like one that is switched on later. PAD_TEST=1 plays with
 * the standard buttons, opens the menu both ways and puts SNES A on the right trigger. PAD_TEST=2, a second start with
 * the same config.ini, checks that this was kept. Every step prints ok or FAIL. scripts/verify_controller.sh runs it. */
#include "pad_test.h"

#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>

#include "common_cpu_infra.h"
#include "desktop/sdl_compat.h"
#include "quintet_menu.h"
#include "snes/snes.h"
#include "snes_overlay_draw.h"

enum { SOUTH, EAST, WEST, NORTH, BACK, GUIDE, START, L3, R3, LB, RB, UP, DOWN, LEFT, RIGHT, R2 = 20 };
#define X(b) (1u << (b))
#define SECOND X(30)      /* the step is for the second controller */
typedef struct { const char *what; uint32_t press; int pad; int menu; bool shot; int hold; } Step;   /* -1: not checked */

static const Step kFirst[] = {
    { "right button is SNES A", X(EAST), SNES_PAD_A, 0 },
    { "lower button is SNES B", X(SOUTH), SNES_PAD_B, 0 },
    { "cross right", X(RIGHT), SNES_PAD_RIGHT, 0 },
    { "second controller plays too", SECOND | X(EAST), SNES_PAD_A, 0 },
    { "second controller, cross left", SECOND | X(LEFT), SNES_PAD_LEFT, 0 },
    { "Select + Start for a moment does not", X(BACK) | X(START), -1, 0 },
    { "Select + Start held opens the menu", X(BACK) | X(START), -1, 1, true, 70 },
    { "right button closes it", X(EAST), -1, 0 },
    { "Select + L3 opens the menu", X(BACK) | X(L3), -1, 1 },
    { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 },
    { "into CONTROLS", X(SOUTH), -1, 1, true },
    { "down", X(DOWN), -1, 1 },
    { "into CONTROLLER", X(SOUTH), -1, 1, true },
    { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 },
    { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 },
    { "change A", X(SOUTH), -1, 1, true },
    { "press the right trigger", X(R2), -1, 1, true },
    { "Start closes the menu", X(START), -1, 0 },
    { "right trigger is SNES A", X(R2), SNES_PAD_A, 0 },
    { "right button does nothing now", X(EAST), 0, 0 },
    { "lower button is still SNES B", X(SOUTH), SNES_PAD_B, 0 },
};
static const Step kSecond[] = {
    { "second controller opens the menu", SECOND | X(BACK) | X(L3), -1, 1 },
    { "and closes it", SECOND | X(EAST), -1, 0 },
    { "right trigger is SNES A after a restart", X(R2), SNES_PAD_A, 0 },
    { "right button does nothing after a restart", X(EAST), 0, 0 },
    { "lower button is still SNES B", X(SOUTH), SNES_PAD_B, 0 },
    { "Select + L3 opens the menu", X(BACK) | X(L3), -1, 1 },
    { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 },
    { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1 }, { "down", X(DOWN), -1, 1, true },
    { "into SAVE STATES, still open while the button is held", X(SOUTH), -1, 1, true, 30 },
    { "lower button saves, the page stays", X(SOUTH), -1, 1, true },
    { "down to LOAD", X(DOWN), -1, 1 },
    { "lower button loads, the menu is gone", X(SOUTH), -1, 0 },
    { "Select + R opens the save states", X(BACK) | X(RB), -1, 1, true },
    { "right button: back to the first page", X(EAST), -1, 1, true },
    { "right button closes it", X(EAST), -1, 0 },
};

static SDL_Joystick *s_pad, *s_pad2;

static void PressOn(SDL_Joystick *s_pad, uint32_t mask)
{
    for (int b = 0; b < 15; b++) SDL_SetJoystickVirtualButton(s_pad, b, (mask >> b & 1) != 0);
    SDL_SetJoystickVirtualAxis(s_pad, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, SDL_JOYSTICK_AXIS_MIN);
    SDL_SetJoystickVirtualAxis(s_pad, SDL_GAMEPAD_AXIS_RIGHT_TRIGGER,
                               mask & X(R2) ? SDL_JOYSTICK_AXIS_MAX : SDL_JOYSTICK_AXIS_MIN);
}

static void Press(uint32_t mask)
{
    PressOn(s_pad, mask & SECOND ? 0 : mask);
    PressOn(s_pad2, mask & SECOND ? mask : 0);
}

static void Shot(int n)
{
    const char *dir = getenv("SNESRECOMP_DUMP_DIR");
    int w = 0, h = 0;
    const uint32_t *p = Qm_IsOpen() ? Qm_Panel(&w, &h) : NULL;
    char path[600];
    snprintf(path, sizeof path, "%s/pad_%02d.ppm", dir ? dir : ".", n);
    FILE *f = p ? fopen(path, "wb") : NULL;
    if (!f) return;
    fprintf(f, "P6\n%d %d\n255\n", w, h);
    for (int i = 0; i < w * h; i++) { fputc(p[i] >> 16 & 255, f); fputc(p[i] >> 8 & 255, f); fputc(p[i] & 255, f); }
    fclose(f);
}

void PadTest_Tick(void)
{
    static int mode = -1, at, failed, pad_seen;
    static unsigned ticks, frames;
    static bool down, done;
    static uint64_t t0;
    if (mode < 0) { const char *e = getenv("PAD_TEST"); mode = e ? atoi(e) : 0; }
    if (!mode || done || ++frames < 4500) return;      /* Stage 1 has started, the button script has ended */
    /* First what some phones list as a pad: a fingerprint reader or a remote, a cross and one button. */
    static bool weak;
    if (!weak) {
        SDL_VirtualJoystickDesc w;
        SDL_INIT_INTERFACE(&w);
        w.type = SDL_JOYSTICK_TYPE_GAMEPAD;
        w.nbuttons = 15;
        w.button_mask = X(SOUTH) | X(UP) | X(DOWN) | X(LEFT) | X(RIGHT);
        w.name = "fingerprint reader";
        const SDL_JoystickID id = SDL_AttachVirtualJoystick(&w);
        char *map = id ? SDL_GetGamepadMappingForID(id) : NULL;
        printf("[pad test] weak pad: %s\n", map ? map : "FAIL: not attached");
        SDL_free(map);
        weak = true;
        t0 = SDL_GetTicks() + 500;
        return;
    }
    if (!s_pad && SDL_GetTicks() < t0) return;
    if (!s_pad) {
        SDL_VirtualJoystickDesc d;
        SDL_INIT_INTERFACE(&d);
        d.type = SDL_JOYSTICK_TYPE_GAMEPAD;
        d.naxes = SDL_GAMEPAD_AXIS_COUNT;
        d.nbuttons = 15;
        d.name = "test controller";
        const SDL_JoystickID id = SDL_AttachVirtualJoystick(&d);
        s_pad = id ? SDL_OpenJoystick(id) : NULL;
        d.name = "second controller";
        const SDL_JoystickID id2 = SDL_AttachVirtualJoystick(&d);
        s_pad2 = id2 ? SDL_OpenJoystick(id2) : NULL;
        if (!s_pad || !s_pad2) { printf("[pad test] FAIL: no virtual controller: %s\n", SDL_GetError()); done = true; return; }
        Press(0);
        t0 = SDL_GetTicks() + 500;
        return;
    }
    const Step *steps = mode == 1 ? kFirst : kSecond;
    const int n = mode == 1 ? (int)(sizeof kFirst / sizeof *kFirst) : (int)(sizeof kSecond / sizeof *kSecond);
    const uint64_t now = SDL_GetTicks();
    if (now < t0) return;
    ticks++;
    const Step *s = &steps[at];
    if (!down) {
        Press(s->press);
        down = true; ticks = 0; t0 = now; pad_seen = 0;
        return;
    }
    if (now - t0 < 5000 && s_pad) {
        if (ticks >= 4 && !Qm_IsOpen()) pad_seen |= g_snes->input1_currentState;
        if (now - t0 >= 120 && ticks >= 8 + s->hold) Press(0);
        if (now - t0 < 420 || ticks < 24 + s->hold) return;
    }
    const bool ok = (s->pad < 0 || pad_seen == s->pad) && (s->menu < 0 || (Qm_IsOpen() != 0) == (s->menu != 0));
    printf("[pad test] %-4s %s (pad %03x, menu %d)\n", ok ? "ok" : "FAIL", s->what, pad_seen, Qm_IsOpen());
    failed += !ok;
    if (s->shot) Shot(at);
    down = false;
    if (++at == n) { done = true; printf("[pad test] %s\n", failed ? "FAILED" : "PASSED"); fflush(stdout); }
}

const uint32_t *PadTest_Panel(int *w, int *h)
{
    PadTest_Tick();
    return Qm_Panel(w, h);
}
