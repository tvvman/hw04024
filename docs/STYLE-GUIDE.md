# Hollow County: Visual & UI Style Guide

Reference: gameplay of a realistic Roblox survival game the owner likes (9-min clip, analysed frame by
frame). Goal: match the FEEL and quality level, not copy it. Use original names, icons, layouts and
assets. **Read this file before any visual, UI, camera, lighting or asset work.**

Status markers: ✅ done · 🟡 partly done · ⏳ planned (see ROADMAP.md)

## 0. ART DIRECTION: REALISTIC (owner decision; replaces the earlier pixel style)

**Gritty, grounded, mid-2000s rural America gone quiet.** Overcast mornings, peeling paint, rusted
trucks, boarded windows. No neon, no cartoon outlines, no "gamey" highlights, **no pixel art**. The
world feels like people lived here, left in a hurry, and never came back. (Merged from the owner's
second style guide; the sections below still hold the notes from the gameplay clips.)

**Colour & light**
- Dynamic day/night; nights really dark (moon + ambient only). ✅
- Overcast, muted sky, low thick clouds; fog that never fully clears. ✅
- Colour grading desaturated, cool cyan-green shadows, warm amber highlights; subtle bloom only on
  wet/metal edges; sun rays off except dawn/dusk. 🟡 (grading exists; tune toward these numbers)
- Reference palette: sky `#6B7A8A`, distant trees `#3D4A3F`, dry grass `#8A7D5E`, rust `#7B4A2E`,
  peeling paint `#5A4F3D`, dried blood `#4A1A1A`, moonlight `#A8B8D0`.

**Materials:** cracked oily asphalt, spalled concrete with moss, greyed splintered wood, rusted
dented metal, mostly broken dusty glass, brown grass and dead kudzu (no bright green), murky still
water. No clean plastic, sci-fi panels or glowing emissives. 🟡 (Roblox materials now; real PBR
textures via MaterialVariants ⏳)

**Architecture (original):** ranch houses with sagging porches, two-storey farmhouses, mobile homes,
storm cellars; gas station with bent canopy, diner, hardware store, U-shaped motel; grain silo,
warehouse with jammed roller doors, water tower, power substation; brick sheriff's office, school with
collapsed gym roof, church with fallen steeple, clinic with rotted triage tents. All enterable,
lootable, hinged doors, interior debris that tells a story. 🟡 (farmhouse, gas station, clinic, sheriff,
garage, checkpoint, prison cell block ✅; diner, hardware, motel, silo, warehouse, water tower,
school, church, trailer ⏳)

**Props:** tire stacks, pallets, leaking drums, shopping carts, bikes, propane tanks, rotted sandbags,
rusted wire; wrecks (sedan on blocks, pickup in a ditch, jackknifed semi, burned ambulance, smashed
cruiser); hand-painted plywood signs ("QUARANTINE", "NO GAS", "THEY HEAR"), faded route markers. ⏳

**Sound:** wind in dry grass, a distant crow, creaking metal; surface-aware footsteps; dry mechanical
guns; wet throat sounds from zombies (no screams); diesel clatter from vehicles. ⏳ (slots exist)

**UI / HUD** ✅
- Font: one monospace font (Roboto Mono). Off-white text `#E8E4DC`, muted amber accents `#C8963A`,
  dried-blood red `#7A1F1F` for buttons, damage and alerts.
- Panels: dark semi-transparent, 1 px border `#3A342C`, 4 px rounded corners. No emojis.
- Damage vignette: dark red edges + colours drain, in 0.3 s, out 1.5 s. ✅ (FeedbackController)
- Hit direction: thin amber arc at the screen edge, fades in 0.8 s. ✅
- Nearest lootable container gets a soft amber outline. ✅

**Camera & movement** ✅
- First person by default; V for third person (pulled back ~16 studs, shoulder offset).
- Subtle head bob that scales with speed; sprint = FOV +5; crouch lowers smoothly; slide tips the
  view back 8°, dust puff, ~0.8 s, ends crouched.

