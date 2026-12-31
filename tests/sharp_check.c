/* Are the picture's pixels equally large on the screen? Needs no game and no window.
 *
 * Draws one-dot stripes the engine's way (sharp_scale.h), at the sizes of a 1280 x 800 screen, and
 * measures how many screen dots each column takes, blended seams counted by their share. Built and run by
 * scripts/check_sharp_scale.sh. */
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "desktop/sharp_scale.h"

enum { H = 224 };

static void Measure(SDL_Renderer *r, int w, int out_w, int out_h, int mode, double *least, double *most) {
    static uint32_t dots[H][400];
    SDL_Texture *t = SDL_CreateTexture(r, SDL_PIXELFORMAT_XRGB8888, SDL_TEXTUREACCESS_STATIC, w, H);
    SDL_Texture *screen = SDL_CreateTexture(r, SDL_PIXELFORMAT_XRGB8888, SDL_TEXTUREACCESS_TARGET, out_w, out_h);
    *least = 1e9;
    *most = 0;
    if (!t || !screen) { printf("no texture: %s\n", SDL_GetError()); exit(1); }
    snesrecomp_sdl_set_texture_linear(t, mode == 1);
    const SDL_Rect from = { 0, 0, w, H }, to = { 0, 0, out_w, out_h };
    for (int c = 8; c < w - 8; c++) {           /* one white column at a time, every eighth to keep it quick */
        if (c % 8) continue;
        for (int k = 0; k < 8; k++) {
            for (int y = 0; y < H; y++) for (int x = 0; x < w; x++) dots[y][x] = x == c + k ? 0xFFFFFFu : 0;
            SDL_UpdateTexture(t, NULL, dots, sizeof dots[0]);
            SDL_SetRenderTarget(r, screen);
            if (mode || !SharpScale_Draw(r, t, &from, &to)) snesrecomp_sdl_render_texture(r, t, &from, &to);
            SDL_Surface *s = SDL_RenderReadPixels(r, NULL);
            SDL_Surface *g = SDL_ConvertSurface(s, SDL_PIXELFORMAT_XRGB8888);
            const uint32_t *row = (const uint32_t *)((const uint8_t *)g->pixels + (out_h / 2) * g->pitch);
            double sum = 0;
            for (int x = 0; x < out_w; x++) sum += (row[x] & 255) / 255.0;
            if (sum < *least) *least = sum;
            if (sum > *most) *most = sum;
            SDL_DestroySurface(g);
            SDL_DestroySurface(s);
            if (c + k >= 64) goto done;
        }
    }
done:
    SDL_SetRenderTarget(r, NULL);
    SDL_DestroyTexture(t);
    SDL_DestroyTexture(screen);
}

int main(void) {
    static const struct { const char *what; int w, out_w, out_h; } kSizes[] = {
        { "4:3", 256, 1067, 800 }, { "16:10", 308, 1280, 800 }, { "16:9", 342, 1280, 720 },
        { "4:3, square pixels", 256, 914, 800 }, { "16:10, square pixels", 358, 1280, 800 }, { "16:9, square pixels", 398, 1280, 720 } };
    static const char *const kMode[] = { "sharp", "smooth", "before" };
    int bad = 0;
    double spread = 0;
    if (!SDL_Init(SDL_INIT_VIDEO)) { printf("no SDL: %s\n", SDL_GetError()); return 2; }
    SDL_Window *win = SDL_CreateWindow("t", 64, 64, SDL_WINDOW_HIDDEN);
    SDL_Renderer *r = win ? SDL_CreateRenderer(win, getenv("RENDERER")) : NULL;
    if (!r) { printf("no renderer: %s\n", SDL_GetError()); return 2; }
    printf("renderer %s\n", SDL_GetRendererName(r));
    for (int i = 0; i < 6; i++) for (int m = 0; m < 3; m++) {
        double least, most;
        Measure(r, kSizes[i].w, kSizes[i].out_w, kSizes[i].out_h, m, &least, &most);
        printf("  %-20s %-6s a column is %.2f to %.2f dots wide\n", kSizes[i].what, kMode[m], least, most);
        if (m == 0) spread = most - least;
        if (m == 1 && spread > most - least + 0.05) bad++;      /* as even as the smooth way, or it is no good */
    }
    printf(bad ? "FAIL: %d sizes with uneven columns\n" : "all sizes even\n", bad);
    return bad != 0;
}
