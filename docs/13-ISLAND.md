# 13: System #7: the island

Our own island, 2560 × 2560 studs, on an A–H × 1–8 grid (one square = 320 studs). Sea all round,
a bay in the north, a hooked headland in the north-east, Lake Whitlow in the middle, a river to the
south-west coast, mountains in the north-east (prison) and north-west (radio tower), pine forests,
fields around the farms.

| Place | Square | What's there |
|---|---|---|
| **Ashford** | E4 | the town: Sheriff's Office, gas station, clinic, houses, garage |
| **St. Avery Medical Center** | G5 | 3 clinics (Medical loot), gas station, house |
| **Fort Haven** | F7 | walled town (wooden palisade with gates), houses, clinic, gas station |
| **Greystone Correctional** | G3 | prison on the mountain: concrete wall, 4 guard towers with searchlights; Police + Military loot |
| **Copperhead Quarry** | E2 | a 24-stud deep pit with boulders; garages + checkpoint on the rim |
| **Ridgeback Radio Tower** | C2 | military: 90-stud radio mast with a red light, 2 checkpoints |
| **Lucky Pines Motel** | B4 | roadside gas station, rooms, garage |
| **Millbrook Farms** | B6 | farmhouses, barns, ploughed fields |
| **Cedar Bend** | D6 | small village by the river |
| **Saltmarsh Landing** | D7 | coastal camp with a wooden pier |
| **Lake Whitlow** | E5 | the lake (the river starts here) |

- **Roads:** asphalt main road (red on the map) loops through every big place; dirt side roads
  (yellow) go into Ashford, Cedar Bend and to dead ends. Where a road meets the river it crosses on
  a ford.
- **Cars and bikes** are parked along the main road (~20), outside towns.
- **Fresh spawns:** 36 spots in the open countryside, away from the towns.
- **[M] map** (D-pad down): the same island in big pixels, the grid, all names, the roads, a note in
  the corner, and you. Walking into a place shows its name at the top of the screen.

## Build it in Studio (once)

1. Connect Rojo as usual.
2. **View → Command Bar**, paste this and press **Enter**:
   ```lua
   require(game.ServerScriptService.Server.Dev.IslandBuilder).build()
   ```
3. Studio freezes for a minute or two (it writes about 18 million terrain blocks). The Output
   window says `[IslandBuilder] done ... Now File > Save.`
4. **File → Save**. The island is now part of your place.
5. Press **Play**. The buildings, cars and loot appear when the game starts (that's why the place file
   only holds small invisible marker parts for them).

Once the island exists, the Studio shooting range, test town and test cars are not made any more.
Want them back? Delete the `IslandMap` attribute of **Workspace** (Properties → Attributes).

Running the builder again rebuilds everything from scratch: anything you sculpted or placed by hand
in the `Island` folder is replaced. Put your own additions in another folder.

## Changing the island

Everything is in `src/shared/World/Island.luau`:
- move a place: change its `x`, `z`; change its buildings: edit its `buildings` list;
- roads: the points in `MainRoads` / `SideRoads` (each line goes through the listed points);
- the river, the lake, the note on the map.
Then run the builder again. The map screen updates by itself.

You can also sculpt by hand after building (Terrain Editor), add `BuildingSpawn` markers
(docs/12-BUILDINGS.md), `VehicleSpawn` markers (docs/09-VEHICLES.md) or `RandomSpawn` parts.
The [M] map is drawn from `Island.luau`, so hand changes don't show on it.

## Notes

- The terrain and placement were planned without Studio and checked in a top-down preview. Things to
  look at on your first walk: steep road sections up to the prison and the radio tower, buildings that
  sit on a slope, trees on roads.
- Not yet: bridges (roads cross the river on fords), the inside of the prison/hospital as big
  buildings, motel rooms, faction mates and pings on the map.

## Big loot, the prison, bridges, supply drops

- **Greystone Correctional** now has 2 **Cell Blocks**: 10 barred cells each (search the bunks:
  `Prison` loot), a guard office, and an **armory** with the **Armory Gun Rack** and an **Ammo Crate**:
  `HighTier` loot (rifles, lots of 5.56, shotguns, first-aid kits). Searching the rack takes 3 s.
- **Bridges:** where a road meets the river there is now a concrete bridge with railings, pillars and
  ramps (2 on the island: south-west of Cedar Bend, and on the main road between Saltmarsh and Millbrook).
  Re-run the IslandBuilder to get them.
- **Supply drops:** every 20 minutes (3 in Studio) a plane crosses the island and drops a crate on a
  parachute somewhere on open land. Everyone sees *"A supply drop is falling near E4!"*, a red **X** on
  the [M] map and a red mark on the compass. It lands with a bang (zombies come), burns a red flare with
  smoke, holds `HighTier` loot and disappears after 10 minutes. Settings: `GameConfig.SupplyDrop`.
