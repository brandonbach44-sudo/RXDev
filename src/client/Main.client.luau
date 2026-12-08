--!strict
-- Client entry point. Runs once on each player's device when they join.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

print(`[Client] {Players.LocalPlayer.Name} joined {Config.GameName}`)
