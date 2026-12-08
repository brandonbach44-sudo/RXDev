--!strict
-- Studio-only test hooks, used by Claude Code through the Studio MCP to check milestones.
-- Never runs in a live server: start() returns at once unless RunService:IsStudio().
--
-- ServerStorage.DevCommands (BindableFunction): Invoke(command, userId, ...)
--   "grantCash", userId, amount -> new cash
--   "getCash", userId           -> cash, or nil if the profile is not loaded
--   "stats", userId             -> the player's derived stats
--   "grantGem", userId, gemId, count -> adds Normal Standard copies to the backpack
--   "progress", userId          -> caves, pickaxes, gear, unlocks, level, xp, perk points, dust
--   "addXP", userId, amount     -> new level
--   "rolls", userId, cave, layer, n -> runs n real break rolls (no rock) and returns
--                                  { shattered, kept, dust, sample } (changes pity and Dust)
--   "goto", userId, cave, layer? -> teleports to that cave's camp, or in front of a gate
--   "gemRush", userId           -> starts a Gem Rush in this server now
--   "event", userId             -> { event, endsIn, rush, spotlight = { [cave] = gemId } }
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local InventoryService = require(script.Parent.InventoryService)
local LevelService = require(script.Parent.LevelService)
local RollService = require(script.Parent.RollService)
local TravelService = require(script.Parent.TravelService)
local ProgressionService = require(script.Parent.ProgressionService)
local EventService = require(script.Parent.EventService)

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
	grantGem = function(player, gemId: string, count: number)
		InventoryService.add(player, GemKey.encode(gemId, Config.Sizes.default, Config.Qualities.default), count)
		return count
	end,
	progress = function(player)
		local data = DataService.get(player)
		if not data then
			return nil
		end
		local out = ProgressionService.snapshot(data)
		out.dust = data.currency.dust
		out.cash = data.currency.cash
		out.book = data.book
		return out
	end,
	addXP = function(player, amount: number)
		LevelService.addXP(player, amount)
		local data = DataService.get(player)
		return data and data.level
	end,
	rolls = function(player, cave: number, layer: number, n: number)
		local out = { shattered = 0, kept = 0, dust = 0, sample = {} :: { any } }
		for _ = 1, n do
			local find = RollService.rollBreak(player, { cave = cave, layer = layer, sparkle = false })
			if find then
				if find.shattered then
					out.shattered += 1
					out.dust += find.dust
					if #out.sample < 5 then
						table.insert(out.sample, find)
					end
				else
					out.kept += 1
				end
			end
		end
		return out
	end,
	gemRush = function()
		EventService.startGemRush()
		return true
	end,
	event = function()
		local now = EventService.now()
		local spotlight = {}
		for cave = 1, 3 do
			spotlight[cave] = EventService.spotlight(cave)
		end
		return {
			event = now.event.id,
			endsIn = now.endsAt - os.time(),
			rush = EventService.gemRushActive(),
			spotlight = spotlight,
		}
	end,
	["goto"] = function(player, cave: number, layer: number?)
		local gate = TravelService.gate(cave, layer or 1)
		if layer == nil then
			TravelService.toCamp(player, cave)
		elseif gate and player.Character then
			player.Character:PivotTo(gate.CFrame * CFrame.new(0, 0, gate.Size.Z / 2 + 4))
		end
		return true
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
