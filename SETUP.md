# Roblox Dev Environment Setup

How to set up a machine (Windows or Mac) for Roblox development with Rojo, git and Claude Code, and how to start a new project with the same tooling.

## Tools

| Tool | Version | What it does |
|---|---|---|
| [git](https://git-scm.com) | any recent | Version control. Code lives on GitHub. |
| [Roblox Studio](https://create.roblox.com) | latest | Builds the world, runs playtests. |
| [Claude Code](https://claude.com/claude-code) | latest | Writes code, drives Studio through the Roblox Studio MCP server. |
| [Rokit](https://github.com/rojo-rbx/rokit) | 1.2.0 | Installs and pins all the tools below, per project. |
| [Rojo](https://github.com/rojo-rbx/rojo) | 7.7.1 | Syncs script files from disk into Studio. |
| [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) | 1.70.1 | Type-checks Luau against the Roblox API. |
| [Selene](https://github.com/Kampfkarren/selene) | 0.33.0 | Linter: catches likely bugs and deprecated APIs. |
| [StyLua](https://github.com/JohnnyMorganz/StyLua) | 2.6.0 | Code formatter. |

Rojo, luau-lsp, Selene and StyLua are never installed by hand. Rokit installs the exact versions listed in each project's `rokit.toml`.

## One-time machine setup

### 1. Base apps
- Install **git**.
  - Windows: https://git-scm.com/download/win (includes Git Credential Manager for GitHub sign-in).
  - Mac: run `git --version` in Terminal; macOS offers to install it if missing.
- Install **Roblox Studio** and sign in.
- Install **Claude Code**.
- Set your git identity (once per machine):
  ```
  git config --global user.name "your-github-username"
  git config --global user.email "your-github-email"
  ```

### 2. Rokit
Download the latest release for your OS from https://github.com/rojo-rbx/rokit/releases and unzip it.

- **Windows** (`rokit-x.y.z-windows-x86_64.zip`): in the unzipped folder run
  ```
  .\rokit.exe self-install
  ```
- **Mac** (`rokit-x.y.z-macos-aarch64.zip` for Apple Silicon, `macos-x86_64` for Intel): in the unzipped folder run
  ```
  xattr -d com.apple.quarantine ./rokit   # allow the downloaded binary to run
  chmod +x ./rokit
  ./rokit self-install
  ```

Close and reopen the terminal, then check: `rokit --version`.

### 3. Roblox Studio MCP server (lets Claude Code control Studio)
Enable the Studio MCP server in Roblox Studio and add it to Claude Code, following Roblox's Studio MCP documentation. Check it works by asking Claude Code to list open Studio instances while Studio is open.

## Setting up an existing project (e.g. this repo)

```
git clone https://github.com/<user>/<repo>.git
cd <repo>
rokit install          # installs the pinned tool versions (answer yes to trust prompts)
rojo plugin install    # installs the Rojo plugin into Studio; restart Studio afterwards
curl -L -o globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau
```

Then open the project's place from Studio's home screen (it is saved to the Roblox cloud).

## Starting a new project

```
mkdir my-game && cd my-game
git init -b main
rokit init
rokit add rojo-rbx/rojo
rokit add JohnnyMorganz/luau-lsp
rokit add Kampfkarren/selene
rokit add JohnnyMorganz/StyLua
```

Copy these files from this repo and adjust names: `default.project.json`, `selene.toml`, `stylua.toml`, `.gitignore`, `.gitattributes`, `CLAUDE.md`, `README.md`, `SETUP.md`, plus the `src/server`, `src/client`, `src/shared` folders.

Create an empty private repo on GitHub, then:
```
git add -A
git commit -m "Initial project setup"
git remote add origin https://github.com/<user>/<repo>.git
git push -u origin main
```

In Studio: new Baseplate → connect Rojo (below) → **File → Save to Roblox** → create new experience. New experiences are private.

## Project layout

```
src/server   → ServerScriptService.Server            (*.server.luau = Script)
src/client   → StarterPlayer.StarterPlayerScripts.Client  (*.client.luau = LocalScript)
src/shared   → ReplicatedStorage.Shared              (*.luau = ModuleScript)
```

- **Code** lives in `src/` and on GitHub.
- **World** (map, models, UI layout built in Studio) lives in the cloud-saved place, not git.

## Daily workflow

**Start**
1. `git pull`
2. Open the place in Studio from the home screen.
3. In the project folder run `rojo serve`, then in Studio: **Plugins → Rojo → Connect**.

**While working**: check code before playtesting:
```
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json src
selene src
stylua src
```

**Finish**
1. `git add -A`, `git commit -m "..."`, `git push`
2. In Studio: **File → Save to Roblox**. (Use **Publish to Roblox** only when players should get the new version.)

## Rules
- Work on one machine at a time. Pull before you start; push and Save to Roblox before you switch.
- Never edit scripts directly in Studio. Rojo overwrites them from `src/`.
- Don't use **Save to File** for syncing; a local `.rbxl` isn't visible to the other machine.

## Troubleshooting
- **`rokit`/`rojo` not found**: open a new terminal after installing (PATH updates only apply to new terminals).
- **Rokit "tool has not been marked as trusted"**: run `rokit trust <owner/tool>` or `rokit add <owner/tool>` once.
- **No Rojo button in Studio**: run `rojo plugin install`, then restart Studio.
- **Rojo won't connect**: make sure `rojo serve` is running in the project folder and the plugin uses `localhost` and the port it prints (default 34872).
- **luau-lsp says types are unknown**: re-download `globalTypes.d.luau` and regenerate `sourcemap.json`.
