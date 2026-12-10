--!strict
-- Client entry point. Runs once on each player's device when they join and starts every
-- controller and screen, once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Controllers = script.Parent.Controllers
local UI = script.Parent.UI
local State = require(Controllers.State)
local RockController = require(Controllers.RockController)
local MiningController = require(Controllers.MiningController)
local InputController = require(Controllers.InputController)
local RevealController = require(Controllers.RevealController)
local OthersController = require(Controllers.OthersController)
local GateController = require(Controllers.GateController)
local UnlockEffects = require(Controllers.UnlockEffects)
local CompanionController = require(Controllers.CompanionController)
local ExplorationController = require(Controllers.ExplorationController)
local CrystalCaveController = require(Controllers.CrystalCaveController)
local MagmaCaveController = require(Controllers.MagmaCaveController)
local HUD = require(UI.HUD)
local BackpackScreen = require(UI.BackpackScreen)
local ForgeScreen = require(UI.ForgeScreen)
local ProgressHUD = require(UI.ProgressHUD)
local BookScreen = require(UI.BookScreen)
local VaultScreen = require(UI.VaultScreen)
local EventHUD = require(UI.EventHUD)
local RollReel = require(UI.RollReel)
local RollHUD = require(UI.RollHUD)
local HatcheryScreen = require(UI.HatcheryScreen)
local DroneScreen = require(UI.DroneScreen)
local GeodeScreen = require(UI.GeodeScreen)
local WelcomeBack = require(UI.WelcomeBack)
local SkillTreeScreen = require(UI.SkillTreeScreen)
local RebirthScreen = require(UI.RebirthScreen)
local PerkHUD = require(UI.PerkHUD)
local ExplorationHUD = require(UI.ExplorationHUD)
local JournalScreen = require(UI.JournalScreen)
local ZoneHUD = require(UI.ZoneHUD)
local MenuScreen = require(UI.MenuScreen)
local Theme = require(UI.Theme)
local Controls = require(Controllers.Controls)
local PromptController = require(Controllers.PromptController)

-- Crystal Glass HUD: no default backpack or health bar.
local StarterGui = game:GetService("StarterGui")
for _, kind in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health } do
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
end

-- Listeners first, so nothing the server sends at join is missed.
State.start()
Controls.start()
PromptController.start()
RockController.start()
RevealController.start()
OthersController.start()
MiningController.start()
InputController.start()
GateController.start()
UnlockEffects.start()
-- The HUD first: the other HUD pieces join its slots and nav buttons.
HUD.start({
	bag = BackpackScreen.toggle,
	book = BookScreen.toggle,
	vault = VaultScreen.toggle,
	pets = HatcheryScreen.toggle,
	skills = SkillTreeScreen.toggle,
	journal = JournalScreen.toggle,
	menu = MenuScreen.toggle,
})
MenuScreen.start()
BackpackScreen.start()
ForgeScreen.start()
BookScreen.start()
VaultScreen.start()
EventHUD.start()
ProgressHUD.start()
ProgressHUD.onAutoChanged(InputController.setAutoSwing)
ProgressHUD.onMinerChanged(InputController.setAutoMiner)
CompanionController.start()
RollReel.start()
HatcheryScreen.start()
RollHUD.start(HatcheryScreen.toggle)
DroneScreen.start()
GeodeScreen.start()
WelcomeBack.start()
SkillTreeScreen.start()
RebirthScreen.start()
PerkHUD.start(SkillTreeScreen.toggle)
ExplorationController.start()
CrystalCaveController.start()
MagmaCaveController.start()
ExplorationHUD.start()
JournalScreen.start()
ZoneHUD.start()

-- The menu: every screen, then Home and Invite (PerkHUD adds Odds, Warp and Sell anywhere).
MenuScreen.add("book", "Book", "gold", "book", BookScreen.toggle, 1)
MenuScreen.add("vault", "Vault", "cyan", "vault", VaultScreen.toggle, 2)
MenuScreen.add("pets", "Pets", "pink", "pets", HatcheryScreen.toggle, 3)
MenuScreen.add("skills", "Skills", "violet", "skills", SkillTreeScreen.toggle, 4)
MenuScreen.add("journal", "Journal", "teal", "journal", JournalScreen.toggle, 5)
MenuScreen.add("bag", "Backpack", "orange", nil, BackpackScreen.toggle, 6)
MenuScreen.add("here", "Here", "clear", "here", EventHUD.toggleHere, 7)
MenuScreen.add("home", "Home", "clear", "home", ProgressHUD.goHome, 30)
MenuScreen.add("invite", "Invite", "cyan", nil, ProgressHUD.invite, 31)

-- The key map (Controls): keyboard keys and gamepad buttons.
Controls.on("book", BookScreen.toggle)
Controls.on("vault", VaultScreen.toggle)
Controls.on("pets", HatcheryScreen.toggle)
Controls.on("skills", SkillTreeScreen.toggle)
Controls.on("journal", JournalScreen.toggle)
Controls.on("menu", function()
	-- With a menu open, M / L2 closes it; otherwise it opens the menu.
	if not Theme.closeTop() then
		MenuScreen.toggle()
	end
end)
Controls.on("back", Theme.closeTop)
Controls.on("sell", HUD.sell)
Controls.on("home", ProgressHUD.goHome)
Controls.onHold("here", function()
	EventHUD.holdHere(true)
end, function()
	EventHUD.holdHere(false)
end)
Controls.changed:Connect(function(gamepad: boolean)
	if gamepad then
		Theme.selectInTop()
	end
end)

-- Studio-only test hook for the Studio MCP, the client twin of ServerStorage.DevCommands:
-- PlayerGui.DevClient:Invoke("miner", mode?) presses the Auto-Miner the way its buttons do;
-- Invoke("journal") opens or closes the Explorer's Journal; Invoke("pad", true/false/nil) forces
-- gamepad mode, since the Studio input tool's gamepad buttons arrive as keyboard input.
if game:GetService("RunService"):IsStudio() then
	local devClient = Instance.new("BindableFunction")
	devClient.Name = "DevClient"
	devClient.OnInvoke = function(command: string, ...)
		if command == "miner" then
			return ProgressHUD.pressMiner(...)
		elseif command == "journal" then
			return JournalScreen.toggle()
		elseif command == "pad" then
			-- Force gamepad mode on or off (nil: follow the last input).
			Controls.forcePad(...)
			return Controls.gamepad()
		end
		return nil
	end
	devClient.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end

print(`[Client] {Config.GameName} started`)
