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
local HUD = require(UI.HUD)
local BackpackScreen = require(UI.BackpackScreen)

-- Listeners first, so nothing the server sends at join is missed.
State.start()
RockController.start()
RevealController.start()
OthersController.start()
MiningController.start()
InputController.start()
BackpackScreen.start()
HUD.start(BackpackScreen.toggle)

print(`[Client] {Config.GameName} started`)
