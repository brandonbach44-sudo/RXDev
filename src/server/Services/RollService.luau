--!strict
-- The break pipeline: every roll for one broken rock happens here, on the server.
-- Milestone 2: tier (with luck and pity) and gem. Size, quality and mutation return their
-- defaults until milestone 5; hardness and shattering arrive in milestone 3.
--
-- API: RollService.rollBreak(player, context) -> Find
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local Celebration = require(ReplicatedStorage.Shared.Odds.Celebration)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)

export type Context = { cave: number, layer: number, sparkle: boolean }

-- What the owner's client needs to show the find.
export type Find = {
	key: string,
	gemId: string,
	tier: string,
	value: number,
	forced: boolean, -- raised by pity
	level: number, -- Celebration level 0 to 6
}

local RollService = {}

local rng = Random.new()

local PERFECT_FORGERY = "PerfectForgery"

function RollService.rollBreak(player: Player, context: Context): Find?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	local luck = StatService.gemLuck(player, {
		layer = context.layer,
		spot = if context.sparkle then "sparkle" else nil,
	})

	local tierId, forced, pity = Roll.applyPity(profile.pity, context.cave, Roll.tier(context.cave, luck, rng))
	local gemId = Roll.gem(context.cave, tierId, rng)
	local forgery = Config.Gems.foolsById[PERFECT_FORGERY]
	if
		not forced
		and Config.Caves.list[context.cave].foolsGems
		and rng:NextNumber() < 1 / (forgery.oneIn :: number)
	then
		tierId, gemId = "Fool", PERFECT_FORGERY
	end

	local key = GemKey.encode(gemId, Config.Sizes.default, Config.Qualities.default)
	local info = GemInfo.describe(key) :: GemInfo.Info

	DataService.update(player, function(data)
		data.pity = pity
		data.stats.breaks += 1
	end)

	return {
		key = key,
		gemId = gemId,
		tier = tierId,
		value = info.value,
		forced = forced,
		level = Celebration.level(context.cave, luck, info.value, {
			size = info.size,
			quality = info.quality,
			mutations = info.mutations,
			prized = info.prized,
			tier = tierId,
			perfectForgery = gemId == PERFECT_FORGERY,
		}),
	}
end

return RollService
