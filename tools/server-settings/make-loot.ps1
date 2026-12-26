# Rebuilds the trimmed loot tables in server-balance\ from the mods on the server.
# Rerun after updating a mob mod, then run apply-settings.ps1.
# Rule: once you have a MekaSuit, is the item still worth picking up?
#   weaker armor, weapons and anything that only crafts them -> removed
#   ritual leftovers, novelty food, decorations               -> removed
#   boss summoning items, boss trophies, charms, totems       -> kept
# Part of every removed drop becomes Mekanism materials (all of it on bosses).
# Bosses also drop machine parts by difficulty ($tiers below): reactor and turbine parts, energy cubes, generators, turrets.
#   never anything a MekaSuit is crafted from (polonium, antimatter, HDPE, modules, ultimate circuits, induction cells, netherite)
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
# gear crafting parts, weaker gear and ritual items: a MekaSuit and Meka-Tool beat all of it
$junk += 'pieceofdarkmetal','pileof_dark_metal','seedof_chaos','dark_upgrade','dark_rod','shattered_skull','spiritual_dust','ethereal_spirit',
  'orbofthe_summoner','fire_dust','corpse_maggot','rotten_fish','gnawed_bones','spiny_shell','monster_flesh','holiday_candy','magical_holiday_candy',
  'bagof_candy','intoxicating_decoction','stimulating_decoction','transmuting_elixir','marigolds','river_mint','cultivated_pumpkin','permafrost_shard',
  'nightmare_claw','nightmare_stalker_skull','spider_mandible','fangofthe_hound_leader','krampus_horn','smoldering_scorched_log','anluka_doors',
  'dark_ritual_dagger','nightmare_scythe','great_reaper_axe','skullbreaker_hammer','intoxicating_dagger','staff_of_magic_arrows','wood_splitter_axe',
  'damned_demomans_hat_helmet','missionary_hat_helmet','spiritual_guide_sombrero_helmet' | ForEach-Object { $B + $_ }
$junk += 'graveyard:corruption','graveyard:dark_iron_ingot','graveyard:dark_iron_block','graveyard:vase_block',
  'illagerinvasion:platinum_chunk','illagerinvasion:unusual_dust','illagerinvasion:illusionary_dust','illagerinvasion:lost_candle',
  'mowziesmobs:naga_fang','mowziesmobs:glowing_jelly','mowziesmobs:foliaath_seed','endermanoverhaul:enderman_tooth',
  'cataclysm:ancient_metal_ingot','cataclysm:ancient_metal_nugget','cataclysm:ancient_metal_block','cataclysm:koboleton_bone','cataclysm:void_jaw',
  'cataclysm:sturdy_boots','cataclysm:black_steel_sword','cataclysm:black_steel_axe','cataclysm:black_steel_shovel',
  'minecraft:leather_horse_armor','minecraft:iron_horse_armor','minecraft:golden_horse_armor','minecraft:diamond_horse_armor'
$junk += 'limb','pelvis','rib','shoulder_pad','skull' | ForEach-Object { "mutantmonsters:mutant_skeleton_$_" }
# only junk in some places: black steel stays in chests (boss weapons need it), Geomancer armor stays on its boss
$junkMob = 'cataclysm:black_steel_nugget','cataclysm:black_steel_ingot'
$junkChest = 'beads','robe','belt','sandals' | ForEach-Object { "mowziesmobs:geomancer_$_" }
# summons Sir Pumpkinhead, so it stays, just less often
$less = 'smoldering_infernal_ember','flaming_evil_pumpkin' | ForEach-Object { $B + $_ }
# same thing under a modded name -> the normal item
$swap = @{ 'born_in_chaos_v1:monster_skin' = 'minecraft:leather'; 'born_in_chaos_v1:phantom_powder' = 'minecraft:gunpowder' }
# seven kinds of novelty pearl that never stack together -> the normal one
$pearls = 'bubble','corrupted','crimson','icy','soul','summoner','warped','ancient' | ForEach-Object { "endermanoverhaul:${_}_pearl" }
$skip = '/lich|/candle_loot|/flower_loot'
# removed drops on these always become the better materials table; mutant skeleton parts always give normal materials
$boss = 'lord_pumpkinhead|/pumpkinhead|/krampus\.|missionary_raider|missioner|lifestealer|glutton_fish|supreme_|dire_hound_leader|nightmare_stalker|fallen_chaos_knight|wadjet|kobolediator|aptrgangr|ancient_remnant'
$jars = 'born_in_chaos*','CreeperOverhaul*','endermanoverhaul*','graveyard*','IllagerInvasion*','mowziesmobs*','L_Ender*','MutantMonsters*'

