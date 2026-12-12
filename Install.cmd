@echo off
setlocal DisableDelayedExpansion
set "MM_BUNDLE=%~dp0"
set "MM_T6=%LOCALAPPDATA%\Plutonium\storage\t6"
if not "%~1"=="" set "MM_T6=%~f1"
powershell.exe -NoProfile -NoLogo -NonInteractive -Command ^
  "$ErrorActionPreference='Stop';" ^
  "$src=[IO.Path]::GetFullPath((Join-Path $env:MM_BUNDLE 'mp_modellos_mod'));" ^
  "$t6=[IO.Path]::GetFullPath($env:MM_T6);" ^
  "$players=Join-Path $t6 'players';" ^
  "$mod=Join-Path $t6 'mods\mp_modellos_mod';" ^
  "$profile=Join-Path $players 'mods\mp_modellos_mod';" ^
  "if(!(Test-Path -LiteralPath (Join-Path $players 'bindings_mp.bdg') -PathType Leaf)){throw 'Start Plutonium multiplayer once, then run Install.cmd again.'};" ^
  "if(!(Test-Path -LiteralPath (Join-Path $src 'mod.iwd') -PathType Leaf)){throw 'Extract the whole zip before running Install.cmd.'};" ^
  "if([IO.Directory]::Exists($mod)){ $meta=Join-Path $mod 'mod.json'; if(!(Test-Path -LiteralPath $meta) -or (Get-Content -LiteralPath $meta -Raw | ConvertFrom-Json).name -ne 'modellos mod'){throw 'A different mod uses the destination folder. Existing files were preserved.'} };" ^
  "$stamp=[Guid]::NewGuid().ToString('N');" ^
  "$backup=Join-Path $t6 ('modellos_backups\'+$stamp);" ^
  "$tmp=Join-Path $t6 ('.modellos-stage-'+$stamp);" ^
  "[void][IO.Directory]::CreateDirectory($tmp);" ^
  "$enc=New-Object Text.UTF8Encoding($false);" ^
  "$files=@{};" ^
  "$applied=New-Object System.Collections.ArrayList;" ^
  "$baseProfile=$players;" ^
  "if([IO.File]::Exists((Join-Path $profile 'bindings_mp.bdg'))){$baseProfile=$profile};" ^
  "function StageText($path,$text){ $s=Join-Path $tmp ([Guid]::NewGuid().ToString('N')); [IO.File]::WriteAllText($s,$text,$enc); $files[$path]=$s };" ^
  "function StageCopy($path,$from){ $s=Join-Path $tmp ([Guid]::NewGuid().ToString('N')); [IO.File]::Copy($from,$s); $files[$path]=$s };" ^
  "function Digest($path){ $sha=[Security.Cryptography.SHA256]::Create(); $stream=[IO.File]::OpenRead($path); try{return [BitConverter]::ToString($sha.ComputeHash($stream))}finally{$stream.Dispose();$sha.Dispose()} };" ^
  "function RetireFile($dst){ $dst=[IO.Path]::GetFullPath($dst); if(!$dst.StartsWith($t6+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Unsafe retirement path'}; $old=Join-Path $backup $dst.Substring($t6.Length+1); [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($old)); [IO.File]::Move($dst,$old); [void]$applied.Add(@($dst,$old)) };" ^
  "try {" ^
  "$roster=Join-Path $t6 'bots.txt'; $namesFile=Join-Path $env:MM_BUNDLE 'bots.txt';" ^
  "$names=@([IO.File]::ReadAllLines($namesFile)); if([IO.File]::Exists($roster)){ $rosterText=[IO.File]::ReadAllText($roster); $used=@(($rosterText -split '\r?\n') | ForEach-Object {($_.Split(',')[0]).Trim()}); $add=@($names | Where-Object {$used -notcontains $_}); if($add.Count -gt 0){StageText $roster ($rosterText.TrimEnd([char]13,[char]10)+[Environment]::NewLine+($add -join [Environment]::NewLine)+[Environment]::NewLine)} }else{StageCopy $roster $namesFile};" ^
  "foreach($f in Get-ChildItem -LiteralPath $src -File -Recurse){ $rel=$f.FullName.Substring($src.Length+1); StageCopy (Join-Path $mod $rel) $f.FullName; if($rel -match '^[a-z_]+\.cfg$'){StageCopy (Join-Path $profile $rel) $f.FullName} };" ^
  "foreach($name in 'user_mp.cgp','user_common.cgp','hardware_mp.chp'){ $target=Join-Path $profile $name; $from=Join-Path $players $name; if(![IO.File]::Exists($target) -and [IO.File]::Exists($from)){StageCopy $target $from} };" ^
  "$cfgFile=Join-Path $baseProfile 'plutonium_mp.cfg';" ^
  "$cfg=''; if([IO.File]::Exists($cfgFile)){$cfg=[IO.File]::ReadAllText($cfgFile)};" ^
  "$existingV2=$cfg -match '(?im)^\s*seta?\s+mm_v2_profile\s';" ^
  "$q=[char]34; $nl=[Environment]::NewLine;" ^
  "$cfg=[regex]::Replace($cfg,'(?im)^\s*seta?\s+(?:bo2TacticalNacLoad|com_maxfps|mm_v2_profile)\s+[^\r\n]*(?:\r?\n|$)','').TrimEnd()+$nl;" ^
  "$cfg+='seta com_maxfps '+$q+'59'+$q+$nl+'seta mm_v2_profile 2'+$nl;" ^
  "$binds=[IO.File]::ReadAllText((Join-Path $baseProfile 'bindings_mp.bdg'));" ^
  "if(!$existingV2){" ^
  "$binds=[regex]::Replace($binds,'(?im)^[ \t]*bind[ \t]+DPAD_(UP|DOWN|LEFT|RIGHT)[ \t]+[^\r\n]*(?:\r?\n|$)','').TrimEnd()+$nl;" ^
  "foreach($pair in 'UP|+actionslot 1','DOWN|vstr mm_do_Down','LEFT|vstr mm_do_Left','RIGHT|+actionslot 4'){ $parts=$pair.Split('|'); $binds+='bind DPAD_'+$parts[0]+' '+$q+$parts[1]+$q+$nl };" ^
  "$cfg+='seta mm_do_Left '+$q+'+usereload;-usereload;wait 288;weapnext'+$q+$nl+'seta mm_do_Down '+$q+'weapnext;wait 2;weapnext;wait 50;weapnext'+$q+$nl;" ^
  "foreach($pair in 'Up|stock','Right|stock','Left|script','Down|script'){ $parts=$pair.Split('|'); $cfg+='seta mm_apply_'+$parts[0]+' '+$q+'exec mm_'+$parts[0].ToLowerInvariant()+'_'+$parts[1]+'.cfg'+$q+$nl };" ^
  "};" ^
  "StageText (Join-Path $profile 'bindings_mp.bdg') $binds;" ^
  "StageText (Join-Path $profile 'plutonium_mp.cfg') $cfg;" ^
  "foreach($dst in ($files.Keys | Sort-Object)){ $from=$files[$dst]; if([IO.File]::Exists($dst) -and (Digest $dst) -eq (Digest $from)){continue}; [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst)); $old=$null; if([IO.File]::Exists($dst)){$old=Join-Path $backup $dst.Substring($t6.Length+1); [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($old)); [IO.File]::Replace($from,$dst,$old)}else{[IO.File]::Move($from,$dst)}; [void]$applied.Add(@($dst,$old)) };" ^
  "$modScripts=Join-Path $mod 'scripts\mp';" ^
  "foreach($f in Get-ChildItem -LiteralPath $modScripts -File -Filter '*.gsc'){ if(!(Test-Path -LiteralPath (Join-Path $src ('scripts\mp\'+$f.Name)) -PathType Leaf)){RetireFile $f.FullName} };" ^
  "foreach($rel in '','raw\ui_mp\t6\hud'){ $dir=Join-Path $mod $rel; if(Test-Path -LiteralPath $dir -PathType Container){ foreach($f in Get-ChildItem -LiteralPath $dir -File){ if($f.BaseName -match '^(.+?)(?:_[0-9]+| \([0-9]+\))$'){ $base=$Matches[1]+$f.Extension; if(Test-Path -LiteralPath (Join-Path (Join-Path $src $rel) $base) -PathType Leaf){RetireFile $f.FullName} } } } };" ^
  "$knownMenu='431E2BA008790C7DA971B9D6419F6344EE407EDD01C26E598CC40F71FF8710FB';" ^
  "foreach($rel in 'scripts\mp','raw\scripts\mp'){ $dir=Join-Path $t6 $rel; if(Test-Path -LiteralPath $dir -PathType Container){ foreach($f in Get-ChildItem -LiteralPath $dir -File -Filter '*.gsc'){ if((Digest $f.FullName).Replace('-','') -eq $knownMenu){RetireFile $f.FullName} } } };" ^
  "Write-Host 'Installed Modellos Mod 3.8.2. Load it in Multiplayer > Mods, host a Custom Game, then press Start, select Modellos Mod, and press A.';" ^
  "if([IO.Directory]::Exists($backup)){Write-Host ('Previous files: '+$backup)};" ^
  "} catch {" ^
  "for($i=$applied.Count-1;$i -ge 0;$i--){$dst=$applied[$i][0]; $old=$applied[$i][1]; if($old -and [IO.File]::Exists($old)){[IO.File]::Copy($old,$dst,$true)}elseif([IO.File]::Exists($dst)){[IO.File]::Delete($dst)}};" ^
  "throw;" ^
  "} finally {" ^
  "if([IO.Path]::GetDirectoryName($tmp) -eq $t6 -and [IO.Path]::GetFileName($tmp) -match '^\.modellos-stage-[a-f0-9]{32}$'){foreach($f in [IO.Directory]::GetFiles($tmp)){[IO.File]::Delete($f)}; [IO.Directory]::Delete($tmp)};" ^
  "};" ^
  ""
set "MM_RC=%ERRORLEVEL%"
if not "%MM_RC%"=="0" echo Update failed. See the message above.
if "%~1"=="" pause
exit /b %MM_RC%
