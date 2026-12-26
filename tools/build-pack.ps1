# Rebuilds the packwiz pack (pack/), mods.json and the Prism instance zip
# from the server's mods folder. Run after adding/removing mods on the server:
#   powershell -ExecutionPolicy Bypass -File tools\build-pack.ps1
param(
  [string]$Server = 'C:\Users\19086\Desktop\all minecraft servers\Mekanism 1.21.1',
  [string]$PackUrl = ''   # e.g. https://USER.github.io/REPO/pack/pack.toml
)
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
# only the server needs these (Modrinth marks them optional on clients)
$ServerOnly = @('craterlib', 'ferrite-core', 'clumps', 'chunky', 'spark', 'simple-backups')
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
$root = Split-Path $PSScriptRoot -Parent
$pack = Join-Path $root 'pack'
$u8 = New-Object Text.UTF8Encoding($false)
function Get-Sum($p, $a) { (Get-FileHash -LiteralPath $p -Algorithm $a).Hash.ToLower() }
function Write-Text($p, $t) { [IO.File]::WriteAllText($p, ($t -replace "`r`n", "`n"), $u8) }
function Esc($s) { $s -replace '\\', '\\' -replace '"', '\"' }

if ($PackUrl -eq '' -and (Test-Path "$root\site.json")) { $PackUrl = (Get-Content "$root\site.json" -Raw | ConvertFrom-Json).packUrl }

# fresh mods folder in the pack
foreach ($d in 'mods', 'shaderpacks', 'config') { if (Test-Path "$pack\$d") { Remove-Item "$pack\$d" -Recurse -Force } }
New-Item -ItemType Directory -Force "$pack\mods", "$pack\shaderpacks", "$pack\config" | Out-Null

$mods = @()
# client-mods\ and client-shaderpacks\ hold things only players need (not loaded by the server)
$jars = @(Get-ChildItem "$Server\mods\*.jar") + @(Get-ChildItem "$Server\client-mods\*.jar", "$Server\client-shaderpacks\*.zip" -ErrorAction SilentlyContinue)
foreach ($j in $jars | Sort-Object Name) {
  $sha1 = Get-Sum $j.FullName SHA1; $client = $j.Directory.Name -like 'client-*'; $shader = $j.Extension -eq '.zip'
  $v = Invoke-RestMethod "https://api.modrinth.com/v2/version_file/$sha1"
  $f = $v.files | Where-Object { $_.hashes.sha1 -eq $sha1 } | Select-Object -First 1
  if (-not $f) { throw "Not on Modrinth: $($j.Name)" }
  $p = Invoke-RestMethod "https://api.modrinth.com/v2/project/$($v.project_id)"
  # server-only mods (and their libraries) are never sent to players' Prism
  $side = if ($client) { 'client' } elseif ($p.client_side -eq 'unsupported' -or $p.slug -in $ServerOnly) { 'server' } else { 'both' }
  $toml = @"
name = "$(Esc $p.title)"
filename = "$(Esc $j.Name)"
side = "$side"

[download]
url = "$([uri]::new($f.url).AbsoluteUri)"
hash-format = "sha512"
hash = "$($f.hashes.sha512)"

[update]
[update.modrinth]
mod-id = "$($v.project_id)"
version = "$($v.id)"
"@
  Write-Text "$pack\$(if ($shader) { 'shaderpacks' } else { 'mods' })\$($p.slug).pw.toml" $toml
  $mods += [ordered]@{ name = $p.title; slug = $p.slug; version = $v.version_number; file = $j.Name; serverOnly = ($side -eq 'server'); clientOnly = $client; shader = $shader
    url = "https://modrinth.com/$(if ($shader) { 'shader' } else { 'mod' })/$($p.slug)"; icon = $p.icon_url; desc = $p.description }
}

# configs everyone should share
Copy-Item "$Server\config\mutantmonsters-common.toml" "$pack\config\" -Force

