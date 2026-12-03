# 02: System #1: Server-authoritative guns

## How it works (the short version)

```
 PLAYER'S DEVICE (client)                         SERVER (the referee)
 ------------------------                         --------------------
 click -> "I fired from my head,   WeaponFire ->  Guard: rate limit + type check every value
           in this direction,                     alive? holding a REAL gun it owns?
           I think I hit THAT part"               not reloading / jammed? round in the mag?
                                                  fire rate OK? (exact long-run rpm)
                                                  origin really at your head? no wall in between?
                                                  roll jam chance
                                                  server raycast (walls block bullets)
                                                  claimed hit: close to the bullet line + clear
                                                    line of sight + capped lag allowance
                                                  damage: falloff, headshot x, PvP rules
 hitmarker  <-------------------- HitConfirm  --  "you hit for 44, headshot"
 HUD ammo   <------------- tool attributes  ----  Mag / Jammed / Action (server writes only)
 tracers of others <------------- ShotFx ------   to everybody else
```

- **Magazine ammo** is a table on the server. The HUD reads tool *attributes*, which only the server
  can write. A cheater editing them only fools their own screen.
- **Reserve ammo** lives in `Inventory/AmmoBank` (temporary; the inventory system replaces it).
- **Shotgun** pellet spread is rolled **on the server**, so cheaters can't make every pellet go straight.
- **Crossbow** fires a real bolt the **server** simulates (speed + gravity). It's almost silent
  (`noiseRadius = 15`), which matters once zombies can hear.
- **Jamming**: each trigger pull may jam (`jamChance`). A jammed gun shows `JAMMED`; press **R** to
  clear it (takes `unjamTime`, ejects one round).
- **Flags**: anything suspicious goes to `Security/FlagLog`. Things lag can cause now and then are
  "strikes"; a flag is written after 3 strikes in 10 seconds. Flags print as orange `[FLAG]` lines
  in Output. The admin system will show them in a panel and auto-kick/ban.

Tune everything in `src/shared/Config/Weapons.luau` (damage, rpm, range, falloff, jam chance...)
and `src/shared/Config/GameConfig.luau` (anti-cheat tolerances, PvP, dev loadout).

**Your own gun models:** in Studio, create a folder **WeaponModels** in **ServerStorage**, put a
**Tool** inside named exactly `Pistol` / `Rifle` / `Shotgun` / `Crossbow`, with a part named `Handle`
and (optionally) an Attachment named `Muzzle` at the barrel tip. The game uses it instead of the grey block.

**Gunshot sounds:** put an audio id in `fireSoundId` (e.g. `"rbxassetid://123456"`). Find free
sounds in Studio's *Toolbox → Audio*.

---

## How to test it in Studio

Start `rojo serve`, connect the plugin, then press **Play**. Open **View → Output** so you can see messages.

You spawn with 4 guns in the hotbar (keys **1-4**) and a **shooting range** in front of you:
dummies at 25 / 60 / 120 / 250 studs, a concrete wall with a dummy behind it on the right, and a
"Runner" dummy walking back and forth on the left.

### A. Normal gameplay checklist

| # | Do this | You should see |
|---|---|---|
| 1 | Press **1** (pistol), click at *Dummy 25* | Tracer, white hitmarker, dummy health bar drops |
| 2 | Aim at a dummy's **head** | Red hitmarker, more damage (x2 for pistol) |
| 3 | Shoot *Dummy 250* with the pistol | Much less damage (falloff). Rifle (**2**) does more out there |
| 4 | Kill a dummy | Bigger red hitmarker; dummy respawns after 3 s |
| 5 | Empty the magazine, press **R** | `RELOADING...`, ammo refills, reserve (`/ 60`) goes down |
| 6 | Switch gun mid-reload | Reload is cancelled (no free ammo) |
| 7 | Rifle: **hold** the mouse | Full-auto. Pistol/shotgun fire once per click |
| 8 | Shotgun (**3**) at *Dummy 25* | 8 pellets; huge damage close, almost nothing far away |
| 9 | Crossbow (**4**) at *Dummy 120* | A visible bolt that **drops**; aim above to hit; reload after every shot |
| 10 | Shoot the **concrete wall** at *Behind Wall* | That dummy **never** takes damage |
| 11 | Shoot the **Runner** | Hits register even while it moves |
| 12 | Press **V** | Switches first / third person (shoulder camera while holding a gun) |
| 13 | Gamepad (if you have one) | R2 shoots, X reloads, R3 switches camera |

