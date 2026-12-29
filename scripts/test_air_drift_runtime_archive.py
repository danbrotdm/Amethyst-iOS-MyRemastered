"""Run actual C tar extractor against disposable valid and hostile archives."""
from pathlib import Path
import io, os, subprocess, tarfile, tempfile, lzma, ctypes.util, sys
root=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as tmp:
    t=Path(tmp); source=t/'runner.c'; source.write_text('''
#include "DriftRuntimeArchive.h"
#include <stdio.h>
#include <stdlib.h>
static int reader(void*ctx,void*b,size_t n){return fread(b,1,n,(FILE*)ctx)==n;}
int main(int argc,char**argv){if(argc<4)return 2;FILE*f=fopen(argv[1],"rb");if(!f)return 2;char err[512]={0};int ok=DriftExtractRuntimeTar(argv[2],reader,NULL,f,strtoull(argv[3],NULL,10),err,sizeof err);fclose(f);if(!ok)fprintf(stderr,"%s\\n",err);return ok?0:1;}
''')
    exe=t/'runner'
    subprocess.run([os.environ.get('CC','cc'),'-std=c11','-Wall','-Wextra','-Werror','-I',str(root/'Natives'),str(source),str(root/'Natives/DriftRuntimeArchive.c'),'-o',str(exe)],check=True)
    def archive(name, entries, fmt=tarfile.PAX_FORMAT):
        p=t/(name+'.tar')
        with tarfile.open(p,'w',format=fmt) as a:
            for path,typ,body in entries:
                h=tarfile.TarInfo(path);h.mode=0o755
                if typ=='file':h.size=len(body);a.addfile(h,io.BytesIO(body))
                elif typ=='dir':h.type=tarfile.DIRTYPE;a.addfile(h)
                else:h.type=tarfile.SYMTYPE if typ=='sym' else tarfile.LNKTYPE;h.linkname=body;a.addfile(h)
        return p
    def run(name,entries,ok,limit=1000000,fmt=tarfile.PAX_FORMAT,truncate=False):
        p=archive(name,entries,fmt);dest=t/(name+'-stage');dest.mkdir()
        if truncate:p.write_bytes(p.read_bytes()[:600])
        got=subprocess.run([str(exe),str(p),str(dest),str(limit)],capture_output=True)
        assert (got.returncode==0)==ok,(name,got.stderr.decode())
        return dest
    jre=[('java/lib/server/libjvm.dylib','file',b'fixture'),('java/release','file',b'JAVA_VERSION="21.0.1"'),('java/lib/link','sym','server/libjvm.dylib'),('java/lib/copy','hard','java/lib/server/libjvm.dylib')]
    d=run('valid',jre,True)
    assert (d/'java/lib/link').read_bytes()==b'fixture' and (d/'java/lib/copy').read_bytes()==b'fixture'
    long='java/'+('very-long-name-'*14)+'file'
    assert (run('pax',[(long,'file',b'long')],True)/long).read_bytes()==b'long'
    assert (run('gnu',[(long,'file',b'long')],True,fmt=tarfile.GNU_FORMAT)/long).read_bytes()==b'long'
    run('traversal',[('../outside','file',b'bad')],False)
    run('absolute',[('/tmp/drift-runtime-test-must-not-exist','file',b'bad')],False)
    run('symlink_escape',[('bad','sym','../outside')],False)
    run('symlink_parent',[('bad','sym','dir'),('bad/write','file',b'bad')],False)
    run('hardlink_escape',[('bad','hard','../outside')],False)
    run('duplicate',[('a','file',b'1'),('a','file',b'2')],False)
    run('dangling',[('broken','sym','missing')],False)
    run('limit',[('large','file',b'x'*1024)],False,limit=100)
    run('truncated',[('file','file',b'x'*1024)],False,truncate=True)
    assert not (t/'outside').exists() and not Path('/tmp/drift-runtime-test-must-not-exist').exists()
    # Linux has the same liblzma ABI and bundled headers used by the iOS build.
    lib=ctypes.util.find_library('lzma')
    if sys.platform.startswith('linux') and lib:
        sx=t/'xz_runner.c';sx.write_text("""
#include "DriftRuntimeXZ.h"
#include <stdio.h>
int main(int argc,char**argv){if(argc!=3)return 2;char e[512]={0};int ok=DriftExtractRuntimeXZ(argv[1],argv[2],1000000,NULL,NULL,NULL,e,sizeof e);if(!ok)fprintf(stderr,"%s\\n",e);return ok?0:1;}
""")
        x=t/'xz_runner'
        subprocess.run([os.environ.get('CC','cc'),'-std=c11','-Wall','-Wextra','-Werror','-I',str(root/'Natives'),'-I',str(root/'Natives/external/lzma'),str(sx),str(root/'Natives/DriftRuntimeArchive.c'),str(root/'Natives/DriftRuntimeXZ.c'),'-Wl,-l:'+lib,'-o',str(x)],check=True)
        tar=archive('xz-test',jre).read_bytes();compressed=lzma.compress(tar)
        for tag,content,ok in [('good',compressed,True),('cut',compressed[:-12],False),('tail',lzma.compress(tar+b'nonzero'),False)]:
            path=t/(tag+'.tar.xz');path.write_bytes(content);dest=t/(tag+'-xz-stage');dest.mkdir()
            result=subprocess.run([str(x),str(path),str(dest)],capture_output=True)
            assert (result.returncode==0)==ok,(tag,result.stderr)

print('Runtime archive: valid GNU/PAX + internal links; rejected traversal, duplicate, dangling, truncation and limits')
