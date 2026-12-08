--!strict
-- Studio-only test hooks, used by Claude Code through the Studio MCP to check milestones.
-- Never runs in a live server: start() returns at once unless RunService:IsStudio().
--
-- ServerStorage.DevCommands (BindableFunction): Invoke(command, userId, ...)
--   "grantCash", userId, amount -> new cash
--   "getCash", userId           -> cash, or nil if the profile is not loaded
--   "stats", userId             -> the player's derived stats
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)

local DevService = {}

local commands: { [string]: (Player, ...any) -> any } = {
	grantCash = function(player, amount: number)
		local cash
		DataService.update(player, function(data)
			data.currency.cash += amount
			cash = data.currency.cash
		end)
		return cash
	end,
	getCash = function(player)
		local data = DataService.get(player)
		return if data then data.currency.cash else nil
	end,
	stats = function(player)
		return StatService.recompute(player)
	end,
}

function DevService.start()
	if not RunService:IsStudio() then
		return
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevCommands"
	bindable.OnInvoke = function(command: string, userId: number, ...: any)
		local player = Players:GetPlayerByUserId(userId)
		local handler = commands[command]
		assert(handler, `unknown dev command "{command}"`)
		assert(player, `no player with id {userId} in this server`)
		return handler(player, ...)
	end
	bindable.Parent = ServerStorage
end

return DevService
