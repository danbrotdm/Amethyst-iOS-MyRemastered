"""Exercise the real transformer with a synthetic desktop menu, not game binaries."""
from pathlib import Path
import subprocess, tempfile, shutil
root = Path(__file__).resolve().parents[1]
agent = root / 'JavaApp/src/patchjna_agent/net/kdt/patchjna/PatchJNAAgent.java'
launcher = (root / 'Natives/JavaLauncher.m').read_text()
assert 'PUSH_MARGV_LITERAL("-Dair.ios.skipDesktopMenu=true")' in launcher
assert 'gameVersion isEqualToString:@"26.4"' in launcher
with tempfile.TemporaryDirectory() as folder:
    src = Path(folder) / 'Check.java'
    src.write_text("""
import net.kdt.patchjna.PatchJNAAgent;
import java.nio.file.*;
class Desktop {
    public static final long TEST = 9999999999L;
    public static void disableCloseWindowMenuItem() { throw new AssertionError(); }
    public static int disableCloseWindowMenuItem(int x) { return x + 1; }
    public static int other() { return 42; }
}
public class Check extends ClassLoader {
    public static void main(String[] args) throws Exception {
        byte[] data = Files.readAllBytes(Paths.get(args[0]));
        PatchJNAAgent a = new PatchJNAAgent();
        String target = "com/mojang/blaze3d/platform/MacosUtil";
        if (a.transform(null,target,null,null,data) != null) throw new AssertionError();
        System.setProperty("air.ios.skipDesktopMenu","true");
        if (a.transform(null,"unrelated",null,null,data) != null) throw new AssertionError();
        if (a.transform(null,null,null,null,data) != null) throw new AssertionError();
        byte[] out = a.transform(null,target,null,null,data);
        Class<?> c = new Check().defineClass(null,out,0,out.length);
        java.lang.reflect.Method menu = c.getDeclaredMethod("disableCloseWindowMenuItem");
        menu.setAccessible(true);
        menu.invoke(null);
        java.lang.reflect.Method over = c.getDeclaredMethod("disableCloseWindowMenuItem",int.class);
        over.setAccessible(true);
        if (!over.invoke(null,5).equals(6)) throw new AssertionError();
        java.lang.reflect.Method other = c.getDeclaredMethod("other");
        other.setAccessible(true);
        if (!other.invoke(null).equals(42)) throw new AssertionError();
    }
}
""")
    compiler = ['javac'] if shutil.which('javac') else ['java','com.sun.tools.javac.Main']
    subprocess.run(compiler + ['-d',folder,str(agent),str(src)],check=True)
    subprocess.run(['java','-Xverify:all','-cp',folder,'Check',str(Path(folder)/'Desktop.class')],check=True)
