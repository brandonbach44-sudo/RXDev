--!strict
-- The 16 mutations. Source: docs/gdd/06-variants-and-mutations.md and
-- docs/gdd/01-build-plan.md (Formulas: p = baseChance * (1 + M) * eventMult).
-- `rule` names an eligibility check that RollService implements in milestone 5;
-- `unlockedBy` lists what makes it possible outside its home rule.

export type Rarity = "Common" | "Uncommon" | "Rare" | "VeryRare" | "Legendary"

export type Mutation = {
	id: string,
	multiplier: number,
	rarity: Rarity,
	rule: string,
	unlockedBy: { string },
	socketBonus: { stat: string, value: number },
}

local rarityWeights: { [Rarity]: number } = {
	Common = 40,
	Uncommon = 20,
	Rare = 8,
	VeryRare = 2,
	Legendary = 1,
}

local list: { Mutation } = {
	{
		id = "Gilded",
		multiplier = 3,
		rarity = "Common",
		rule = "always",
		unlockedBy = {},
		socketBonus = { stat = "sellBonus", value = 0.05 },
	},
	{
		id = "Frozen",
		multiplier = 2,
		rarity = "Common",
		rule = "cave5",
		unlockedBy = { "enchant:Frostbite" },
		socketBonus = { stat = "swingSpeedColdCaves", value = 0.10 },
	},
	{
		id = "Molten",
		multiplier = 2.5,
		rarity = "Common",
		rule = "cave4or12",
		unlockedBy = { "enchant:Ember" },
		socketBonus = { stat = "powerHotCaves", value = 0.10 },
	},
	{
		id = "Tidal",
		multiplier = 2,
		rarity = "Common",
		rule = "cave6HighTide",
		unlockedBy = { "enchant:Tidecaller" },
		socketBonus = { stat = "swimSpeed", value = 0.15 },
	},
	{
		id = "Bloomed",
		multiplier = 3,
		rarity = "Uncommon",
		rule = "bloomNodeDuringCrystalBloom",
		unlockedBy = {},
		socketBonus = { stat = "qualityLuck", value = 0.05 },
	},
	{
		id = "Starlit",
		multiplier = 4,
		rarity = "Uncommon",
		rule = "meteorNodeDuringMeteorShowerOrCave11",
		unlockedBy = {},
		socketBonus = { stat = "glimmerChance", value = 0.10 },
	},
	{
		id = "Sporebloom",
		multiplier = 2.5,
		rarity = "Uncommon",
		rule = "cave8ThreeMushroomStacks",
		unlockedBy = {},
		socketBonus = { stat = "mushroomDuration", value = 0.20 },
	},
	{
		id = "Haunted",
		multiplier = 3,
		rarity = "Uncommon",
		rule = "cave7HauntedLanterns",
		unlockedBy = { "charm:Ghostlight" },
		socketBonus = { stat = "pingRangeStuds", value = 20 },
	},
	{
		id = "Fossil",
		multiplier = 4,
		rarity = "Rare",
		rule = "layer5",
		unlockedBy = { "perk:Archaeologist" }, -- layer 3 and deeper
		socketBonus = { stat = "xpBonus", value = 0.10 },
	},
	{
		id = "Draconic",
		multiplier = 5,
		rarity = "Rare",
		rule = "cave9WakeAbove75",
		unlockedBy = {},
		socketBonus = { stat = "breakCashBonus", value = 0.10 },
	},
	{
		id = "Voidtouched",
		multiplier = 5,
		rarity = "Rare",
		rule = "cave10",
		unlockedBy = { "enchant:Voidcall" },
		socketBonus = { stat = "glitchedChance", value = 0.10 },
	},
	{
		id = "Twin",
		multiplier = 2.2,
		rarity = "Rare",
		rule = "perkDoubleStrike",
		unlockedBy = {},
		socketBonus = { stat = "doubleRollChance", value = 0.01 },
	},
	{
		id = "Cursed",
		multiplier = 0.5,
		rarity = "Rare",
		rule = "bloodNodeDuringBloodMoonWithDarkArts",
		unlockedBy = {},
		socketBonus = { stat = "socketBonusMultiplier", value = 3 },
	},
	{
		id = "Rainbow",
		multiplier = 10,
		rarity = "VeryRare",
		rule = "prismaticWithPrismPick",
		unlockedBy = {},
		socketBonus = { stat = "allSocketBonuses", value = 0.05 },
	},
	{
		id = "Ascended",
		multiplier = 20,
		rarity = "VeryRare",
		rule = "ascension1",
		unlockedBy = {},
		socketBonus = { stat = "gemLuck", value = 0.02 },
	},
	{
		id = "Heartbound",
		multiplier = 50,
		rarity = "Legendary",
		rule = "cave12TenPerfectHeartbeats",
		unlockedBy = {},
		socketBonus = { stat = "gemLuck", value = 0.05 },
	},
}

local byId: { [string]: Mutation } = {}
for _, mutation in list do
	byId[mutation.id] = mutation
end

return {
	list = list,
	byId = byId,
	rarityWeights = rarityWeights,
	baseChance = 0.01,
	secondMutationShare = 0.10, -- Double Mutation: a second roll at 10% of the normal chance
	gildedDragonsHoardWeightMultiplier = 3,
	gildingEnchantWeightMultiplier = 2,
}