## 1. Overall mood

- Grim, cold, realistic post-apocalypse. Late autumn / winter: snow on the ground, light snowfall, bare trees.
  The world also has other seasons (see **Seasons** below); winter is the signature look.
- Heavily desaturated, almost grey-blue. Very little saturated colour; the only strong colours are UI
  accents (red, green, yellow) and loot icons.
- Grounded, not cartoony: no bright Roblox plastic, no neon, no smooth default baseplate. (Pixel style, see 0.)
- Quiet and tense. The world feels empty and abandoned.

## 2. Lighting & atmosphere

- ✅ Lighting technology: Future. Shadows on.
- ✅ Atmosphere: noticeable haze. Distant objects fade into grey-white; you can see far, but it is soft.
- ✅ ColorCorrection: Saturation about -0.4 to -0.6, slight cool/blue tint by day, Contrast +0.1.
- ✅ Light Bloom only on bright snow and sky; SunRays subtle or off.
- ✅ Overcast cloudy sky by day (Clouds object, high cover, grey).
- ✅ Day/night cycle is part of the look:
  - Day: flat overcast grey-white light, soft shadows.
  - Sunset/dusk: dark red-brown/maroon sky, very dim world.
  - Night: VERY dark. Silhouettes only, so you need a flashlight (⏳ flashlight). Do not make night
    "blue and readable"; it should be dangerous.
- ✅ Snowfall: ParticleEmitter around the camera (small white soft flakes, slow, slight drift). Always
  on in outdoor areas **in winter**.

## 3. World & materials

- 🟡 Terrain: snow-covered grass, patches of tall frosted grass/weeds (white-tipped), mud and gravel
  along rail lines, dark asphalt roads. (✅ grass, tall grass, mud, asphalt road; ⏳ rail lines.)
- ⏳ Materials must look real: corrugated metal roofs and walls, red/brown brick, cracked concrete,
  weathered wood planks, rusty steel, chain-link fences, barbed wire.
- ⏳ Use MaterialVariants with pixel-art textures (see 0). Avoid plain SmoothPlastic.
- ⏳ Props everywhere: cardboard boxes, wooden crates, pallets, shipping containers, rusted wrecked
  cars, a military 4x4, lockers, shelving, fuel barrels, railway tracks, wagons, power lines, telegraph poles.
- ⏳ Buildings: industrial (warehouses, depots, sheds), small wooden houses, brick factory blocks, a
  prison, a hospital. Many have enterable interiors with loot.
- ⏳ Climbable: ladders on buildings, walkable roofs (rooftops are a big part of movement and fights).
- ⏳ Trees: tall bare deciduous trees and dark pines, partly snow-covered.

## 4. Camera

- ✅ Default: third-person, behind and above the character, fairly far back (you see the whole body
  and plenty of surroundings). NOT a tight over-the-shoulder camera.
- ✅ Shift-lock (Z) for aiming/strafing; character offset slightly to the side.
- ✅ Toggle first-person / third-person on V ("Perspective").
- ✅ Right mouse = aim (camera zooms in closer over the shoulder, a tiny crosshair of four small dots
  appears; see Combat feel); RMB+LMB = shoot ("Fight").
- ✅ No crosshair while not aiming.

## 5. Characters & gear

- ⏳ Players look like tactical survivors: dark/black clothing, plate carriers, combat helmets with NVG
  mounts, gas masks, chest rigs, large camo backpacks/duffel bags, slung rifles on the back.
- ⏳ Gear is visible on the character model (helmet, vest, backpack, weapon on back when holstered).
- ⏳ Mostly black, olive and grey colours; camo patterns on bags.
- ⏳ Use R15 avatars with layered/accessory gear models, not blocky placeholder parts.

## 6. Weapons

- 🟡 Realistic, detailed weapon models of real-world types (SMG, carbine, compact AK-style rifle,
  bolt-action sniper, pump shotgun, pistols). Use generic/original names in-game (e.g. "Compact SMG .45",
  "Bolt Rifle 7.62"). (✅ detailed Forma models for all 4 guns: docs/08-GUN-MODELS.md; Creator Store
  models also possible via docs/04.)
