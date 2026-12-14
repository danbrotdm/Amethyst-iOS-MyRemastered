package net.kdt.patchjna;

import java.io.*;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.IllegalClassFormatException;
import java.lang.instrument.Instrumentation;
import java.security.ProtectionDomain;

public class PatchJNAAgent implements ClassFileTransformer {
    // Air on iOS has no desktop Window menu. Replace only the static, no-argument
    // menu action, not Cocoa itself or the platform checks used by JNA.
    // Keep this agent compatible with Java 8; do not depend on a private ASM API.
    private static void skip(DataInputStream in, int n) throws IOException {
        if (n < 0 || n > in.available() || in.skipBytes(n) != n) throw new EOFException();
    }

    private static byte[] withoutDesktopMenu(byte[] bytes) throws IOException {
        DataInputStream in = new DataInputStream(new ByteArrayInputStream(bytes));
        if (in.readInt() != 0xCAFEBABE) return null;
        skip(in, 4);
        String[] pool = new String[in.readUnsignedShort()];
        for (int i = 1; i < pool.length; i++) {
            switch (in.readUnsignedByte()) {
                case 1: pool[i] = in.readUTF(); break;
                case 5: case 6: skip(in, 8); i++; break;
                case 3: case 4: case 9: case 10: case 11: case 12:
                case 17: case 18: skip(in, 4); break;
                case 7: case 8: case 16: case 19: case 20: skip(in, 2); break;
                case 15: skip(in, 3); break;
                default: return null;
            }
        }
        skip(in, 6);
        skip(in, 2 * in.readUnsignedShort());
        // Fields and methods have the same attribute framing.
        for (int table = 0; table < 2; table++) {
            int members = in.readUnsignedShort();
            for (int i = 0; i < members; i++) {
                int flags = in.readUnsignedShort();
                String name = pool[in.readUnsignedShort()];
                String type = pool[in.readUnsignedShort()];
                boolean target = table == 1 && (flags & 8) != 0 &&
                    "disableCloseWindowMenuItem".equals(name) && "()V".equals(type);
                int attributes = in.readUnsignedShort();
                for (int a = 0; a < attributes; a++) {
                    String attribute = pool[in.readUnsignedShort()];
                    int length = in.readInt();
                    int prefix = bytes.length - in.available() - 4;
                    skip(in, length);
                    if (!target || !"Code".equals(attribute)) continue;
                    ByteArrayOutputStream buffer = new ByteArrayOutputStream(bytes.length);
                    DataOutputStream out = new DataOutputStream(buffer);
                    out.write(bytes, 0, prefix);
                    out.writeInt(13); // Code attribute length
                    out.writeShort(0); // max_stack
                    out.writeShort(0); // max_locals (static, no arguments)
                    out.writeInt(1);
                    out.writeByte(0xb1); // return
                    out.writeShort(0); // exception handlers
                    out.writeShort(0); // nested attributes
                    out.write(bytes, bytes.length - in.available(), in.available());
                    return buffer.toByteArray();
                }
            }
        }
        return null;
    }

    public byte[] transform(ClassLoader loader, String className, Class<?> classBeingRedefined,
    ProtectionDomain protectionDomain, byte[] classfileBuffer) throws IllegalClassFormatException {
        if ("com/mojang/blaze3d/platform/MacosUtil".equals(className)
                && Boolean.getBoolean("air.ios.skipDesktopMenu")) {
            try {
                byte[] result = withoutDesktopMenu(classfileBuffer);
                System.out.println("[AirPlatform] macOS menu action: " +
                    (result == null ? "unrecognized signature, unchanged" : "skipped on iOS"));
                return result;
            } catch (IOException | RuntimeException ex) {
                System.err.println("[AirPlatform] Unchanged MacosUtil: " + ex);
                return null;
            }
        }
        if (!"com/sun/jna/Platform".equals(className)) return null;
        try (InputStream in = PatchJNAAgent.class.getResourceAsStream("/com/sun/jna/Platform.class.patch")) {
            if (in == null) throw new FileNotFoundException("Missing iOS JNA platform resource");
            ByteArrayOutputStream output = new ByteArrayOutputStream();
            byte[] chunk = new byte[4096];
            int n;
            while ((n = in.read(chunk)) != -1) output.write(chunk, 0, n);
            return output.toByteArray();
        } catch (IOException ex) {
            System.err.println("[AirPlatform] JNA platform replacement failed: " + ex);
            return null;
        }
    }

    public static void premain(String args, Instrumentation instrumentation) {
        System.out.println("PatchJNAAgent: premain called");
        instrumentation.addTransformer(new PatchJNAAgent());
    }
}
