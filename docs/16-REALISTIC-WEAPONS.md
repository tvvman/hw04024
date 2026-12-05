# 16 · Really realistic weapons (meshes + textures)

Part-built guns (`Config/ItemModels.luau`) can only look so real. For guns like in the reference
screenshots you need **mesh models with textures**. The game is ready for them:

> Put a model in **ReplicatedStorage › WeaponModels**, named exactly like the item id below, with a part
> named **`Handle`** (where the hand holds it). From then on that model is used **in your hands, on the
> ground, and as the inventory / hotbar icon**. No code changes needed.

- A `Tool` or a `Model`, both work. Scripts inside are removed automatically (never trusted).
- No `Muzzle` attachment in the Handle? The game puts one at the front tip of the model.
- A `Tool` keeps its own `Grip`. Otherwise: the gun points along the Handle's **-Z** (front), **+Y** is up.

## Item ids (name each model exactly like this)

| Id | Gun | Id | Gun |
|---|---|---|---|
| `Pistol` | Glock 17 | `HuntingRifle` | M40 |
| `M1911` | M1911 | `AntiMateriel` | Barrett M82A1 |
| `HandCannon` | Desert Eagle .50 | `Rifle20mm` | Anzio 20mm |
| `Revolver` | Colt Python .357 | `Shotgun` | Remington 870 |
| `SMG` | MP5 | `CombatShotgun` | SPAS-12 |
| `AssaultRifle` | M16A2 | `DoubleBarrel` | Double-Barrel |
| `Rifle` | AK-47 | `Crossbow` | Hunting Crossbow |
| `BattleRifle` | SCAR-H | `BullpupRifle` | Steyr AUG |
| `BullpupCarbine` | FAMAS F1 | | |

Melee (held upright, +Y = blade end): `Knife`, `Machete`, `Crowbar`, `BaseballBat`, `FireAxe`.
Items also work the same way, e.g. `FirstAidKit`, `IFAK`, `Bandage`, `MRE`, `WaterBottle`, `PlateCarrier`.

## The easy way: let your local Claude Code do it (Roblox Studio MCP)

Open the place in Studio, then in **your own computer's** Claude Code (the one with `/mcp` → Roblox_Studio)
paste this:

```
In the open Roblox Studio place, set up realistic weapon models for Hollow County:
1. Create ReplicatedStorage > Folder "WeaponModels" if it does not exist.
2. For each id in this list, search the Creator Store (free models / meshes) for a realistic,
   textured model of that gun:
   Pistol=Glock 17, M1911=M1911, HandCannon=Desert Eagle, Revolver=Colt Python, SMG=MP5,
   AssaultRifle=M16A2, Rifle=AK-47, BattleRifle=SCAR-H, HuntingRifle=M40 sniper,
   AntiMateriel=Barrett M82A1, Rifle20mm=Anzio 20mm, Shotgun=Remington 870, CombatShotgun=SPAS-12,
   DoubleBarrel=double barrel shotgun, BullpupRifle=Steyr AUG, BullpupCarbine=FAMAS,
   Crossbow=crossbow, Knife=combat knife, Machete=machete, Crowbar=crowbar,
   BaseballBat=baseball bat, FireAxe=fire axe.
   Prefer MeshParts with textures (SurfaceAppearance or TextureID), under ~60 parts, no scripts.
   Skip anything ripped from another game or with a name/logo of another game.
3. Insert it, delete every Script/LocalScript/ModuleScript inside it, name it exactly the id,
   make sure it has one part named "Handle" at the pistol grip (rename the grip part or add a
   small invisible Part named Handle there), and that the barrel points along the Handle's -Z.
   Scale it so a rifle is about 4-4.5 studs long and a pistol about 1.2 studs.
4. Put it in ReplicatedStorage > WeaponModels and report which ids got a model.
Do not change any scripts of the game.
```

Then press Play: the guns, ground items and inventory icons use the new models. **File › Save**.

## Our own meshes (Forma)

The repo also has `.glb` gun meshes (docs/08-GUN-MODELS.md). Import them (Avatar/3D Importer), keep them
in Workspace named by id, run `require(game.ServerScriptService.Server.Dev.WeaponModelSetup).setup()`
in the command bar; it now puts them in ReplicatedStorage › WeaponModels too.

## Decals / textures

A decal or texture must be an image **uploaded to Roblox** first (Asset Manager › Import), which gives
an `rbxassetid://…`. On a MeshPart: set `TextureID`, or add a `SurfaceAppearance` (ColorMap, NormalMap,
RoughnessMap, MetalnessMap) for the most realistic look. Part-built guns can't wear real textures well.
