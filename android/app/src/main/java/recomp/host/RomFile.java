package recomp.host;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.Arrays;
import java.util.zip.CRC32;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

/*
 * Finds the game's ROM by its checksum: the file as it is, with the 512 bytes some copiers put in front, or either
 * of these inside a zip under any name. The approach is Quintet Enhanced Recomp's. Plain Java, tested by
 * tests/RomFileTest.java.
 */
final class RomFile {
    static final int MOST = 16 << 20;

    private RomFile() { }

    /* The bare ROM, or null when it is not in there. */
    static byte[] find(byte[] file, long crc) throws IOException {
        byte[] rom = match(file, crc);
        if (rom != null || !isZip(file)) return rom;
        try (ZipInputStream zip = new ZipInputStream(new ByteArrayInputStream(file))) {
            for (ZipEntry e; (e = zip.getNextEntry()) != null; ) {
                byte[] inside = e.isDirectory() ? null : readAll(zip);
                if (inside != null && (rom = match(inside, crc)) != null) return rom;
            }
        }
        return null;
    }

    static boolean isZip(byte[] d) { return d.length > 4 && d[0] == 'P' && d[1] == 'K' && d[2] < 9 && d[3] < 9; }

    private static byte[] match(byte[] d, long crc) {
        for (int skip = 0; skip <= 512 && skip < d.length; skip += 512) {
            CRC32 c = new CRC32();
            c.update(d, skip, d.length - skip);
            if (c.getValue() == crc) return skip == 0 ? d : Arrays.copyOfRange(d, skip, d.length);
        }
        return null;
    }

    /* null: longer than MOST */
    static byte[] readAll(InputStream in) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buf = new byte[65536];
        for (int n; (n = in.read(buf)) > 0; ) {
            if (out.size() + n > MOST) return null;
            out.write(buf, 0, n);
        }
        return out.toByteArray();
    }
}
