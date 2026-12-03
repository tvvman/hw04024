# 01: One-time setup (beginner friendly)

**What is Rojo?** Normally scripts live *inside* your Studio place. With Rojo they live as normal
files in this folder (so Git can track them and you can use VS Code), and Rojo *syncs* them into
Studio live. You edit in VS Code → Studio updates instantly.

> Rule: **edit scripts in VS Code, never inside Studio.** Rojo overwrites synced scripts.
> Build the *map* (parts, models, terrain) in Studio as usual. Rojo leaves those alone.

---

## Step 1: Install the programs

1. **Roblox Studio**: https://create.roblox.com → *Start Creating*.
2. **Git**: https://git-scm.com/downloads. On Windows keep all the default options.
3. **VS Code**: https://code.visualstudio.com.

## Step 2: Get the project onto your computer

Open a terminal (Windows: *PowerShell*; Mac: *Terminal*) and run:

```bash
cd Documents
git clone https://github.com/tvvman/hw04024.git HollowCounty
cd HollowCounty
git checkout claude/hollow-county-setup-buvann
```

## Step 3: Install Rokit (it installs Rojo for you)

Rokit is a small tool manager. It reads `rokit.toml` and installs the exact versions of
Rojo, StyLua (auto-formatter) and Selene (linter) this project uses.

- **Windows**: go to https://github.com/rojo-rbx/rokit/releases, download the newest
  `rokit-...-windows-x86_64.zip`, unzip it, then in PowerShell *inside that unzipped folder* run:
  ```powershell
  .\rokit.exe self-install
  ```
- **Mac / Linux**:
  ```bash
  curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
  ```

**Close and reopen your terminal**, go back into the project folder, and run:

```bash
rokit install
rojo --version      # should print: Rojo 7.7.1
```

If it says *"rojo is not recognized"*: you didn't reopen the terminal, or Rokit's install didn't finish. Repeat this step.

## Step 4: Install the Rojo plugin into Studio

**Close Studio first**, then:

```bash
rojo plugin install
```

Open Studio. You should now see **Rojo** in the **Plugins** tab.

## Step 5: VS Code

1. *File → Open Folder* → choose the `HollowCounty` folder.
2. A popup offers the **recommended extensions** (Rojo, Luau Language Server, StyLua, Selene). Click **Install**.
   They give you autocomplete for Roblox, error highlighting, and auto-formatting on save.

## Step 6: Create the place in Studio

1. Studio → **New** → **Baseplate**.
2. **File → Save to Roblox As…** → name it **Hollow County**. (This saves your map in the cloud.)
3. **Home → Game Settings → Security** → turn on **Enable Studio Access to API Services**
   (needed later for saving player data) → *Save*.

## Step 7: Connect Rojo (do this every time you work)

1. In the terminal, inside the project folder:
   ```bash
   rojo serve
   ```
   Leave this terminal open. It should say it's listening on port 34872.
2. In Studio: **Plugins → Rojo → Connect**.
3. In the **Explorer** you'll now see:
   - `ReplicatedStorage > Shared`
   - `ServerScriptService > Server`
   - `StarterPlayer > StarterPlayerScripts > Client`
4. Press **Play** (F5). The Output window (View → Output) should print `[Hollow County] server ready`.

Change any `.luau` file in VS Code and save: it updates in Studio immediately (stop and restart Play to run the new code).

## Step 8: Saving your work with Git

Code is saved by Git; the map is saved by Studio (*File → Save to Roblox*, or `Ctrl+S`).

```bash
git status                      # what changed?
git add -A                      # stage everything
git commit -m "Tuned rifle recoil"
git push                        # upload to GitHub
```

Commit often, with a short message describing *what* you changed. If you break something,
`git diff` shows exactly what you changed since the last commit.

**Backing up the map in Git (optional):** *File → Save to File As…* → save as
`places/HollowCounty.rbxl` inside this folder, then commit it.

## How the file names work

| File | Becomes in Studio |
|---|---|
| `Something.server.luau` | **Script** (runs on the server) |
| `Something.client.luau` | **LocalScript** (runs on each player's device) |
| `Something.luau` | **ModuleScript** (code other scripts `require`) |
| a folder | **Folder** |

Where things go is defined in `default.project.json`.

## Troubleshooting

- **Rojo plugin says version mismatch**: close Studio, run `rojo plugin install` again.
- **"Address already in use"**: another `rojo serve` is still running. Close that terminal.
- **Scripts don't appear**: check the plugin is connected (green) and `rojo serve` is running in *this* folder.
- **Red errors in VS Code about `game`/`workspace`**: make sure the *Luau Language Server* extension is installed and enabled.
