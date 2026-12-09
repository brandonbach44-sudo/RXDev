# RXDev — Roblox game

Developed on two machines (Windows PC and Mac), one at a time. Claude writes most of the code.

## Where things live
- **Code**: `src/` in this repo, synced into Studio by Rojo. GitHub is the source of truth.
  - `src/server` → ServerScriptService.Server
  - `src/client` → StarterPlayer.StarterPlayerScripts.Client
  - `src/shared` → ReplicatedStorage.Shared
- **World** (map, models, UI layout built in Studio): lives in the cloud-saved Roblox place, not git.
- **Tool versions**: pinned in `rokit.toml`.

## Rules
- Never edit scripts directly in Studio — Rojo overwrites them from `src/`. Change the files.
- Build world content (parts, terrain, lighting, UI instances) through the Roblox Studio MCP tools.
- Only one machine works at a time. Pull before starting; before switching, push code and do File → Save to Roblox (not Publish — Publish pushes to players).
- File naming: `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript.

## Check loop (run after writing code, before playtesting)
```
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json src
selene src
stylua src
```
Shortcut: `bash tools/check.sh` runs all four (and fetches missing types/packages).

`globalTypes.d.luau` is gitignored. If missing, download it:
`curl -L -o globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau`

Then playtest via Studio MCP and read console output for runtime errors.

## The game: Gem Depths
- **Design:** `docs/GDD.md` indexes the design doc, one file per tab in `docs/gdd/`. Read the index and the tabs a task touches before building it.
- **Build order:** `docs/gdd/01-build-plan.md` lists 13 milestones. Do one milestone per session, and check every "Done when" item before calling it finished.
- **Numbers:** every odds table, price, cost and timer comes from `docs/gdd/02-numbers-and-balance.md`, which wins over other tabs. Put them in config modules under `src/shared/Config`; never hard-code them in game logic.
- **Changing a number:** change it in `tools/balance/` first, run `python3 tests.py` there until it prints ALL CHECKS PASSED, then update the config and the doc together. See `tools/balance/README.md`.
- **Caves:** one design file per cave in `docs/caves/` (start with its `README.md` for the rules and build method). When building or changing a cave, read that cave's file; it wins over `docs/gdd/08-caves.md` on layout and props. Cave work never changes prices, odds, node counts or the economy.
- **Feel:** every player action needs an animation and a sound; `docs/gdd/03-game-feel.md` lists them by FX_/SFX_ id and sets the reveal (celebration) levels.

## Game rules
- Server-authoritative: the client only sends requests ("I hit this rock"); the server rolls, pays and saves.
- All remotes go through `src/shared/Net.luau` with argument type checks and per-player rate limits.
- One service per system in `src/server/Services`; one controller or screen per module on the client.
- Gems are stored as counts keyed `gemId|size|quality|mutation`, never one object per gem.
- Purchases use ProcessReceipt with receipt ids saved in the profile, so nothing is ever granted twice.
- Placeholders first: no final art is needed to finish a milestone.
- Every feature works on mobile (touch, hold to mine) and PC.
