[CmdletBinding()]
param(
    [ValidateSet('FFA','SD')][string]$Mode = 'FFA',
    [string]$GameDirectory = $env:MS_ROOT,
    [ValidateRange(1024,65535)][int]$Port = 4977,
    [switch]$CheckOnly
)
$ErrorActionPreference = 'Stop'
$runtime = Join-Path $env:LOCALAPPDATA 'Plutonium'
$storage = Join-Path $runtime 'storage\t6'
$exe = Join-Path $runtime 'bin\plutonium-bootstrapper-win32.exe'
$cfg = 'modellos_ffa.cfg'
$gts = 'mm_dm.cfg'
if ($Mode -eq 'SD') { $cfg = 'modellos_sd.cfg'; $gts = 'mm_sd.cfg' }
if (!$GameDirectory) { $GameDirectory = Read-Host 'BO2 game folder' }
$GameDirectory = $GameDirectory.Trim().Trim('"')
if (!$GameDirectory) { throw 'A game folder is required.' }
$game = (Resolve-Path -LiteralPath $GameDirectory).ProviderPath
if (!(Test-Path -LiteralPath (Join-Path $game 'zone') -PathType Container)) { throw 'Select the BO2 folder containing zone.' }
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Run Plutonium Launcher on this Windows account first.' }
foreach ($file in @($cfg,'modellos_common.cfg',"gamesettings\$gts",'mods\mp_modellos_server\mod.iwd',
    'mods\mp_modellos_server\mod.json','scripts\mp\modellos_server.gsc','scripts\mp\modellos_server_bots.gsc',
    'scripts\mp\modellos_server_vote.gsc','scripts\mp\modellos_server_assist.gsc')) {
    if (!(Test-Path -LiteralPath (Join-Path $storage $file) -PathType Leaf)) { throw "Missing server file $file" }
}
Write-Output "Modellos $Mode on UDP $Port. Using $cfg and mods/mp_modellos_server."
if ($CheckOnly) { return }
$key = Read-Host 'Plutonium T6 MP server key' -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($key)
try {
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    if ($plain -notmatch '^[A-Za-z0-9._-]+$') { throw 'Invalid server key format.' }
    Push-Location -LiteralPath $runtime
    try {
        & $exe t6mp $game '-dedicated' '+set' 'key' $plain '+set' 'fs_game' 'mods/mp_modellos_server' '+set' 'net_port' $Port '+exec' $cfg '+map_rotate'
        if ($LASTEXITCODE -ne 0) { throw "Server stopped with exit code $LASTEXITCODE" }
    } finally { Pop-Location }
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
    $plain = $null
    $key.Dispose()
}
