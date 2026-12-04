# Hollow County: Visual & UI Style Guide

Reference: gameplay of a realistic Roblox survival game the owner likes (9-min clip, analysed frame by
frame). Goal: match the FEEL and quality level, not copy it. Use original names, icons, layouts and
assets. **Read this file before any visual, UI, camera, lighting or asset work.**

Status markers: ✅ done · 🟡 partly done · ⏳ planned (see ROADMAP.md)

## 1. Overall mood

- Grim, cold, realistic post-apocalypse. Late autumn / winter: snow on the ground, light snowfall, bare trees.
  The world also has other seasons (see **Seasons** below); winter is the signature look.
- Heavily desaturated, almost grey-blue. Very little saturated colour; the only strong colours are UI
  accents (red, green, yellow) and loot icons.
- Realistic, not cartoony: no bright Roblox plastic, no neon, no smooth default baseplate.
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
- ⏳ Use PBR SurfaceAppearance / MaterialVariants (textures with normal maps). Avoid plain SmoothPlastic.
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
  "Bolt Rifle 7.62"). (Placeholders now; real models via docs/04-CREATOR-STORE-MODELS.md.)
- ⏳ Weapons have condition: Pristine (green text) / Worn (yellow) / Damaged (orange) / Broken (red).
  Worse condition = more jams. (The HUD already shows a `Condition` attribute if a gun has one.)
- ✅ Each weapon shows ammo type + reserve count, e.g. ".45 ACP [61x]".
- ⏳ Fire mode switch on X (Semi-Auto / Full-Auto). Unload on U.
- ⏳ Attachments exist (e.g. suppressor) and show in the item tooltip.

## 7. HUD (in-game, not in a menu)

Clean, minimal, small text, dark semi-transparent panels, thin white/grey sans-serif font (e.g.
Gotham/Builder Sans), no big rounded cartoon buttons.

- ✅ Top centre: compass strip with headings (N, NE, E, SE, S, SW, W, NW) and degree ticks; a small
  triangle marks the facing direction. ⏳ Pings/markers appear on the compass.
- ✅ Top right: small FPS and "Server: players/max" text.
- ⏳ Top centre-ish (red text): zone/event warnings when relevant (e.g. "Combat log active (25s)").
- 🟡 Bottom centre: hotbar of 5 square slots (numbered 1–5) with weapon/item icons, plus ⏳ 2 special
  slots on the right: radio (walkie-talkie) and map.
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
- ⏳ Interaction prompts: small dark pill in the world near the object ("Pick up M4", "Search crate").
- ✅ Light vignette around the screen edges.

## 8. Inventory screen (TAB) ⏳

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

## 9. Map (M) ⏳

- Full-screen illustrated paper/satellite-style top-down island map, muted green/blue, with a
  letter-number grid (A–H × 1–8) on the edges.
- Hand-drawn style location labels (ORIGINAL names), a "stay alert"-type handwritten note in a corner.
- Shows the player's position; faction mates and pings are shown too.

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
- Red marks appear on the top compass strip showing the direction the shots came from.
- The body status icon (bottom-left) reacts: the heart turns red/orange and red blood drips appear next
  to it while bleeding. A small extra icon appears next to it for status effects (e.g. in a vehicle).

## 13. Squad list ⏳

- Left side, under the top-left corner: a compact list of faction/squad members with tiny round
  avatars, names and a small value next to each (distance or health), in faint grey text.
  Dead/far members are dimmer.

## 14. Vehicles ⏳

- Inside a car the camera stays third-person behind the car.
- The driver/seat is shown with a thin glowing blue outline through the car body so you can see who
  sits where.
- Key prompts appear on the left: [F] Start engine, [X] Exit vehicle.
- Cars are dark, realistic sedans, no headlights unless the engine is on.

## 15. Combat feel

- ⏳ Close-quarters fights inside small dark buildings are common: narrow doors, corners, ladders.
- ✅ Muzzle flash is a big bright white-yellow glow with lens flare that lights up the dark room for a moment.
- ✅ When aiming, the crosshair is tiny: four small dots, not a big circle.
- ⏳ Doors show a small prompt: [F] Open / Close.
- ⏳ Suppressed weapons exist (e.g. a suppressed DMR with 9x39 ammo, 20-round mag, full-auto).

## 16. Main menu (before spawning) ⏳

- Full-screen menu with a 3D scene in the background: your character standing in a fortified spot
  (sandbags, ivy, wooden beams), snow falling.
- Top nav bar, small caps text: Home · Servers · Character · Store · Faction · Settings · Credits.
- Left side: big game logo (white + red), "Current server: <name>", a big red "PLAY GAME >" button,
  and a "Featured item" store card under it.
- Right side: "Latest Update" panel, a scrollable changelog with coloured section headers and bullet points.

## 17. Server browser ⏳

- Tabs: Official / Community. Table columns: server name, PvP on/off, uptime, SEASON
  (Winter/Autumn/Spring/Summer), region flag, players (e.g. 31/50). Search box on the right, red PLAY button.
- Each server has its own season, which changes the map look (snow vs green summer). (✅ server-side season exists.)
- After joining: black screen with "Generating Spawn Location" + small spinner, then a random spawn.

## 18. Death screen ⏳

- The world turns grey/desaturated, the camera stays on your body. Fades in centred: "YOU DIED", a big
  white skull, then "Life #73" (counts how many lives you've had), "Cause of Death: Human Violence"
  (or Zombie, Bleeding, Starvation...), "Days Survived: 0".
- Your body stays in the world as a lootable corpse with all your gear.

## 19. Faction screen (Faction tab) ⏳

- Three panels: "Message Board" (faction chat/notes) on the left; the faction emblem in the middle (a
  shield icon by default; owner can edit name/emblem with pencil icons) and a "Place Banner" button;
  "Members (n)" list on the right with Roblox avatars, names and an "Invite" button for nearby/online players.

## 20. Radial menu ⏳

- Hold a key to open a dark semi-transparent circular wheel in the centre of the screen, split into
  segments (emotes / quick actions).

## 21. Movement & world ⏳

- You can climb wooden power poles and walk along cables between them, plus ladders and rooftops.
- Horses exist and can be ridden.
- Big landmarks: a tall water tower on a red-railed metal platform, industrial yards with rusty fuel
  tanks, forklifts, scrap piles, shipping containers, chain-link fences with barbed wire, an outdoor
  cafe with umbrellas and plastic chairs.

## 22. Vehicles & fuel ⏳

- Cars need fuel. A Jerry Can item shows its fill % in the weapon/item panel; use it on a car to refuel.
- In the car: [F] Start/Stop Engine (HOLD), [X] Exit. A small car icon appears next to the body status icon.

## 23. Gear ⏳

- Ghillie suits exist (full camo cover for sneaking in grass).
- Gear also shown in the item info panel: e.g. revolver ".357 Magnum", pump shotgun "12 Gauge",
  condition Worn/Pristine. (✅ the weapon panel already shows ammo type and a Condition if set.)
- A small red "Combat log active (25s)" text appears at the top after fighting: leaving the game during
  it kills you or leaves your body behind.

## Assets

- Free Creator Store models: delete every Script/LocalScript inside before use (backdoor risk).
  See docs/04-CREATOR-STORE-MODELS.md.
