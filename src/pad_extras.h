/* Controller help this project adds to the framework's host. */
#pragma once
struct SDL_Window;

/* Host hook attach_window, after the start window and before controllers are opened. On Android any connected
 * controller plays: the start window ties player 1 to one device, or to the keyboard, and the host then ignores every
 * other controller. Elsewhere the player's choice stands. */
void PadExtras_BeforeControllers(struct SDL_Window *window);

/* Once per simulated frame: Select + Start held for a second opens the settings menu too, for controllers without
 * stick buttons (the same as in U.N. Squadron Recomp). */
void PadExtras_Frame(void);
