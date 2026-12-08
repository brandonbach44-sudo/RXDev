--!strict
-- The break pipeline: every roll for one broken rock happens here, on the server.
-- Tier (with luck and pity), gem, and the hardness check: a gem harder than the pickaxe
-- shatters into Gem Dust and is marked "Seen" in the book, unless pity raised it.
-- Size, quality and mutation return their defaults until milestone 5.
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
	shattered: boolean, -- too hard for the pickaxe: Dust instead of the gem
	dust: number, -- Gem Dust paid for a shattered gem (0 otherwise)
	hardness: number, -- the gem's hardness
	pickaxeHardness: number, -- the player's at the moment of the break
	oneIn: number, -- odds of this exact find at the player's luck, as "1 in X"
}

local RollService = {}

local rng = Random.new()

local PERFECT_FORGERY = "PerfectForgery"

-- Gem Dust for a shattered (or ground) gem: the tier's Dust x size x quality, at least 1.
function RollService.dustFor(key: string): number
	local info = GemInfo.describe(key)
	if not info then
		return 0
	end
	local size = Config.Sizes.byId[info.size]
	local quality = Config.Qualities.byId[info.quality]
	return math.max(1, math.floor(info.tier.dustPerGem * size.multiplier * quality.multiplier))
end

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

	local hardness = Roll.hardness(gemId, context.cave)
	local pickaxeHardness = StatService.get(player, "hardness") or 1
	local shattered = not forced and hardness > pickaxeHardness
	local dust = if shattered then RollService.dustFor(key) else 0

	DataService.update(player, function(data)
		data.pity = pity
		data.stats.breaks += 1
		data.currency.dust += dust
	end)

	return {
		key = key,
		gemId = gemId,
		tier = tierId,
		value = info.value,
		forced = forced,
		shattered = shattered,
		dust = dust,
		hardness = hardness,
		pickaxeHardness = pickaxeHardness,
		oneIn = (function()
			local chance = Roll.findChance(context.cave, luck, gemId, info.size, info.quality)
			return if chance > 0 then math.floor(1 / chance + 0.5) else 0
		end)(),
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
