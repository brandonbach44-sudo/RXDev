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
local HUD = require(UI.HUD)
local BackpackScreen = require(UI.BackpackScreen)
local ForgeScreen = require(UI.ForgeScreen)
local ProgressHUD = require(UI.ProgressHUD)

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
ProgressHUD.start()
ProgressHUD.onAutoChanged(InputController.setAutoSwing)

print(`[Client] {Config.GameName} started`)
