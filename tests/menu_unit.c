/* From Quintet Enhanced Recomp (tests/menu_unit.c, PolyForm Noncommercial 1.0.0), changed for SDL3 and this menu.
 *
 * The settings menu without a game: holding left or right, and saving on a full disk. Built and run by menu_unit.sh.
 * One push moves one line, also when it arrives twice (Steam can send the stick as keys, or as a second controller) and when the stick trembles.
 * Wanted: a switch or choice changes once a press however long it is held, a number goes on; what cannot be written
 * leaves the old file as it was. */
#include <assert.h>
#include <signal.h>
#include <sys/resource.h>
#include <unistd.h>
#include "desktop/sdl_compat.h"
static uint32_t t_now;
#define SDL_GetTicks() (t_now)
#include QUINTET_MENU
#include "util.h"
void WriteConfigFile(const char *filename);

static int t_bad, t_toggle, t_choice, t_sets;
const char *snesrecomp_desktop_config_path(void) { return "./config.ini"; }
void snesrecomp_set_volume(int v) { g_config.volume = v; }
static int t_loads = -1, t_page;
void RtlSaveSlotPath(int slot, char *buf, size_t n) { snprintf(buf, n, "slot%d.sav", slot); }
void snesrecomp_load_slot(int slot) { t_loads = slot; }
int snesrecomp_menu_page(void) { return t_page; }
int snesrecomp_menu_point(int x, int y, int *mx, int *my) { *mx = x; *my = y; return 1; }
static int TSaveSlot(int slot) {   /* a state and its picture, all of it one colour */
  char p[300], q[320]; RtlSaveSlotPath(slot, p, sizeof p); snprintf(q, sizeof q, "%s.thumb", p);
  FILE *f = fopen(p, "wb"); if (!f) return 0; fputs("state", f); fclose(f);
  const uint32_t head[3] = { 0x42485453u, 128, 112 }, dot = 0x123456; f = fopen(q, "wb"); if (!f) return 0;
  fwrite(head, 4, 3, f); for (int i = 0; i < 128 * 112; i++) fwrite(&dot, 4, 1, f); fclose(f); return 1;
}
static int TGet(void *u) { return *(int *)u; }
static void TSet(void *u, int v) { *(int *)u = v; t_sets++; }
static const char *const kC[3] = { "A", "B", "C" };
static const QmItem kI[] = {
  { .kind = kQm_Toggle, .label = "T", .help = "", .get = TGet, .set = TSet, .ud = &t_toggle },
  { .kind = kQm_Choice, .label = "C", .help = "", .get = TGet, .set = TSet, .choices = kC, .count = 3, .ud = &t_choice } };
static const QmGame kG = { .ini = "menu.ini", .shapes = 2, .items = kI, .n_items = 2, .access_items = kI, .n_access_items = 2, .save_slot = TSaveSlot };

