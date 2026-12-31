#pragma once
/* Widescreen (widescreen_view.c): off by default; settings menu, WIDESCREEN page. */
#include <stdio.h>

void Widescreen_BeforeDraw(void);
void Widescreen_Forget(void);          /* a loaded state: what was seen before is of another moment */
void Widescreen_PrepareFrame(int drawable_w, int drawable_h, int *frame_w, int *frame_h);
int  Widescreen_WindowBaseWidth(int frame_w);
int  Widescreen_Get(void);
void Widescreen_Set(int on);
int  Widescreen_IniKey(const char *key, int value);
void Widescreen_IniWrite(FILE *f);
