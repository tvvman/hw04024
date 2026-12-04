# 03: Visuals, animations, effects & sounds

Everything in this guide is **client-side decoration**. The server still decides every hit,
every point of damage and every round of ammo. Effects only show what already happened.

| What | Where it lives | Who decides |
|---|---|---|
| Lighting / fog / colour grading | `default.project.json` → `Lighting` | Rojo applies it to the place |
| Terrain | built once by `Server/Dev/TerrainBuilder` | saved in your place |
| Muzzle flash, tracers, holes, dust, blood | `client/Controllers/WeaponFx.luau` | client draws, server's `BloodFx` says where bodies were hit |
| Recoil kick, camera shake, aim zoom | `client/Controllers/CameraController.luau` | client only |
| Animations | `client/Controllers/WeaponAnimator.luau` + ids in `Weapons.luau` | client plays, Roblox shows them to others |
| Sounds | ids in `Weapons.luau` and `Effects.luau` | client plays |
| Gun placeholder models | `server/Weapons/PlaceholderModels.luau` | server builds the Tools |

---

## 1. Lighting: cold, grey, hazy, with a day/night cycle

The look follows [STYLE-GUIDE.md](STYLE-GUIDE.md) section 2. Rojo sets the **day** look live in Studio:

- **Lighting.Technology = Future**, shadows on, soft shadows.
- **Atmosphere**: grey-white haze; far things fade out softly.
- **ColorCorrection**: `Saturation -0.5` (almost grey-blue), `Contrast +0.1`, a cool blue tint.
- **Bloom**: light, mostly on bright snow and sky. **SunRays**: off.
- Overcast grey **clouds** (added by the TerrainBuilder).

When you press Play, **`Services/LightingService`** runs the clock and blends between four moods:

| Time | Look |
|---|---|
| Day (07:30-16:50) | flat overcast grey-white light |
| Dusk (~18:00) | dark red-brown / maroon sky, very dim |
| Night (19:20-04:50) | **very dark**: silhouettes only; a flashlight will be needed |
| Dawn (~06:00) | cold grey-pink |

Speeds are in `GameConfig.DayNight` (default: 20 min day, 8 min night, servers start at 09:00).
Jump to a time while testing: in Play, switch the Command Bar to **Server** and run
`require(game.ServerScriptService.Server.Services.LightingService).setTime(19)` (try 18, 21, 6).

**Snow** falls around your camera everywhere outdoors and stops under a roof
(`Effects.Snow`, `Effects.SnowRate`).

**To tweak the day look**: change the numbers in `default.project.json` (what you see in Studio)
**and** the `DAY` values in `LightingService.luau` (what you see in game). Dusk/night/dawn are only in
`LightingService.luau`. Rojo overwrites Lighting changes made in Studio's Properties window.

**Can't see Future lighting in Studio?** *File → Studio Settings → Rendering → Editor Quality Level*
→ **Automatic** or high, and set in-game graphics high (Esc → Settings).

## 2. Terrain: replace the Baseplate

Run this **once**, in Studio **edit mode** (not while playing):

1. Connect Rojo.
2. *View → Command Bar*, paste, press Enter:
   ```lua
   require(game.ServerScriptService.Server.Dev.TerrainBuilder).build()
   ```
3. Studio freezes for a few seconds. When Output says `done`, press **Ctrl+S** to save the place.

You get a 1024 × 1024 stud area: grass (white and snowy in winter), thick tall-grass patches, bare
earth, mud in the low wet spots, a dark asphalt road with muddy edges winding north from the spawn,
and a flat muddy lane for the shooting range. The Baseplate is deleted, the materials get the current
season's colours, and grey overcast clouds are added.

