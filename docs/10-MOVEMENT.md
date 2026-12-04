# 10: Sprint, crouch and sliding

## Controls

| | Keyboard | Gamepad |
|---|---|---|
| Sprint | hold **Shift** | click **L3** (stops when you let go of the stick) |
| Crouch on / off | **C** or **Ctrl** | **B** |
| **Slide** | sprint, then press **C** / **Ctrl** | sprint, then **B** |
| Stand up | **C** again, start sprinting, or **Space** | **B** again, **L3**, or jump |

- Walk 16 · sprint 24 · crouch 8 studs per second.
- **Slide:** you shoot forward along the ground at 40 studs/s and slow down to crouch speed in 0.8 s.
  You can steer a little with A/D (or the stick). You end the slide crouched. Jump during a slide to
  leap out of it. Running into a wall stops it. One slide every 1.2 s.
- You can only slide while really sprinting (already running at least 18 studs/s) on the ground.
  Aiming stops sprinting.
- Dust puffs up under anyone sliding. Crouching and sliding characters bend their legs (R15 avatars).

## How it stays cheat-proof

- **The server sets everyone's WalkSpeed.** The client can only ask "I want to sprint / crouch /
  slide" through the rate-limited `MovementAction` remote.
- A slide is only allowed if the server agrees: you are sprinting, on the ground, moving fast enough,
  not seated, and the cooldown is over. If not, it tells your client to stop the slide at once.
- The slide itself moves on your own computer (on Roblox your character always does, that's why it
  feels instant). `MovementService.maxSpeed(player)` says how fast you may legitimately be right now
  (sprint speed, or slide speed during a slide + 0.5 s). The **movement anti-cheat** (speed, teleport,
  noclip, next on the roadmap) will check every player against it.
- Your stance is shown to everyone with the character attribute **Stance**
  (`Walk` / `Sprint` / `Crouch` / `Slide`), set only by the server.

## Test it in Studio

1. Press **Play**, spawn.
2. Hold **Shift** and run with **W**: you get faster.
3. While running, press **C**: you slide, with dust. Afterwards you are crouched (slow, legs bent).
4. Press **C** again or **Space** to stand up.
5. Try sliding at a wall: you stop. Try sliding twice quickly: the second one only works after 1.2 s.
6. Two players (**Test** tab → *Clients and Servers* → 2 → *Start*): each sees the other crouch,
   slide and the dust.
7. Want to see the server's view? Select your character in the **Explorer** (server side) →
   **Attributes**: `Stance` changes as you move.

## Animations (optional)

Without animations the game bends the legs by code (a simple pose). For a nicer look, make
animations in Studio (**Avatar** tab → **Animation Editor**, select a R15 rig), upload them
(**...** → *Publish to Roblox*), and paste the ids in `src/shared/Config/Effects.luau`:

```lua
Animations = table.freeze({
	Crouch = "rbxassetid://123456789",
	Slide = "rbxassetid://987654321",
}),
```

Make both **looped**. With an id set, that animation is played instead of the built-in pose.

## Tuning

All numbers: `GameConfig.Movement` in `src/shared/Config/GameConfig.luau` (speeds, slide length,
cooldown, how low your hips go). The built-in poses are at the top of
`src/client/Controllers/MovementController.luau` (`POSES`): the angles were set without Studio, so if
the legs look wrong (knees bending the wrong way, feet in the ground) tell me what you see and I'll fix
them, or change `CrouchHipHeight` / `SlideHipHeight`.

## Ideas for later

- Crouching makes you harder for zombies to notice; sprinting makes footstep noise.
- A stamina bar so you can't sprint forever.
