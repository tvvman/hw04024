# 12: Buildings and looting

## The buildings

Six original buildings, made of blocky parts (pixel style). Each has its own loot:

| Building | What you search | Loot table |
|---|---|---|
| **Farmhouse** (2 rooms, porch) | Kitchen Cabinet, Fridge, Wardrobe, Dresser, items on the table | Kitchen, Residential |
| **Gas Station** (shop + canopy) | Shelves, Back Shelf, Storage Crate, counter; 2 **fuel pumps** | Store, Garage |
| **Clinic** | Medical Cabinets, Supply Shelf, desk | Medical |
| **Sheriff Outpost** (office + armory) | Weapon Lockers, Evidence Box, Filing Cabinet, desks | Police |
| **Garage** (big open door) | Workbench, Tool Cabinet, floor | Garage |
| **Military Checkpoint** (sandbags, tent) | Military Crates, Ammo Box, table | Military |
| **Cell Block** (prison) | 10 Bunks, Guard Locker, **Armory Gun Rack**, Ammo Crate | Prison, Police, **HighTier** |

- **Doors:** walk up and press **[F] Open / Close**. About half the doors start open. Closed doors
  also stop zombies.
- **Windows:** some have glass, some are boarded up, some are broken. The sheriff's have bars.
- **Fuel pumps:** **hold [F]** to fill every Jerry Can you carry. Each pump has 15–60 L
  (shown on the prompt: *Fuel Pump (37 L left)*) and gets 1 L back per minute.

## Looting

- **[F] Search** opens the container in your TAB screen (as before). Bigger things take longer to
  search: a drawer 0.8 s, a crate 1.5 s, a weapon locker 2 s (the `SearchTime` attribute).
- When everything is taken the prompt says **"Kitchen Cabinet (empty)"**, so you don't waste time.
- Containers and item spots refill after 15 minutes (1 minute in Studio), but only when nobody is close.
- New loot tables in `src/shared/Config/LootTables.luau`: **Kitchen**, **Store**, **Police**,
  **Garage** (plus Residential, Military, Medical from before). Change the weights to make things
  rarer or more common.

## Test it in Studio

1. Press **Play** → **PLAY GAME**. Walk **south** (away from the shooting range, past the 2 test
   vehicles): the test town is there (Z = 70 to 140).
2. Open a door with **F**, search the furniture (hold **F**), take things in the TAB screen. Empty
   furniture now says *(empty)*.
3. Your test kit has a Jerry Can: go to the **gas station**, empty the can into a car first (TAB →
   right-click → *Refuel nearby vehicle*), then hold **F** at a pump to fill it again.
4. Close a door behind you with zombies chasing: they can't get in.
5. Don't want the test town? `GameConfig.Dev.SpawnTestTownInStudio = false`.

## Putting buildings on your map

1. Insert a **Part** where the building should stand (in the middle of where it will be).
2. Turn it so its **Front** side faces the way the building's front door should face.
3. Properties → **Tags** → add **`BuildingSpawn`**.
4. Properties → **Attributes** → **+** → `BuildingType` (string): `Farmhouse`, `GasStation`, `Clinic`,
   `SheriffOutpost`, `Garage` or `MilitaryCheckpoint`.
5. Press Play: the building appears on the ground there. Under it the terrain is made flat and the
   terrain inside it is removed. The marker part turns invisible.

Leave enough room: a farmhouse needs about 28 × 26 studs, the gas station (with its forecourt) 30 × 38.

Your own furniture works too: tag any part `LootContainer` (attributes `DisplayName`, `LootTable`,
`Capacity`, `SearchTime`), any part `Door` (it gets the Open/Close prompt and swings on its left edge),
any part `FuelPump`.

## Notes

- I placed the doors, windows, roofs and furniture without Studio, and checked them in a 3D preview.
  If something looks off in Studio (a roof slanted the wrong way, a door swinging into furniture),
  tell me which building and I'll fix it.
- Not yet: more building types (motel, prison, warehouse, rail yard), lights inside, and zombies
  breaking doors.
