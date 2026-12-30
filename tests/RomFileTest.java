package recomp.host;

import java.io.ByteArrayOutputStream;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.Arrays;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

/* java -cp OUT recomp.host.RomFileTest ROM CRC   (scripts/verify_rom_picker.sh) */
public class RomFileTest {
    static int bad;

    static void check(String what, byte[] got, byte[] want) {
        boolean ok = want == null ? got == null : Arrays.equals(got, want);
        System.out.println((ok ? "ok   " : "FAIL ") + what);
        if (!ok) bad++;
    }

    static byte[] zip(Object... nameAndData) throws Exception {
        ByteArrayOutputStream b = new ByteArrayOutputStream();
        try (ZipOutputStream z = new ZipOutputStream(b)) {
            for (int i = 0; i < nameAndData.length; i += 2) {
                z.putNextEntry(new ZipEntry((String) nameAndData[i]));
                if (nameAndData[i + 1] != null) z.write((byte[]) nameAndData[i + 1]);
                z.closeEntry();
            }
        }
        return b.toByteArray();
    }

    public static void main(String[] a) throws Exception {
        byte[] rom = Files.readAllBytes(Paths.get(a[0]));
        long crc = Long.parseLong(a[1], 16);
        byte[] headed = new byte[rom.length + 512];
        System.arraycopy(rom, 0, headed, 512, rom.length);
        byte[] wrong = rom.clone();
        wrong[1000] ^= 1;
        byte[] text = "read me".getBytes("US-ASCII");
        check("bare ROM", RomFile.find(rom, crc), rom);
        check("with a copier header", RomFile.find(headed, crc), rom);
        check("in a zip", RomFile.find(zip("Game (USA).sfc", rom), crc), rom);
        check("in a zip, after other files, in a folder, odd name",
              RomFile.find(zip("readme.txt", text, "roms/", null, "roms/wrong.sfc", wrong, "roms/x.bin", rom), crc), rom);
        check("with a header in a zip", RomFile.find(zip("game.smc", headed), crc), rom);
        check("after an entry that is too large",
              RomFile.find(zip("huge.bin", new byte[RomFile.MOST + 1], "game.sfc", rom), crc), rom);
        check("one byte changed: refused", RomFile.find(wrong, crc), null);
        check("zip without the ROM: refused", RomFile.find(zip("readme.txt", text, "wrong.sfc", wrong), crc), null);
        check("empty file: refused", RomFile.find(new byte[0], crc), null);
        check("short file: refused", RomFile.find(text, crc), null);
        System.out.println(bad == 0 ? "PASS" : "FAILED " + bad);
        System.exit(bad == 0 ? 0 : 1);
    }
}
