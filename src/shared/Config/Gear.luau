--!strict
-- Helmets, backpacks, gloves and boots. Source: docs/gdd/10-equipment.md.
-- The first item of each slot is free and equipped on a new profile.

export type Helmet = { id: string, name: string, price: number, light: number, luck: number }
export type Backpack = { id: string, name: string, price: number, capacity: number }
export type Gloves = {
	id: string,
	name: string,
	price: number,
	swingSpeed: number,
	crit: number,
	resist: string?,
}
export type Boots = {
	id: string,
	name: string,
	price: number,
	walkSpeed: number,
	resist: string?,
	extra: string?,
}

local helmets: { Helmet } = {
	{ id = "CandleCap", name = "Candle Cap", price = 0, light = 20, luck = 0 },
	{ id = "MinersLamp", name = "Miner's Lamp", price = 2_000, light = 35, luck = 0.02 },
	{ id = "CarbideLamp", name = "Carbide Lamp", price = 200_000, light = 50, luck = 0.05 },
	{ id = "CrystalLanternHelm", name = "Crystal Lantern Helm", price = 20_000_000, light = 70, luck = 0.10 },
	{ id = "SunfireHelm", name = "Sunfire Helm", price = 2_000_000_000, light = 90, luck = 0.20 },
	{ id = "StarlightCrown", name = "Starlight Crown", price = 500_000_000_000, light = 120, luck = 0.35 },
}

local backpacks: { Backpack } = {
	{ id = "Pouch", name = "Pouch", price = 0, capacity = 20 },
	{ id = "Satchel", name = "Satchel", price = 300, capacity = 50 },
	{ id = "Rucksack", name = "Rucksack", price = 5_000, capacity = 120 },
	{ id = "MiningPack", name = "Mining Pack", price = 50_000, capacity = 300 },
	{ id = "OreHauler", name = "Ore Hauler", price = 500_000, capacity = 750 },
	{ id = "CrystalPack", name = "Crystal Pack", price = 10_000_000, capacity = 2_000 },
	{ id = "BottomlessBag", name = "Bottomless Bag", price = 500_000_000, capacity = 5_000 },
	{ id = "DragonhidePack", name = "Dragonhide Pack", price = 20_000_000_000, capacity = 12_000 },
	{ id = "VoidPocket", name = "Void Pocket", price = 1_000_000_000_000, capacity = 25_000 },
	{ id = "StarSatchel", name = "Star Satchel", price = 50_000_000_000_000, capacity = 50_000 },
}

local gloves: { Gloves } = {
	{ id = "ClothWraps", name = "Cloth Wraps", price = 0, swingSpeed = 0, crit = 0 },
	{ id = "LeatherGloves", name = "Leather Gloves", price = 1_000, swingSpeed = 0.10, crit = 0 },
	{ id = "IronGrip", name = "Iron Grip", price = 100_000, swingSpeed = 0.20, crit = 0 },
	{
		id = "HeatproofGauntlets",
		name = "Heatproof Gauntlets",
		price = 5_000_000,
		swingSpeed = 0.30,
		crit = 0,
		resist = "heat",
	},
	{ id = "DragonhideGloves", name = "Dragonhide Gloves", price = 5_000_000_000, swingSpeed = 0.45, crit = 0.03 },
	{ id = "Voidgrip", name = "Voidgrip", price = 2_000_000_000_000, swingSpeed = 0.60, crit = 0.06 },
}

local boots: { Boots } = {
	{ id = "Sandals", name = "Sandals", price = 0, walkSpeed = 0 },
	{ id = "WorkBoots", name = "Work Boots", price = 2_000, walkSpeed = 0.10 },
	{ id = "ClimbingBoots", name = "Climbing Boots", price = 200_000, walkSpeed = 0.20, extra = "higherJump" },
	{ id = "FurLinedBoots", name = "Fur-lined Boots", price = 2_000_000, walkSpeed = 0.25, resist = "cold" },
	{ id = "TideWalkers", name = "Tide Walkers", price = 20_000_000, walkSpeed = 0.30, extra = "fastSwim" },
	{ id = "RocketBoots", name = "Rocket Boots", price = 20_000_000_000, walkSpeed = 0.50, extra = "doubleJump" },
	{
		id = "GravityBoots",
		name = "Gravity Boots",
		price = 1_000_000_000_000,
		walkSpeed = 0.60,
		extra = "gravityControl",
	},
}

local function index<T>(items: { T }): { [string]: T }
	local out = {}
	for _, item in items do
		out[(item :: any).id] = item
	end
	return out
end

return {
	helmets = helmets,
	backpacks = backpacks,
	gloves = gloves,
	boots = boots,
	helmetsById = index(helmets),
	backpacksById = index(backpacks),
	glovesById = index(gloves),
	bootsById = index(boots),
	starting = { helmet = "CandleCap", backpack = "Pouch", gloves = "ClothWraps", boots = "Sandals" },
	-- Light a helmet needs to highlight nodes in deep caves.
	lightNeeded = { [7] = 50, [8] = 50, [9] = 50, [10] = 70, [11] = 70, [12] = 70 },
}