- **Tall frosted grass**: select *Workspace → Terrain* and tick **Decoration** in Properties (if the builder couldn't).
- **Hand-edit it**: *Home → Editor* (Terrain Editor) → **Paint** with *Mud* / *Ground* / *Grass*,
  **Grow / Erode / Smooth** to sculpt. Undo with Ctrl+Z.
- Running the builder again **wipes and rebuilds** the terrain.

The real island (system #7) will be sculpted by hand later; this is the test ground until then.

## 2b. Seasons and tall grass

The server picks the season (`GameConfig.Season.Start`: `"Spring"`, `"Summer"`, `"Autumn"` or `"Winter"`;
`CycleMinutes` > 0 makes it change by itself). The terrain is painted with grass once; each season
**recolours** it: white (snow-covered) in winter, dark green in summer, yellow-brown in autumn.

**Tall grass** grows around you on grass terrain: thick on the darker *LeafyGrass* patches, scattered
on normal grass, never on dirt, mud, roads or inside buildings. Its colour, height and amount follow
the season (tall and dense in summer, short and frosted in winter). It only exists on your own screen,
so it costs nothing on the server, and bullets go straight through it.
Snow only falls in winter.

Try it while playing (Command Bar switched to **Server**):
```lua
require(game.ServerScriptService.Server.Services.SeasonService).setSeason("Summer")
```
Tune the looks in `src/shared/Config/Seasons.luau`; the grass range and on/off switch in `Effects.luau`.
Want better-looking grass? Put a Model named **GrassTuft** in ReplicatedStorage (e.g. a grass mesh
from the Creator Store, cleaned as in docs/04) and it replaces the generated blades.

**Already built the terrain before this update?** Run the TerrainBuilder command from section 2 again:
older terrain used the Snow material, which doesn't change with the seasons.

## 3. Effects (already working, no setup)

| Effect | Details |
|---|---|
| Muzzle flash | big white-yellow glare + fire and smoke at the gun's `Muzzle` attachment; a bright light that lights up dark rooms |
| Tracers | a glowing streak flies from the muzzle to the hit point (`TracerSpeed`, `TracerColor`) |
| Bullet holes | dark hole + chipped ring on concrete, wood and metal (not grass/dirt). Fade after 25 s, max 80 |
| Dust on hit | colour depends on the surface: white snow puff, brown dirt, grey concrete, wood chips, **sparks on metal** |
| Blood | red mist, a wound mark stuck to the body part, and a splat on the ground under it |
| Camera | kick up + a little sideways on each shot, springs back; shake (strong on the shotgun) |
| Aim | hold **right mouse / L2**: camera moves in over the shoulder, a tiny four-dot crosshair appears, less kick. You can only shoot while aiming |

Settings in `src/shared/Config/Effects.luau`. Per-gun recoil in `Weapons.luau` → `recoil = { kick, shake }`.

**About blood and Roblox rules:** blood is allowed, but you must declare it. In the Creator Dashboard
open your experience → *Audience → Maturity & Compliance* questionnaire and answer the violence/blood
questions honestly. Want none? Set `Blood = false` in `Effects.luau` (hits still make a sound).

**Why blood waits for the server:** your own bullet holes and dust appear instantly (they don't
matter for gameplay). Blood only appears where the **server** confirmed a body hit (`BloodFx`), so you
never see fake blood on a shot the server refused.

## 4. Animations (R15)

Each gun can have 4 animations. Put their ids in `Weapons.luau`:

```lua
animations = {
	idle = "rbxassetid://1111111111",   -- holding the gun, looped
	aim = "rbxassetid://2222222222",    -- gun raised to the eye (right mouse / L2), looped
	reload = "rbxassetid://3333333333", -- auto-sped up/slowed to match reloadTime
	fire = "rbxassetid://4444444444",   -- a short recoil kick
},
```

Empty `""` = skipped. If `fire` is empty, the code already does a small recoil kick of the gun, so
shooting never feels dead. Animations you play on your character are shown to everyone automatically.

### Step by step: making them in the Animation Editor

**A. Get a dummy holding the gun**

1. *Avatar* tab → **Rig Builder** → **R15** → **Block Rig**. A dummy called *Rig* appears.
2. Press **Play**, equip the gun (e.g. press 2 for the rifle). In the Explorer open
   *Workspace → (your name)* → select the gun Tool → **Ctrl+C**. Press **Stop**.
3. Select the *Rig* → **Ctrl+V**. The gun is now inside the Rig but floating.
4. Select the *Rig*, then run this in the Command Bar to attach the gun to its hand exactly like in game:
   ```lua
   local rig = game.Selection:Get()[1]
   local tool = rig:FindFirstChildOfClass("Tool")
   local hand = rig.RightHand
   local weld = Instance.new("Weld")
   weld.Part0, weld.Part1 = hand, tool.Handle
   weld.C0, weld.C1 = hand.RightGripAttachment.CFrame, tool.Grip
   weld.Parent = hand
   ```

**B. Animate**

5. *Avatar* tab → **Animation Editor** → click the Rig → name it, e.g. `RifleIdle`.
6. Rotate the joints with the rotate tool (Ctrl+2 / R). **Only key the upper body** (UpperTorso,
   Head, both arms). Leave the legs alone so walking and running still animate the legs.
7. What to make:
   - **idle**: rifle held at the chest, barrel slightly down. 2 identical keyframes (0 s and 1 s), **Looping on**.
   - **aim**: rifle raised, stock at the right shoulder, head tilted to the sight. **Looping on**.
   - **reload**: about 1.5–2 s: left hand drops to the magazine → pulls down → brings a new one up →
     slaps it in → back to idle pose. Length doesn't matter; the code stretches it to `reloadTime`.
   - **fire**: 0.12 s: arms and shoulders jolt back a little, then return. Not looped.
8. Priority: *… menu → Set Animation Priority* → `Action` (idle), `Action2` (aim), `Action3` (reload),
   `Action4` (fire). (The code also sets these, but setting them in the editor keeps it tidy.)

**C. Publish and use**

9. *… menu → Publish to Roblox*. **Choose the same owner as the game** (your account, or the group
   if the game is in a group). Animations owned by someone else **won't play** in your game.
10. Copy the number it gives you → paste into `Weapons.luau` as `"rbxassetid://THE_NUMBER"` → save.
11. Play and test. If the Output shows `[WeaponAnimator] could not load…`, the id is wrong or owned by someone else.

Tips: one set can be shared by the rifle and shotgun; the pistol and crossbow look better with their
own. Keep idle/aim poses so the barrel points roughly at the crosshair.

## 5. Sounds

Put Roblox audio ids (`"rbxassetid://123456"`) in:

- `Weapons.luau`, per gun → `sounds = { fire, reload, empty, equip }`
- `Effects.luau` → `Sounds = { Hitmarker, Headshot, Kill, ImpactFlesh, ImpactHard, ImpactSoft, ImpactMetal, ImpactWood }`

| Sound | When | Who hears it |
|---|---|---|
| fire | each shot | everyone, from the gun's position (far away = quieter) |
| reload | the server starts a reload | everyone nearby |
| empty | trigger on an empty or jammed gun | you |
| equip | gun taken out | everyone nearby |
| Hitmarker / Headshot / Kill | server confirmed your hit | you |
| Impact… | bullet hits a surface / body | everyone nearby |

**Finding sounds:** *View → Toolbox → Audio* (or create.roblox.com → Creator Store → Audio).
Search e.g. `pistol shot`, `rifle shot`, `shotgun pump`, `dry fire click`, `bullet impact dirt`,
`crossbow`. Click to preview; right-click → *Copy Asset ID*. Use sounds that are free in the Creator
Store or that you uploaded yourself (*Create → Audio*). Private audio from other people won't play.
Each shot sound gets a tiny random pitch change so rapid fire doesn't sound robotic.

## 6. Test checklist (Studio Play)

| Do | Expect |
|---|---|
| Look around | Cold, grey-blue, hazy distance, falling snow; snowy terrain instead of baseplate (after step 2) |
| `setTime(18)`, then `setTime(21)` | Maroon dusk, then near-black night |
| Hold right mouse | Camera zooms in over the shoulder, four-dot crosshair; release = back out |
| Walk into the fields | Tall grass around you; thicker on darker patches; none on the range lane or road |
| `setSeason("Summer")`, `("Autumn")`, `("Winter")` | Green tall grass, no snow → yellow-brown → white ground, short frosted grass, snowfall |
| Shoot the concrete wall | Grey dust, dark bullet holes that stay ~25 s |
| Shoot the wooden fence (left) | Brown wood dust + holes |
| Shoot the metal sheet / barrels (right) | Orange sparks |
| Shoot the snow / dirt | White or brown puff, no hole |
| Shoot a dummy | Red mist, a wound on that body part, a blood splat on the ground |
| Shoot fast with the rifle | Camera kicks up and settles; shotgun kicks a lot more |
| Crossbow at the wall | Bolt sticks in, dust puff |
| 2-player test | You see the other player's muzzle flash, tracers, holes and the blood they cause |
| Command-bar cheat tests (docs/02) | Still all refused: effects changed nothing on the server |
