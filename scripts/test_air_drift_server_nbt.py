"""Exercise actual C NBT server list locator with preserved unrelated tags."""
from pathlib import Path
import ctypes, tempfile, struct, subprocess, os, sys
root=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as td:
    lib=Path(td)/('nbt.dylib' if sys.platform=='darwin' else 'nbt.so')
    subprocess.run([os.environ.get('CC','cc'),'-dynamiclib' if sys.platform=='darwin' else '-shared','-fPIC','-std=c11','-Wall','-Wextra','-Werror',str(root/'Natives/DriftServerNBT.c'),'-o',str(lib)],check=True)
    l=ctypes.CDLL(str(lib))
    class List(ctypes.Structure):_fields_=[('countOffset',ctypes.c_size_t),('entriesStart',ctypes.c_size_t),('entriesEnd',ctypes.c_size_t),('count',ctypes.c_uint32)]
    class Entry(ctypes.Structure):_fields_=[(k,ctypes.c_size_t) for k in ('start','end','nameOffset','nameLength','ipOffset','ipLength')]
    l.DriftServerNBTList.argtypes=[ctypes.c_char_p,ctypes.c_size_t,ctypes.POINTER(List)]
    l.DriftServerNBTEntryAt.argtypes=[ctypes.c_char_p,ctypes.c_size_t,ctypes.POINTER(List),ctypes.c_uint32,ctypes.POINTER(Entry)]
    def text(s):return struct.pack('>H',len(s))+s
    def tag(t,n,p):return bytes([t])+text(n)+p
    def server(name,ip):return tag(8,b'name',text(name))+tag(1,b'hidden',b'\x01')+tag(8,b'ip',text(ip))+tag(7,b'icon',struct.pack('>I',3)+b'abc')+b'\0'
    root_head=b'\x0a\0\0';extra=tag(3,b'other',struct.pack('>I',42));list_head=b'\x09'+text(b'servers')+b'\x0a';first=server(b'One',b'example.test');second=server(b'Two',b'localhost:25565')
    nbt=root_head+extra+list_head+struct.pack('>I',2)+first+second+extra+b'\0';state=List();assert l.DriftServerNBTList(nbt,len(nbt),ctypes.byref(state)) and state.count==2
    e=Entry();assert l.DriftServerNBTEntryAt(nbt,len(nbt),ctypes.byref(state),1,ctypes.byref(e))
    assert nbt[e.start:e.end]==second and nbt[e.nameOffset:e.nameOffset+e.nameLength]==text(b'Two')
    changed=nbt[:e.ipOffset]+text(b'new.test')+nbt[e.ipOffset+e.ipLength:];assert l.DriftServerNBTList(changed,len(changed),ctypes.byref(state))
    assert l.DriftServerNBTEntryAt(changed,len(changed),ctypes.byref(state),1,ctypes.byref(e)) and b'icon' in changed[e.start:e.end]
    for bad in (nbt[:-1],nbt[:state.countOffset]+b'\xff'*4+nbt[state.countOffset+4:],root_head+extra+b'\0'):
        assert not l.DriftServerNBTList(bad,len(bad),ctypes.byref(state))
print('Server NBT: real compound spans preserved unrelated fields; rejected malformed/oversized lists')
