/* Test only (-DCYB_PAD_TEST=ON, never in a release): a virtual controller works the game and the menu. */
#pragma once
#include <stdint.h>
void PadTest_Tick(void);
const uint32_t *PadTest_Panel(int *w, int *h);
