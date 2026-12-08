--!strict
-- Pickaxe enchantments. Source: docs/gdd/10-equipment.md and
-- docs/gdd/02-numbers-and-balance.md (Gem Dust costs). Enchanting is built in milestone 12;
-- StatService already reads the stat enchants.

export type Enchant = {
	id: string,
	maxLevel: number,
	weight: number, -- percent chance on a roll
	stat: string?, -- the stat it adds to, if any
	perLevel: number?,
	key: boolean?, -- unlocks a mutation everywhere
}

local list: { Enchant } = {
	{ id = "Haste", maxLevel = 5, weight = 13, stat = "swingSpeed", perLevel = 0.04 },
	{ id = "Might", maxLevel = 5, weight = 14, stat = "power", perLevel = 0.04 },
	{ id = "Fortune", maxLevel = 5, weight = 10, stat = "gemLuck", perLevel = 0.04 },
	{ id = "Lustre", maxLevel = 5, weight = 10, stat = "qualityLuck", perLevel = 0.05 },
	{ id = "Heft", maxLevel = 5, weight = 10, stat = "sizeLuck", perLevel = 0.05 },
	{ id = "Catalyst", maxLevel = 5, weight = 8, stat = "mutationChance", perLevel = 0.05 },
	{ id = "VeinSeeker", maxLevel = 3, weight = 8, stat = "shinyNodeChance", perLevel = 0.15 },
	{ id = "Midas", maxLevel = 3, weight = 8, stat = "sellBonus", perLevel = 0.05 },
	{ id = "Seismic", maxLevel = 3, weight = 6, stat = "splashHitChance", perLevel = 0.04 },
	{ id = "ProspectEcho", maxLevel = 3, weight = 4, stat = "secretChance", perLevel = 0.10 },
	{ id = "Frostbite", maxLevel = 1, weight = 2, key = true },
	{ id = "Ember", maxLevel = 1, weight = 2, key = true },
	{ id = "Tidecaller", maxLevel = 1, weight = 2, key = true },
	{ id = "Voidcall", maxLevel = 1, weight = 1.5, key = true },
	{ id = "Gilding", maxLevel = 1, weight = 1.5, stat = "gildedWeight", perLevel = 1 },
}

local byId: { [string]: Enchant } = {}
for _, enchant in list do
	byId[enchant.id] = enchant
end

return {
	list = list,
	byId = byId,
	-- Gem Dust per roll or reroll, by slot. Level II/III/IV/V cost 1/2/4/8 x the slot's roll cost.
	slotRollCost = { 600, 4_000, 6_000, 10_000 },
	levelCostMultipliers = { [2] = 1, [3] = 2, [4] = 4, [5] = 8 },
	lockRerollMultiplier = 2,
}
