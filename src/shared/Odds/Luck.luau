--!strict
-- Pure luck and odds math, shared by the server, the client (odds displays) and tests.
-- Formulas: docs/gdd/02-numbers-and-balance.md (How luck is calculated, The rarity ladder).
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Tiers = require(Shared.Config.Tiers)
local Rebirth = require(Shared.Config.Rebirth)
local Economy = require(Shared.Config.Economy)
local Caves = require(Shared.Config.Caves)

local Luck = {}

-- R = (1 + 0.25 * n^0.85) * (1 + 0.75 * A), n = rebirths since the last Ascension.
function Luck.rebirthMultiplier(rebirths: number, ascensions: number): number
	local r = Rebirth.luck
	return (1 + r.perRebirth * math.max(rebirths, 0) ^ r.exponent) * (1 + r.perAscension * math.max(ascensions, 0))
end

-- H: +2% per day played in a row, up to +20%.
function Luck.hotStreakMultiplier(streakDays: number): number
	local h = Economy.hotStreak
	return 1 + math.min(h.max, h.perDay * math.max(streakDays, 0))
end

export type LuckParts = {
	gear: number, -- G
	perks: number, -- S (capped)
	boosts: number, -- B
	rebirths: number,
	ascensions: number,
	streakDays: number,
}

-- Gem Luck before event and spot multipliers: min((1 + G + S + B) * R, cap) * H.
function Luck.gemLuck(parts: LuckParts): number
	local s = math.min(parts.perks, Economy.perkLuckCap)
	local r = Luck.rebirthMultiplier(parts.rebirths, parts.ascensions)
	local capped = math.min((1 + parts.gear + s + parts.boosts) * r, Economy.luckCap)
	return capped * Luck.hotStreakMultiplier(parts.streakDays)
end

-- C x E: the spot (depth layer, vein, pocket, sparkle, glimmer) and the event.
function Luck.contextMultiplier(context: Types.LuckContext?): number
	if not context then
		return 1
	end
	local layer = math.clamp(context.layer or 1, 1, #Caves.layers)
	-- Depth Sense and Deep Delver add to every layer below the first.
	local c = 1 + Caves.layers[layer].luckBonus + (context.depthBonus or 0) * (layer - 1)
	if context.spot then
		c *= Economy.spotMultipliers[context.spot]
	end
	if context.spots then
		for _, spot in context.spots do
			c *= (Economy.spotMultipliers :: any)[spot] or 1
		end
	end
	return c * (context.eventMultiplier or 1)
end

-- Exact probability of each tier for one break in a cave at Gem Luck L.
-- Tiers are checked rarest first and the first success wins; the rest is Fool's
-- (1 in 12 from Cave 2) or Common. The values always add up to 1.
function Luck.tierProbabilities(caveId: number, luck: number): { [string]: number }
	local cave = Caves.list[caveId]
	local probs: { [string]: number } = {}
	local remaining = 1
	for _, tierId in Tiers.ladder do
		local oneIn = cave.oneIn[tierId]
		if oneIn then
			local tier = Tiers.byId[tierId]
			local p = math.min(tier.maxChance :: number, (1 / oneIn) * luck ^ (tier.luckExponent :: number))
			probs[tierId] = remaining * p
			remaining *= 1 - p
		end
	end
	local fool = if cave.foolsGems then 1 / Tiers.foolOneIn else 0
	probs.Fool = remaining * fool
	probs.Common = remaining * (1 - fool)
	return probs
end

return Luck