static void Check(const char *what, int ok, int got) { printf("%-58s %s (%d)\n", what, ok ? "ok" : "WRONG", got); t_bad += !ok; }
static void Panel(int ms) { int w, h; for (int i = 0; i < ms; i += 16) { t_now += 16; Qm_Panel(&w, &h); } }
static void Pad(int type, int b, int host) { SDL_Event e; memset(&e, 0, sizeof e); e.type = type; e.gbutton.button = (Uint8)b; Qm_Event(&e, host); }
static void Stick(int v) { SDL_Event e; memset(&e, 0, sizeof e); e.type = SDL_CONTROLLERAXISMOTION; e.gaxis.axis = SDL_CONTROLLER_AXIS_LEFTX; e.gaxis.value = (Sint16)v; Qm_Event(&e, -1); }
static void Key(int repeat) { SDL_Event e; memset(&e, 0, sizeof e); e.type = SDL_KEYDOWN; e.key.key = SDLK_RIGHT; e.key.repeat = repeat != 0; Qm_Event(&e, -1); }
/* how often the row changes while right is held for two seconds: d-pad, stick, keyboard */
static int Hold(int how) {
  t_sets = 0;
  if (how == 0) { Pad(SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_DPAD_RIGHT, kGamepadBtn_DpadRight); Panel(2000); Pad(SDL_CONTROLLERBUTTONUP, SDL_CONTROLLER_BUTTON_DPAD_RIGHT, kGamepadBtn_DpadRight); }
  else if (how == 1) { Stick(30000); Panel(2000); Stick(0); }
  else { Key(0); for (int i = 0; i < 50; i++) { Panel(32); Key(1); } }
  Panel(500);
  return t_sets;
}
/* one event of a controller (number `who`) or a key; the clock stands still between two that belong together */
static void PadOf(int who, int type, int b, int host) { SDL_Event e; memset(&e, 0, sizeof e); e.type = type; e.gbutton.which = who; e.gbutton.button = (Uint8)b; Qm_Event(&e, host); }
static void StickOf(int who, int axis, int v) { SDL_Event e; memset(&e, 0, sizeof e); e.type = SDL_CONTROLLERAXISMOTION; e.gaxis.which = who; e.gaxis.axis = (Uint8)axis; e.gaxis.value = (Sint16)v; Qm_Event(&e, -1); }
static void KeyOf(int sym) { SDL_Event e; memset(&e, 0, sizeof e); e.type = SDL_KEYDOWN; e.key.key = sym; Qm_Event(&e, -1); }
#define LY SDL_CONTROLLER_AXIS_LEFTY
#define LX SDL_CONTROLLER_AXIS_LEFTX
static int Rows(void) { const int n = M.scr == SCR_MAIN ? M.sel[SCR_MAIN] : 90 + M.scr; M.scr = SCR_MAIN; M.sel[SCR_MAIN] = 0; Panel(600); M.sel[SCR_MAIN] = 0; return n; }
static void OnePush(void) {
  static const int shake[] = { 9000, 17000, 15800, 16300, 15500, 17500, 15000, 16100, 20000, 15900, 16200, 14000, 9000, 0 };
  M.scr = SCR_MAIN; M.sel[SCR_MAIN] = 0; Panel(600); int n;
  for (unsigned i = 0; i < sizeof shake / sizeof *shake; i++) { StickOf(1, LY, shake[i]); Panel(16); } n = Rows(); Check("one push of a trembling stick: rows moved", n == 1, n);
  StickOf(1, LY, 30000); Panel(16); KeyOf(SDLK_DOWN); Panel(100); StickOf(1, LY, 0); n = Rows(); Check("the stick, also sent as a key", n == 1, n);
  KeyOf(SDLK_DOWN); Panel(32); StickOf(1, LY, 30000); Panel(100); StickOf(1, LY, 0); n = Rows(); Check("the same, the key first", n == 1, n);
  StickOf(1, LY, 30000); Panel(16); PadOf(2, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown); Panel(80); PadOf(2, SDL_CONTROLLERBUTTONUP, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown); StickOf(1, LY, 0); n = Rows(); Check("the stick, also sent as a second controller's d-pad", n == 1, n);
  StickOf(1, LY, 30000); Panel(16); StickOf(2, LY, 30000); Panel(80); StickOf(1, LY, 0); Panel(16); StickOf(2, LY, 200); Panel(16); StickOf(2, LY, 0); n = Rows(); Check("two controllers with the same stick", n == 1, n);
  PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown); PadOf(2, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown); Panel(80); PadOf(1, SDL_CONTROLLERBUTTONUP, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown); PadOf(2, SDL_CONTROLLERBUTTONUP, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown); n = Rows(); Check("two controllers with the same d-pad", n == 1, n);
  StickOf(1, LY, 26000); StickOf(1, LX, 15000); StickOf(1, LX, 17000); Panel(80); StickOf(1, LX, 0); StickOf(1, LY, 0); n = Rows(); Check("down, leaning to the right: rows moved", n == 1, n);
  for (int i = 0; i < 3; i++) { StickOf(1, LY, 30000); Panel(60); StickOf(1, LY, 0); Panel(60); } n = Rows(); Check("three quick pushes", n == 3, n);
  for (int i = 0; i < 3; i++) { PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown); Panel(48); PadOf(1, SDL_CONTROLLERBUTTONUP, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown); Panel(48); } n = Rows(); Check("three quick presses of the d-pad", n == 3, n);
  StickOf(1, LY, 30000); Panel(1000); StickOf(1, LY, 0); n = M.sel[SCR_MAIN]; Rows(); Check("held for a second it still runs on", n >= 5, n);
  M.sel[SCR_MAIN] = MAIN_CONTROLS; PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_A, kGamepadBtn_A); Panel(16); KeyOf(SDLK_RETURN); n = M.scr == SCR_CONTROLS; Panel(400); Check("accept, also sent as Enter: one page on, not two", n, M.scr);
  PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_B, kGamepadBtn_B); Panel(16); KeyOf(SDLK_ESCAPE); n = M.open && M.scr == SCR_MAIN; Check("back, also sent as Esc: one page back", n, M.open); if (!M.open) Qm_Open(); Panel(600);
  Close(); Panel(600); Qm_Open(); Panel(16); KeyOf(SDLK_ESCAPE); Check("opened with a button that is also sent as Esc: stays open", M.open, M.open); if (!M.open) Qm_Open(); Panel(600);
}
static long Size(const char *p) { FILE *f = fopen(p, "rb"); if (!f) return -1; fseek(f, 0, SEEK_END); long n = ftell(f); fclose(f); return n; }
static void Full(int on) { struct rlimit r; getrlimit(RLIMIT_FSIZE, &r); r.rlim_cur = on ? 16 : r.rlim_max; setrlimit(RLIMIT_FSIZE, &r); }

