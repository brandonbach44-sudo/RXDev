--!strict
-- Pure roll logic for one break: tier (rarity ladder), pity, and which gem.
-- Every function takes its Random, so tests can seed it and the server owns the real one.
-- Formulas: docs/gdd/02-numbers-and-balance.md; pipeline: docs/gdd/01-build-plan.md.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Tiers = require(Shared.Config.Tiers)
local Caves = require(Shared.Config.Caves)
local Gems = require(Shared.Config.Gems)
local Pickaxes = require(Shared.Config.Pickaxes)
local Sizes = require(Shared.Config.Sizes)
local Qualities = require(Shared.Config.Qualities)
local Luck = require(Shared.Odds.Luck)
local Events = require(Shared.Config.Events)
local Secrets = require(Shared.Config.Secrets)
local WeightedRandom = require(Shared.Util.WeightedRandom)

local Roll = {}

-- Tier for one break at Gem Luck `luck`: rarest first, the first success wins; a miss is
-- Fool's (1 in 12, Cave 2 on) or Common. Matches Luck.tierProbabilities exactly.
-- `belowTop` skips the cave's rarest tiers (drones roll capped one tier below the top).
function Roll.tier(caveId: number, luck: number, rng: Random, belowTop: number?): Types.TierId
	local cave = Caves.list[caveId]
	local skip = belowTop or 0
	for _, tierId in Tiers.ladder do
		local oneIn = cave.oneIn[tierId]
		if oneIn and skip > 0 then
			skip -= 1
		elseif oneIn then
			local tier = Tiers.byId[tierId]
			local p = math.min(tier.maxChance :: number, (1 / oneIn) * luck ^ (tier.luckExponent :: number))
			if rng:NextNumber() < p then
				return tierId :: Types.TierId
			end
		end
	end
	if cave.foolsGems and rng:NextNumber() < 1 / Tiers.foolOneIn then
		return "Fool"
	end
	return "Common"
end

-- Pity tiers this cave can drop, rarest first (Rare to Mythic; never above Mythic).
local function pityTiers(caveId: number): { Types.Tier }
	local out = {}
	local cave = Caves.list[caveId]
	for _, tierId in Tiers.ladder do
		local tier = Tiers.byId[tierId]
		if tier.pityLimit and cave.oneIn[tierId] then
			table.insert(out, tier)
		end
	end
	return out
end

-- Applies pity to a rolled tier. `counters` maps tier id -> breaks since the player last
-- found that tier or better (only for tiers the cave can drop). When this break would be
-- the limit-th in a row without one, the roll is raised to that tier and `forced` is true.
-- Returns the final tier, whether it was forced, and the new counters (a copy).
-- `reduction` (Pity Pact) shortens every limit by that share.
function Roll.pityLimit(tier: Types.Tier, reduction: number?): number
	return math.max(1, math.ceil((tier.pityLimit :: number) * (1 - (reduction or 0))))
end

function Roll.applyPity(
	counters: { [string]: number },
	caveId: number,
	tierId: Types.TierId,
	reduction: number?
): (Types.TierId, boolean, { [string]: number })
	local result: Types.TierId, forced = tierId, false
	local tiers = pityTiers(caveId)
	for _, tier in tiers do
		local count = (counters[tier.id] or 0) + 1
		if not forced and Tiers.byId[result].rank < tier.rank and count >= Roll.pityLimit(tier, reduction) then
			result, forced = tier.id, true
		end
	end
	local out = table.clone(counters)
	local rank = Tiers.byId[result].rank
	for _, tier in tiers do
		out[tier.id] = if rank >= tier.rank then 0 else (counters[tier.id] or 0) + 1
	end
	return result, forced, out
end

