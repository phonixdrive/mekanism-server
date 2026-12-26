# Rebuilds the trimmed loot tables in server-balance\ from the mods on the server.
# Rerun after updating a mob mod, then run apply-settings.ps1.
#   junk items       -> removed (a small part of that chance becomes Mekanism materials)
#   crafting items   -> kept, but dropped about a third as often
#   bosses, Cataclysm, and all gear -> not touched
param([string]$Server = 'C:\Users\19086\Desktop\all minecraft servers\Mekanism 1.21.1')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$u8 = New-Object Text.UTF8Encoding($false)
$out = "$PSScriptRoot\server-balance\data"

$B = 'born_in_chaos_v1:'
$junk = @(
  'caramel_pepper','chocolate_heart','coffee_candy','gummy_vampire_teeth','mint_candy','mint_ice_cream','bloody_gadfly_eye','mesh_door',
  'trident_hayfork','smoked_flesh','rotten_infernal_pumpkin','birch_branches','serpumpkinhead_m','monstrous_easter_egg',
  'rotten_easter_egg','spiritual_easter_egg','killer_rabbit_ears_helmet' | ForEach-Object { $B + $_ }) + @(
  'graveyard:diary_page','graveyard:creeper_skeleton','graveyard:leaning_skeleton','graveyard:lying_skeleton','graveyard:skeleton_hand',
  'graveyard:skull_pile','graveyard:skull_with_rib_cage','graveyard:chronicle/pages_world',
  'endermanoverhaul:badlands_hood','endermanoverhaul:savanna_hood','endermanoverhaul:snowy_hood','endermanoverhaul:tiny_skull',
  'mowziesmobs:sand_rake') + @(
  'kelp','seagrass','sea_pickle','turtle_egg','fire_coral','horn_coral','tube_coral','wooden_shovel','poisonous_potato','clay_ball','cod',
  'tropical_fish','salmon','pufferfish','beetroot','sand','red_sand','sandstone','red_sandstone','cactus','dead_bush','white_wool','stone','cobweb',
  'pointed_dripstone','bamboo','acacia_log','birch_log','spruce_log','dark_oak_log','snowball','packed_ice','red_mushroom','brown_mushroom',
  'crimson_fungus','warped_fungus','chorus_fruit','stick','spruce_sapling','dark_oak_sapling','acacia_sapling','short_grass','tall_grass',
  'diorite','andesite','granite','gravel','cobbled_deepslate','calcite','dripstone_block','moss_block','lily_pad','small_dripleaf','big_dripleaf',
  'flowering_azalea_leaves','azalea_leaves','glow_lichen','melon_seeds','pumpkin_seeds','beetroot_seeds','wheat_seeds','feather','paper',
  'mushroom_stew','rabbit_hide' | ForEach-Object { 'minecraft:' + $_ })
$less = @('corpse_maggot','rotten_fish','gnawed_bones','spiny_shell','monster_flesh','holiday_candy','intoxicating_decoction','stimulating_decoction',
  'marigolds','river_mint','flaming_evil_pumpkin','shattered_skull','cultivated_pumpkin','monster_skin' | ForEach-Object { $B + $_ }) + 'graveyard:corruption'
# seven kinds of novelty pearl that never stack together -> the normal one
$pearls = 'bubble','corrupted','crimson','icy','soul','summoner','warped','ancient' | ForEach-Object { "endermanoverhaul:${_}_pearl" }
$skip = 'lord_pumpkinhead|/pumpkinhead|/krampus\.|missionary_raider|missioner|lifestealer|glutton_fish|supreme_|dire_hound_leader|nightmare_stalker|/lich|/candle_loot|/flower_loot'
$jars = 'born_in_chaos*','CreeperOverhaul*','endermanoverhaul*','graveyard*','IllagerInvasion*','mowziesmobs*'

function Set-Prop($o, $n, $v) { if ($o.PSObject.Properties[$n]) { $o.$n = $v } else { $o | Add-Member -NotePropertyName $n -NotePropertyValue $v } }

# clean out the previous run
foreach ($ns in 'born_in_chaos_v1','creeperoverhaul','endermanoverhaul','graveyard','illagerinvasion','mowziesmobs','minecraft','serverbalance') {
  if (Test-Path "$out\$ns\loot_table") { Remove-Item "$out\$ns\loot_table" -Recurse -Force }
}
New-Item -ItemType Directory -Force "$out\serverbalance\loot_table" | Out-Null
$mek = 'mekanism:raw_osmium','mekanism:raw_tin','mekanism:raw_lead','mekanism:fluorite_gem','minecraft:redstone' | ForEach-Object {
  '{"type":"minecraft:item","name":"' + $_ + '","functions":[{"function":"minecraft:set_count","count":{"min":1,"max":2}}]}' }
[IO.File]::WriteAllText("$out\serverbalance\loot_table\materials.json", '{"type":"minecraft:generic","pools":[{"rolls":1,"entries":[' + ($mek -join ',') + ']}]}', $u8)

$n = 0; $gone = 0; $cut = 0
foreach ($jar in Get-ChildItem "$Server\mods\*.jar" | Where-Object { $f = $_.Name; $jars | Where-Object { $f -like $_ } }) {
  $z = [IO.Compression.ZipFile]::OpenRead($jar.FullName)
  foreach ($e in $z.Entries) {
    if ($e.FullName -notmatch '^data/([^/]+)/loot_table/(entities|chests)/.*\.json$' -or $e.FullName -match $skip) { continue }
    $mob = $matches[2] -eq 'entities'
    $r = New-Object IO.StreamReader($e.Open()); $t = $r.ReadToEnd() | ConvertFrom-Json; $r.Close()
    if (-not $t.pools) { continue }
    $changed = $false
    foreach ($p in $t.pools) {
      $new = @()
      foreach ($x in $p.entries) {
        $id = if ($x.name) { $x.name } else { $x.value }
        $w = if ($x.weight) { [int]$x.weight } else { 1 }
        if ($id -in $junk) {
          $changed = $true; $gone++
          $part = if ($mob) { 3 } else { 6 }
          $new += [pscustomobject]@{ type = 'minecraft:empty'; weight = $w * (20 - $part) }
          $new += [pscustomobject]@{ type = 'minecraft:loot_table'; value = 'serverbalance:materials'; weight = $w * $part }
        } elseif ($id -in $less) {
          $changed = $true; $cut++
          $new += [pscustomobject]@{ type = 'minecraft:empty'; weight = $w * 13 }
          Set-Prop $x 'weight' ($w * 7); $new += $x
        } else {
          if ($id -in $pearls) { $changed = $true; $x.name = 'minecraft:ender_pearl' }
          Set-Prop $x 'weight' ($w * 20); $new += $x
        }
      }
      $p.entries = @($new)
    }
    if (-not $changed) { continue }
    # creepers whose only drop was filler give gunpowder like a normal creeper
    if ($e.FullName -match 'creeperoverhaul' -and ($t | ConvertTo-Json -Depth 50) -notmatch 'gunpowder') {
      $t.pools = @($t.pools) + ('{"rolls":1,"entries":[{"type":"minecraft:item","name":"minecraft:gunpowder","functions":[{"function":"minecraft:set_count","count":{"min":0,"max":2}}]}]}' | ConvertFrom-Json)
    }
    $f = "$out\" + $e.FullName.Substring(5).Replace('/', '\')
    New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null
    [IO.File]::WriteAllText($f, ($t | ConvertTo-Json -Depth 50 -Compress), $u8); $n++
  }
  $z.Dispose()
}
"$n loot tables written: $gone junk drops removed, $cut made rarer"
