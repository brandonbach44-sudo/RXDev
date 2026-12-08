--!strict
-- XP, levels and perk points. Every break gives XP (shattered gems too):
--   tier XP x (1 + 0.25 x cave) x size x quality   (docs/gdd/15-skill-tree.md)
-- Each level gives a perk point, up to the level cap; spending them arrives in milestone 7.
--
-- API: LevelService.xpFor(key, cave), LevelService.addXP(player, amount),
--      LevelService.onBreak(player, key, cave, multiplier?) (Mossy nodes double XP)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local StatService = require(script.Parent.StatService)

local LevelService = {}

-- Pure: XP for breaking this gem in this cave (at least 1).
function LevelService.xpFor(key: string, cave: number): number
	local info = GemInfo.describe(key)
	if not info then
		return 0
	end
	local size = Config.Sizes.byId[info.size]
	local quality = Config.Qualities.byId[info.quality]
	-- A secret gives XP like its value class tier x 3.
	local secretMultiplier = if info.secret then Config.Secrets.valueClassMultiplier else 1
	local xp = info.tier.xp
		* secretMultiplier
		* (1 + Config.Levels.caveBonus * cave)
		* size.multiplier
		* quality.multiplier
	return math.max(1, math.floor(xp))
end

-- Pure: applies `amount` XP to (level, xp). Returns the new level, the XP into it and how many
-- levels were gained. At the cap, XP stops counting.
function LevelService.apply(level: number, xp: number, amount: number): (number, number, number)
	local Levels = Config.Levels
	local gained = 0
	xp += amount
	while level < Levels.cap and xp >= Levels.xpToNext(level) do
		xp -= Levels.xpToNext(level)
		level += 1
		gained += 1
	end
	if level >= Levels.cap then
		xp = 0
	end
	return level, xp, gained
end

function LevelService.addXP(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	local newLevel, newXp, gained, points
	local ok = DataService.update(player, function(data)
		newLevel, newXp, gained = LevelService.apply(data.level, data.xp, amount)
		data.level, data.xp = newLevel, newXp
		data.stats.xpEarned += amount
		data.perkPoints += gained * Config.Levels.pointsPerLevel
		points = data.perkPoints
	end)
	if not ok then
		return
	end
	Net.fire("XPChanged", player, newLevel, newXp, points, amount)
	if gained > 0 then
		Net.fire("LevelUp", player, newLevel, gained * Config.Levels.pointsPerLevel)
	end
end

-- XP for a break, doubled during Miner's Frenzy, plus companion XP bonuses (Firefly).
function LevelService.onBreak(player: Player, key: string, cave: number, multiplier: number?)
	local bonus = 1 + (StatService.get(player, "xpBonus") or 0)
	LevelService.addXP(
		player,
		math.floor(LevelService.xpFor(key, cave) * EventService.multipliers().xp * bonus * (multiplier or 1))
	)
end

return LevelService
