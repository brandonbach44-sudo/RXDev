--!strict
-- Quality roll and polishing. Source: docs/gdd/02-numbers-and-balance.md.
-- weight is a percentage. Glitched has weight 0 unless an unlock applies (Void Rift,
-- Glitch Theory perk, Void Splinter relic or Glitch Chip charm); Void Rift triples it.

export type Quality = {
	id: string,
	weight: number,
	multiplier: number,
	sensitivity: number,
	-- Polishing this quality up one step. nil on the top quality.
	polishSuccess: number?,
	polishCostMultiplier: number?,
}

local list: { Quality } = {
	{ id = "Cracked", weight = 10, multiplier = 0.3, sensitivity = 0, polishSuccess = 0.90, polishCostMultiplier = 1 },
	{ id = "Flawed", weight = 15, multiplier = 0.6, sensitivity = 0, polishSuccess = 0.80, polishCostMultiplier = 1 },
	{
		id = "Standard",
		weight = 55.48,
		multiplier = 1,
		sensitivity = 0,
		polishSuccess = 0.60,
		polishCostMultiplier = 2,
	},
	{
		id = "Polished",
		weight = 13,
		multiplier = 2,
		sensitivity = 0.5,
		polishSuccess = 0.40,
		polishCostMultiplier = 3,
	},
	{
		id = "Radiant",
		weight = 4.5,
		multiplier = 5,
		sensitivity = 0.75,
		polishSuccess = 0.20,
		polishCostMultiplier = 5,
	},
	{
		id = "Flawless",
		weight = 1.5,
		multiplier = 10,
		sensitivity = 0.9,
		polishSuccess = 0.08,
		polishCostMultiplier = 8,
	},
	{
		id = "Prismatic",
		weight = 0.5,
		multiplier = 25,
		sensitivity = 1,
		polishSuccess = 0.02,
		polishCostMultiplier = 15,
	},
	{ id = "Glitched", weight = 0.02, multiplier = 100, sensitivity = 1 },
}

local byId: { [string]: Quality } = {}
for _, quality in list do
	byId[quality.id] = quality
end

return {
	list = list,
	byId = byId,
	default = "Standard",
	glitchedVoidRiftMultiplier = 3,
}
