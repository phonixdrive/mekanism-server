# Rebuilds the pack from the server's mods folder and publishes it to GitHub Pages.
# Everyone gets the change the next time they click Launch in Prism.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$gh = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter gh.exe -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
if ($gh) { $env:PATH = (Split-Path $gh) + ';' + $env:PATH }

& "$PSScriptRoot\build-pack.ps1"
Set-Location $root
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -eq 0) { 'No changes to publish.'; exit 0 }
git commit -q -m "Update modpack $(Get-Content "$root\pack-version.txt")"
git push -q origin main
if ($LASTEXITCODE -ne 0) { throw 'Push to GitHub failed. Try: gh auth login' }
'Published. The page updates within about a minute; players update next time they click Launch.'