int main(void) {
  static const char *const by[3] = { "d-pad", "stick", "keyboard" };
  char what[96];
  signal(SIGXFSZ, SIG_IGN);
  FILE *f = fopen("config.ini", "wb"); fputs("# mine\n[GamepadMap]\nControls = A, B\n[Sound]\nVolume = 40\n", f); fclose(f);
  Qm_Install(&kG); Qm_Open();
  Enter(SCR_GAME);
  for (int row = 0; row < 2; row++) for (int h = 0; h < 3; h++) {
    M.sel[SCR_GAME] = row; const int n = Hold(h);
    snprintf(what, sizeof what, "%s held 2 s with the %s: changes", row ? "a choice" : "a switch", by[h]); Check(what, n == 1, n);
  }
  M.scr = SCR_MAIN; M.sel[SCR_MAIN] = MAIN_VOLUME;
  for (int h = 0; h < 3; h++) { g_config.volume = 0; Hold(h); snprintf(what, sizeof what, "volume held 2 s with the %s: goes on to", by[h]); Check(what, g_config.volume > 50, g_config.volume); }
  M.sel[SCR_MAIN] = 0; Pad(SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown); Panel(700); Pad(SDL_CONTROLLERBUTTONUP, SDL_CONTROLLER_BUTTON_DPAD_DOWN, kGamepadBtn_DpadDown);
  Check("down held 0.7 s: rows moved", M.sel[SCR_MAIN] >= 4, M.sel[SCR_MAIN]);
  OnePush();
  t_page = 1; Qm_Open(); Panel(600); Check("SAVE STATES opened from outside, on SAVE", M.scr == SCR_STATES && M.sel[SCR_STATES] == STA_SAVE, M.scr); t_page = 0;
  Check("the slot is empty", !g_st.there && !g_st.pic, g_st.there);
  M.sel[SCR_STATES] = STA_LOAD; PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_A, kGamepadBtn_A); Panel(600); Check("an empty slot is not loaded, the menu stays", t_loads == -1 && M.open, t_loads);
  M.sel[SCR_STATES] = STA_SAVE; PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_A, kGamepadBtn_A); Panel(600); Check("saved: there, with picture and date", g_st.there && g_st.pic && strlen(g_st.when) == 16 && !strcmp(M.note, "SAVED"), g_st.there);
  Check("the picture is drawn", (L[(32 + 50) * LW + 114 + 60] & 0xFFFFFF) == 0x123456, (int)L[(32 + 50) * LW + 114 + 60]);
  remove("slot0.sav.thumb"); PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_A, kGamepadBtn_A); Panel(600); Check("saving over it asks first", M.armed && access("slot0.sav.thumb", F_OK) != 0, M.armed); PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_A, kGamepadBtn_A); Panel(600); Check("the second press replaces it", !M.armed && access("slot0.sav.thumb", F_OK) == 0, M.armed);
  M.sel[SCR_STATES] = STA_SLOT; Move(1, 0); Panel(100); Check("the next slot is empty", g_slot == 1 && !g_st.there, g_slot); Move(-1, 0); Panel(100);
  M.sel[SCR_STATES] = STA_LOAD; PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_A, kGamepadBtn_A); Panel(600); Check("loads slot 1 and closes the menu", t_loads == 0 && !M.open, t_loads);
  Qm_Open(); Panel(600); Check("opened as usual: the first page", M.scr == SCR_MAIN, M.scr);
  /* every page: no line runs into the line above the help text, or into the last line where there is no help */
  for (int scr = 0; scr < SCR_N; scr++) {
    int low = 0, w, h; M.scr = scr; M.sel[scr] = 0; Enter(scr); Qm_Panel(&w, &h);
    for (int i = 0; i < 32; i++) if (M.row_y[i] > low) low = M.row_y[i];
    char t[60]; snprintf(t, sizeof t, "page %d: its last line is whole", scr); Check(t, low + 8 <= (scr == SCR_KEYS || scr == SCR_PADS ? 199 : 174), low);
    if (getenv("MENU_PICTURES")) { snprintf(t, sizeof t, "page_%02d.ppm", scr); char q[600]; snprintf(q, sizeof q, "%s/%s", getenv("MENU_PICTURES"), t); FILE *f = fopen(q, "wb");
      if (f) { fprintf(f, "P6 %d %d 255\n", LW, LH); for (int i = 0; i < LW * LH; i++) { fputc(L[i] >> 16 & 255, f); fputc(L[i] >> 8 & 255, f); fputc(L[i] & 255, f); } fclose(f); } }
  }
  M.scr = SCR_MAIN; Panel(600);
