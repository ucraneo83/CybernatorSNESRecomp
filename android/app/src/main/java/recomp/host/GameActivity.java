package recomp.host;

import android.app.Activity;
import android.content.Intent;
import android.content.res.AssetManager;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.OpenableColumns;
import android.util.Log;
import android.view.InputDevice;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Toast;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.concurrent.CountDownLatch;

import org.libsdl.app.SDLActivity;
import org.libsdl.app.SDLControllerManager;

/*
 * The Android shell around the game (libmain.so, SDL3 linked into it).
 *
 * The game keeps its files in the app's private folder. The start window's fonts and pictures travel in the APK
 * and are copied there once per version. The player's ROM comes through Android's own document picker and is
 * copied into roms/, also out of a zip (RomFile); the APK holds none. Native side: src/android_shell.c.
 */
public class GameActivity extends SDLActivity {
    private static final String TAG = "recomp";
    private static final int PICK = 0x5243;

    /* What the native side is doing, see AndroidShell_* */
    static final int STATE_LAUNCHER = 0, STATE_GAME = 1, STATE_MENU = 2, STATE_WAITS_FOR_KEY = 3;
    static native int nativeState();
    static native void nativeButtons(int pad);

    private final Handler handler = new Handler(Looper.getMainLooper());
    private TouchPad pad;
    private volatile Uri picked;
    private volatile CountDownLatch pickDone;

    @Override
    protected String[] getLibraries() {
        return new String[] { "main" };
    }