function Set-Prop($o, $n, $v) { if ($o.PSObject.Properties[$n]) { $o.$n = $v } else { $o | Add-Member -NotePropertyName $n -NotePropertyValue $v } }

# clean out the previous run
foreach ($ns in 'born_in_chaos_v1','creeperoverhaul','endermanoverhaul','graveyard','illagerinvasion','mowziesmobs','cataclysm','mutantmonsters','minecraft','serverbalance') {
  if (Test-Path "$out\$ns\loot_table") { Remove-Item "$out\$ns\loot_table" -Recurse -Force }
}
New-Item -ItemType Directory -Force "$out\serverbalance\loot_table" | Out-Null
$mek = 'mekanism:raw_osmium','mekanism:raw_tin','mekanism:raw_lead','mekanism:fluorite_gem','minecraft:redstone' | ForEach-Object {
  '{"type":"minecraft:item","name":"' + $_ + '","functions":[{"function":"minecraft:set_count","count":{"min":1,"max":2}}]}' }
[IO.File]::WriteAllText("$out\serverbalance\loot_table\materials.json", '{"type":"minecraft:generic","pools":[{"rolls":1,"entries":[' + ($mek -join ',') + ']}]}', $u8)

$best = @{ 'mekanism:alloy_infused' = '4,8'; 'mekanism:alloy_reinforced' = '1,3'; 'mekanism:advanced_control_circuit' = '2,4'; 'mekanism:energy_tablet' = '1,3'; 'mekanism:fluorite_gem' = '3,6' }.GetEnumerator() | ForEach-Object {
  $lo, $hi = $_.Value -split ','; '{"type":"minecraft:item","name":"' + $_.Key + '","functions":[{"function":"minecraft:set_count","count":{"min":' + $lo + ',"max":' + $hi + '}}]}' }
[IO.File]::WriteAllText("$out\serverbalance\loot_table\boss_materials.json", '{"type":"minecraft:generic","pools":[{"rolls":1,"entries":[' + ($best -join ',') + ']}]}', $u8)

# boss rewards: item = weight, min, max
$G = 'mekanismgenerators:'; $M = 'mekanism:'
$kits = @{
  boss_small = @{
    "${G}fission_reactor_casing" = 4,2,4; "${G}turbine_casing" = 4,2,4; "${M}advanced_energy_cube" = 3,1,1; "${M}elite_control_circuit" = 3,1,2
    "${M}alloy_reinforced" = 3,2,4; "${G}wind_generator" = 2,1,1; "${M}energy_tablet" = 2,3,6 }
  boss_medium = @{
    "${M}elite_energy_cube" = 4,1,1; "${G}fission_reactor_casing" = 4,4,8; "${G}fission_fuel_assembly" = 3,1,2; "${G}turbine_blade" = 3,2,4
    "${G}turbine_vent" = 2,2,4; "${G}advanced_solar_generator" = 2,1,1; "${G}gas_burning_generator" = 2,1,1; "${M}elite_tier_installer" = 2,1,1
    'mekanism_turrets:elite_laser_turret' = 2,1,1 }
  boss_big = @{
    "${M}ultimate_energy_cube" = 4,1,1; 'mekanism_turrets:ultimate_laser_turret' = 3,1,1; "${G}control_rod_assembly" = 3,1,2
    "${G}fission_reactor_port" = 2,1,2; "${G}electromagnetic_coil" = 2,1,2; "${G}saturating_condenser" = 2,1,2; "${G}gas_burning_generator" = 2,2,4
    "${M}ultimate_tier_installer" = 2,1,1; "${G}rotational_complex" = 1,1,1; "${M}quantum_entangloporter" = 1,1,1; "${M}digital_miner" = 1,1,1 }
}
foreach ($k in $kits.Keys) {
  $e = $kits[$k].GetEnumerator() | Sort-Object Name | ForEach-Object {
    '{"type":"minecraft:item","weight":' + $_.Value[0] + ',"name":"' + $_.Key + '","functions":[{"function":"minecraft:set_count","count":{"min":' + $_.Value[1] + ',"max":' + $_.Value[2] + '}}]}' }
  [IO.File]::WriteAllText("$out\serverbalance\loot_table\$k.json", '{"type":"minecraft:generic","pools":[{"rolls":1,"entries":[' + ($e -join ',') + ']}]}', $u8)
}
# which boss gives which kits
$tiers = @(
  @{ mobs = 'mutant_(enderman|skeleton|zombie)|dire_hound_leader|nightmare_stalker|supreme_bonescaller_stage_2|ignited_revenant|coral_golem|coralssus'; kits = @('boss_small') }
  @{ mobs = 'ender_golem|the_prowler|amethyst_crab|kobolediator|wadjet|aptrgangr|clawdian|ferrous_wroughtnaut|sculptor|umvuthi|lifestealer_true_form|missioner|missionary_raider|invoker'; kits = @('boss_medium') }
  @{ mobs = 'frostmaw|krampus|ender_guardian|netherite_monstrosity|the_harbinger|ancient_remnant|the_leviathan|scylla'; kits = 'boss_big', 'boss_medium' }
  @{ mobs = 'ignis|maledictus|lord_pumpkinhead_head|lich'; kits = 'boss_big', 'boss_big', 'boss_medium' }
)