# starting keybinds and settings for players; 'preserve' means a player's own changes are never overwritten
if (Test-Path "$pack\options.txt") { Remove-Item "$pack\options.txt" }
$preserve = @()
if (Test-Path "$Server\client-settings") {
  Copy-Item "$Server\client-settings\*" $pack -Recurse -Force
  $preserve = @(Get-ChildItem "$Server\client-settings" -Recurse -File | ForEach-Object { $_.FullName.Substring("$Server\client-settings\".Length) -replace '\\', '/' })
}

# index.toml
$idx = "hash-format = `"sha256`"`n"
$files = Get-ChildItem $pack -Recurse -File | Where-Object { $_.Name -notin 'pack.toml', 'index.toml' } |
  Sort-Object { $_.FullName.Substring($pack.Length + 1) -replace '\\', '/' }
foreach ($f in $files) {
  $rel = $f.FullName.Substring($pack.Length + 1) -replace '\\', '/'
  $idx += "`n[[files]]`nfile = `"$rel`"`nhash = `"$(Get-Sum $f.FullName SHA256)`"`n"
  if ($rel -like '*.pw.toml') { $idx += "metafile = true`n" }
  if ($rel -in $preserve) { $idx += "preserve = true`n" }
}
$oldIdx = if (Test-Path "$pack\index.toml") { [IO.File]::ReadAllText("$pack\index.toml") } else { '' }
Write-Text "$pack\index.toml" $idx

# version only changes when the pack contents change
$stamp = if ($oldIdx -eq ($idx -replace "`r`n", "`n") -and (Test-Path "$root\pack-version.txt")) {
  (Get-Content "$root\pack-version.txt" -Raw).Trim() } else { Get-Date -Format 'yyyy.MM.dd.HHmm' }
Write-Text "$pack\pack.toml" @"
name = "Mekanism + Bosses"
author = "Server admin"
version = "$stamp"
pack-format = "packwiz:1.1.0"

[index]
file = "index.toml"
hash-format = "sha256"
hash = "$(Get-Sum "$pack\index.toml" SHA256)"

[versions]
minecraft = "1.21.1"
neoforge = "21.1.268"
"@

Write-Text "$root\mods.json" (ConvertTo-Json @($mods) -Depth 4)
Write-Text "$root\pack-version.txt" $stamp

# Prism instance zip: no mods inside, it syncs them on every launch
if ($PackUrl) {
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  $tmp = Join-Path $env:TEMP "prism-inst-$PID"
  if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
  New-Item -ItemType Directory -Force "$tmp\.minecraft" | Out-Null
  Copy-Item "$PSScriptRoot\packwiz-installer-bootstrap.jar" "$tmp\.minecraft\"
  $cfg = @"
[General]
ConfigVersion=1.3
InstanceType=OneSix
name=Mekanism + Bosses
iconKey=default
OverrideMemory=true
MinMemAlloc=1024
MaxMemAlloc=6144
OverrideCommands=true
PreLaunchCommand="\"`$INST_JAVA\" -jar packwiz-installer-bootstrap.jar $PackUrl"
"@
  [IO.File]::WriteAllText("$tmp\instance.cfg", $cfg, $u8)
  [IO.File]::WriteAllText("$tmp\mmc-pack.json", '{"formatVersion":1,"components":[{"uid":"net.minecraft","version":"1.21.1","important":true},{"uid":"net.neoforged","version":"21.1.268"}]}', $u8)
  New-Item -ItemType Directory -Force "$root\downloads" | Out-Null
  $zip = "$root\downloads\Mekanism-Bosses-Prism.zip"
  $same = $false
  if (Test-Path $zip) {
    $old = [IO.Compression.ZipFile]::OpenRead($zip)
    $e = $old.GetEntry('instance.cfg')
    if ($e) { $r = New-Object IO.StreamReader($e.Open()); $same = ($r.ReadToEnd() -eq [IO.File]::ReadAllText("$tmp\instance.cfg")); $r.Close() }
    $old.Dispose()
  }
  if ($same) { Remove-Item $tmp -Recurse -Force; "Built pack $stamp with $($mods.Count) mods"; return }
  if (Test-Path $zip) { Remove-Item $zip }
  $z = [IO.Compression.ZipFile]::Open($zip, 'Create')
  foreach ($e in 'instance.cfg', 'mmc-pack.json', '.minecraft/packwiz-installer-bootstrap.jar') {
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, (Join-Path $tmp ($e -replace '/', '\')), $e)
  }
  $z.Dispose(); Remove-Item $tmp -Recurse -Force
}
"Built pack $stamp with $($mods.Count) mods"