    @Override
    protected void onCreate(Bundle state) {
        installAssets();
        super.onCreate(state);
        if (mBrokenLibraries || mLayout == null) return;
        pad = new TouchPad(this);
        pad.setVisibility(View.GONE);
        mLayout.addView(pad, new ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT,
                                                        ViewGroup.LayoutParams.MATCH_PARENT));
    }

    /* The on-screen pad shows while the game runs and no controller is connected. */
    private final Runnable watch = new Runnable() {
        @Override
        public void run() {
            int now = nativeState();
            pad.setMenu(now >= STATE_MENU);
            pad.show(now != STATE_LAUNCHER && !controllerConnected());
            handler.postDelayed(this, 200);
        }
    };

    @Override
    protected void onResume() {
        super.onResume();
        if (pad != null) handler.post(watch);
    }

    @Override
    protected void onPause() {
        handler.removeCallbacks(watch);
        if (pad != null) pad.release();
        super.onPause();
    }

    /* SDL starts the game only once per process: without this, the next start after quitting would close at once.
     * The process ends only when the game's thread has, so nothing is cut off while it is being written. */
    @Override
    protected void onDestroy() {
        CountDownLatch waiting = pickDone;
        if (waiting != null) waiting.countDown();       /* closed while the file chooser was open */
        Thread game = mSDLThread;
        super.onDestroy();
        if (isFinishing() && (game == null || !game.isAlive())) System.exit(0);
    }

    /* Android's Back opens the settings menu, and goes back inside it: with a controller connected the pad on the
     * screen, and its MENU button, are hidden. A controller's own Back button stays its Select. SDL would swallow the
     * key, so it is taken here. */
    @Override
    public boolean dispatchKeyEvent(KeyEvent e) {
        if (e.getKeyCode() == KeyEvent.KEYCODE_BACK && pad != null
                && !SDLControllerManager.isDeviceSDLJoystick(e.getDeviceId())) {
            int now = nativeState();
            if (now != STATE_LAUNCHER) {
                if (e.getAction() == KeyEvent.ACTION_UP && !e.isCanceled()) {
                    int key = now >= STATE_MENU ? KeyEvent.KEYCODE_ESCAPE : KeyEvent.KEYCODE_INSERT;
                    onNativeKeyDown(key);
                    onNativeKeyUp(key);
                }
                return true;
            }
        }
        return super.dispatchKeyEvent(e);
    }

    private static boolean controllerConnected() {
        for (int id : InputDevice.getDeviceIds()) {
            InputDevice d = InputDevice.getDevice(id);
            if (d == null || d.isVirtual()) continue;
            if ((d.getSources() & InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD
                    && d.hasKeys(KeyEvent.KEYCODE_BUTTON_A)[0]) return true;
        }
        return false;
    }

    /* Called on the game's thread, which waits: the path of the app's own copy, null when nothing was chosen. */
    @SuppressWarnings("unused")
    public String pickFile() {
        final CountDownLatch done = new CountDownLatch(1);
        picked = null;
        pickDone = done;
        runOnUiThread(() -> {
            Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT);
            i.addCategory(Intent.CATEGORY_OPENABLE);
            i.setType("*/*");
            try {
                startActivityForResult(i, PICK);
            } catch (Exception e) {
                Log.w(TAG, "no document picker: " + e);
                done.countDown();
            }
        });
        try {
            done.await();
        } catch (InterruptedException e) {
            return null;
        }
        Uri uri = picked;
        return uri == null ? null : copyIn(uri);
    }

    @Override
    protected void onActivityResult(int request, int result, Intent data) {
        if (request != PICK) {
            super.onActivityResult(request, result, data);
            return;
        }
        if (result == Activity.RESULT_OK && data != null) picked = data.getData();
        CountDownLatch done = pickDone;
        if (done != null) done.countDown();
    }

    private String copyIn(Uri uri) {
        String name = null;
        try (Cursor c = getContentResolver().query(uri, new String[] { OpenableColumns.DISPLAY_NAME },
                                                   null, null, null)) {
            if (c != null && c.moveToFirst()) name = c.getString(0);
        } catch (Exception e) {
            Log.w(TAG, "name of the chosen file: " + e);
        }
        if (name == null || name.isEmpty()) name = "game.sfc";
        name = name.replaceAll("[^A-Za-z0-9 ._()\\[\\]!-]", "_");
        if (name.startsWith(".")) name = "_" + name;
        byte[] data;
        try (InputStream in = getContentResolver().openInputStream(uri)) {
            data = in == null ? null : RomFile.readAll(in);
            if (data == null) return refuse("This file is too large.");
            byte[] rom = RomFile.find(data, Long.parseLong(getString(R.string.rom_crc), 16));
            if (rom != null) {
                data = rom;
                name = getString(R.string.rom_name);
            } else if (RomFile.isZip(data) && name.toLowerCase(java.util.Locale.ROOT).endsWith(".zip")) {
                return refuse("This zip does not contain " + getString(R.string.rom_name) + ", CRC32 "
                              + getString(R.string.rom_crc) + ".");
            }
        } catch (Exception e) {
            Log.w(TAG, "reading the chosen file: " + e);
            return refuse("The file could not be read.");
        }
        /* Anything else goes on as it is: the start window says what is wrong with a ROM, and mods are chosen here too. */
        File dir = new File(getFilesDir(), "roms");
        dir.mkdirs();
        File part = new File(dir, "incoming.part"), out = new File(dir, name);
        try (FileOutputStream o = new FileOutputStream(part)) {
            o.write(data);
            o.getFD().sync();
        } catch (IOException e) {
            Log.w(TAG, "storing the chosen file: " + e);
            part.delete();
            return refuse("The file could not be stored.");
        }
        return part.renameTo(out) ? out.getAbsolutePath() : null;
    }

    private String refuse(String why) {
        runOnUiThread(() -> Toast.makeText(this, why, Toast.LENGTH_LONG).show());
        return null;
    }

    private static void copy(InputStream in, File to) throws IOException {
        try (OutputStream out = new FileOutputStream(to)) {
            byte[] buf = new byte[65536];
            for (int n; (n = in.read(buf)) > 0; ) out.write(buf, 0, n);
        }
    }

    private void installAssets() {
        File root = getFilesDir(), mark = new File(root, ".installed");
        String version;
        try {
            version = Long.toString(getPackageManager().getPackageInfo(getPackageName(), 0).lastUpdateTime);
        } catch (Exception e) {
            version = "?";
        }
        if (version.equals(readAll(mark))) return;
        try {
            for (String top : new String[] { "assets", "mods", "licenses" })
                copyTree(getAssets(), top, new File(root, top));
            try (OutputStream out = new FileOutputStream(mark)) {
                out.write(version.getBytes("UTF-8"));
            }
        } catch (IOException e) {
            Log.e(TAG, "installing the start window's files: " + e);
        }
    }

    private static void copyTree(AssetManager am, String path, File to) throws IOException {
        String[] children = am.list(path);
        if (children != null && children.length > 0) {
            to.mkdirs();
            for (String c : children) copyTree(am, path + "/" + c, new File(to, c));
            return;
        }
        try (InputStream in = am.open(path)) {
            copy(in, to);
        } catch (java.io.FileNotFoundException e) {
            /* a folder this title does not have */
        }
    }

    private static String readAll(File f) {
        try (InputStream in = new FileInputStream(f)) {
            byte[] b = new byte[64];
            int n = in.read(b);
            return n > 0 ? new String(b, 0, n, "UTF-8") : "";
        } catch (IOException e) {
            return "";
        }
    }
}
