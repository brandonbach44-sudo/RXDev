--!strict
-- Pure rolls for a gem's variants (docs/gdd/06-variants-and-mutations.md), shared by the server,
-- the client's mutation panel and tests. Every roll takes its Random.
--   Size:     w' = w x (1 + (Size Luck - 1) x s)
--   Quality:  the same with Quality Luck; Glitched has weight 0 unless unlocked (Void Rift x3,
--             Glitch Theory perk, Void Splinter relic x2, Glitch Chip charm x1.5)
--   Mutation: p = 1% x (1 + Mutation Chance) x event multiplier; if it hits, pick one of the
--             mutations possible here by rarity weight (Common 40 ... Legendary 1)
local Shared = script.Parent.Parent
local Sizes = require(Shared.Config.Sizes)
local Qualities = require(Shared.Config.Qualities)
local Mutations = require(Shared.Config.Mutations)
local WeightedRandom = require(Shared.Util.WeightedRandom)

local Variants = {}

local VOID_RIFT = 10
local GLITCHED = "Glitched"

---------------------------------------------------------------- size and quality

-- `giantChance` (Giant Slayer) makes Giant and Colossal that much more common.
function Variants.sizeChances(sizeLuck: number, giantChance: number?): { number }
	local weights, sens = {}, {}
	for i, size in Sizes.list do
		local boost = if size.id == "Giant" or size.id == "Colossal" then 1 + (giantChance or 0) else 1
		weights[i], sens[i] = size.weight * boost, size.sensitivity
	end
	return WeightedRandom.normalize(WeightedRandom.luckWeights(weights, sens, sizeLuck))
end

function Variants.rollSize(sizeLuck: number, rng: Random, giantChance: number?): string
	return Sizes.list[WeightedRandom.pickIndex(Variants.sizeChances(sizeLuck, giantChance), rng)].id
end

export type QualityContext = {
	cave: number,
	glitchTheory: boolean?, -- perk
	voidSplinter: boolean?, -- relic pickaxe equipped
	glitchChip: boolean?, -- charm equipped
	glitchedBonus: number?, -- Void Cat: +10% Glitched chance where it can roll
	lowQualityCut: number?, -- Steady Hands: Cracked and Flawed this much less common
	prismLuck: number?, -- Prism Mastery: extra Quality Luck for Prismatic and Glitched only
}

-- Glitched's weight multiplier here: 0 when it cannot roll at all.
function Variants.glitchedMultiplier(context: QualityContext): number
	local mult = 0
	if context.cave == VOID_RIFT then
		mult = Qualities.glitchedVoidRiftMultiplier
	elseif context.glitchTheory or context.voidSplinter or context.glitchChip then
		mult = 1
	end
	if mult > 0 and context.voidSplinter then
		mult *= 2 -- Glitched variants twice as likely (docs/gdd/10-equipment.md)
	end
	if mult > 0 and context.glitchChip then
		mult *= 1.5
	end
	if mult > 0 and context.glitchedBonus then
		mult *= 1 + context.glitchedBonus
	end
	return mult
end

function Variants.qualityChances(qualityLuck: number, context: QualityContext): { number }
	local weights, sens = {}, {}
	local glitched = Variants.glitchedMultiplier(context)
	local cut = math.clamp(1 - (context.lowQualityCut or 0), 0, 1)
	for i, quality in Qualities.list do
		weights[i] = if quality.id == GLITCHED then quality.weight * glitched else quality.weight
		if quality.id == "Cracked" or quality.id == "Flawed" then
			weights[i] *= cut
		end
		sens[i] = quality.sensitivity
	end
	local out = WeightedRandom.luckWeights(weights, sens, qualityLuck)
	-- Prism Mastery: Prismatic and Glitched weigh as if Quality Luck were higher.
	local prism = context.prismLuck or 0
	if prism > 0 then
		for i, quality in Qualities.list do
			if quality.id == "Prismatic" or quality.id == GLITCHED then
				out[i] = WeightedRandom.luckWeights({ weights[i] }, { sens[i] }, qualityLuck + prism)[1]
			end
		end
	end
	return WeightedRandom.normalize(out)
end

function Variants.rollQuality(qualityLuck: number, context: QualityContext, rng: Random): string
	return Qualities.list[WeightedRandom.pickIndex(Variants.qualityChances(qualityLuck, context), rng)].id
end

---------------------------------------------------------------- mutations

-- Everything a mutation's condition can depend on. Fields for cave mechanics that do not exist
-- yet (tides, mushrooms, lanterns, wake meter, heartbeat) stay nil, so those rules never pass.
export type MutationContext = {
	cave: number,
	layer: number,
	event: string?, -- world event id
	node: string?, -- "meteor", "bloom" or "blood" for an event node
	quality: string?,
	enchants: { [string]: boolean }?,
	charms: { [string]: boolean }?,
	perks: { [string]: number }?,
	relic: string?,
	ascensions: number?,
	highTide: boolean?,
	hauntedLanterns: boolean?,
	mushroomStacks: number?,
	wakeMeter: number?,
	perfectHeartbeats: number?,
	attuned: boolean?, -- Event Attunement: the event's mutation rolls on any node
}

