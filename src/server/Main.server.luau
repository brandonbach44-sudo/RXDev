--!strict
-- Server entry point. Starts every service in order, once, when the server starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Services = script.Parent.Services
local DataService = require(Services.DataService)
local StatService = require(Services.StatService)
local DevService = require(Services.DevService)

Net.start() -- remotes must exist before clients look for them
StatService.start() -- listens for profiles, so it starts before DataService loads any
DataService.start()
DevService.start()

print(`[Server] {Config.GameName} started`)
