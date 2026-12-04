# 08: Gun models made with Forma

The 4 guns now have proper 3D models built with **Forma** (github.com/wrong-nebula/forma), a small
code-driven 3D modeling tool ("headless Blender"). Each gun is a short script you can read and change.

| File | What |
|---|---|
| `assets/forma/Pistol.forma` … `Crossbow.forma` | the model scripts (shapes, cuts, bevels) |
| `assets/forma/Pistol.glb` … `Crossbow.glb` | the exported 3D models: **import these into Studio** |
| `assets/forma/previews/*.png` | 4-view pictures of each gun |
| `src/server/Dev/WeaponModelSetup.luau` | turns the imported models into ready weapon Tools |

Previews: ![Pistol](../assets/forma/previews/Pistol.png) ![Rifle](../assets/forma/previews/Rifle.png)
![Shotgun](../assets/forma/previews/Shotgun.png) ![Crossbow](../assets/forma/previews/Crossbow.png)

## Put them in the game (once, ~3 minutes)

1. Connect Rojo (so `WeaponModelSetup` exists). Do this in **edit mode**, not while playing.
2. **Home → Import 3D** → pick `assets/forma/Pistol.glb` → **Import**. Repeat for `Rifle.glb`,
   `Shotgun.glb`, `Crossbow.glb`. Each one appears in **Workspace** as a Model named `Pistol`,
   `Rifle`, … (keep those names). The default import settings are fine.
3. **View → Command Bar**, paste, Enter:
   ```lua
   require(game.ServerScriptService.Server.Dev.WeaponModelSetup).setup()
   ```
   Output should say `Pistol: ready …` for each gun. They're moved to **ServerStorage → WeaponModels**.
4. **File → Save**. Press Play: you now hold the real guns instead of the block placeholders.

What the setup does for you: scales each gun to the right size (so import units don't matter), gives
every part a real Roblox material and colour (steel, polymer, olive furniture, wood, brass bead…),
places the invisible **Handle** at the grip facing along the barrel, and adds the **Muzzle**
attachment at the barrel tip (muzzle flash + tracers start there). Running it again replaces them.

**If a gun sits wrong in the hand:** select `ServerStorage → WeaponModels → <gun>` and adjust its
`Grip` property (or use the free *Tool Grip Editor* plugin). Re-running the setup resets it.

## Changing a model

Edit the `.forma` script, then re-export (needs the Forma tool; one-time build with Rust):

```bash
git clone https://github.com/wrong-nebula/forma && cd forma && cargo build --release -p forma-cli
cd <this project>/assets/forma
<path-to-forma>/target/release/forma eval --scene --out Rifle.glb --render previews/Rifle.png Rifle.forma
```

Script basics: `box(sx, sy, sz, at=(x,y,z), rot=(rx,ry,rz))`, `cyl(r, h, axis=y, at=…)`, then pipes:
`| bevel(vertical, 0.03)`, `| cut(box(…), at=…)`, `| add(…)`, `| mat("name", color=(r,g,b))`.
Units are studs; **+Y is the barrel direction, +Z is up**. Every name (`slide = …`) becomes a part;
if you add a new part, also give it a look in `WeaponModelSetup.luau` (`parts = { name = "steel" }`).
Keep the `GripPoint` and `MuzzlePoint` markers.

The guns have generic, original names and designs (style guide: real-world *types*, no brands).

## More guns (10 new)

| Gun | Ammo | Where to find it |
|---|---|---|
| M1911 .45 | .45 ACP | houses, police |
| .50 Hand Cannon | .50 AE | supply drops, prison armory |
| .357 Revolver | .357 | houses |
| Compact SMG | 9mm | police, military |
| Assault Rifle | 5.56mm | military, high-tier |
| Battle Rifle | 7.62mm | military, high-tier |
| Bolt Hunting Rifle | 7.62mm | garages |
| .50 Anti-Materiel Rifle | .50 BMG | supply drops, prison armory (rare) |
| Combat Shotgun | 12 gauge | police |
| Double-Barrel Shotgun | 12 gauge | houses |

Until you import their models they borrow the look of the pistol / rifle / shotgun stand-ins.
To give them their real look: Home → Import 3D → the 10 new `.glb` files from `assets/forma`
(`M1911.glb`, `HandCannon.glb`, `Revolver.glb`, `SMG.glb`, `AssaultRifle.glb`, `BattleRifle.glb`,
`HuntingRifle.glb`, `AntiMateriel.glb`, `CombatShotgun.glb`, `DoubleBarrel.glb`), then run
`require(game.ServerScriptService.Server.Dev.WeaponModelSetup).setup()` and save.

## Even more guns

| Gun | Ammo | Where |
|---|---|---|
| M16 Rifle (was "Assault Rifle") | 5.56mm | military, high-tier |
| Bullpup Rifle (AUG-style, built-in scope) | 5.56mm | military, high-tier |
| Bullpup Carbine (FAMAS-style, very fast) | 5.56mm | military, high-tier |
| .50 Anti-Materiel Rifle (M82-style) | .50 BMG | supply drops, prison armory |
| **20mm Rifle (Anzio-style), THE RAREST** | 20mm | supply drops / prison armory only, very rare |

Models: `BullpupRifle.glb`, `BullpupCarbine.glb`, `Rifle20mm.glb` in `assets/forma` (import + setup as above).

## Recoil

Every gun has its own recoil in `Weapons.luau` (`recoil = { kick, shake, side, climb }`):
kick = how far up, side = sideways wobble, climb = how much more each shot of a full-auto burst
kicks. Gamepads get 30% less (aiming with a stick is harder). Recoil always happens; the Settings
"Camera shake" switch only turns off the extra shake.

## First-person view

In first person you see your gun and hands (in your outfit's colours) bottom right; aiming brings
the sights to the middle. It sways when you turn, bobs when you walk, kicks back when you shoot.

## Attachments

Found as loot (military, police, high-tier). TAB → right-click the attachment → **Attach to <gun>**;
right-click a gun → **Remove ...**. They stay on the gun (also when saved / on other servers).

| Attachment | Slot | Effect | Fits |
|---|---|---|---|
| Suppressor | Muzzle | zombies hear the shot ~1/3 as far | pistols, SMG, rifles, hunting rifle |
| Red Dot | Optic | closer, clearer aim | pistols, SMG, rifles, shotguns |
| 4x Scope | Optic | strong zoom | rifles, snipers |
| Extended Mag | Magazine | +50% rounds | pistols, SMG, rifles, .50 |
| Foregrip | Underbarrel | 30% less recoil | SMG, rifles, combat shotgun |
