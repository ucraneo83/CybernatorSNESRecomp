#pragma once
#include <stdio.h>
#include "quintet_menu.h"

enum { kGodModeItemCount = 1 };
extern const QmItem kGodModeItems[kGodModeItemCount];

void GodMode_BeforeFrame(void);
int  GodMode_IniKey(const char *key, int value);
void GodMode_IniWrite(FILE *f);
