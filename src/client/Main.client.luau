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

-- Listeners first, so nothing the server sends at join is missed.
State.start()
RockController.start()
RevealController.start()
OthersController.start()
MiningController.start()
InputController.start()
GateController.start()
UnlockEffects.start()
BackpackScreen.start()
ForgeScreen.start()
HUD.start(BackpackScreen.toggle)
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
ProgressHUD.onMenu(BookScreen.toggle, VaultScreen.toggle)
SkillTreeScreen.start()
RebirthScreen.start()
PerkHUD.start(ProgressHUD.menu, SkillTreeScreen.toggle)
ExplorationController.start()
ExplorationHUD.start()
JournalScreen.start()

-- Studio-only test hook for the Studio MCP, the client twin of ServerStorage.DevCommands:
-- PlayerGui.DevClient:Invoke("miner", mode?) presses the Auto-Miner the way its buttons do;
-- Invoke("journal") opens or closes the Explorer's Journal.
if game:GetService("RunService"):IsStudio() then
	local devClient = Instance.new("BindableFunction")
	devClient.Name = "DevClient"
	devClient.OnInvoke = function(command: string, ...)
		if command == "miner" then
			return ProgressHUD.pressMiner(...)
		elseif command == "journal" then
			return JournalScreen.toggle()
		end
		return nil
	end
	devClient.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end

print(`[Client] {Config.GameName} started`)
