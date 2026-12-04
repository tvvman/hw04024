# 14: Movement anti-cheat and admin tools

## Movement anti-cheat (automatic)

Every half second the server checks every player who is on foot:

| Check | Caught when |
|---|---|
| Speed | moving faster than allowed right now (walk / sprint / slide, `MovementService.maxSpeed`) + some lag slack |
| Teleport | more than 80 studs in one check |
| Noclip | the path from the last good spot goes through a wall (a solid part at least 6 studs tall) |
| Fly | in the air for more than 3.5 s without coming down |

Caught → **rubber-band**: the player is put back on their last good spot and a strike goes to the flag
log. Driving is checked by VehicleService instead. Spawns, banner respawns and admin teleports are
allowed (the server tells the anti-cheat). Settings at the top of `MovementAntiCheatService.luau`.

## Admin panel (F2)

**Who:** the game owner (or the owner of the group that owns it), anyone in `GameConfig.Admin.UserIds`,
and everybody in Studio playtests (`EveryoneInStudio`, for testing). Add a user id:

```lua
Admin = {
	UserIds = { 12345678 },
```

Press **F2**:
- **Players** with their flag counts (Speed 3, Noclip 1, FireRate 2, ...). Click one.
- **Kick**, **Ban 1 day / 7 days / forever** (Roblox Ban API: they can't join any server of the game),
  **TP to**, **Bring**, **Spectate** (your camera follows them; press again to stop), **Heal**, **Kill**.
- **Unban** by user id, **Supply drop now**, **Noclip (me)** (the anti-cheat ignores you), **Refresh**.
- **Flag log** updates live; **Today's reports** are the Report Player messages with the reported
  player's flags.

Every button only asks the server; the server checks you're an admin (a cheater pressing F2 gets a
"FakeAdmin" flag, nothing else).

**Ban API in Studio:** bans only work in the published game. Turn on *Game Settings → Security →
Enable Studio Access to API Services* to test kicks/reports in Studio.
