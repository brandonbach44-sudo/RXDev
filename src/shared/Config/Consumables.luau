--!strict
-- Potions and tools crafted at the Forge. Source: docs/gdd/10-equipment.md.
-- Potions of the same type extend their duration instead of stacking.
-- `recipe` keys are a tier id ("Common") or a gem id; values are counts.

export type Consumable = {
	id: string,
	name: string,
	stat: string?,
	value: number?,
	seconds: number?,
	recipe: { [string]: number },
}

local list: { Consumable } = {
	{
		id = "LuckPotion",
		name = "Luck Potion",
		stat = "gemLuckBoost",
		value = 1.0,
		seconds = 15 * 60,
		recipe = { Uncommon = 50, Rare = 10 },
	},
	{
		id = "MegaLuckPotion",
		name = "Mega Luck Potion",
		stat = "gemLuckBoost",
		value = 1.0,
		seconds = 60 * 60,
		recipe = { LuckPotion = 4, Epic = 1 },
	},
	{
		id = "SpeedPotion",
		name = "Speed Potion",
		stat = "swingSpeed",
		value = 0.5,
		seconds = 10 * 60,
		recipe = { Common = 100 },
	},
	{
		id = "CashPotion",
		name = "Cash Potion",
		stat = "sellMultiplier",
		value = 2,
		seconds = 15 * 60,
		recipe = { Rare = 30 },
	},
	{
		id = "XPPotion",
		name = "XP Potion",
		stat = "xpMultiplier",
		value = 2,
		seconds = 15 * 60,
		recipe = { Uncommon = 60 },
	},
	{ id = "VariantPolish", name = "Variant Polish", stat = "variantLuckNextTen", value = 5, recipe = { Epic = 5 } },
	{ id = "Torch", name = "Torch", recipe = { EmberShard = 3 } },
	{ id = "Dynamite", name = "Dynamite", stat = "blastRadiusStuds", value = 10, recipe = { Common = 200, Rare = 5 } },
}

local byId: { [string]: Consumable } = {}
for _, item in list do
	byId[item.id] = item
end

return {
	list = list,
	byId = byId,
}
