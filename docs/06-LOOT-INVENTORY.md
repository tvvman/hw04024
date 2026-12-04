# 06: System #3: Loot, inventory and saving

## How it works

- **Your items only exist on the server** (`Services/InventoryService`). Your screen gets a copy to
  draw; every move / drop / use / take is a *request* the server checks: is the item yours, is the
  crate close enough (12 studs), is there room? Fake requests do nothing (and get noticed).
- **Direct Storage:** 20 slots. Items take 1–4 slots (pistol 2, rifle 4, ammo 1...). A whole stack
  counts once (60 rounds of 9mm = 1 slot).
- **Hotbar:** 5 slots for weapons and throwables. Each one becomes the gun / bottle you hold (keys 1–5).
- **Ammo is real items.** Reloading takes rounds out of your "9mm Rounds" stacks; the HUD shows the
  total (`9mm [60x]`).
- **Weapon condition:** guns are found Pristine / Worn / Damaged / Broken (coloured bar on the tile,
  shown in the weapon panel). Worse condition = more jams (Worn ×2, Damaged ×4, Broken ×10).
- **Loot containers** (crates, lockers, cabinets) fill from a loot table and **refill** 15 minutes
  after being looted (1 minute in Studio), but only when no player is within 60 studs.
- **Ground loot** spawns at marker parts and respawns the same way. Items you drop stay 10 minutes.
- **Death:** everything you carried stays on **your body** (a ragdoll) for 10 minutes; anyone can search
  it with [F]. You respawn empty (in Studio you get the test kit again). Some dead zombies carry a
  bandage, a few rounds or a bottle.
- **Saving:** when you leave, every 90 s, and when the server shuts down. **Session lock:** a second
  server can't load your data while another one has it, which stops item duplication tricks.

Item stats: `src/shared/Config/Items.luau` · what spawns where: `src/shared/Config/LootTables.luau`.

## Turn on saving in Studio (once)

*Home → Game Settings → Security → **Enable Studio Access to API Services** → Save.*
Your place must be published (File → Publish to Roblox) for DataStores to work. Without this you can
still play and test; the Output just says it's not saving.

## Put loot in your map (Studio)

**A container** (crate, locker, car trunk...):
1. Select the part (or a Model with a PrimaryPart).
2. Properties → **Tags** → add `LootContainer`.
3. Properties → **Attributes** → **+**, add:
   - `LootTable` (string): `Residential`, `Military` or `Medical` (or your own table name)
   - `DisplayName` (string): what the prompt shows, e.g. `Metal Locker`
   - `Capacity` (number): slots, e.g. `12`

**A ground spawn** (an item lying around): a small part with tag `LootSpawn` and attribute
`LootTable`. The marker turns invisible in game; one random item appears on it.

New loot tables: add them in `LootTables.luau` (copy one and change the entries/weights).

## Controls

| Action | Mouse / keyboard | Gamepad |
|---|---|---|
| Open / close inventory | TAB | Back |
| Search crate / body, pick up item | F (near it) | X |
| Move an item | drag it onto a column or a hotbar slot | — |
| Quick move (take / put / to hotbar) | click it | A |
| Options (Use, Drop...) | right-click | Y |
| Drop on the ground | drag it outside the panels, or right-click → Drop | Y → Drop |

## How to test it in Studio

Press **Play**. Behind the spawn there is a **Wooden Crate**, a **Military Crate**, a **Medical Cabinet**
and three ground items.

| # | Do this | You should see |
|---|---|---|
| 1 | Press **TAB** | Screen dims and blurs; your character in the middle, hotbar slots 1–5 filled (4 guns + 3 bottles), Direct Storage with ammo and bandages, `Direct Storage (n/20)` |
| 2 | Hover a tile | Tooltip: name, condition (coloured), damage / fire rate / magazine, description |
| 3 | Walk to the Wooden Crate, look at it | A small dark pill: `[F] Search · Wooden Crate` |
| 4 | Press **F** | The inventory opens; *Looting* shows the crate's items `(used/12)` |
| 5 | Click an item in the crate | It moves to your storage (guns go to a free hotbar slot) |
| 6 | Drag an item from your storage onto the crate's column | It goes into the crate |
| 7 | Drag your rifle from hotbar slot 2 to slot 5 | They swap; press 5 to hold the rifle |
| 8 | Fire the rifle until empty, press **R** | Reload takes rounds from your *5.56mm Rounds* stack (watch the count drop) |
| 9 | Hurt yourself (let a zombie bite you), right-click a Bandage → **Use** | Health goes up, one bandage less |
| 10 | Drag a bandage outside the panels | It's dropped on the ground: `[F] Pick up · Bandage` |
| 11 | Walk away from the crate with TAB open | The Looting column closes ("Nothing open") |
| 12 | Die (let zombies get you) | You respawn; your body lies where you died. `[F] Search · <you>'s body` shows everything you had |
| 13 | Loot the crate empty, walk 60+ studs away, wait 1 minute, come back | It's full again (new random items) |
| 14 | With saving on: put something in storage, stop, Play again | Your items are still there |

### "Pretend to be a cheater" checks (Command Bar on **Client**)

1. **Take from a crate across the map** (walk ~30 studs away from the crate first):
   ```lua
   game.ReplicatedStorage.Remotes.InventoryAction:FireServer("QuickMove", "made-up-id")
   ```
   Nothing happens (unknown id / too far). Repeat it quickly: `[FLAG] ... BadInventoryAction`.
2. **Spam the inventory remote**
   ```lua
   for i = 1, 100 do game.ReplicatedStorage.Remotes.InventoryAction:FireServer("Refresh") end
   ```
   `[FLAG] ... RemoteSpam`; the server keeps working.
3. **Invent ammo on your screen**: `game.Players.LocalPlayer:SetAttribute("Ammo_556", 9999)`.
   The HUD shows 9999, but reloading still only uses the rounds the server knows you have.
