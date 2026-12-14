"""Exercise a clean install and conflicts in a disposable Windows test tree."""
from pathlib import Path
import json, os, subprocess, tempfile, sys, hashlib
base=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else Path(__file__).resolve().parents[1]
def call(name,*args,ok=True):
    r=subprocess.run(['powershell.exe','-NoProfile','-NonInteractive','-ExecutionPolicy','RemoteSigned','-File',str(base/name),*map(str,args)],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=25)
    if (r.returncode==0)!=ok: raise RuntimeError(r.stdout)
    return r.stdout
with tempfile.TemporaryDirectory(prefix='ms test ') as scratch:
    scratch=Path(scratch)
    env=dict(os.environ,LOCALAPPDATA=str(scratch))
    root=scratch/'Plutonium/storage/t6'
    original=root/'mods/mp_modellos_mod/mod.iwd'
    original.parent.mkdir(parents=True)
    original.write_bytes(b'private')
    assert '2 new files' in call('Install.ps1','-Role','Client','-CheckOnly')
    assert not (root/'mods/mp_modellos_server').exists()
    call('Install.ps1','-Role','Client')
    assert not (root/'scripts').exists()
    assert len(list(root.rglob('*.*')))==3
    assert '9 new files' in call('Install.ps1','-Role','Server')
    manifest=json.loads((base/'Files.json').read_text())
    for rel,expected in manifest.items():
        assert hashlib.sha256((root/rel).read_bytes()).hexdigest()==expected
    assert '0 new files' in call('Install.ps1')
    assert original.read_bytes()==b'private'
    exe=scratch/'Plutonium/bin/plutonium-bootstrapper-win32.exe'
    exe.parent.mkdir()
    exe.touch()
    game=scratch/'Game with spaces'
    (game/'zone').mkdir(parents=True)
    for mode in ['FFA','SD']:
        out=call('Launch.ps1','-CheckOnly','-GameDirectory',game,'-Mode',mode)
        assert 'modellos_'+mode.lower()+'.cfg' in out
    (root/'modellos_common.cfg').write_text('custom')
    assert 'Preserving existing settings' in call('Install.ps1')
    (root/'scripts/mp/modellos_server.gsc').write_text('custom')
    first=root/'mods/mp_modellos_server/mod.iwd'
    first.unlink()
    assert 'customized file' in call('Install.ps1',ok=False)
    assert not first.exists() and (root/'modellos_common.cfg').read_text()=='custom'
    assert original.read_bytes()==b'private'
    print('PASS client/server installs, role isolation, restart-safe reinstallation, profile preflight, customized-file protection')

    # Test against real, verified RC1-RC4 files when the developer backups
    # are available. They are never included in the deployment package.
    for version in range(1, 5):
        source=Path(__file__).resolve().parents[2]/f'modellos-server-rc{version}-backup'
        if not (source/'Files.json').is_file():
            print(f'SKIP RC{version} upgrade fixtures unavailable')
            continue
        old=json.loads((source/'Files.json').read_text())
        settings=b'set mm_server_admins "12345 23456"\r\nset mm_server_vips "34567 45678"\r\n'
        for role in ('Server','Client'):
            target=scratch/f'RC{version} {role}'
            sentinel=target/'mods/mp_modellos_mod/mod.iwd'
            sentinel.parent.mkdir(parents=True)
            sentinel.write_bytes(b'private')
            changed={}
            expected={}
            for rel,old_digest in old.items():
                if role=='Client' and not rel.startswith('mods/'): continue
                data=(source/'server'/rel).read_bytes()
                assert hashlib.sha256(data).hexdigest()==old_digest,rel
                if rel=='modellos_common.cfg':
                    data=settings
                path=target/rel
                path.parent.mkdir(parents=True,exist_ok=True)
                path.write_bytes(data)
                if rel.endswith('.cfg'):
                    expected[rel]=data
                else:
                    expected[rel]=(base/'server'/rel).read_bytes()
                    if data!=expected[rel]: changed[rel]=data
            args=('Install.ps1','-Role',role,'-T6Root',target)
            if version==4:
                before={p:p.read_bytes() for p in target.rglob('*') if p.is_file()}
                assert f'{len(changed)} upgrades.' in call(*args,'-CheckOnly')
                assert before=={p:p.read_bytes() for p in target.rglob('*') if p.is_file()}
            assert f'{len(changed)} upgraded.' in call(*args)
            archives=list(target.glob('modellos_server_backup_*'))
            assert len(archives)==int(bool(changed))
            for rel,original_data in changed.items():
                assert (archives[0]/rel).read_bytes()==original_data,rel
            for rel,expected_data in expected.items():
                assert (target/rel).read_bytes()==expected_data,rel
            if role=='Client':
                assert not (target/'scripts').exists()
                assert not (target/'modellos_common.cfg').exists()
            else:
                assert (target/'modellos_common.cfg').read_bytes()==settings
            assert sentinel.read_bytes()==b'private'
            if version==4:
                assert '0 upgraded.' in call(*args)
                assert list(target.glob('modellos_server_backup_*'))==archives
            print(f'PASS RC{version} {role} upgrade, {len(changed)} replacements and verified backups')