#define TAP(tx, ty) { SDL_Event e; memset(&e, 0, sizeof e); e.type = SDL_EVENT_MOUSE_BUTTON_DOWN; e.button.button = SDL_BUTTON_LEFT; e.button.x = (tx); e.button.y = (ty); Qm_Event(&e, -1); Panel(600); }
  for (int r = 0; r < MainCount(); r++) if (MainId(r) == MAIN_CONTROLS) TAP(60, 31 + 14 * r + 4); Check("tapping CONTROLS opens it", M.scr == SCR_CONTROLS, M.scr);
  { const int was = g_config.gamepad_deadzone; TAP(230, 82 + 4); Check("tapping MENU ACCEPTS changes it", g_loweraccepts == 0 && M.sel[SCR_CONTROLS] == CTL_OK, g_loweraccepts); TAP(230, 82 + 4); (void)was; }
  TAP(60, 98 + 4); Check("tapping BACK goes back", M.scr == SCR_MAIN && g_loweraccepts == 1, M.scr);
  TAP(60, 5); Check("tapping the title does nothing", M.scr == SCR_MAIN && M.open, M.scr);
  M.scr = SCR_CONTROLS; M.sel[SCR_CONTROLS] = CTL_OK; Panel(600); PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_A, kGamepadBtn_A); Panel(600);
  Check("MENU ACCEPTS: the lower button changed it", Qm_LowerAccepts() == 0, Qm_LowerAccepts());
  PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_A, kGamepadBtn_A); Panel(600); Check("now the lower button goes back", M.scr == SCR_MAIN, M.scr);
  M.sel[SCR_MAIN] = MAIN_CONTROLS; PadOf(1, SDL_CONTROLLERBUTTONDOWN, SDL_CONTROLLER_BUTTON_B, kGamepadBtn_B); Panel(600); Check("and the right one accepts", M.scr == SCR_CONTROLS, M.scr);
  g_loweraccepts = 1; g_loaded = 0; Load(); Check("kept in the settings file", g_loweraccepts == 0, g_loweraccepts);
  g_loweraccepts = 1; M.scr = SCR_MAIN;

  Qm_Save(); PadSave(); WriteConfigFile("config.ini"); keybinds_save();
  const char *file[3] = { "menu.ini", "config.ini", "keybinds.ini" }; long before[3];
  for (int i = 0; i < 3; i++) { before[i] = Size(file[i]); snprintf(what, sizeof what, "%s written: bytes", file[i]); Check(what, before[i] > 30, (int)before[i]); }
  Full(1); Qm_Save(); keybinds_save(); PadSave(); Full(0);
  for (int i = 0; i < 3; i++) { const long n = Size(file[i]); snprintf(what, sizeof what, "%s after a save on a full disk: bytes", file[i]); Check(what, n == before[i], (int)n); }
  Full(1); WriteConfigFile("config.ini"); Full(0);
  Check("config.ini after the host's save on a full disk: bytes", Size("config.ini") == before[1], (int)Size("config.ini"));
  Check("nothing left behind", Size("menu.ini.new") < 0 && Size("config.ini.new") < 0 && Size("keybinds.ini.new") < 0, 0);
  g_config.volume = 35; WriteConfigFile("config.ini"); char *s = ReadAll("config.ini");
  Check("saving works again; own comment kept", s && strstr(s, "Volume = 35") && strstr(s, "# mine"), 0);
  printf(t_bad ? "%d WRONG\n" : "all as wanted\n", t_bad);
  return t_bad != 0;
}
