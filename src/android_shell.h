/* The native half of the Android shell (android/, recomp.host.GameActivity). Android builds only. */
#pragma once
#include "desktop/display_layout.h"
/* A phone held upright: the picture near the top, the buttons below it (PadLayout.java, the same numbers). */
void AndroidShell_Viewport(int frame_w, int frame_h, int drawable_w, int drawable_h, SnesDisplayViewport *viewport);
void AndroidShell_Install(void);   /* before the host starts: the start window's file picker */
void AndroidShell_Frame(void);     /* once per simulated frame: the game is running */
