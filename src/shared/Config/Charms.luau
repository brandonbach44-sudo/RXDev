--!strict
-- Charms. Source: docs/gdd/10-equipment.md. Each level past 1 makes a charm 20% stronger,
-- up to level 5. Slots: 1 to start, +1 from the Explorer branch, +1 at Ascension 3.

export type Charm = {
	id: string,
	name: string,
	source: string,
	stat: string?,
	value: number?, -- at level 1
}

local list: { Charm } = {
	{ id = "LuckyCoin", name = "Lucky Coin", source = "dailyQuestStreak", stat = "gemLuck", value = 0.10 },
	{ id = "Magnet", name = "Magnet", source = "prismShop", stat = "collectRadius", value = 2 },
	{ id = "EmberHeart", name = "Ember Heart", source = "cave4ObsidianAltar", stat = "heatImmunity" },
	{ id = "Snowglobe", name = "Snowglobe", source = "cave5FrozenMiner", stat = "coldImmunity" },
	{ id = "VaultKey", name = "Vault Key", source = "cave6Shipwreck", stat = "sellBonus", value = 0.10 },
	{ id = "Ghostlight", name = "Ghostlight", source = "cave7GhostMiner", stat = "hauntedEventRate", value = 2 },
	{ id = "MushroomCap", name = "Mushroom Cap", source = "cave8Canopy", stat = "mushroomStacks", value = 1 },
	{ id = "DragonScale", name = "Dragon Scale", source = "cave9DragonVault", stat = "wakeMeterRate", value = 0.5 },
	{ id = "GlitchChip", name = "Glitch Chip", source = "cave10GlitchRoom", stat = "glitchedChance", value = 1.5 },
	{ id = "StarCompass", name = "Star Compass", source = "cave11Observatory", stat = "meteorMinutes", value = 7 },
	{ id = "PityStone", name = "Pity Stone", source = "achievement1000Rares", stat = "pityRate", value = 0.10 },
	{ id = "FoolsEye", name = "Fool's Eye", source = "foolsCollection", stat = "foolSellMultiplier", value = 3 },
	{ id = "Birthstone", name = "Birthstone", source = "birthstoneSet", stat = "xpBonus", value = 0.10 },
	-- docs/gdd/07-secret-gems.md: the reward for finding 5 secrets.
	{ id = "RiddleLocket", name = "Riddle Locket", source = "fiveSecrets", stat = "secretChance", value = 0.05 },
}

local byId: { [string]: Charm } = {}
for _, charm in list do
	byId[charm.id] = charm
end

local LEVEL_STEP = 0.20

-- Strength of an additive charm effect at a level (1 to 5).
local function valueAt(charmId: string, level: number): number
	local base = byId[charmId].value or 0
	return base * (1 + LEVEL_STEP * (math.clamp(level, 1, 5) - 1))
end

return {
	list = list,
	byId = byId,
	maxLevel = 5,
	levelStep = LEVEL_STEP,
	valueAt = valueAt,
	baseSlots = 1,
}
