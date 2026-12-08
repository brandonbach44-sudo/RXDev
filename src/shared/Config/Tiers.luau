--!strict
-- The nine gem tiers plus Fool's gems.
-- Source: docs/gdd/02-numbers-and-balance.md (ladder exponents, caps, pity, polish)
-- and tools/balance/sim3.py (hardness bonus). Dust per gem: docs/gdd/06-variants-and-mutations.md.
-- XP per break: docs/gdd/15-skill-tree.md (Levels and XP); Fool's gems give a Common's XP.
local Types = require(script.Parent.Parent.Types)

type Tier = Types.Tier

local list: { Tier } = {
	{
		id = "Common",
		rank = 1,
		name = "Common",
		badge = "C",
		color = Color3.fromRGB(176, 176, 176),
		baseValue = 5,
		hardnessBonus = 0,
		xp = 1,
		dustPerGem = 1,
		polishBase = 1,
		variantRowPrisms = 50,
	},
	{
		id = "Uncommon",
		rank = 2,
		name = "Uncommon",
		badge = "U",
		color = Color3.fromRGB(85, 200, 90),
		baseValue = 25,
		luckExponent = 0.5,
		maxChance = 0.40,
		hardnessBonus = 0,
		xp = 3,
		dustPerGem = 3,
		polishBase = 2,
		variantRowPrisms = 75,
	},
	{
		id = "Rare",
		rank = 3,
		name = "Rare",
		badge = "R",
		color = Color3.fromRGB(60, 140, 255),
		baseValue = 150,
		luckExponent = 0.6,
		maxChance = 0.35,
		hardnessBonus = 0,
		pityLimit = 20,
		xp = 10,
		dustPerGem = 10,
		polishBase = 5,
		variantRowPrisms = 100,
	},
	{
		id = "Epic",
		rank = 4,
		name = "Epic",
		badge = "E",
		color = Color3.fromRGB(170, 80, 255),
		baseValue = 900,
		luckExponent = 0.7,
		maxChance = 0.30,
		hardnessBonus = 0,
		pityLimit = 400,
		xp = 40,
		dustPerGem = 40,
		polishBase = 15,
		variantRowPrisms = 200,
	},
	{
		id = "Legendary",
		rank = 5,
		name = "Legendary",
		badge = "L",
		color = Color3.fromRGB(255, 196, 40),
		baseValue = 6_000,
		luckExponent = 0.8,
		maxChance = 0.30,
		hardnessBonus = 1,
		pityLimit = 3_000,
		xp = 200,
		dustPerGem = 200,
		polishBase = 60,
		variantRowPrisms = 400,
	},
	{
		id = "Mythic",
		rank = 6,
		name = "Mythic",
		badge = "M",
		color = Color3.fromRGB(235, 50, 60),
		baseValue = 50_000,
		luckExponent = 0.85,
		maxChance = 0.25,
		hardnessBonus = 1,
		pityLimit = 25_000,
		xp = 1_000,
		dustPerGem = 1_000,
		polishBase = 200,
		variantRowPrisms = 800,
	},
	{
		id = "Exotic",
		rank = 7,
		name = "Exotic",
		badge = "X",
		color = Color3.fromRGB(40, 230, 230),
		baseValue = 600_000,
		luckExponent = 0.9,
		maxChance = 0.20,
		hardnessBonus = 2,
		xp = 8_000,
		dustPerGem = 8_000,
		polishBase = 600,
		variantRowPrisms = 1_500,
	},
	{
		id = "Divine",
		rank = 8,
		name = "Divine",
		badge = "D",
		color = Color3.fromRGB(255, 240, 190),
		baseValue = 10_000_000,
		luckExponent = 0.95,
		maxChance = 0.15,
		hardnessBonus = 2,
		xp = 60_000,
		dustPerGem = 60_000,
		polishBase = 2_000,
		variantRowPrisms = 3_000,
	},
	{
		id = "Celestial",
		rank = 9,
		name = "Celestial",
		badge = "S",
		-- Rainbow in game; this is the fallback colour for flat UI.
		color = Color3.fromRGB(255, 120, 220),
		baseValue = 500_000_000,
		luckExponent = 1.0,
		maxChance = 0.10,
		hardnessBonus = 2,
		xp = 1_000_000,
		dustPerGem = 1_000_000,
		polishBase = 8_000,
		variantRowPrisms = 5_000,
	},
}

local fool: Tier = {
	id = "Fool",
	rank = 0,
	name = "Fool's",
	badge = "?",
	color = Color3.fromRGB(150, 130, 90),
	baseValue = 10, -- flat in every cave (tools/balance/model.py FOOL_VALUE)
	hardnessBonus = 0,
	xp = 1,
	dustPerGem = 3,
	polishBase = 0,
}

local byId: { [string]: Tier } = { Fool = fool }
for _, tier in list do
	byId[tier.id] = tier
end

-- Checked rarest first when rolling a tier.
local ladder: { Types.TierId } = { "Celestial", "Divine", "Exotic", "Mythic", "Legendary", "Epic", "Rare", "Uncommon" }

return {
	list = list,
	byId = byId,
	fool = fool,
	ladder = ladder,
	foolOneIn = 12, -- share of ladder misses that become Fool's gems, Cave 2 and deeper
}
