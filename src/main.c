/*
 * Cybernator — desktop host shim.
 *
 * Identity and hooks, nothing else. The host itself is the framework's
 * (snesrecomp/runner/src/desktop/host_main.h): the pre-boot launcher, ROM
 * resolution and digest checks, config.ini and keybinds.ini, the window and
 * the SDL / OpenGL presenters, audio, gamepads, the in-game save-state
 * browser and rewind filmstrip, the OSD, the pacing clock, crash handlers and
 * the post-mortem report, mod packages, Generate & rebuild, and the netplay
 * barrier when the project is built with it. A fix there reaches this
 * project on a submodule pull; nothing in this file needs to change for it.
 *
 * This file used to BE the host -- a ~700-line copy made at scaffold time --
 * so every project scaffolded before a fix kept the bug. Two ports of the
 * same game, a week apart, had different hosts.
 *
 * Nothing here ever ships a ROM. The player supplies one; the host makes
 * that easy (launcher, then positional argument, then a copy beside the
 * executable, then the rom.cfg cache, then a file picker) and checks what it
 * is handed against the digests in rom_identity.txt.
 *
 * Grow this file only with what is specific to THIS title: a custom
 * presenter (prepare_frame / draw_frame), an SPC player, a pacing rule
 * (keep_pacing_debt), a Mods provider. See SnesDesktopHostGame for the
 * complete list of hooks and what each is for.
 *
 * This title adds the shared settings menu (quintet_menu.*) and the reduced-
 * flashing accessibility option (reduced_flashing.c): the menu hooks below and
 * the g_game_host the option attaches its draw_frame filter to while it is on.
 */

#include "game_host.h"
#include "quintet_menu.h"
#include "god_mode.h"
#include "widescreen_view.h"
#include "pad_extras.h"
#include "recomp_launcher.h"
#include "snes_osd.h"
#ifdef CYB_PAD_TEST
#include "pad_test.h"
#endif
#include "game_rtl.h"
#include "snesrecomp_rom_identity.h"  /* generated from rom_identity.txt */

#ifndef __ANDROID__
#define SDL_MAIN_HANDLED 1
#endif
#include "desktop/sdl_compat.h"
#if !SNESRECOMP_SDL3
#error "Build with SDL3: the even pixels (patches/snesrecomp-sharp-scale.patch) and the controller code are written for it."
#endif
#ifdef __ANDROID__
/* SDLActivity loads libmain.so and dlsyms its SDL_main. */
#define main SDL_main
#include "android_shell.h"
#endif

#ifndef SNES_GAME_VERSION
#define SNES_GAME_VERSION "dev"
#endif

/* Nothing in the game tells how to open the settings, so every start says it once, for six seconds. Pictures taken by the
 * tests do not show the host's messages. */
static void MenuHint(void)
{
    static int frame;
    if (frame > 90 || ++frame != 90) return;
#ifdef __ANDROID__
    snes_osd_push("Menu: hold Select + Start, or tap MENU", 6000);
#else
    snes_osd_push("Menu: hold Select + Start, or press Esc", 6000);
#endif
}

/* The game does not use Mode 7. */
static int NoMode7(void) { return 0; }

/* The settings are read: the start window follows the choice of the button that accepts. */
static void SettingsRead(void) { recomp_launcher_set_lower_accepts(Qm_LowerAccepts()); }

extern const QmGame kMenuGame;
static void MenuFrame(const SnesDesktopHostFrameStats *stats)
{
    (void)stats;
    Qm_Frame();
    PadExtras_Frame();
    MenuHint();
#ifdef __ANDROID__
    AndroidShell_Frame();
#endif
#ifdef CYB_PAD_TEST
    PadTest_Tick();
#endif
}

SnesDesktopHostGame g_game_host = {
    .display_name        = "Cybernator",
    .window_title        = "Cybernator",
    .region              = SNESRECOMP_ROM_REGION,
    .rom_file            = SNESRECOMP_ROM_FILE,
    .expected_sha256_hex = SNESRECOMP_ROM_EXPECTED_SHA256,
    .expected_crc32_hex  = SNESRECOMP_ROM_EXPECTED_CRC32,
    .game_id             = SNESRECOMP_ROM_GAME_ID,
    .build_version       = SNES_GAME_VERSION,
    .game_info           = &kGameInfo,
    .num_players         = 1,
    /* No sram_path: the cartridge has no battery, so the start window shows no save. Save states are kept in saves/. */
    .hd_mode7_supported  = NoMode7,
    .after_config        = SettingsRead,
    .menu_lower_accepts  = Qm_LowerAccepts,
    .menu_has_states     = 1,
    .native_widescreen   = 1,                  /* the field can be wider; 256 while the option is off */
    .prepare_frame       = Widescreen_PrepareFrame,
    .window_base_width   = Widescreen_WindowBaseWidth,
#ifdef __ANDROID__
    .compute_viewport    = AndroidShell_Viewport,
#endif
    .on_reset            = ReducedFlashingForget,
    .attach_window       = PadExtras_BeforeControllers,
    /* The settings menu: Select + L3, Select + Start held, Escape or Insert. */
    .after_run_frame     = MenuFrame,
    .before_run_frame    = GodMode_BeforeFrame,
    .menu_hotkey         = SDLK_INSERT,
    .menu_open           = Qm_Open,
    .menu_is_open        = Qm_IsOpen,
    .menu_event          = Qm_Event,
#ifdef CYB_PAD_TEST
    .menu_panel          = PadTest_Panel,
#else
    .menu_panel          = Qm_Panel,
#endif
};

#ifndef __ANDROID__
#undef main   /* desktop: keep plain main() even if SDL_main.h remapped it */
#endif
int main(int argc, char **argv)
{
    Qm_Install(&kMenuGame);
#ifdef __ANDROID__
    AndroidShell_Install();
#endif
    return snesrecomp_desktop_main(&g_game_host, argc, argv);
}
