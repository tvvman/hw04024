# Hollow County

An open-world zombie survival game for Roblox: scavenge, fight, form factions, survive.
Built **server-authoritative**: the client only *asks*, the server *decides*. That's how we keep cheaters out.

## Quick start

1. Set up your tools once: **[docs/01-SETUP.md](docs/01-SETUP.md)** (Rojo, Studio plugin, Git, VS Code).
2. In this folder run `rojo serve`, then in Studio click **Plugins → Rojo → Connect**.
3. Press **Play**. In Studio you spawn with all 4 guns next to a shooting range.
4. Build the test terrain once and learn the visuals: **[docs/03-VISUALS.md](docs/03-VISUALS.md)**.
5. Test the gun system: **[docs/02-GUN-SYSTEM.md](docs/02-GUN-SYSTEM.md)**.
6. Using models from the Creator Store: **[docs/04-CREATOR-STORE-MODELS.md](docs/04-CREATOR-STORE-MODELS.md)**. Read it before inserting any free model!

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Inventory | TAB | Back |
| Search / pick up | F | X |
| Aim | Right mouse (hold) | L2 |
| Shoot (while aiming) | Right + left mouse | L2 + R2 |
| Reload / clear jam | R | X |
| Shift-lock | Z | n/a |
| First / third person | V | R3 |
| Hotbar | 1-5 | L1 / R1 |
| Ping a spot for your faction | G | D-pad up |
| Throw bottle / rock (in hand) | Left mouse | R2 |
| Get in a vehicle | F at a seat | X |
| Start / stop engine | Hold F | Hold Y |
| Get out of a vehicle | X | B |

The look, HUD and camera follow **[docs/STYLE-GUIDE.md](docs/STYLE-GUIDE.md)**.

## Project layout

```
src/
  server/   -> ServerScriptService.Server       (all game rules, never visible to players)
    Main.server.luau        starts every system
    Services/               one module per game system (WeaponService, ...)
    Security/               Guard (remote checks), RateLimiter, FlagLog
    Weapons/                factory, placeholder models, hit validation, damage, projectiles
    Inventory/              Container (item lists), AmmoBank (guns' view of your ammo items)
    Vehicles/               VehicleFactory (builds the blocky sedan + dirt bike)
    Dev/                    Studio-only shooting range, one-time TerrainBuilder
  shared/   -> ReplicatedStorage.Shared          (config + remote list, readable by both sides)
  client/   -> StarterPlayerScripts.Client       (input, camera, HUD, effects, sounds, animations only)
    UI/Theme.luau           the game's UI style: use it for every new menu
docs/       setup, testing, visuals and model-safety guides, roadmap
default.project.json   Rojo mapping + Lighting (Future, fog, colour grading, bloom)
```

## Build order

- [x] Project setup (Rojo, Git, tooling)
- [x] 1. Server-side guns (pistol, rifle, shotgun, crossbow) with hit validation + jamming
- [x] Visual polish: lighting, terrain, effects, recoil, sound + animation slots
- [x] Real gun models made with Forma: [docs/08-GUN-MODELS.md](docs/08-GUN-MODELS.md)
- [x] 2. Zombie AI (wander, sight + sound, hordes, throwable distractions): [docs/05-ZOMBIES.md](docs/05-ZOMBIES.md)
- [x] 3. Loot spawns + inventory + DataStore saving: [docs/06-LOOT-INVENTORY.md](docs/06-LOOT-INVENTORY.md)
- [x] 4. Factions (custom ranks/permissions, banner respawns with cooldown): [docs/07-FACTIONS.md](docs/07-FACTIONS.md)
- [x] 5. Team ping on G (faction-only): [docs/07-FACTIONS.md](docs/07-FACTIONS.md#team-ping-g)
- [x] 6. Vehicles (car + motorcycle, fuel + Jerry Cans): [docs/09-VEHICLES.md](docs/09-VEHICLES.md)
- [ ] 7. The island map
- [ ] Movement anti-cheat (speed / teleport / noclip) + admin tools (reports, flag log panel, Ban API)

See [docs/ROADMAP.md](docs/ROADMAP.md) for the plan and the original setting.
