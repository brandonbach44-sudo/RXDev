--!strict
-- The ten main pickaxes. Prices: docs/gdd/02-numbers-and-balance.md. Power, luck and
-- sockets: docs/gdd/00-overview.md. Hardness, forge gems and enchant slots:
-- docs/gdd/05-gems.md and docs/gdd/10-equipment.md. Relic pickaxes arrive in milestone 9.
local Types = require(script.Parent.Parent.Types)
local Tiers = require(script.Parent.Tiers)
local Caves = require(script.Parent.Caves)

type Pickaxe = Types.Pickaxe

local list: { Pickaxe } = {
	{
		id = "Wooden",
		name = "Wooden Pickaxe",
		order = 1,
		price = 0,
		power = 1,
		luck = 0,
		hardness = 1,
		sockets = 0,
		enchantSlots = 0,
		forgeGems = {},
	},
	{
		id = "Stone",
		name = "Stone Pickaxe",
		order = 2,
		price = 2_000,
		power = 3,
		luck = 0.05,
		hardness = 2,
		sockets = 0,
		enchantSlots = 0,
		forgeGems = {},
	},
	{
		id = "Copper",
		name = "Copper Pickaxe",
		order = 3,
		price = 32_000,
		power = 8,
		luck = 0.10,
		hardness = 3,
		sockets = 1,
		enchantSlots = 0,
		forgeGems = {},
	},
	{
		id = "Iron",
		name = "Iron Pickaxe",
		order = 4,
		price = 240_000,
		power = 20,
		luck = 0.20,
		hardness = 4,
		sockets = 1,
		enchantSlots = 1,
		forgeGems = {},
	},
	{
		id = "Steel",
		name = "Steel Pickaxe",
		order = 5,
		price = 1_300_000,
		power = 50,
		luck = 0.35,
		hardness = 5,
		sockets = 2,
		enchantSlots = 1,
		forgeGems = { Garnet = 25, Topaz = 10 },
	},
	{
		id = "Cobalt",
		name = "Cobalt Pickaxe",
		order = 6,
		price = 130_000_000,
		power = 125,
		luck = 0.60,
		hardness = 6,
		sockets = 2,
		enchantSlots = 2,
		forgeGems = { Kyanite = 40, Ruby = 15, Diamond = 1 },
	},
	{
		id = "Mythril",
		name = "Mythril Pickaxe",
		order = 7,
		price = 6_300_000_000,
		power = 300,
		luck = 1.0,
		hardness = 7,
		sockets = 3,
		enchantSlots = 2,
		forgeGems = { Tourmaline = 50, Emerald = 20, BlackOpal = 3 },
	},
	{
		id = "Dragonbone",
		name = "Dragonbone Pickaxe",
		order = 8,
		price = 86_000_000_000,
		power = 750,
		luck = 1.75,
		hardness = 8,
		sockets = 3,
		enchantSlots = 2,
		forgeGems = { Chrysoberyl = 50, Alexandrite = 20, Demantoid = 5, Painite = 1 },
	},
	{
		id = "Voidsteel",
		name = "Voidsteel Pickaxe",
		order = 9,
		price = 900_000_000_000,
		power = 2_000,
		luck = 3.0,
		hardness = 9,
		sockets = 4,
		enchantSlots = 3,
		forgeGems = { FireOpal = 60, Riftglass = 20, EclipseDiamond = 5, DragonsEye = 1 },
	},
	{
		id = "Starforged",
		name = "Starforged Pickaxe",
		order = 10,
		price = 4_300_000_000_000,
		power = 5_000,
		luck = 5.0,
		hardness = 10,
		sockets = 4,
		enchantSlots = 3,
		forgeGems = { Tektite = 60, StarlightSapphire = 25, CometDiamond = 5, NebulaOpal = 2, StarfallShard = 1 },
	},
}

local byId: { [string]: Pickaxe } = {}
for _, pickaxe in list do
	byId[pickaxe.id] = pickaxe
end

local upgrade = {
	maxLevel = 10,
	-- The Wooden pickaxe has no upgrades: it is free, so its levels would cost nothing, and a
	-- level-10 Wooden would match Stone's hardness (tools/balance/model.py UPGRADABLE_FROM).
	notUpgradable = { Wooden = true } :: { [string]: boolean },
	powerPerLevel = 0.10, -- +10% power per level
	costShare = 0.02, -- level n costs 2% of the pickaxe's price times n
	hardnessBonusAtMax = 1, -- +1 hardness at level 10
}

local function canUpgrade(pickaxeId: string): boolean
	return byId[pickaxeId] ~= nil and not upgrade.notUpgradable[pickaxeId]
end

local function upgradeCost(pickaxeId: string, level: number): number
	return byId[pickaxeId].price * upgrade.costShare * level
end

-- A gem's hardness: its home cave's recommended pickaxe, +1 for Legendary and Mythic,
-- +2 for Exotic and above (docs/gdd/05-gems.md).
local function gemHardness(caveId: number, tierId: string): number
	local recommended = byId[Caves.list[caveId].recommendedPickaxe]
	return recommended.hardness + Tiers.byId[tierId].hardnessBonus
end

-- The first pickaxe that keeps a gem of this hardness, and whether it needs level 10 for
-- it (the level 10 bonus is cheaper than the next pickaxe only when that is the last one).
-- nil when no plain pickaxe can (it takes Hard Rock or Awakening).
local function keeperFor(hardness: number): (Pickaxe?, boolean)
	for _, pickaxe in list do
		if pickaxe.hardness >= hardness then
			return pickaxe, false
		end
	end
	local last = list[#list]
	if last.hardness + upgrade.hardnessBonusAtMax >= hardness then
		return last, true
	end
	return nil, false
end

return {
	list = list,
	byId = byId,
	starting = "Wooden",
	upgrade = upgrade,
	upgradeCost = upgradeCost,
	canUpgrade = canUpgrade,
	gemHardness = gemHardness,
	keeperFor = keeperFor,
	awakening = { hardnessBonus = 1, extraEnchantSlots = 1, dust = 50_000, requiresAscensions = 1 },
}
