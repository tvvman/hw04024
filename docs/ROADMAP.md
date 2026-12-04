# Roadmap & world bible

## The rule: inspired, not copied

Hollow County plays like the survival games our players love (loot, factions, zombies,
PvP, community servers) but every name, place, character and asset is **ours**.
Don't use names from the TV show or other games (no "walkers", no famous towns or characters,
no copied maps/logos/models). Players who know the genre will feel at home anyway.

**Our zombies:** *the Hollow* ("a Hollow", "Hollows"), which ties into the county's name.

## The island (system #7): original locations

A large island in the American South, cut off after the outbreak. Roads link everything;
a river and a ring road make natural routes and ambush spots.

| Location | What it is | Loot tier |
|---|---|---|
| **Millbrook Farms** | farmland, barns, silos, fields of tall grass | low (food, tools) |
| **Greystone Correctional** | fenced prison, guard towers, cell blocks | high (guns, armor) |
| **St. Avery Medical Center** | multi-floor hospital | medical |
| **Copperhead Quarry** | open pit, machinery, cliffs | tools, explosives |
| **Hollow County Sheriff's Office** | police station, armory (keycard) | guns, ammo |
| **Lucky Pines Motel** | roadside motel + gas station | mixed |
| **Fort Haven** | walled town, safe-ish trading hub | mixed |
| **Radio tower / National Guard checkpoint** | military | high, contested |

## Systems (build order)

1. ✅ **Guns**: server hit validation, falloff, headshots, jamming, crossbow projectile
2. ✅ **The Hollow (zombie AI)**: wander → hear (gunshots use `noiseRadius`) → see → chase; hordes;
   throw bottles/rocks to make noise and pull them away (server-simulated like the crossbow bolt)
3. ✅ **Loot + inventory + saving**: server-only inventory, DataStore with session locking, loot respawn timers
4. ✅ **Factions**: create/join, owner-made ranks with permissions, faction banners as respawn points
   with a **respawn cooldown timer** (stops a team respawning instantly on a fight)
5. ✅ **Team ping (G)**: visible to faction members only
6. ✅ **Vehicles**: car + motorcycle, fuel + Jerry Cans, server speed/teleport checks, parked = anchored
   (still to do: damage/wrecks, running people over, engine sounds)
7. ✅ **The island map**: terrain, 10 places, roads, river, lake, forests, [M] map (docs/13-ISLAND.md)
8. **Movement anti-cheat**: speed, teleport and noclip (inside walls) checks, rubber-band + flag
9. **Admin tools**: report button ✅ (TAB → Report Player, saved for admins), flag log panel,
   kick/ban with Roblox Ban API, whitelisted admin commands

## From the style guide (docs/STYLE-GUIDE.md), not built yet

Flashlight / headlamp (nights are pitch dark) · weapon condition (Pristine → Broken, more jams) ·
fire-mode switch (X) and unload (U) · attachments (suppressor) · TAB inventory screen (Looting /
Equipment / Inventory columns, drag & drop, tooltips) · M map with grid and original location names ·
body-status icon (bleeding, hunger, thirst) · interaction prompts (dark pill) · radio + map hotbar
slots and "(Walkie)" chat · compass pings · combat-log warning · tactical survivor gear on characters ·
realistic PBR props/buildings, ladders and walkable roofs · snow-crunch footsteps, wind ambience.

Also from the second clip: red damage vignette + hit-direction marks on the compass · squad list
(top-left) · vehicle seat outlines and [F]/[X] prompts ✅ · door prompts · suppressed weapons (DMR 9x39) ·
summer fireflies · seasonal foliage/trees.

And from 8 more clips: main menu with 3D background, PLAY button and changelog · server browser with
per-server season · "Generating Spawn Location" + random spawn · death screen (Life #, cause of death,
days survived) + lootable corpse · faction screen (message board, emblem, Place Banner, members,
Invite) · radial menu · climbable power poles and cables · horses · landmarks (water tower,
industrial yards, outdoor cafe) · fuel + Jerry Can ✅ · ghillie suits · combat-log timer.

And from the latest batch: loading screen · fresh spawn with only radio + map · Create Faction screen ·
invite popup · blue through-wall outline + name tags for faction mates · NVGs ([Y], green noisy view) ·
red damage tint · scoped assault rifles + LMGs · prison interior, lamp-lit garage, rail yard, roadside
gas station/motel, rivers/lakes, sheriff cruisers, industrial zone, birch/pine forests.

## Decided by the owner

- **Realistic style** (STYLE-GUIDE section 0, replaced the earlier pixel style): mono font, amber/blood
  UI, first-person camera feel, damage vignette ✅; PBR textures via MaterialVariants, more building
  types, props, wrecks, sounds ⏳. Ideas from the owner's second plan (items like flashlight, NVG,
  suppressor, food/water; diner, motel, school, church, rail yard, swamp) are on the list.
- **Sliding:** sprint + crouch = short slide ✅ (docs/10-MOVEMENT.md). The server allows each slide;
  the movement anti-cheat will check speeds against `MovementService.maxSpeed` ⏳.

## Ideas for later (players ask for these)

Bleeding + bandages · private storage boxes · seasons/weather · military supply drops (plane flyover) ·
handcuffs / hands-up robbing · community servers with editable rules · weapon condition + cleaning kits ·
proximity chat + walkie-talkie · console action wheel
