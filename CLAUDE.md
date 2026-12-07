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
`globalTypes.d.luau` is gitignored. If missing, download it:
`curl -L -o globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau`

Then playtest via Studio MCP and read console output for runtime errors.
