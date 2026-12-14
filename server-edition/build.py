"""Rebuild using the PC T6 tools. Pass their directory as the first parameter."""
from pathlib import Path
import hashlib, json, subprocess, tempfile, sys, re
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parent
server = root/'server'
tools = Path(sys.argv[1]).resolve() if len(sys.argv)>1 else root.parent/'v2tools'
mod = server/'mods/mp_modellos_server'
lua = mod/'raw/ui_mp/t6/hud/class.lua'
scripts = sorted((server/'scripts/mp').glob('*.gsc'))
assert len(scripts)==4
cfgs = sorted(mod.glob('*.cfg'))
assert len(cfgs)==9
manifest = {p.stem.lower():set(re.findall(r'^(\w+)\(',p.read_text().lower(),re.M)) for p in scripts}
for file in scripts:
    s = file.read_text().lower()
    assert 'init' in manifest[file.stem]
    for script, method in re.findall(r'scripts\\mp\\(\w+)::(\w+)',s):
        assert method in manifest[script], (file,script,method)
    assert 'mm_req_' not in s and 'ishost(' not in s
assert json.loads((mod/'mod.json').read_text())['author']=='Modellos'
with tempfile.TemporaryDirectory(dir=root.parent) as stage:
    folder=Path(stage)
    binary=folder/'class.luac'
    for p in scripts:
        c = subprocess.run([tools/'gsc-tool.exe','-m','comp','-g','t6','-s','pc',p],cwd=folder,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,check=True)
        output=list(folder.rglob(p.name))
        if 'compiled t6/' not in c.stdout or len(output)!=1 or output[0].stat().st_size<100:
            raise RuntimeError(c.stdout+' '+str(output))
        print(p.name,output[0].stat().st_size,'compiled bytes')
    subprocess.run([tools/'hksc-t6.exe','-a','-c','-s','-o',binary,lua],check=True)
    subprocess.run([tools/'hksc-t6.exe','-b','-p',binary],check=True)
    entries={'ui_mp/t6/hud/class.lua':binary.read_bytes(),**{p.name:p.read_bytes() for p in cfgs}}
    assert len(entries['ui_mp/t6/hud/class.lua'])>1000
    for pos,slot in enumerate(['up','down','left','right'],1):
        for suffix,cmd in [('script','vstr ms_do_'+slot.title()),('stock','+actionslot '+str(pos))]:
            assert entries['ms_'+slot+'_'+suffix+'.cfg'].decode().strip()==f'bind DPAD_{slot.upper()} "{cmd}"'
    # Preserve byte-identical client downloads for server-only changes.
    unchanged=False
    if (mod/'mod.iwd').exists():
        with ZipFile(mod/'mod.iwd') as archive:
            unchanged=(archive.namelist()==list(entries) and all(archive.read(k)==v for k,v in entries.items()))
    if not unchanged:
        with ZipFile(mod/'mod.iwd','w',ZIP_DEFLATED) as archive:
            for name,data in entries.items(): archive.writestr(name,data)
    with ZipFile(mod/'mod.iwd') as archive:
        assert len(archive.namelist())==10 and all(archive.read(k)==v for k,v in entries.items())
    print('Lua bytecode verified in IWD with 9 CFGs')
runtime = scripts + sorted(server.glob('*.cfg')) + sorted((server/'gamesettings').glob('*.cfg')) + [mod/'mod.json',mod/'mod.iwd']
assert len(runtime)==11
(root/'Files.json').write_text(json.dumps({p.relative_to(server).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in runtime},indent=2)+'\n')
