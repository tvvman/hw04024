# 04: Using gun models from the Creator Store (safely)

Free models are great for getting real-looking guns fast. They're also the #1 way games get
**backdoored**: a hidden script inside a model gives a stranger admin powers in your game, lets them
spawn items, or shows inappropriate content, which can get **your** game banned.
The rule: **models are for looks only. Delete every script that comes with them.**

## 1. Find a good model

1. *View → Toolbox* → **Creator Store** → **Models**. Search e.g. `rifle low poly`, `shotgun model`,
   `pistol mesh`, `crossbow`. (Or browse create.roblox.com → *Creator Store* → *Models*.)
2. Pick models that:
   - are **meshes or parts only** (look for a model, not a "gun kit" or "weapon system"),
   - come from a **verified creator** (tick *Verified creators only* in the Toolbox filter),
   - have **good ratings and many favourites**.
3. Avoid anything with "kit", "admin", "FE", "script", "free robux" in the name.
4. **Never** use models ripped from other games (including TWDO). Only use what's offered
   free in the Creator Store or what you made yourself. Credit the creators somewhere in the game.

## 2. Insert it in a test place first

Open a **new empty Baseplate place** (File → New) and insert the model there, not in Hollow County.
If it contains something nasty, it never touches your real game.

## 3. Find and remove every script

Select the inserted model in the Explorer, then paste this into the **Command Bar** and press Enter.
It lists every script inside, says which ones look like backdoors, and deletes them all:

```lua
local suspicious = { "require%s*%(%s*%d", "getfenv", "setfenv", "loadstring", "InsertService", "HttpService", "TeleportService", "MarketplaceService", "string%.reverse", "\\%d%d%d" }
local removed = 0
for _, root in game.Selection:Get() do
	for _, item in root:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			local source = item.Source
			local flags = {}
			for _, pattern in suspicious do
				if source:find(pattern) then table.insert(flags, pattern) end
			end
			print((#flags > 0 and "!! SUSPICIOUS " or "script ") .. item:GetFullName(), table.concat(flags, ", "))
			item:Destroy()
			removed += 1
		end
	end
end
print(removed .. " script(s) removed. Now check the Explorer by hand too.")
```

Then check by hand:
- Expand **every** folder/part of the model. Scripts can hide deep inside parts, named things like
  `Weld`, `Fix`, `Ambient`, `Vaccine`, `ThumbnailCamera`.
- Delete leftovers that don't belong in a gun: `ClickDetector`, `RemoteEvent`, `BindableEvent`,
  `ProximityPrompt`, extra `Tool` or `Humanoid` objects.

**Defence in depth:** even if you miss something, `WeaponFactory` deletes every script in a weapon
model before using it and prints a warning in Output. Don't rely on that alone; models can also be
dropped into the map, where nothing cleans them.

### Scan your whole game now and then

All of our code lives in `ServerScriptService.Server`, `StarterPlayerScripts.Client` and
`ReplicatedStorage.Shared`. Any script anywhere else is suspicious. In edit mode run:

```lua
local ours = { game.ServerScriptService:FindFirstChild("Server"), game.StarterPlayer.StarterPlayerScripts:FindFirstChild("Client"), game.ReplicatedStorage:FindFirstChild("Shared") }
local function isOurs(item) for _, root in ours do if root and item:IsDescendantOf(root) then return true end end return false end
for _, service in { workspace, game.ServerScriptService, game.ServerStorage, game.ReplicatedStorage, game.ReplicatedFirst, game.StarterGui, game.StarterPack, game.StarterPlayer, game.Lighting } do
	for _, item in service:GetDescendants() do
		if item:IsA("LuaSourceContainer") and not isOurs(item) then warn("Not ours:", item:GetFullName()) end
	end
end
print("scan finished")
```

Also check *Home → Game Settings → Security*: keep **Allow HTTP Requests** off unless you need it,
and never turn on `LoadStringEnabled` (ServerScriptService).

## 4. Turn the model into a Hollow County weapon

1. Make a **Tool** (*Explorer → ServerStorage → + → Tool*). Name it **exactly** `Pistol`, `Rifle`,
   `Shotgun` or `Crossbow`.
2. **Size first:** a rifle is about **3.5–4 studs** long, a pistol about **1.2**. Scale the model
   with the *Scale* tool (or `Model:ScaleTo()`), then drag all its parts / MeshParts into the Tool.
3. **Add an invisible Handle** (easiest way to get the grip right):
   *+ → Part* inside the Tool, name it **`Handle`**, Size `0.2, 0.2, 0.2`, Transparency `1`.
   Move it to where the right hand holds the gun (the pistol grip). The hand will hold exactly this spot.
4. **Point the Handle along the barrel:** the barrel must come out of the Handle's **Front** face.
   Rotate **only the Handle** (not the gun) until its front faces the muzzle.
   Not sure which side is Front? Just test: press **Play**. If the gun points sideways or backwards,
   stop, rotate the Handle 90° or 180° and try again.
5. **Muzzle:** select the Handle → *+ → Attachment*, name it **`Muzzle`**, and move it to the end of
   the barrel. Muzzle flash and tracers start there.
6. **Fine-tune** the hand position later with the free **Tool Grip Editor** plugin
   (Creator Store → Plugins) if needed.
7. Create a folder **`WeaponModels`** in **ServerStorage** and put the Tool inside.

You **don't** need to weld, anchor or set collisions. `WeaponFactory` automatically unanchors
everything, turns off collisions, makes parts massless, welds loose parts to the Handle and stops
bullets from hitting held guns. The stats (damage, fire rate…) still come from `Weapons.luau`;
the model is purely what it looks like.

## 5. Test

Press **Play**: the gun should appear in your hand pointing forward, with the muzzle flash at the
barrel tip. Look at the Output: if you see `removed script …`, you missed one in step 3; go back
and clean the original in ServerStorage too.