- ✅ Weapons have condition: Pristine (green text) / Worn (yellow) / Damaged (orange) / Broken (red).
  Worse condition = more jams. (⏳ wear from use / repair kits.)
- ✅ Each weapon shows ammo type + reserve count, e.g. ".45 ACP [61x]".
- ⏳ Fire mode switch on X (Semi-Auto / Full-Auto). Unload on U.
- ⏳ Attachments exist (e.g. suppressor) and show in the item tooltip.

## 7. HUD (in-game, not in a menu)

Clean, minimal, small text, dark semi-transparent panels, **pixel font** (Arcade; was Builder Sans
before the pixel decision), no big rounded cartoon buttons.

- ✅ Top centre: compass strip with headings (N, NE, E, SE, S, SW, W, NW) and degree ticks; a small
  triangle marks the facing direction. ✅ Pings/markers appear on the compass.
- ✅ Top right: small FPS and "Server: players/max" text.
- ⏳ Top centre-ish (red text): zone/event warnings when relevant (e.g. "Combat log active (25s)").
- 🟡 Bottom centre: hotbar of 5 square slots (numbered 1–5) with weapon/item icons (✅ server-driven
  slots; ⏳ item icons), plus ⏳ 2 special slots on the right: radio (walkie-talkie) and map.
- ✅ Under the hotbar: one row of key hints, small grey text:
  `[TAB] Inventory [Z] ShiftLock [V] Perspective [RMB+LMB] Fight [M] Map [ALT] Emotes`
  (only keys that already work are shown).
- ✅ Above the hotbar: ammo counter "18 / 30" (mag / mag size) with a small bullet icon, only when a
  gun is equipped.
- ✅ Left middle: weapon info panel when a gun is equipped: name, condition (coloured), ammo type +
  reserve, fire mode key, unload key.
- ⏳ Bottom left: body status icon, a small white anatomical figure with heart and blood-drop icons
  that change colour for bleeding, hunger, thirst and injuries. NO big health bar.
- ⏳ Left side: chat with small text and a "(Walkie)" tag on radio messages.
- ✅ Interaction prompts: small dark pill in the world near the object ("Pick up M4", "Search crate").
- ✅ Light vignette around the screen edges.

## 8. Inventory screen (TAB) 🟡

Status: ✅ overlay with dim + blur, tab bar (only Inventory works yet), three columns (Looting with a
Ground section, Equipment with character preview + hotbar slots, Inventory with Direct Storage
(used/capacity)), tiles sized by slot count, red medical tiles, condition bars, drag & drop, click
quick-move, right-click menu (Use / Drop), tooltips, gamepad navigation. ⏳ gear slots (helmet, vest,
backpack, mask, clothing), extra storage from backpacks/duffel bags, item icons, "Uses left".


Full-screen overlay with the world dimmed and blurred behind it.

- Top tab bar: Inventory · Faction · Settings · Friends · Report Player · Main Menu. Active tab underlined/red.
- Three columns:
  - Left, "Looting": the container you are searching (crate, locker, dead body, ground) as a grid of
    item icons, with a name and capacity, e.g. "Military Crate (6/20)". There is also a "Ground" section.
  - Centre, "Equipment": 3D preview of your character with gear slots around/below it: primary weapon,
    secondary weapon, helmet, vest, backpack, mask, clothing, plus a "Hands" slot.
  - Right, "Inventory": storage per container you wear, e.g. "Direct Storage (18/48)",
    "Duffel Bag (32/64)", each shown as a grid.
- Items are icon tiles (realistic small renders, not emojis); size reflects slot count. Medical items
  have a red icon background.
- Drag and drop between columns. Hovering shows a tooltip card (name, description, condition, stats,
  "Uses left: 3/3").
- Dark grey panels, thin borders, small headers.