$n = 0; $gone = 0; $cut = 0; $rewarded = @()
foreach ($jar in Get-ChildItem "$Server\mods\*.jar" | Where-Object { $f = $_.Name; $jars | Where-Object { $f -like $_ } }) {
  $z = [IO.Compression.ZipFile]::OpenRead($jar.FullName)
  foreach ($e in $z.Entries) {
    if ($e.FullName -notmatch '^data/([^/]+)/loot_table/(entities|chests)/.*\.json$' ) { continue }
    $tier = $null; if ($matches[2] -eq 'entities') { $who = $e.Name -replace '\.json$', ''; $tier = $tiers | Where-Object { $who -match "^($($_.mobs))$" } | Select-Object -First 1 }
    if ($e.FullName -match $skip -and -not $tier) { continue }
    $null = $e.FullName -match '^data/([^/]+)/loot_table/(entities|chests)/'
    $mob = $matches[2] -eq 'entities'
    $r = New-Object IO.StreamReader($e.Open()); $t = $r.ReadToEnd() | ConvertFrom-Json; $r.Close()
    if (-not $t.pools -and -not $tier) { continue }
    $changed = $false
    foreach ($p in @($t.pools | Where-Object { $_ -and $e.FullName -notmatch $skip })) {
      $new = @()
      foreach ($x in $p.entries) {
        $id = if ($x.name) { $x.name } else { $x.value }
        $w = if ($x.weight) { [int]$x.weight } else { 1 }
        if ($id -in $junk -or ($mob -and $id -in $junkMob) -or (-not $mob -and $id -in $junkChest)) {
          $changed = $true; $gone++
          $isBoss = $e.FullName -match $boss
          $part = if ($isBoss -or $e.FullName -match 'mutant_skeleton/') { 20 } elseif ($mob) { 3 } else { 6 }
          if ($part -lt 20) { $new += [pscustomobject]@{ type = 'minecraft:empty'; weight = $w * (20 - $part) } }
          $m = [pscustomobject]@{ type = 'minecraft:loot_table'; value = $(if ($isBoss) { 'serverbalance:boss_materials' } else { 'serverbalance:materials' }); weight = $w * $part }
          if ($x.conditions) { Set-Prop $m 'conditions' @($x.conditions) }
          $new += $m
        } elseif ($id -in $less) {
          $changed = $true; $cut++
          $new += [pscustomobject]@{ type = 'minecraft:empty'; weight = $w * 13 }
          Set-Prop $x 'weight' ($w * 7); $new += $x
        } else {
          if ($id -and $swap[$id]) { $changed = $true; $x.name = $swap[$id] }
          if ($id -in $pearls) { $changed = $true; $x.name = 'minecraft:ender_pearl' }
          Set-Prop $x 'weight' ($w * 20); $new += $x
        }
      }
      $p.entries = @($new)
    }
    if ($tier) {
      $changed = $true; $rewarded += $who
      Set-Prop $t 'pools' (@($t.pools | Where-Object { $_ }) + @($tier.kits | ForEach-Object { ('{"rolls":1,"entries":[{"type":"minecraft:loot_table","value":"serverbalance:' + $_ + '"}]}') | ConvertFrom-Json }))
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
"$n loot tables written: $gone junk drops removed, $cut made rarer, $($rewarded.Count) bosses with rewards: $($rewarded -join ', ')"