local function has(set: { [string]: any }?, id: string): boolean
	return set ~= nil and set[id] ~= nil and set[id] ~= false and set[id] ~= 0
end

local RULES: { [string]: (MutationContext) -> boolean } = {
	always = function()
		return true
	end,
	cave5 = function(c)
		return c.cave == 5
	end,
	cave4or12 = function(c)
		return c.cave == 4 or c.cave == 12
	end,
	cave6HighTide = function(c)
		return c.cave == 6 and c.highTide == true
	end,
	bloomNodeDuringCrystalBloom = function(c)
		return (c.node == "bloom" or c.attuned == true) and c.event == "CrystalBloom"
	end,
	meteorNodeDuringMeteorShowerOrCave11 = function(c)
		return ((c.node == "meteor" or c.attuned == true) and c.event == "MeteorShower") or c.cave == 11
	end,
	cave8ThreeMushroomStacks = function(c)
		return c.cave == 8 and (c.mushroomStacks or 0) >= 3
	end,
	cave7HauntedLanterns = function(c)
		return c.cave == 7 and c.hauntedLanterns == true
	end,
	layer5 = function(c)
		return c.layer >= 5 or (has(c.perks, "Archaeologist") and c.layer >= 3)
	end,
	cave9WakeAbove75 = function(c)
		return c.cave == 9 and (c.wakeMeter or 0) > 0.75
	end,
	cave10 = function(c)
		return c.cave == 10
	end,
	perkDoubleStrike = function(c)
		return has(c.perks, "DoubleStrike")
	end,
	bloodNodeDuringBloodMoonWithDarkArts = function(c)
		return (c.node == "blood" or c.attuned == true) and c.event == "BloodMoon" and has(c.perks, "DarkArts")
	end,
	prismaticWithPrismPick = function(c)
		return c.quality == "Prismatic" and c.relic == "PrismPick"
	end,
	ascension1 = function(c)
		return (c.ascensions or 0) >= 1
	end,
	cave12TenPerfectHeartbeats = function(c)
		return c.cave == 12 and (c.perfectHeartbeats or 0) >= 10
	end,
}

-- True if the mutation's own rule passes, or something in `unlockedBy` (enchant:X, charm:X)
-- makes it possible anywhere. Perk unlocks (Archaeologist) live inside their rule.
function Variants.mutationPossible(mutation: Mutations.Mutation, context: MutationContext): boolean
	local rule = RULES[mutation.rule]
	if rule and rule(context) then
		return true
	end
	for _, unlock in mutation.unlockedBy do
		local kind, id = string.match(unlock, "^(%a+):(.+)$")
		if kind == "enchant" and id and has(context.enchants, id) then
			return true
		elseif kind == "charm" and id and has(context.charms, id) then
			return true
		end
	end
	return false
end

-- The mutations possible here and their pick weights (the HUD mutation panel shows this list).
function Variants.possibleMutations(context: MutationContext): ({ string }, { number })
	local ids, weights = {}, {}
	for _, mutation in Mutations.list do
		if Variants.mutationPossible(mutation, context) then
			local weight = Mutations.rarityWeights[mutation.rarity]
			if mutation.id == "Gilded" then
				if context.cave == 9 then
					weight *= Mutations.gildedDragonsHoardWeightMultiplier
				end
				if has(context.enchants, "Gilding") then
					weight *= Mutations.gildingEnchantWeightMultiplier
				end
			end
			table.insert(ids, mutation.id)
			table.insert(weights, weight)
		end
	end
	return ids, weights
end

-- Chance that a break mutates: 1% x (1 + M) x event multiplier, capped at 1.
function Variants.mutationChance(mutationBonus: number, eventMultiplier: number): number
	return math.min(1, Mutations.baseChance * (1 + mutationBonus) * eventMultiplier)
end

-- Rolls a mutation for one break: nil (usually), or one mutation id.
function Variants.rollMutation(
	context: MutationContext,
	mutationBonus: number,
	eventMultiplier: number,
	rng: Random
): string?
	if rng:NextNumber() >= Variants.mutationChance(mutationBonus, eventMultiplier) then
		return nil
	end
	local ids, weights = Variants.possibleMutations(context)
	if #ids == 0 then
		return nil
	end
	return ids[WeightedRandom.pickIndex(weights, rng)]
end

-- Double Mutation: after a first mutation, a second, different one rolls at `share` (10%) of the
-- normal chance. Returns the second mutation id or nil.
function Variants.rollSecondMutation(
	context: MutationContext,
	first: string,
	share: number,
	mutationBonus: number,
	eventMultiplier: number,
	rng: Random
): string?
	if share <= 0 or rng:NextNumber() >= Variants.mutationChance(mutationBonus, eventMultiplier) * share then
		return nil
	end
	local ids, weights = Variants.possibleMutations(context)
	local otherIds, otherWeights = {}, {}
	for i, id in ids do
		if id ~= first then
			table.insert(otherIds, id)
			table.insert(otherWeights, weights[i])
		end
	end
	if #otherIds == 0 then
		return nil
	end
	return otherIds[WeightedRandom.pickIndex(otherWeights, rng)]
end

return Variants
