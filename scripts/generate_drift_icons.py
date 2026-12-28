"""Developer-only regeneration of native image assets from approved V12.
Requires Node and Inkscape. Production and CI use committed PNGs.
"""
import hashlib, json, subprocess, tempfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
ref=(root/'docs/drift/Drift-V12-Final.html').read_text()
js=ref[ref.index('<script>')+8:ref.rindex('</script>')]
out=root/'Natives/resources/DriftIcons'
out.mkdir(parents=True,exist_ok=True)
with tempfile.TemporaryDirectory(prefix='drift-icons-') as tmp:
    tmp=Path(tmp)
    src=tmp/'source.js'
    src.write_text(js+"""
const names=['home','download','ai','instances','settings'];
const result={};
for(const k of names){result[k]=icon(k,24,false);result[k+'-active']=icon(k,24,true);}
for(const k of ['logo','more','account','down','play','grassblock','weave','anvil','shard','sun','packs'])result[k]=icon(k,24,false);
console.log(JSON.stringify(result));
""")
    defs=json.loads(subprocess.check_output(['node',str(src)],text=True))
    hashes={}
    for name,svg in defs.items():
        path=tmp/(name+'.svg')
        path.write_text(svg.replace('<svg ','<svg xmlns="http://www.w3.org/2000/svg" color="white" ',1))
        dest=out/(name+'.png')
        subprocess.run(['inkscape',str(path),'--export-width=72','--export-height=72','--export-background-opacity=0','--export-filename='+str(dest)],check=True,capture_output=True)
        hashes[name]=hashlib.sha256(dest.read_bytes()).hexdigest()
    (out/'manifest.json').write_text(json.dumps(hashes,indent=2,sort_keys=True)+'\n')