**Testing jams:** jams are rare (under 1%). To see one, in `Weapons.luau` set the pistol's
`jamChance = 0.5`, save, restart Play, shoot until `JAMMED` appears, press **R** to clear.
**Set it back to `0.008` afterwards.**

### B. "Pretend to be a cheater" tests

A cheat program can fire your RemoteEvents with any values it wants. You can do the same with the
**Command Bar** (View → Command Bar). While playing, on the **Test** tab switch
**Current: Server** to **Current: Client** (or click into the game window, then use the command bar):
commands then run *as the player*, exactly like a cheat would.

**Equip the pistol first** (press 1), then paste each line into the command bar and press Enter.

1. **Shooting from somewhere you're not (teleport shot)**: should be refused + flagged
   ```lua
   local r = game.ReplicatedStorage.Remotes.WeaponFire for i = 1, 3 do r:FireServer(Vector3.new(0, 50, -50), Vector3.new(0, 0, -1)) end
   ```
   Output: `[FLAG] ... ShotOrigin: origin ... studs from head`. Your magazine count does **not** go down.

2. **Shooting through a wall by "claiming" a hit**: dummy must take no damage
   ```lua
   local d = workspace.ShootingRange["Behind Wall"] local h = game.Players.LocalPlayer.Character.Head game.ReplicatedStorage.Remotes.WeaponFire:FireServer(h.Position, (d.Head.Position - h.Position).Unit, d.Head)
   ```
   The *Behind Wall* dummy keeps full health (the bullet hits the wall).

3. **Rapid fire hack (machine-gun pistol)**: only a couple of shots go through
   ```lua
   local r = game.ReplicatedStorage.Remotes.WeaponFire local h = game.Players.LocalPlayer.Character.Head for i = 1, 12 do r:FireServer(h.Position, Vector3.new(0, 0, -1)) end
   ```
   Magazine drops by about 3, not 12. Output: `[FLAG] ... FireRate`.

4. **Garbage / broken values** (wrong types, NaN, a "direction" that isn't length 1)
   ```lua
   local r = game.ReplicatedStorage.Remotes.WeaponFire for i = 1, 3 do r:FireServer("hello", 0/0) r:FireServer(Vector3.zero, Vector3.new(0, 0, -50)) end
   ```
   Output: `[FLAG] ... BadRemoteArgs`. Nothing happens in game.

5. **Spamming a remote** (fire a few shots first so a reload is possible)
   ```lua
   for i = 1, 200 do game.ReplicatedStorage.Remotes.WeaponAction:FireServer("Reload") end
   ```
   Output: a single `[FLAG] ... RemoteSpam` line (flags are limited to one per type every 10 s). Only one reload happens.

6. **Faking ammo on your screen**
   ```lua
   game.Players.LocalPlayer.Character:FindFirstChildOfClass("Tool"):SetAttribute("Mag", 999)
   ```
   Your HUD may show 999, but once the *real* magazine is empty the server refuses every shot.

### C. Lag and multiplayer

- **Lag**: *File → Studio Settings → Network → Incoming Replication Lag* = `0.2`, then Play again.
  Shooting the Runner should still register most hits. Set it back to `0` afterwards.
- **Two players**: *Test* tab → *Clients and Servers* → **2 Players** → *Start*. Two windows open.
  Shoot each other (PvP is on in `GameConfig`), and check you can see the other player's tracers.

If something doesn't behave like the tables above, copy the red/orange lines from Output and send them to me.
