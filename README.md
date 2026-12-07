# RXDev

Roblox game. Code is managed with Rojo + git; the world lives in the published Roblox place.

## Setting up a new machine (Mac or PC)

1. Install **git**, **Roblox Studio**, and **Claude Code**. Connect the Roblox Studio MCP server to Claude Code.
2. Install **Rokit**: download the latest release for your OS from https://github.com/rojo-rbx/rokit/releases,
   unzip, and run `./rokit self-install` (Mac) or `rokit.exe self-install` (Windows). Open a new terminal.
3. Clone and install the tools:
   ```
   git clone https://github.com/brandonbach44-sudo/RXDev.git
   cd RXDev
   rokit install
   ```
4. Install the Rojo Studio plugin: `rojo plugin install`, then restart Studio.
5. Download Roblox type definitions for luau-lsp:
   ```
   curl -L -o globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau
   ```

## Daily workflow

**Start:**
1. `git pull`
2. Open the published place in Studio.
3. `rojo serve`, then click **Connect** in the Rojo plugin.

**Finish:**
1. Commit and push code: `git add -A`, `git commit -m "..."`, `git push`
2. In Studio: **File → Publish to Roblox**.

Work on one machine at a time. Never edit scripts directly in Studio; edit the files in `src/`.
