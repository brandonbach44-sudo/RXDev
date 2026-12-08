--!strict
-- Server entry point. Starts every service in order, once, when the server starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Services = script.Parent.Services
local DataService = require(Services.DataService)
local StatService = require(Services.StatService)
local InventoryService = require(Services.InventoryService)
local EconomyService = require(Services.EconomyService)
local NodeService = require(Services.NodeService)
local CharacterService = require(Services.CharacterService)
local TravelService = require(Services.TravelService)
local ProgressionService = require(Services.ProgressionService)
local SocialService = require(Services.SocialService)
local VaultService = require(Services.VaultService)
local EventService = require(Services.EventService)
local RollService = require(Services.RollService)
local GeodeService = require(Services.GeodeService)
local CompanionService = require(Services.CompanionService)
local AutomationService = require(Services.AutomationService)
local PerkService = require(Services.PerkService)
local RebirthService = require(Services.RebirthService)
local JournalService = require(Services.JournalService)
local MechanicService = require(Services.MechanicService)
local DevService = require(Services.DevService)

Net.start() -- remotes must exist before clients look for them
-- These listen for profiles, so they start before DataService loads any.
-- StatService first: the others read stats when a profile loads.
StatService.start()
EventService.start()
RollService.start()
-- Miner's Frenzy doubles everyone's swing speed while it runs.
StatService.setWorldSwingSpeed(EventService.multipliers().swingSpeed)
EventService.onChanged(function()
	StatService.setWorldSwingSpeed(EventService.multipliers().swingSpeed)
end)
InventoryService.start()
EconomyService.start()
NodeService.start()
GeodeService.start()
CompanionService.start()
AutomationService.start()
CharacterService.start()
TravelService.start()
ProgressionService.start()
SocialService.start()
VaultService.start()
PerkService.start()
RebirthService.start()
JournalService.start()
MechanicService.start()
DataService.start()
DevService.start()

print(`[Server] {Config.GameName} started`)
