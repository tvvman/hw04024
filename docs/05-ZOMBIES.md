# 05: System #2: Zombies ("the Hollow") and throwables

## How it works

Everything runs on the **server** (`Server/Services/ZombieService.luau`). The server also owns the
zombies' physics, so an exploiter can't teleport, freeze or steer them. Clients just see them move.

Every zombie is in one of three states:

| State | What it does |
|---|---|
| **Wander** | shuffles slowly around its home spot, stops and sways now and then, groans |
| **Investigate** | heard something (gunshot, thrown bottle) or was called by another zombie → walks there, looks around for a few seconds, then settles there |
| **Chase** | sees you → runs at you, bites when close, and **calls every zombie within 30 studs** (that's how hordes form) |

- **Sight:** in front of them (130°) up to 75 studs; walls, buildings and hills block it. Closer than
  7 studs they notice you from any side.
- **Hearing:** every gunshot makes a noise as big as the gun's `noiseRadius` (rifle 220 studs, pistol
  120, crossbow only 15: the silent option). Thrown bottles make noise where they land (80 studs,
  rocks 50).
- **Losing you:** out of sight for 7 s → they run to where they last saw you, search, then give up.
- **Attacks:** 14 damage every 1.3 s when within 4.5 studs, only with a clear line (no biting through
  walls). Your death cause is stored as "Zombie" for the future death screen.
- **Spawning:** small groups of 2–6 appear 90–180 studs from players (hidden by the fog), at most 14
  around one player and 40 on the server. Zombies far from everybody for 25 s are removed.
- **Moving around obstacles:** straight at you when they can see you; otherwise they use Roblox
  pathfinding (limited to 8 path calculations per second for the whole server, so it stays cheap).
- **Dying:** headshots count (guns do their normal headshot bonus), the body ragdolls and stays for
  60 s (later: lootable).
- **Look:** grey skin, dark dirty clothes, no face, slightly different sizes, Roblox's free *Zombie*
  walk/run/idle animations. Make them scarier later with clothing templates, a face decal or your own
  zombie models (all in `Shared/Config/Zombies.luau` / `ServerStorage > ZombieModels`).

**Throwables** (`ThrowableService`): hold a bottle/rock and click (no aiming needed) to throw it where
your crosshair points. The server checks you really have one, starts the throw from *your head*,
simulates the flight and makes the noise where it lands. The hotbar shows how many you have left,
e.g. "Glass Bottle (2)".

All numbers: `src/shared/Config/Zombies.luau` and `src/shared/Config/Throwables.luau`.
Sounds (groan, alert, attack, death, bottle throw/smash): empty slots in those same files.

## How to test it in Studio

Press **Play**. In Studio you get a **test horde of 5** behind the shooting range (to the right, past
the concrete wall) and more zombies spawn around you over time. Each zombie shows its state above its
head (**Wander** grey, **Investigate** yellow, **Chase** red); this only appears in Studio.

| # | Do this | You should see |
|---|---|---|
| 1 | Look right, past the concrete wall (~150 studs away) | A group of grey zombies shuffling slowly, labels say *Wander* |
| 2 | Fire **one rifle shot** in the air (aim + click) | All of them turn *Investigate* (yellow) and walk toward where you shot |
| 3 | Hide behind the wall and wait | They arrive, look around, then go back to *Wander* where they stopped |
| 4 | Step out in front of one | It turns *Chase* (red), runs at you, and the others near it come too |
| 5 | Let one reach you | You lose 14 health about every 1.3 s |
| 6 | Run away and break line of sight (behind the wall) | After ~7 s they search where they last saw you, then give up |
| 7 | Headshot one | Dies faster; the body falls over (ragdoll) and disappears after 60 s |
| 8 | Press **5** (Glass Bottle), click to throw it far to the side of a group | Bottle flies, smashes; zombies within 80 studs go *Investigate* toward the smash, not toward you |
| 9 | Shoot with the **crossbow** near a wandering zombie | They don't react to the sound (crossbow is almost silent) |
| 10 | Stand still a long time | More small groups keep appearing out in the fog (max 14 near you) |

**Too many zombies while testing guns?** Set `SpawnInStudio = false` and/or `TestHordeInStudio = false`
in `Zombies.luau`. To test rocks, change the Bottle entry of `Dev.StudioKit` in `GameConfig.luau` to `{ id = "Rock", count = 3 }`.

### "Pretend to be a cheater" checks

With the Command Bar on **Client** (see docs/02):

1. **Fake noise**: there is no remote that makes noise. Only real server events (shots, landed
   throws) do. Nothing to exploit.
2. **Throw spam**
   ```lua
   for i = 1, 50 do game.ReplicatedStorage.Remotes.Throw:FireServer(Vector3.new(0, 0, -1)) end
   ```
   At most one bottle is thrown (0.8 s cooldown), and Output shows `[FLAG] ... RemoteSpam`.
3. **Throwing something you don't have**: unequip the bottle (press 5 again) and run the line
   above: nothing is thrown.
4. **Moving a zombie from the client**
   ```lua
   workspace.Zombies:FindFirstChild("Hollow"):PivotTo(CFrame.new(0, 50, 0))
   ```
   It moves on *your* screen only. The server and every other player still see it where it really
   is, its attacks still come from its real position, and on your screen it snaps back as soon as it
   moves again.

If something doesn't behave like this, copy the red/orange lines from Output and send them to me.
