package recomp.host;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;

import org.libsdl.app.SDLActivity;

/*
 * On-screen SNES pad, placed by PadLayout and drawn as in ActRaiser 2 Enhanced. In the game it hands over the pad's bits;
 * the settings menu listens to keys, so there it sends the arrows, Enter (A) and Escape (B). A touch beside the buttons
 * goes to the menu as a click: its lines can be tapped (from Quintet Enhanced Recomp).
 */
final class TouchPad extends View {
    private static final int B = PadLayout.B, START = PadLayout.START, UP = PadLayout.UP, DOWN = PadLayout.DOWN,
                             LEFT = PadLayout.LEFT, RIGHT = PadLayout.RIGHT, A = PadLayout.A, MENU = PadLayout.MENU;
    private static final int[][] MENU_KEYS = {
        { UP, KeyEvent.KEYCODE_DPAD_UP }, { DOWN, KeyEvent.KEYCODE_DPAD_DOWN },
        { LEFT, KeyEvent.KEYCODE_DPAD_LEFT }, { RIGHT, KeyEvent.KEYCODE_DPAD_RIGHT },
        { A, KeyEvent.KEYCODE_ENTER }, { START, KeyEvent.KEYCODE_ENTER }, { B, KeyEvent.KEYCODE_ESCAPE },
    };

    private PadLayout layout = new PadLayout(1, 1);
    private final Paint fill = new Paint(Paint.ANTI_ALIAS_FLAG), line = new Paint(Paint.ANTI_ALIAS_FLAG),
                        text = new Paint(Paint.ANTI_ALIAS_FLAG);
    private int held, spent, oneWay;
    private boolean menu, tapping;

    TouchPad(Context c) {
        super(c);
        text.setTextAlign(Paint.Align.CENTER);
        text.setColor(0xC0FFFFFF);
        line.setStyle(Paint.Style.STROKE);
        line.setColor(0x90FFFFFF);
    }

    void show(boolean on) {
        int v = on ? VISIBLE : GONE;
        if (v == getVisibility()) return;
        if (!on) release();
        setVisibility(v);
    }

    void setMenu(boolean on) {
        if (on == menu) return;
        release();          /* nothing stays held across the change */
        menu = on;
        place(getWidth(), getHeight());
    }

    /* Lets go of everything. A finger still down counts again only once it has left its button: MENU held a little longer
     * would close the menu it has just opened. */
    void release() {
        spent |= held;
        oneWay = 0;
        set(0);
    }

    private void place(int w, int h) {
        layout = new PadLayout(Math.max(w, 1), Math.max(h, 1), menu);
        invalidate();
    }

    @Override
    protected void onSizeChanged(int w, int h, int ow, int oh) {
        release();          /* turned while a button was held */
        place(w, h);
    }

    @Override
    protected void onDraw(Canvas c) {
        PadLayout p = layout;
        line.setStrokeWidth(p.unit * 0.004f);
        disc(c, p.padX, p.padY, p.padR, false);
        int[] way = { RIGHT, DOWN, LEFT, UP };
        for (int i = 0; i < 4; i++)
            disc(c, p.padX + p.padR * 0.62f * (float) Math.cos(i * Math.PI / 2),
                 p.padY + p.padR * 0.62f * (float) Math.sin(i * Math.PI / 2), p.padR * 0.30f, (held & way[i]) != 0);
        for (int i = 0; i < PadLayout.BITS.length; i++) {
            if (p.r[i] == 0) continue;
            String name = PadLayout.NAMES[i];
            disc(c, p.x[i], p.y[i], p.r[i], (held & PadLayout.BITS[i]) != 0);
            text.setTextSize(p.r[i] * (name.length() > 1 ? 0.46f : 0.75f));
            c.drawText(name, p.x[i], p.y[i] - (text.ascent() + text.descent()) / 2f, text);
        }
    }

    private void disc(Canvas c, float x, float y, float r, boolean on) {
        fill.setColor(on ? 0x70FFFFFF : 0x28FFFFFF);
        c.drawCircle(x, y, r, fill);
        c.drawCircle(x, y, r, line);
    }

    @Override
    public boolean onTouchEvent(MotionEvent e) {
        int action = e.getActionMasked(), now = 0;
        if (action == MotionEvent.ACTION_DOWN) {
            spent = oneWay = 0;
            tapping = menu && layout.at(e.getX(), e.getY()) == 0
                      && Math.hypot(e.getX() - layout.padX, e.getY() - layout.padY) > layout.padR;
            if (tapping) SDLActivity.onNativeMouse(MotionEvent.BUTTON_PRIMARY, MotionEvent.ACTION_DOWN, e.getX(), e.getY(), false);
        }
        if (action == MotionEvent.ACTION_CANCEL || action == MotionEvent.ACTION_UP) {
            if (tapping) SDLActivity.onNativeMouse(0, MotionEvent.ACTION_UP, e.getX(), e.getY(), false);
            tapping = false;
            release();
            spent = 0;
            return true;
        }
        if (tapping) return true;
        for (int i = 0; i < e.getPointerCount(); i++)
            if (action != MotionEvent.ACTION_POINTER_UP || i != e.getActionIndex()) now |= layout.at(e.getX(i), e.getY(i));
        int cross = now & (UP | DOWN | LEFT | RIGHT);
        if (cross == 0) {
            oneWay = 0;
        } else if (menu) {      /* a finger is never quite still: one direction until it leaves the cross */
            if (oneWay == 0 && (cross & (cross - 1)) == 0) oneWay = cross;
            now = now & ~(UP | DOWN | LEFT | RIGHT) | oneWay;
        }
        spent &= now;
        set(now & ~spent);
        return true;
    }

    private void set(int now) {
        int changed = now ^ held;
        if (changed == 0) return;
        held = now;
        if ((changed & MENU) != 0) key(KeyEvent.KEYCODE_INSERT, (now & MENU) != 0);
        if (menu) {
            for (int[] k : MENU_KEYS) if ((changed & k[0]) != 0) key(k[1], (now & k[0]) != 0);
        } else {
            GameActivity.nativeButtons(now & 0xfff);
        }
        invalidate();
    }

    private static void key(int code, boolean down) {
        /* While the keyboard page waits for a key, a touch must not become that key; Escape (B) cancels. */
        if (down && code != KeyEvent.KEYCODE_ESCAPE && GameActivity.nativeState() == GameActivity.STATE_WAITS_FOR_KEY)
            return;
        if (down) SDLActivity.onNativeKeyDown(code);
        else SDLActivity.onNativeKeyUp(code);
    }
}
