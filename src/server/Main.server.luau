--!strict
-- Server entry point. Runs once when the server starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)

print(`[Server] {Config.GameName} started (ProfileStore loaded: {ProfileStore ~= nil})`)
