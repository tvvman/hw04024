# 11: Main menu, server browser, Settings, Friends, Report Player

## Main menu

You join with **no character**. The main menu opens, with the camera slowly circling the map behind it.

| Tab | What it does |
|---|---|
| **HOME** | Logo, the name of this server, **PLAY GAME**, *Your survivor* (lives, faction, season, PvP), *Latest Update* |
| **SERVERS** | Server browser (below) |
| **FACTION** | Your faction page (same as TAB → Faction) |
| **SETTINGS** | Same as TAB → Settings |
| **CREDITS** | Names from `GameInfo.Credits` |

- **PLAY GAME** the first time → "Generating Spawn Location" → random spot.
- **TAB → MAIN MENU** opens the menu again later. Then the button says **RESUME** (back to the game). If
  you are dead it takes you back to the death screen. While the menu is open the game's keys do nothing.
- Every server gets its own name from its id, like *Rusted Crossing* or *Silent Orchard*
  (word lists in `src/shared/Config/GameInfo.luau`, all original).
- **Latest Update:** edit `GameInfo.Changelog` and add a new entry at the **top** for each update.
- **Your own menu background:** put an anchored, invisible part where the camera should be, facing
  what it should look at, and give it the tag **`MenuCamera`** (Properties → Tags).

## Server browser (SERVERS)

- Every running server writes a small note (name, PvP, start time, season, players, version) to a
  Roblox **MemoryStore** every 30 seconds. The browser shows all of them: Server, PvP, Up Time,
  Season, Players. Players are coloured white → yellow → orange as the server fills up.
- **Search** by name, filter **PvP** (Any / Enabled / Disabled) and **Population** (Any / Not full /
  Has players). The list refreshes by itself every 15 s, or press **REFRESH**.
- Click a server → **JOIN SERVER**. The **server** checks it (exists, not full) and teleports you.
- **No combat logging:** you can't switch servers within 20 s of hurting someone or being hurt
  (`GameInfo.ServerBrowser.CombatSeconds`).
- Private servers aren't listed.
- **Studio:** teleports and the shared list only work in the **published** game. In Studio you only
  see this server ("Studio Test") and JOIN tells you that.
- No *Region* column: Roblox doesn't tell a server where it is. Asking a website would send each
  server's address to someone else, so it's left out on purpose.

## TAB screen tabs

- **Settings:** camera shake, field of view, blood, tall grass, falling snow, key hints. Saved with
  your profile; the server checks every value. Add more in `src/shared/Config/PlayerSettings.luau`.
- **Friends:** your Roblox friends who are online. *In Hollow County* friends get a **JOIN** button
  (the server checks you are friends and finds their server). **INVITE FRIENDS** opens Roblox's invite
  window.
- **Report Player:** pick a player on this server, a reason and (optionally) what happened, then
  **SEND REPORT**. One report a minute; the same player once per 10 minutes. The text goes through
  Roblox's filter. Reports are saved in the `Reports_v1` DataStore (one key per day, `reports_YYYY-MM-DD`)
  together with that player's anti-cheat flags, for the admin panel (next system). Reports never
  punish anyone by themselves.

## Test it in Studio

1. Press **Play**: the menu appears, the camera circles the map. Try every tab.
2. **SETTINGS:** turn *Key hints* off, change *Field of view*, then **PLAY GAME**: the hint row under
   the hotbar is gone and the view is wider/narrower.
3. **PLAY GAME:** "Generating Spawn Location", then you spawn.
4. Press **TAB**: the tabs *Settings*, *Friends*, *Report Player* now work. **MAIN MENU** opens the menu;
   the big button says **RESUME**.
5. Report: start 2 players (Test tab → *Clients and Servers* → 2 → *Start*), report the other one. The
   Output window shows `[REPORT] ...`.
6. **Saving settings:** settings are saved when Studio can use DataStores (Game Settings → Security →
   *Enable Studio Access to API Services*). Change one, stop, Play again: it's still changed.
7. To test the real server list and JOIN: publish, then join the game from two different devices or
   accounts so Roblox opens 2 servers (or set *Max Players* low, e.g. 1, in Game Settings).
