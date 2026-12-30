/* The native half of the Android shell (android/, recomp.host.GameActivity). Android builds only. */
#pragma once
void AndroidShell_Install(void);   /* before the host starts: the start window's file picker */
void AndroidShell_Frame(void);     /* once per simulated frame: the game is running */
