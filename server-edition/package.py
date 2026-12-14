"""Create a clean deployment ZIP plus a reviewable source archive."""
from pathlib import Path
import hashlib, json, subprocess, sys, tempfile
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parent
output = root.parent.parent / "outputs" if len(sys.argv)<2 else Path(sys.argv[1]).resolve()
output.mkdir(exist_ok=True,parents=True)
files = json.loads((root/"Files.json").read_text())
for rel,digest in files.items():
    assert hashlib.sha256((root/"server"/rel).read_bytes()).hexdigest()==digest
common = ["Files.json","Hosting.md","README.md","Install.ps1","Launch.ps1",
          "Install-Server.cmd","Install-Client.cmd","Start-FFA.cmd","Start-SD.cmd"]
deploy = common + ["server/"+f for f in files]
mod = root/"server/mods/mp_modellos_server"
src = deploy + [p.relative_to(root).as_posix() for p in sorted(mod.rglob('*')) if p.suffix in ('.cfg','.lua')]
src += ["build.py","package.py","tests/menu.py","tests/install.py","tests/scenarios.js","DEVELOPMENT.md"]
for name,entries in [('Modellos-Server-RC5',deploy),('Modellos-Server-RC5-Source',src)]:
    zipfile = output/(name+'.zip')
    assert len(set(entries))==len(entries) and not any('mp_modellos_mod/' in f for f in entries)
    with ZipFile(zipfile,'w',ZIP_DEFLATED) as z:
        for rel in entries: z.write(root/rel,rel)
    with ZipFile(zipfile) as z:
        assert z.testzip() is None
        assert all(z.read(rel)==(root/rel).read_bytes() for rel in entries)
        if entries is deploy:
            with tempfile.TemporaryDirectory(dir=root.parent, prefix='Modellos extracted ') as tmp:
                z.extractall(tmp)
                subprocess.run([sys.executable,root/'tests/install.py',tmp],check=True)
    print(zipfile,len(entries),'files',zipfile.stat().st_size,'bytes',hashlib.sha256(zipfile.read_bytes()).hexdigest())
