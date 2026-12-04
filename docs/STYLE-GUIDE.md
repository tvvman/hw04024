# Hollow County: Visual & UI Style Guide

Reference: gameplay of a realistic Roblox survival game the owner likes (9-min clip, analysed frame by
frame). Goal: match the FEEL and quality level, not copy it. Use original names, icons, layouts and
assets. **Read this file before any visual, UI, camera, lighting or asset work.**

Status markers: ✅ done · 🟡 partly done · ⏳ planned (see ROADMAP.md)

## 1. Overall mood

- Grim, cold, realistic post-apocalypse. Late autumn / winter: snow on the ground, light snowfall, bare trees.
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
  on in outdoor areas.

## 3. World & materials

- 🟡 Terrain: snow-covered grass, patches of tall frosted grass/weeds (white-tipped), mud and gravel
  along rail lines, dark asphalt roads.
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
- ✅ Right mouse = aim (camera zooms in closer over the shoulder, small crosshair circle appears);
  RMB+LMB = shoot ("Fight").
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

## Assets

- Free Creator Store models: delete every Script/LocalScript inside before use (backdoor risk).
  See docs/04-CREATOR-STORE-MODELS.md.
