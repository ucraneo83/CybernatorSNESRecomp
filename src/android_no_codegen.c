/* Android has no compiler to rebuild the game with, and the release is interpreter-only anyway: the start window's
 * "Generate & rebuild" is not offered. Stands in for snesrecomp/host/snesrecomp_codegen_host.c. */
#include "snesrecomp_codegen_host.h"

#include <stdlib.h>

void snesrecomp_codegen_host_apply(RecompLauncherCGameInfo *gi, const SnesrecompCodegenHostConfig *cfg)
{ (void)gi; (void)cfg; }
int snesrecomp_codegen_host_sources_missing(const SnesrecompCodegenHostConfig *cfg) { (void)cfg; return 0; }
void snesrecomp_codegen_host_relaunch_or_exit(const char *rom_path) { (void)rom_path; exit(0); }
void snesrecomp_codegen_host_autowire(RecompLauncherCGameInfo *gi, const char *name) { (void)gi; (void)name; }
