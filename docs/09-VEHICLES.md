# 09: System #6: Vehicles (car + motorcycle)

## What there is

| Vehicle | Seats | Top speed | Fuel tank | Zombies hear the engine |
|---|---|---|---|---|
| **Old Sedan** | driver + 3 passengers | 70 studs/s (≈ 70 km/h) | 50 L | 70 studs |
| **Dirt Bike** | driver only | 85 studs/s | 12 L | 60 studs |

Both are built from blocky parts  by
`src/server/Vehicles/VehicleFactory.luau`. Every car gets a random faded paint colour.

## Controls

| | Keyboard | Gamepad |
|---|---|---|
| Get in | walk up to a seat, **[F]** (*Drive* / *Ride*) | same prompt |
| Start / stop engine | **hold F** (0.8 s) | hold **Y** |
| Drive | **W / S** gas and brake/reverse, **A / D** steer | left stick + triggers (Roblox default) |
| Get out | **X** | **B** |
| Refuel | TAB → right-click a **Jerry Can** → *Refuel nearby vehicle* (stand within 12 studs) | |

While you sit in a vehicle a small panel on the left shows its name, speed in km/h, fuel and the key
hints. Everybody inside gets a thin **blue outline** (only on your screen) so you can see who sits where.
Headlights only shine while the engine runs.

## Fuel

- Vehicles found in the world are abandoned: they have only **10–40 %** fuel.
- The engine burns fuel all the time it runs (a little when idling, the full amount at full throttle).
  Empty tank → the engine stops.
- **Jerry Cans** (size 3 in your pockets) spawn in houses (Residential loot) with a random amount
  of fuel. Using one pours as much as fits into the nearest vehicle; whatever doesn't fit stays in the
  can. The can's tile shows how full it is.

## How it stays cheat-proof

Smooth driving needs the **driver's computer** to move the car (Roblox "network ownership"), so the
server checks everything that comes back:

- **Speed check** every 0.5 s: faster than the vehicle's top speed × 1.35 (+ a little) → strike.
- **Teleport check:** moved further than is possible in the time since the last check → strike.
- On a strike the server **takes the car back**, puts it where it last was legit (rubber-band), records
  it in the flag log, and gives control back after 1 s.
- **Fuel, the engine switch, headlights and seats are decided only by the server.** The only thing a
  client can ask for is "toggle my engine", and only the driver may, through the rate-limited
  `VehicleAction` remote.
- A vehicle nobody drives that stands still for 3 s gets **anchored** (parked: costs no physics, can't be
  pushed around).

## Test it in Studio

1. **Rojo:** start `rojo serve` and connect the plugin as usual (docs/01-SETUP.md).
2. Press **Play**. Pick *Spawn randomly* (in Studio you land near the shooting range).
3. A **Sedan** and a **Dirt Bike** stand a little to the side of the spawn (around X = 30 and 42).
   Both have 60 % fuel.
4. Walk to the car's driver door, press **F** (*Drive*). The panel appears on the left.
5. **Hold F** until the engine starts (headlights come on). Drive with **W A S D**.
6. Press **X** to get out. Try a passenger seat ([F] *Ride*).
7. Refuel: your Studio test kit has a full **Jerry Can**. Stand next to a vehicle, press **TAB**,
   right-click the can → *Refuel nearby vehicle*. The fuel bar in the panel goes up when you get in.
8. Zombies: drive near some with the engine running: they come to look.
9. Two players: **Test** tab → *Clients and Servers* → 2 players → *Start*. One drives, the other
   rides: both see each other's outline.

### Putting vehicles on your own map

1. Insert a **Part** where a vehicle should stand (any size) and set **Transparency = 1**,
   **CanCollide = off**, **Anchored = on** so players don't see or bump into it. The vehicle will face
   the part's *Front* side.
2. Properties → **Tags** → add the tag **`VehicleSpawn`**.
3. Properties → **Attributes** → **+** → name `VehicleType`, type *string*, value `Sedan` or
   `Motorcycle`. Optional: `Fuel` (number, litres) to choose the fuel instead of the random 10–40 %.
4. Press Play: the vehicle is built on the ground under the part.

## Tuning

All numbers are in `src/shared/Config/Vehicles.luau`: `maxSpeed`, `acceleration`, `brake`,
`steerAngle` (lower = wider turns), `grip` (lower = slides more), `fuelCapacity`, `fuelPerSecond`,
`suspension` (spring length) and `noiseRadius`. The driving feel was tuned without Studio, so expect
to adjust `acceleration`, `grip` and `steerAngle` after your first test drive. Tell me what feels wrong
("slides in corners", "too slow uphill", "bounces") and I'll tune it.

## Not built yet

- Vehicle **damage** and wrecks, and vehicles respawning after they are destroyed.
- Hitting zombies/players with a car (needs a server-side damage check, later).
- Engine sounds (needs a sound from the Creator Store; I'll add a slot for it in `Effects.luau`).

## Real models (Forma)

`assets/forma/Sedan.forma` and `Motorcycle.forma` are detailed models (rounded body, wheel arches,
sloped glass, chrome bumpers, a real bike frame and fork). Previews: `assets/forma/previews/`.

1. **Home → Import 3D** → pick `assets/forma/Sedan.glb` → Import. Do the same for `Motorcycle.glb`.
   They appear in Workspace as `Sedan` and `Motorcycle`.
2. **Command Bar** (or ask the Claude in your Command Prompt to run it):
   `require(game.ServerScriptService.Server.Dev.VehicleModelSetup).setup()`
3. **File → Save.**

From then on every spawned car / bike wears the real model with its own random paint colour. The old
blocky parts are still there but invisible: they are the collision, so driving feels the same.
To change a model: edit the `.forma` file, run `forma eval --scene --out Sedan.glb Sedan.forma`,
import again and run the setup again.
