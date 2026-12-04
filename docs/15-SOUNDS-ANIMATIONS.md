# 15: Sounds and animations

## Animations (made by code, already working)

No uploads needed (`src/client/Controllers/PoseAnimator.luau`):
- **Holding a gun:** both hands on it. Rifles/shotguns: left hand on the front; pistols: two-handed grip.
- **Reloading:** the left hand drops to the magazine, the head looks down.
- **Shooting:** your arms kick up a little with each shot (more for big guns).
- **First person:** your gun + hands in front of the camera, sway, bob, kick, aim down the sights.
- **Sliding / crouching:** legs bend (docs/10-MOVEMENT.md).
- **Zombies:** arms reaching forward with a slow uneven sway, head lolling; a sweeping arm swing when
  they attack; hunched pose.

Want real animations? Make them in Studio (**Avatar → Animation Editor**), publish them **from your
own account / group** (Roblox only plays animations owned by the game's owner), and paste the ids into
`Weapons.luau` (`animations = { idle, aim, reload, fire }`) or `Zombies.luau` (`Animations`). The code
poses stay on top for the arms.

## Sounds (you choose them, no code)

Every sound has a **slot** (a name like `Pistol_Fire`, `Zombie_Groan`, `Step_Grass`). Footsteps already
use a sound that comes with Roblox; everything else is silent until you pick a sound.

1. Command Bar, once:
   ```lua
   require(game.ServerScriptService.Server.Dev.SoundSetup).create()
   ```
   This makes **SoundService → HollowSounds** with one Sound per slot (its *About* attribute says what
   it's for).
2. **Toolbox → Audio** (or the Creator Store website): find a sound, right-click → **Copy Asset ID**.
3. Click the slot's Sound → Properties → **SoundId** → paste (`rbxassetid://123456`). Change **Volume**
   if it's too loud. You can press **Play** on the Sound in Properties to hear it.
4. **File → Save.** Done: the game uses it everywhere.

| Slots | When |
|---|---|
| `<Gun>_Fire`, `<Gun>_Reload` (17 guns), `Gun_Empty`, `Gun_Equip` | shots, reloads, dry click, taking out |
| `Zombie_Groan/Alert/Attack/Death` | the dead |
| `Impact_Flesh/Hard/Soft/Metal/Wood`, `Hitmarker`, `Kill` | bullets hitting things |
| `Step_Grass/Dirt/Concrete/Wood/Metal/Snow` | footsteps by ground (winter grass = snow) |
| `Engine_Sedan`, `Engine_Motorcycle` (loops) | engines; pitch rises with speed |
| `Door_Open/Close`, `Loot_Search` | doors, searching |
| `Plane_Flyby` (loop), `Supply_Land` | supply drops |
| `Ambience_Wind` (loop), `Ambience_Night` (loop), `Ambience_Crow`, `Ambience_Dog` | the world |
| `UI_Click`, `Ping` | menus, faction pings |

Search tips: "pistol shot", "rifle shot", "shotgun", "reload", "zombie groan", "footstep grass",
"car engine loop", "door creak", "wind ambience loop", "crickets night loop", "crow". Use sounds that
are free to use / public, or upload your own (.mp3/.ogg) from the Creator Dashboard.