-- Which gem of a tier: the cave's own gems (weight 1, Prized 0.2) plus gems from the cave
-- above at a quarter of that weight, so older gems keep turning up. The world event's Spotlight
-- gem, if given, is twice as likely within its tier.
function Roll.gemCandidates(caveId: number, tierId: string, spotlight: string?): ({ string }, { number })
	local ids, weights = {}, {}
	local function add(fromCave: number, share: number)
		local byTier = Gems.byCaveTier[fromCave]
		local bucket: { Types.Gem }? = byTier and byTier[tierId]
		if bucket then
			for _, gem in bucket do
				table.insert(ids, gem.id)
				local weight = share * (if gem.prized then Gems.prizedWeight else 1)
				if gem.id == spotlight then
					weight *= Events.spotlightWeightMultiplier
				end
				table.insert(weights, weight)
			end
		end
	end
	add(caveId, 1)
	if caveId > 1 then
		add(caveId - 1, Caves.deeperDropWeight)
	end
	return ids, weights
end

function Roll.gem(caveId: number, tierId: string, rng: Random, spotlight: string?): string
	if tierId == "Fool" then
		-- The Perfect Forgery has its own odds (RollService); the rest are equally likely.
		local fools = {}
		for _, fool in Gems.fools do
			if not fool.oneIn then
				table.insert(fools, fool.id)
			end
		end
		return fools[rng:NextInteger(1, #fools)]
	end
	local ids, weights = Roll.gemCandidates(caveId, tierId, spotlight)
	assert(#ids > 0, `no {tierId} gem can drop in cave {caveId}`)
	return ids[WeightedRandom.pickIndex(weights, rng)]
end

-- Chance that one break in `caveId` at Gem Luck `luck` gives this gem (any size or quality):
-- the tier's chance x the gem's share of its tier. Fool's gems: 1 in 12 of the ladder misses,
-- shared by the 12 ordinary fakes; the Perfect Forgery has its own odds.
function Roll.gemChance(caveId: number, luck: number, gemId: string): number
	local secretId = string.match(gemId, "^(%w+):%d+$")
	local secret = secretId and Secrets.byId[secretId]
	if secret then
		return 1 / secret.oneIn -- once its condition is met; luck never changes it
	end
	local probs = Luck.tierProbabilities(caveId, luck)
	local fool = Gems.foolsById[gemId]
	if fool then
		if fool.oneIn then
			return if Caves.list[caveId].foolsGems then 1 / (fool.oneIn :: number) else 0
		end
		return (probs.Fool or 0) / (#Gems.fools - 1)
	end
	local gem = Gems.byId[gemId]
	if not gem then
		return 0
	end
	local ids, weights = Roll.gemCandidates(caveId, gem.tier)
	local total, mine = 0, 0
	for i, id in ids do
		total += weights[i]
		if id == gemId then
			mine += weights[i]
		end
	end
	return if total > 0 then (probs[gem.tier] or 0) * mine / total else 0
end

-- Chance of this exact find (gem, size and quality): the gem's chance x the size and quality
-- chances. Sizes and qualities use their base weights until milestone 5 adds their luck.
-- Used for "1 in X" on pedestal labels and to rank finds by rarity.
function Roll.findChance(caveId: number, luck: number, gemId: string, sizeId: string, qualityId: string): number
	local function share(list: { any }, id: string): number
		local total, mine = 0, 0
		for _, entry in list do
			total += entry.weight
			if entry.id == id then
				mine = entry.weight
			end
		end
		return if total > 0 then mine / total else 0
	end
	return Roll.gemChance(caveId, luck, gemId) * share(Sizes.list, sizeId) * share(Qualities.list, qualityId)
end

-- A gem's hardness (docs/gdd/05-gems.md): its home cave's recommended pickaxe, +1 for
-- Legendary and Mythic, +2 for Exotic and up. Fool's gems have no home, so they use the cave
-- they broke in (they are as hard as that cave's Commons).
function Roll.hardness(gemId: string, breakCave: number): number
	local gem = Gems.byId[gemId]
	if gem then
		return Pickaxes.gemHardness(gem.cave, gem.tier)
	end
	-- Secret gems use their value class, in the cave where they were found.
	local secretId, secretCave = string.match(gemId, "^(%w+):(%d+)$")
	local secret = secretId and Secrets.byId[secretId]
	if secret then
		return Pickaxes.gemHardness(tonumber(secretCave) or breakCave, secret.valueClass)
	end
	return Pickaxes.gemHardness(breakCave, "Fool")
end

return Roll
