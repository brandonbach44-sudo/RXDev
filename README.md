# RXDev

Roblox game. Code is managed with Rojo + git; the world lives in the cloud-saved Roblox place.

Full tool list, install steps for Windows/Mac, and how to start a new project with the same setup: **[SETUP.md](SETUP.md)**.

## Setting up a new machine (Mac or PC)

1. Install **git**, **Roblox Studio**, and **Claude Code**. Connect the Roblox Studio MCP server to Claude Code
   (once per machine, then restart Claude Code; it is saved in your user config, not the repo):
   - Windows: `claude mcp add --scope user --transport stdio Roblox_Studio -- "cmd.exe" "/c" "cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat"`
   - Mac: `claude mcp add --scope user Roblox_Studio -- "/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP"` (unverified path: ask Claude Code to find StudioMCP inside the app bundle on first Mac setup)
   - Check: `claude mcp get Roblox_Studio` shows Connected while Studio is open.
2. Install **Rokit**: download the latest release for your OS from https://github.com/rojo-rbx/rokit/releases,
   unzip, and run `./rokit self-install` (Mac) or `rokit.exe self-install` (Windows). Open a new terminal.
3. Clone and install the tools:
   ```
   git clone https://github.com/brandonbach44-sudo/RXDev.git
   cd RXDev
   rokit install
   wally install          # downloads ProfileStore into ServerPackages/ (gitignored)
   ```
4. Install the Rojo Studio plugin: `rojo plugin install`, then restart Studio.
5. Download Roblox type definitions for luau-lsp:
   ```
   curl -L -o globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau
   ```

## Daily workflow

**Start:**
1. `git pull` (then `wally install` if `wally.toml` changed)
2. Open the RXDev place from Studio's home screen (the cloud-saved version).
3. `rojo serve`, then click **Connect** in the Rojo plugin.

**Finish:**
1. Commit and push code: `git add -A`, `git commit -m "..."`, `git push`
2. In Studio: **File → Save to Roblox** (saves the world to the cloud so the other machine gets it).
   Use **Publish to Roblox** only when you want players to get the new version.

Work on one machine at a time. Never edit scripts directly in Studio; edit the files in `src/`.
