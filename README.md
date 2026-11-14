# Roll for an Height

A Roblox height RNG game: roll for a random height (rarer = taller), craft luck gear from stored heights, and climb the leaderboards.

## Scripts

The game's scripts, exported from Roblox Studio. Folders match where each script lives in Studio.

- `src/ServerScriptService/` – server scripts: rolling, saving, gear, auras, admin commands, leaderboards, Moon travel
- `src/ReplicatedStorage/HeightRNG/` – shared modules: `Heights` (height list and odds) and `Gear` (craftable gear)
- `src/StarterPlayer/StarterPlayerScripts/` – client scripts: intro cutscene, Moon client, lobby animation, character fixes
- `src/StarterGui/` – UI scripts: roll screen, inventory, gear shop

File endings: `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript.
