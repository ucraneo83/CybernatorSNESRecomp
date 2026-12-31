package recomp.host;

import java.awt.*;
import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;

/** From ActRaiser 2 Enhanced (PolyForm Noncommercial 1.0.0). scripts/check_pad_layout.sh: on many screens every button must be on the screen, clear of the others and, upright, of the picture;
 *  a finger on it must press it and nothing else. */
public class PadLayoutTest {
    static int bad;

    static void no(int w, int h, String what) {
        if (bad++ < 20) System.out.println("BAD " + w + " x " + h + ": " + what);
    }

    static void check(int w, int h) {
        PadLayout p = new PadLayout(w, h);
        int n = PadLayout.BITS.length;
        float under = p.upright ? PadLayout.TOP * h + PadLayout.SHAPE * w : 0;
        for (int i = 0; i < n; i++) {
            String a = PadLayout.NAMES[i];
            if (p.x[i] - p.r[i] < 0 || p.x[i] + p.r[i] > w || p.y[i] - p.r[i] < 0 || p.y[i] + p.r[i] > h) no(w, h, a + " is not wholly on the screen");
            if (h - under > .2f * h && p.y[i] - p.r[i] < under) no(w, h, a + " covers the picture");
            if (p.at(p.x[i], p.y[i]) != PadLayout.BITS[i]) no(w, h, a + " pressed gives " + p.at(p.x[i], p.y[i]));
            if (Math.hypot(p.x[i] - p.padX, p.y[i] - p.padY) < p.r[i] + p.padR) no(w, h, a + " lies on the cross");
            for (int j = i + 1; j < n; j++)
                if (Math.hypot(p.x[i] - p.x[j], p.y[i] - p.y[j]) < p.r[i] + p.r[j]) no(w, h, a + " lies on " + PadLayout.NAMES[j]);
        }
        if (p.padX - p.padR < 0 || p.padY + p.padR > h || h - under > .2f * h && p.padY - p.padR < under) no(w, h, "the cross is not in its place");
        float side = (w - h / PadLayout.SHAPE) / 2f;          // sideways, from 16:9 on: SELECT, START and MENU beside the picture
        if (!p.upright && side >= .22f * h) for (int i : new int[] {6, 7, 8})
            if (p.x[i] + p.r[i] > side && p.x[i] - p.r[i] < w - side) no(w, h, PadLayout.NAMES[i] + " covers the picture");
        int[] dx = {1, 0, -1, 0}, dy = {0, 1, 0, -1}, want = {PadLayout.RIGHT, PadLayout.DOWN, PadLayout.LEFT, PadLayout.UP};
        for (int i = 0; i < 4; i++)
            if (p.at(p.padX + dx[i] * p.padR * .8f, p.padY + dy[i] * p.padR * .8f) != want[i]) no(w, h, "direction " + i);
    }

    /** With the settings menu open: its buttons apart and on the screen; beside the picture where the screen is wide enough. */
    static void menu(int w, int h) {
        PadLayout p = new PadLayout(w, h, true);
        if (p.upright) return;                                // as in the game
        float side = (w - h / PadLayout.SHAPE) / 2f;
        int there = 0;
        for (int i = 0; i < PadLayout.BITS.length; i++) {
            if (p.r[i] == 0) continue;
            there |= PadLayout.BITS[i];
            String a = PadLayout.NAMES[i] + " (menu)";
            if (p.x[i] - p.r[i] < 0 || p.x[i] + p.r[i] > w || p.y[i] - p.r[i] < 0 || p.y[i] + p.r[i] > h) no(w, h, a + " is not wholly on the screen");
            if (side >= .27f * h && p.x[i] + p.r[i] > side && p.x[i] - p.r[i] < w - side) no(w, h, a + " covers the menu");
            if (p.at(p.x[i], p.y[i]) != PadLayout.BITS[i]) no(w, h, a + " pressed gives " + p.at(p.x[i], p.y[i]));
            if (Math.hypot(p.x[i] - p.padX, p.y[i] - p.padY) < p.r[i] + p.padR) no(w, h, a + " lies on the cross");
            for (int j = i + 1; j < PadLayout.BITS.length; j++)
                if (p.r[j] > 0 && Math.hypot(p.x[i] - p.x[j], p.y[i] - p.y[j]) < p.r[i] + p.r[j]) no(w, h, a + " lies on " + PadLayout.NAMES[j]);
        }
        if (there != (PadLayout.A | PadLayout.B | PadLayout.MENU)) no(w, h, "menu buttons " + there);
        if (p.padX - p.padR < 0 || p.padY + p.padR > h || side >= .27f * h && p.padX + p.padR > side) no(w, h, "the cross (menu) is not in its place");
    }

    static void draw(int w, int h, String file) throws Exception {
        PadLayout p = new PadLayout(w, h);
        BufferedImage m = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = m.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setColor(new Color(40, 70, 60));
        if (p.upright) g.fillRect(0, (int) (PadLayout.TOP * h), w, (int) (PadLayout.SHAPE * w));
        else g.fillRect((int) (w - h / .75) / 2, 0, (int) (h / .75), h);
        disc(g, p.padX, p.padY, p.padR, "");
        for (int i = 0; i < 4; i++) disc(g, p.padX + p.padR * .62f * (float) Math.cos(i * Math.PI / 2), p.padY + p.padR * .62f * (float) Math.sin(i * Math.PI / 2), p.padR * .3f, "");
        for (int i = 0; i < PadLayout.BITS.length; i++) disc(g, p.x[i], p.y[i], p.r[i], PadLayout.NAMES[i]);
        ImageIO.write(m, "png", new File(file));
    }

    static void disc(Graphics2D g, float x, float y, float r, String name) {
        g.setColor(new Color(255, 255, 255, 50));
        g.fillOval((int) (x - r), (int) (y - r), (int) (2 * r), (int) (2 * r));
        g.setColor(new Color(255, 255, 255, 170));
        g.setStroke(new BasicStroke(3));
        g.drawOval((int) (x - r), (int) (y - r), (int) (2 * r), (int) (2 * r));
        g.setFont(new Font(Font.SANS_SERIF, Font.PLAIN, (int) (r * (name.length() > 1 ? .46 : .75))));
        FontMetrics f = g.getFontMetrics();
        g.drawString(name, x - f.stringWidth(name) / 2f, y + (f.getAscent() - f.getDescent()) / 2f);
    }

    public static void main(String[] a) throws Exception {
        int[][] real = {{1080, 2340}, {1080, 2400}, {1440, 3200}, {720, 1600}, {1080, 1920}, {1600, 2560}, {1536, 2048}, {1812, 2176}, {1768, 2208}, {904, 2316}};
        int n = 0;
        for (int[] s : real) { menu(s[0], s[1]); menu(s[1], s[0]); }
        for (int w = 500; w <= 2600; w += 50) for (int h = 500; h <= 2600; h += 50) menu(w, h);
        for (int[] s : real) { check(s[0], s[1]); check(s[1], s[0]); n += 2; }
        for (int w = 500; w <= 2600; w += 50) for (int h = 500; h <= 2600; h += 50) { check(w, h); n++; }
        for (int i = 0; i + 1 < a.length; i += 2) { String[] s = a[i].split("x"); draw(Integer.parseInt(s[0]), Integer.parseInt(s[1]), a[i + 1]); }
        System.out.println(n + " screens, " + (bad == 0 ? "every button in its place" : bad + " BAD"));
        System.exit(bad == 0 ? 0 : 1);
    }
}
