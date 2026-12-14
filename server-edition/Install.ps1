[CmdletBinding()]
param(
    [ValidateSet('Server','Client')][string]$Role = 'Server',
    [string]$T6Root = (Join-Path $env:LOCALAPPDATA 'Plutonium\storage\t6'),
    [switch]$CheckOnly
)
$ErrorActionPreference = 'Stop'
function Get-ModellosDigest([string]$Path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        return [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($Path))).Replace('-','')
    } finally { $sha.Dispose() }
}
$root = [IO.Path]::GetFullPath($T6Root)
$source = Join-Path $PSScriptRoot 'server'
$mod = 'mods\mp_modellos_server'
$items = @("$mod\mod.iwd","$mod\mod.json")
if ($Role -eq 'Server') {
    $items += @('modellos_common.cfg','modellos_ffa.cfg','modellos_sd.cfg',
        'gamesettings\mm_dm.cfg','gamesettings\mm_sd.cfg',
        'scripts\mp\modellos_server.gsc','scripts\mp\modellos_server_vote.gsc',
        'scripts\mp\modellos_server_bots.gsc','scripts\mp\modellos_server_assist.gsc')
}
$hashes = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Files.json') -Raw | ConvertFrom-Json
# Only unmodified RC1 through RC4 versions may be upgraded automatically.
# Repeated digests are listed once for files shared by multiple releases.
$knownHashes = @{
    'scripts\mp\modellos_server.gsc' = @(
        '5c86ec380f94629ce0bab596b28fb1e763a4ba95d204d16bdda69a288d245313',
        '42ed8313124b449cc6596a56fc258f1f68878786ec55e838e9dd6ca76645074a',
        'bf540f51225b4febd893ab6bf25971359e382d2a730433237cce02c95a79ba5a',
        '133dafc80a46bb543e08523b3e1b71822e9366727e7b691b0f0d65f863aef5cb'
    )
    'scripts\mp\modellos_server_assist.gsc' = @(
        '8fa79e48eda98fd8c7898990c6a3d8b8a74fad7f154a4f9a8ea671112905282a',
        'e94d7fd3fe2f73ad4c66b1f4e225c5e17ac525db9c0736a2bf592ef760d19855',
        '3dbe21b2c7057a979f1a106eba6c1401565750e4a68d50f9ba1872f207bedc1c'
    )
    'scripts\mp\modellos_server_bots.gsc' = @(
        '57c5cdaf95f097b813f77fb373fdab8a4a924405f5e606f05ff6a7c9fa1be09e'
    )
    'scripts\mp\modellos_server_vote.gsc' = @(
        '389c163a37f6f13e22429ff9948d20a2ec0e2cb17f9ccec6f94a1babc864d4c7'
    )
    'mods\mp_modellos_server\mod.json' = @(
        'fe9a32a5c2e473358a0f03c1d7ca48ea8e223598d3f672c2741a9e666f8564b7',
        'e83838a81c25e1e5010899c2b0d7d35721f64e4618bf5be49574bde39ad83a69',
        'c861c460f66e8be2ecf2a8c3a1a237fcf5ce2ed7269cb8ec39b11bbb503a0279'
    )
    'mods\mp_modellos_server\mod.iwd' = @(
        'b18211ef0814b02ed62f0086607cc215ced2bd3b2bdde56c59db43d27a727488',
        'c4c5ce539f4531f83c1da6619aa4929facf093b07ac60ef9a51e927a8e7d6b62',
        '3a234e76629804fb39635338506f797291294b3be63475b08a33e37091da3c08'
    )
}
$previous = @{}
$upgrades = @()
$pending = @()
foreach ($rel in $items) {
    $from = Join-Path $source $rel
    $to = Join-Path $root $rel
    $expected = $hashes.($rel.Replace('\','/'))
    if ((Get-ModellosDigest $from) -ne $expected) { throw "Package mismatch in $rel" }
    $parent = [IO.Path]::GetDirectoryName($to)
    while ($parent -and $parent -ne $root) {
        if ((Test-Path -LiteralPath $parent) -and
            ((Get-Item -LiteralPath $parent).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Check redirected directory $parent before installing."
        }
        $parent = [IO.Path]::GetDirectoryName($parent)
    }
    if (Test-Path -LiteralPath $to) {
        if ((Get-Item -LiteralPath $to).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Check redirected file $to" }
        $present = Get-ModellosDigest $to
        if ($present -eq $expected) { continue }
        if ($rel.EndsWith('.cfg')) { Write-Output "Preserving existing settings in $rel"; continue }
        if ($knownHashes[$rel] -contains $present) {
            $previous[$rel] = $present
            $upgrades += $rel
            continue
        }
        throw "Found an existing customized file at $to. Back it up and move it aside to install this version."
    }
    $pending += $rel
}
if ($CheckOnly) { Write-Output "Verified $($items.Count) files for $Role. $($pending.Count) new files needed. $($upgrades.Count) upgrades."; return }
if ($upgrades.Count) {
    $archive = Join-Path $root ('modellos_server_backup_' + [Guid]::NewGuid().ToString('N'))
    foreach ($rel in $upgrades) {
        $backup = Join-Path $archive $rel
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($backup))
        [IO.File]::Copy((Join-Path $root $rel),$backup,$false)
        if ((Get-ModellosDigest $backup) -ne $previous[$rel]) { throw "Backup mismatch for $rel" }
    }
    Write-Output "Previous files saved in $archive"
}
foreach ($rel in ($pending + $upgrades)) {
    $to = Join-Path $root $rel
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
    if ($upgrades -contains $rel) {
        if ((Get-ModellosDigest $to) -ne $previous[$rel]) { throw "File changed during install. Check $to" }
        $staged = Join-Path $archive ([Guid]::NewGuid().ToString('N') + '.tmp')
        [IO.File]::Copy((Join-Path $source $rel),$staged,$false)
        [IO.File]::Replace($staged,$to,(Join-Path $archive ([Guid]::NewGuid().ToString('N') + '.original')))
    } else {
        [IO.File]::Copy((Join-Path $source $rel),$to,$false)
    }
    if ((Get-ModellosDigest $to) -ne $hashes.($rel.Replace('\','/'))) {
        throw "Could not verify $to"
    }
}
Write-Output "$Role files verified in $root. $($pending.Count) new files installed. $($upgrades.Count) upgraded."
