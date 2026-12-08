--!strict
-- Client entry point. Runs once on each player's device when they join.
-- Controllers and screens are started from here from milestone 2 on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)

Net.listen("CurrencyChanged", function(currency)
	print(`[Client] cash: {Format.short(currency.cash)}`)
end)

-- The profile loads a moment after joining; ask until the server has it.
local profile
for _ = 1, 20 do
	profile = Net.invoke("GetProfile")
	if profile then
		break
	end
	task.wait(1)
end

if profile then
	print(
		`[Client] {Players.LocalPlayer.Name} joined {Config.GameName} with {Format.short(profile.currency.cash)} cash`
	)
else
	warn("[Client] profile did not load")
end
