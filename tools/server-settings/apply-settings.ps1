# Applies the balance settings (hordes, elites, building limits) to a server folder.
# Run it with the server stopped. Needed again after making a fresh world, because the
# building limits and the "bosses never become elites" datapack live inside the world folder.
#   powershell -ExecutionPolicy Bypass -File apply-settings.ps1
param([string]$Server = 'C:\Users\19086\Desktop\all minecraft servers\Mekanism 1.21.1')
$ErrorActionPreference = 'Stop'
$u8 = New-Object Text.UTF8Encoding($false)

function Set-Key($file, $pairs) {
  $t = [IO.File]::ReadAllText($file)
  foreach ($k in $pairs.Keys) {
    $re = '(?m)^(\s*"?' + $k + '"?\s*[=:]\s*)[^\r\n,]+'
    if ([regex]::Matches($t, $re).Count -ne 1) { throw "$k not found once in $file" }
    $t = [regex]::Replace($t, $re, ('${1}' + $pairs[$k]))
  }
  [IO.File]::WriteAllText($file, $t, $u8)
}

Set-Key "$Server\config\hordes-common.toml" @{
  hordeSpawnDays = '3'; enableMobInfection = 'false'; infectPlayers = 'false'
  # hordes grow by (multiplier - 1) per scheduled horde, so 1.02 every 3 days grows at the same pace as 1.05 every 7
  hordeSpawnMultiplier = '1.02'; hordeSpawnMax = '100'; hordePathingInterval = '30'
  # keep vanilla behaviour: undead burn by day, zombie villagers can be cured
  zombiesBurn = 'true'; skeletonsBurn = 'true'; zombieVillagersCanBeCured = 'true'
}
Set-Key "$Server\config\champions-server.toml" @{ spawnChance = '0.04' }
Set-Key "$Server\config\creeperoverhaul.jsonc" @{ destroyBlocks = 'false' }
Set-Key "$Server\server.properties" @{ difficulty = 'hard' }
# automatic world backups: every 2 hours of play, newest 10 kept, 12 GB at most (Simple Backups)
Copy-Item "$PSScriptRoot\simplebackups-common.toml" "$Server\config\" -Force

New-Item -ItemType Directory -Force "$Server\world\effortlessbuilding", "$Server\world\datapacks" | Out-Null
Copy-Item "$PSScriptRoot\effortless-server_config.json" "$Server\world\effortlessbuilding\server_config.json" -Force
Copy-Item "$PSScriptRoot\server-balance" "$Server\world\datapacks\" -Recurse -Force
'settings applied'