## 9. Map (M) ✅ (docs/13-ISLAND.md)

Built: pixel-style top-down map drawn from the island data, A–H × 1–8 grid, original place names,
red main / yellow side roads, river + lake, a handwritten-style note, your position + facing, place name
when you enter. Not yet: faction mates and pings on the map ⏳.


- Full-screen illustrated paper/satellite-style top-down island map, muted green/blue, with a
  letter-number grid (A–H × 1–8) on the edges.
- Hand-drawn style location labels (ORIGINAL names), a "stay alert"-type handwritten note in a corner.
- Shows the player's position; faction mates and pings are shown too.
- Layout reference (owner's screenshot of a map they like), use as INSPIRATION only:
  - one big island filling an A–H × 1–8 grid, sea along the east and south coast, beaches on the west;
  - a river winding through the middle with a few lakes;
  - main roads (drawn red) form a big loop linking every major location; smaller roads (yellow) branch
    off to villages, farms and dead ends; grid-like streets inside towns;
  - about 10–12 named locations spread evenly: farmland in a corner, a prison with a "keep out" zone,
    a walled town, a hospital town, a quarry, a motel, a police station, an outpost, coastal camps;
  - a handwritten "stay alert"-type note in a corner.
- Our map must have its **own layout and original names** (see ROADMAP.md: Millbrook Farms,
  Greystone Correctional, St. Avery Medical Center, Copperhead Quarry, Fort Haven, …). Do not trace
  the reference map or reuse its location names.

## 10. Sound & feel (from owner, to fill in)

- Gunshots: loud, punchy, echoing outdoors.
- Snow crunch footsteps, wind ambience, distant zombie groans.
- TODO (owner): describe recoil, running speed, and anything else you like or dislike.

## 11. Seasons

- ✅ The world is not always winter. Support seasons (spring / summer / autumn / winter) by swapping
  terrain colours, grass, foliage and snow particles. (✅ terrain colours, tall grass, snowfall per season;
  ⏳ foliage/trees.)
- Summer (night) look: dark green tall grass, no snow, ⏳ fireflies-like specks.
- ✅ Each server has its own season (shown in the server browser), which changes the map look.
- Summer servers: dark green grass, ⏳ heavy grey fog in forests, overcast sky, tall dry grass clumps,
  ⏳ cars abandoned in the grass. (⏳ per-season fog/lighting.)
- How it works: `Shared/Config/Seasons.luau` (looks), `SeasonService` (server picks the season),
  `SeasonController` / `TallGrassController` / `SnowController` (clients draw it).

## 12. Damage feedback ⏳

- When you get hit, a strong red vignette covers the screen edges and fades out over ~1–2 s.
  The more damage, the stronger.
- The whole screen also gets a strong red tint (on top of the red edge vignette) when you take damage.
- Red marks appear on the top compass strip showing the direction the shots came from.
- The body status icon (bottom-left) reacts: the heart turns red/orange and red blood drips appear next
  to it while bleeding. A small extra icon appears next to it for status effects (e.g. in a vehicle).

## 13. Squad list ⏳

- Left side, under the top-left corner: a compact list of faction/squad members with tiny round
  avatars, names and a small value next to each (distance or health), in faint grey text.
  Dead/far members are dimmer.

## 14. Vehicles ✅ (docs/09-VEHICLES.md)

- Inside a car the camera stays third-person behind the car. ✅ (Roblox default follow camera)
- The driver/seat is shown with a thin glowing blue outline through the car body so you can see who
  sits where. ✅
- Key prompts appear on the left: [F] Start engine, [X] Exit vehicle. ✅ (panel with name, km/h, fuel)
- Cars are dark, faded sedans, no headlights unless the engine is on. ✅ Blocky pixel-style models
  (section 0) instead of realistic ones; pixel textures come with the texture pack ⏳.

## 15. Combat feel

- ⏳ Close-quarters fights inside small dark buildings are common: narrow doors, corners, ladders.
- ✅ Muzzle flash is a big bright white-yellow glow with lens flare that lights up the dark room for a moment.
- ✅ When aiming, the crosshair is tiny: four small dots, not a big circle.
- ⏳ Doors show a small prompt: [F] Open / Close.
- ⏳ Suppressed weapons exist (e.g. a suppressed DMR with 9x39 ammo, 20-round mag, full-auto).

## 16. Main menu (before spawning) ✅ (docs/11-MENUS.md)

Built: Home / Servers / Faction / Settings / Credits; logo, current server, PLAY GAME, "Your survivor"
card (instead of a store item: no store yet), Latest Update changelog, orbiting camera or a `MenuCamera`
part. Not yet: Character and Store tabs, "NEW" badge, your character standing in the scene ⏳.


- Full-screen menu with a 3D scene in the background: your character standing in a fortified spot
  (sandbags, ivy, wooden beams), snow falling.
- Top nav bar, small caps text: Home · Servers · Character · Store · Faction · Settings · Credits.
- Left side: big game logo (white + red), "Current server: <name>", a big red "PLAY GAME >" button,
  and a "Featured item" store card under it.
- Right side: "Latest Update" panel, a scrollable changelog with coloured section headers and bullet points.
- Screenshot details: active nav item underlined in red, a small red "NEW" badge on a tab; logo is
  heavy condensed caps, white word over a red word (ours: original **Hollow County** logo, never theirs);
  changelog entries = small orange build/date line, yellow caps section title, grey bullets; the panels
  are dark see-through over the 3D scene.

## 17. Server browser ✅ (docs/11-MENUS.md)

Built: Official list from a MemoryStore, all columns except region (Roblox gives no server location),
search + PvP/population filters, version tag, colours as below, JOIN SERVER via a server-checked
teleport. Community tab ⏳.

(✅ after choosing a spawn: black screen "Generating Spawn Location" + spinner, then a random spawn.)


- Tabs: Official / Community. Table columns: server name, PvP on/off, uptime, SEASON
  (Winter/Autumn/Spring/Summer), region flag, players (e.g. 31/50). Search box on the right, red PLAY button.
- Each server has its own season, which changes the map look (snow vs green summer). (✅ server-side season exists.)
- Screenshot details: dark red header row, dark rows with a small grey version tag in the corner,
  the selected row highlighted dark red; PvP "Enabled" in orange, "Disabled" in green; player count
  coloured by how full the server is (white → yellow → orange); server names are short and moody
  (use our own, e.g. "Frozen Crossing", "Dead Signal").
- After joining: black screen with "Generating Spawn Location" + small spinner, then a random spawn.

## 18. Death screen ✅

(✅ grey world, YOU DIED, skull, Life #, Cause of Death, Days Survived, Spawn at banner / randomly;
✅ your body stays in the world as a lootable corpse with all your gear.)


- The world turns grey/desaturated, the camera stays on your body. Fades in centred: "YOU DIED", a big
  white skull, then "Life #73" (counts how many lives you've had), "Cause of Death: Human Violence"
  (or Zombie, Bleeding, Starvation...), "Days Survived: 0".
- Your body stays in the world as a lootable corpse with all your gear.

## 19. Faction screen (Faction tab) ✅

- Screenshot details: each panel has a small centred title with a thin red line under it; small
  pencil icons to edit name/emblem; "Established on <date>" and the faction ID in tiny grey text under
  the emblem; member rows show the Roblox avatar, @name, a green online dot, and a dark "Invite" button.

- Three panels: "Message Board" (faction chat/notes) on the left; the faction emblem in the middle (a
  shield icon by default; owner can edit name/emblem with pencil icons) and a "Place Banner" button;
  "Members (n)" list on the right with Roblox avatars, names and an "Invite" button for nearby/online players.

## 20. Radial menu ⏳

- Hold a key to open a dark semi-transparent circular wheel in the centre of the screen, split into
  segments (emotes / quick actions).

## 21. Movement & world ⏳

- Sprint (Shift / L3), crouch (C / B) and slide (crouch while sprinting) with dust and bent-leg
  poses. ✅ (docs/10-MOVEMENT.md; uploaded animations can replace the poses ⏳)

- You can climb wooden power poles and walk along cables between them, plus ladders and rooftops.
- Horses exist and can be ridden.
- Big landmarks: a tall water tower on a red-railed metal platform, industrial yards with rusty fuel
  tanks, forklifts, scrap piles, shipping containers, chain-link fences with barbed wire, an outdoor
  cafe with umbrellas and plastic chairs.

## 22. Vehicles & fuel 🟡

- Cars need fuel. A Jerry Can item shows its fill % in the weapon/item panel; use it on a car to refuel.
  ✅ (fill % on the inventory tile + tooltip; refuel from the right-click menu)
- In the car: [F] Start/Stop Engine (HOLD), [X] Exit. ✅ A small car icon appears next to the body
  status icon. ⏳ (body status icon not built yet)

## 23. Gear ⏳

- Ghillie suits exist (full camo cover for sneaking in grass).
- Gear also shown in the item info panel: e.g. revolver ".357 Magnum", pump shotgun "12 Gauge",
  condition Worn/Pristine. (✅ the weapon panel already shows ammo type and a Condition if set.)
- A small red "Combat log active (25s)" text appears at the top after fighting: leaving the game during
  it kills you or leaves your body behind.

## 24. Loading & spawn ⏳

- Game start: black screen, game logo in the centre, small spinner and "Loading Game".
- ✅ Fresh spawn: you start with an empty hotbar and no gear (⏳ radio + map). Everything else must be
  looted. (Studio gives a test kit when your inventory is empty.)

## 25. Factions (more) ✅

- "Create Faction" screen: fields Faction Name, Faction Motto, Faction Icon (Roblox image ID), shield
  icon preview, red "CREATE FACTION" button.
- Faction invites appear as a small popup at the top of the screen: "<Name> has invited you to their
  faction" with Accept / Decline.
- Squad/faction mates are shown with their name above the head and a thin blue glowing outline that is
  visible through walls, so you never shoot your own people.

## 26. Night vision ⏳

- NVGs are an item you equip on the helmet; a [Y] Toggle NVGs prompt appears on the left when equipped.
- Night vision view = green/monochrome bright image with noise.
- Screenshot details (night, no NVGs): almost black, fog swallows everything past ~30 studs, only
  faint shapes and the odd lit window; snow still visible near the camera. The HUD stays readable.

## 27. Combat feedback (more)

- ✅ Hitting a player shows a dark red blood splash at the hit point (blood mist + wound mark, server-confirmed).
- ⏳ When you take damage the whole screen gets a strong red tint plus the red edge vignette (see 12).
- ⏳ Long-range scope also on assault rifles with optics (e.g. bullpup 5.56 rifle with scope): round
  black scope overlay, mil-dot crosshair, "Sensitivity" + "[LCTRL / B] Hold Breath" text.
- ⏳ Light machine guns exist (e.g. 75-round drum, 7.62x39).

## 28. World (more locations & props) 🟡

Built (docs/12-BUILDINGS.md): farmhouse, gas station with canopy and pumps, clinic, sheriff outpost
(made-up "Sheriff" sign), garage, military checkpoint; openable doors, boarded/broken windows. Blocky
pixel style instead of the realistic look below. Not yet: prison, warehouse, rail yard, motel ⏳.


- Prison interior: brick and white-washed walls, cell doors with small barred windows, benches, blood
  stains on walls and doors, cardboard boxes.
- Big indoor garage/warehouse lit by warm orange lamps: parked military 4x4s, old sedans, rows of metal
  lockers, shelves.
- Rail yard: many parallel tracks overgrown with tall grass, derailed freight wagons, an old yellow
  locomotive, an abandoned military truck.
- Roadside area: gas station with canopy, motel, small shops, parking lots with painted lines and
  disabled-parking signs, burnt rusted car wrecks.
- Rivers and lakes you can wade through; shallow water with reflections.
- Abandoned police cruisers with a generic, made-up "County Sheriff"-style livery (not a real state's).
- Industrial zone: tall multi-storey concrete factory, high chain-link fences with barbed wire,
  sheet-metal hangars. Rooftops are big walkable corrugated-metal surfaces (some with glass skylights).
- Summer: lush tall green grass with dirt paths and mud patches, birch and pine trees, soft fog; very
  realistic grass is a big part of the look (✅ tall grass exists; swap in a real grass mesh via
  `ReplicatedStorage.GrassTuft` for the realistic look).

## 29. Zombies: our own design (no reference yet) 🟡

- 🟡 Slow shambling walkers in torn, dirty clothes, grey skin. (✅ grey skin, dark dirty colours,
  shamble animation; ⏳ real torn clothing textures / a zombie face via the slots in Zombies.luau.)
- 🟡 Groan sounds (⏳ needs audio ids); ✅ attracted by gunshots (each gun's `noiseRadius`) and thrown
  bottles/rocks.
- ✅ Dangerous in groups (hordes), not alone. Name: "the Hollow". See docs/05-ZOMBIES.md.

## Assets

- Free Creator Store models: delete every Script/LocalScript inside before use (backdoor risk).
  See docs/04-CREATOR-STORE-MODELS.md.

## 30. Notes from the owner's latest screenshots (snowy suburb, house interior)

- **Starter quests** panel top right: "STARTER QUESTS 0/4": Find food or water, Explore a nearby
  location, Kill a zombie, Find a backpack; under it the nearest place + distance ("Gas Station - 123 M");
  a reward strip "REWARD IN 4 QUESTS: FREE STARTER PACK" with item icons. ✅ (SurvivalHud + QuestService; reward = M1911, .45 ammo, bandages, water, beans; once ever)
- **Key bar** above the hotbar, one box per key: L-SHIFT Sprint (Hold), C Crouch, X Lay Down,
  L-ALT/V Perspective, M Map, TAB Inventory. ✅
- **Hotbar:** 7 numbered slots, dark diagonal-striped, selected one outlined white; slot 7 = flashlight /
  radio with a red dot. 7 slots ✅, striped look + flashlight ⏳
- **Bottom left:** hunger (stomach), thirst (drop), health (heart) icons over one bar; a class line
  ("MEDIC T1 · HEAL 350 HP · 0/350"). Survival bars ✅ (HEALTH / FOOD / WATER meters), classes ⏳
- **Nearest place marker** in the world: house icon + "Gas Station - 117 M" floating over it. ✅ (until you finish "Explore")
- **"PROTECTED"** with a shield in the middle after spawning. ✅ (30 s, ends when you shoot)
- **Lay down** (prone) on X. ✅
- **Interaction:** "[E] Search" small key box next to the object. ✅ E is the interaction key now.
- **Houses:** white/grey walls, dark wood floors, kitchen with fridge, stove with burners, sink, microwave,
  wall cabinets, a tiled kitchen floor, dining table + chairs, windows with frames and crossbars, doors
  with glass panes, bookshelves full of books, small wall shelves. ✅ detail pass (burners, oven window, microwave, cabinet doors + knobs, fridge handle, tap, books on every shelf, window crossbars); tiled kitchen floor ✅, door glass + panels + knobs ✅
- **Outside:** snowy suburb, siding houses, wooden power poles with wires along the road, pines,
  sidewalks. Power poles ✅ (every 70 studs along all roads, sagging wires, transformers)
- Zombies in plaid shirts / camo, arms forward. ✅ (reach pose)

## 31. Notes from the second screenshot set (character screen, map, inventory, scope)

- **Character tab:** left panel with Skin swatches (11 tones), Hair Color swatches (some locked), Face grid,
  Hair grid, Facial Hair grid; a column of big category icons (outfits, head, shirt, pants, hat, cabinet,
  kit box); "Equipped Items" thumbnails top right; character in the middle on a blurred room. ✅ (tile grids, HEAD / SHIRT / PANTS / GEAR column, Equipped Items; text tiles until we have icon images)
- **Locked items** with a padlock and "0/5" counters. ✅ "LOCKED" tiles (gear + bright hair colours) open after the starter quests; counters ✅ (zombie kills: hair colours 25/50/100/200/400, Balaclava 40, Duffel 75, Gas Mask 150)
- **Map:** paper-style map with an A–H / 1–8 grid, hand-written place names, a green "YOU" arrow,
  "STAY ALERT STAY ALIVE" scribbled in a corner, key hints along the bottom. Grid ✅, greener paper colours + grey roads ✅
- **Inventory:** "Vicinity / Ground" on the left, "Equipment" in the middle (character preview, 2 gun
  slots + helmet / vest / backpack slots, "Hands"), "Inventory" on the right with "Direct Storage (40/40)"
  and a bag section ("Military Duffel Bag (64/64)"). Backpacks give space ✅ (Daypack +10, Hiking Pack +20); Vicinity column, "Hands", bag as its own section ✅; helmet/vest slots under the preview ⏳
- **HUD:** compass strip top middle with degrees ✅, FPS + "Server: 34/50" top right ✅, survival icons
  bottom left ✅, hotbar with T (radio) and M (map) slots ⏳, bottom key line
  "[TAB] Inventory [Z] ShiftLock [V] Perspective [RMB+LMB] Fight [M] Map [ALT] Emotes" ✅ (our key bar)
- **Gun info** on the left while holding a gun: name, condition ("Pristine" in green), ammo type with
  count "[88x]", "[X] Semi-Auto" fire mode, "[U] Unload". ✅ (WeaponHud panel)
- **Scope:** full-screen black ring with a duplex reticle, "Sensitivity: 0.04", "[LCTRL / B] Hold Breath". ✅ (ScopeOverlay: 4x Scope + built-in sniper scopes, breathing sway)
- **Food items:** MRE packs in the inventory. ✅ (CannedBeans, MRE, Chips, Water Bottle, Soda)
- **World:** snow ground, frosted grass ✅ (winter season), plywood / boarded windows ✅, brick foundations ✅

## 32. Owner's rules (latest)

- **Clothes are chosen on the Character screen** (all four sections) and saved: never found or dropped. ✅
- **Armour is loot:** Combat / Riot Helmet (head), Plate Carrier / Police Vest / Chest Rig (body). Right-click
  -> Wear; worn armour shows in the "Armour" row, replaces your hat / vest look, cuts damage (helmets vs
  headshots, vests vs everything else and half vs zombie bites) and drops on your body when you die. ✅
- **Radio:** carry a Hand Radio, press T to talk to your faction (no faction: open channel). ✅
- **Loot zones:** every place is Green / Yellow / Red (Island.lua `zone`). Better loot in Yellow / Red
  (extra rolls, HighTier chance) comes with more, tougher, faster zombies. Shown on the map (coloured
  circles), on the HUD ("RED ZONE") and with the place name when you arrive. ✅
- **Scale:** houses must tower over a survivor (walls ~2.5x your height). Buildings are built 1.3x. ✅
- **Crouch:** low ready crouch, feet flat, short steps while moving. ✅
- **Weapons & items in 3D:** every gun and common item has a detailed part-built model
  (`tools/gen_item_models.py` -> `Config/ItemModels.luau`): round barrels, rails, sights, curved mags,
  stocks, scopes, bipods. Used in your hands, on the ground and as 3D pictures on inventory / hotbar tiles.
  Imported meshes (WeaponModelSetup) still win when present. ✅
- **Suppressor:** round can with rings on the muzzle; quieter shot, almost no flash, zombies hear less. ✅
- **Emotes:** removed for now (owner).
- **Melee:** Combat Knife, Machete, Crowbar, Baseball Bat, Fire Axe (hotbar, click to swing, quiet). ✅
- **Medical in the hotbar:** bandage / IFAK / medkit, click to use. ✅  No classes (owner's call).
