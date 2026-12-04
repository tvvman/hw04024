# Hollow County: notes for Claude

Roblox zombie survival game (Luau, Rojo). The owner is a beginner: explain Studio steps plainly.

- **Before any visual, UI, camera, lighting or asset work, read `docs/STYLE-GUIDE.md`** and keep its
  status markers up to date.
- Server-authoritative: clients only send requests through `Remotes` and `Server/Security/Guard`
  (rate limit + type checks). Effects, sounds, animations and camera are client-side visuals only.
- One ModuleScript per system (`src/server/Services`, `src/client/Controllers`), started from
  `Main.server.luau` / `Main.client.luau`.
- Original names and assets only (no names/locations/assets from The Walking Dead or other games).
- Check before committing: `stylua src`, `rojo build -o build.rbxl`, `selene src`.
