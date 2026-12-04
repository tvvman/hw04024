# 07: System #4: Factions, banners and respawning

## How it works

- **Factions are saved** in their own DataStore, so they exist on every server. Changes are applied to
  the newest saved copy (two servers can't overwrite each other) and other servers reload instantly.
- **Creating:** TAB → **Faction** tab → name (3–24 characters, must be unique), optional motto and icon
  (a Roblox *image* id; the default is a shield) → **CREATE FACTION**. You become the **Leader**.
- **Joining:** someone with the *Invite* permission invites you (only players on the same server).
  A popup appears at the top: **Accept / Decline**. Invites expire after 2 minutes.
- **Ranks:** every faction starts with Leader, Officer, Member. With *Manage ranks* you can add ranks
  (up to 8), rename them, delete them and switch each permission on/off:
  *Invite players · Kick members · Place banner · Edit name/motto/icon · Manage ranks*.
  You can only change ranks **below** your own. The Leader can do everything and can hand leadership to
  someone else (click the member → *Make Leader*). A Leader can only leave once someone else leads;
  the last member leaving disbands the faction.
- **Message Board:** faction notes / chat, the newest 30 posts are kept.
- **Text filter:** names, mottos, rank names and posts all go through Roblox's text filter.
- **Friendly fire is off:** faction mates can't hurt each other (`FriendlyFire` in `Factions.luau`).
- **Seeing your people:** faction mates get a thin **blue outline through walls** and their name above
  their head (only on your screen).

## Banners and respawning

- *Place Banner* (needs that permission) plants your faction's flag in front of you. One per faction per
  server; placing again moves it (cooldown 2 min).
- **Enemies can tear it down** by holding **F** for 5 seconds.
- **When you die:** the world turns grey, the death screen shows **YOU DIED**, a skull, *Life #*,
  *Cause of Death* (Zombie / Human Violence / ...) and *Days Survived*. You choose:
  - **Spawn at banner:** only if your faction has one, **30 s after dying** (no instant respawn in a
    fight), and **not more than once every 5 minutes**. The button counts down.
  - **Spawn randomly:** any time.
  There is no automatic respawn: the death screen stays until you choose.
  Then: black screen "Generating Spawn Location" → you spawn. Your body (with your gear) stays where
  you died (docs/06).
- Random spawns use parts tagged **`RandomSpawn`** if your map has any (add them later), otherwise a
  random spot on the ground (near the shooting range in Studio).

All numbers: `src/shared/Config/Factions.luau` and `GameConfig.Spawn`.

## Team ping (G)

Press **G** (gamepad: D-pad up) to mark the spot under your crosshair. Your faction mates on the
server see a **blue diamond** there (through walls) with your name and the distance in metres,
plus a marker on the **compass**. You see your own ping in white. It fades after 12 seconds; a new
ping replaces your old one. Not in a faction? Only you see it. The server sends pings only to your
faction, so enemies can never see them (and checks the position, max 1 ping per second).

## How to test it in Studio

Factions need **two players** for most things: *Test* tab → *Clients and Servers* → **2 Players** →
*Start*. (Saving needs Studio API access, see docs/06; without it factions work until you stop.)

| # | Do this (Player 1 = P1, Player 2 = P2) | You should see |
|---|---|---|
| 1 | P1: TAB → **Faction** | "Create Faction" form with a shield preview |
| 2 | P1: type a name, CREATE FACTION | Three panels: Message Board, your emblem/name, Members (1) |
| 3 | P1: Members panel → *Invite players* → Invite P2 | P2 gets a popup "P1 has invited you…" |
| 4 | P2: Accept | Both see Members (2); P1 and P2 see each other with a **blue outline + name**, even through walls |
| 5 | P1: shoot P2 | No damage (friendly fire off) |
| 6 | P1: Manage ranks → add "Scout", give it *Place banner* | The rank appears with its permission ticked |
| 7 | P1: click P2 in Members → Set rank: Scout | P2's rank changes; P2 now sees the Place Banner button |
| 8 | P1: write on the Message Board, Enter | P2 sees the post |
| 9 | P1: Place Banner | A flag on a pole appears; "Banner placed" |
| 10 | P1: die (zombies) | Grey world, YOU DIED screen; *Spawn at banner* counts down from 30 |
| 11 | P1: after the countdown, Spawn at banner | "Generating Spawn Location", then you stand next to the banner |
| 12 | P1: die again right away | Banner button counts down from ~5 minutes (the cooldown); *Spawn randomly* works now |
| 13 | P2: leave the faction, then hold **F** at the banner | It gets torn down for P1's faction |
| 14 | P1: Leave faction while P2 is still in it as a member? | "Make someone else Leader first" (Make Leader → then Leave) |
| 15 | P1 (same faction as P2): look at a spot, press **G** | P2 sees a blue diamond "P1 · 23m" there and on the compass; P1 sees it in white |
| 16 | A third player not in the faction | Sees nothing |

### "Pretend to be a cheater" checks (Command Bar on **Client**)

```lua
game.ReplicatedStorage.Remotes.FactionAction:FireServer("Kick", "1")          -- not allowed: nothing happens
game.ReplicatedStorage.Remotes.SpawnRequest:FireServer("Banner")              -- while alive: ignored
for i = 1, 50 do game.ReplicatedStorage.Remotes.FactionAction:FireServer("Refresh") end  -- [FLAG] RemoteSpam
```
While dead, `SpawnRequest:FireServer("Banner")` before the countdown ends is refused by the server.
