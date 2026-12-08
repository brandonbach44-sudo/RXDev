--!strict
-- The world event loop and Gem Rush. Source: docs/gdd/06-variants-and-mutations.md and
-- docs/gdd/01-build-plan.md (Clocks that every server shares). Built in milestone 5.

export type WorldEvent = {
	id: string,
	name: string,
	gemLuck: number?, -- E multiplier (Meteor Shower: x2 chance of Rare or better)
	swingSpeed: number?,
	xp: number?,
	qualityLuck: number?,
	sizeLuck: number?,
	mutationChance: number?,
	node: string?, -- the event's own special node
	banner: string, -- the one-line bonus shown on the banner
}

-- index = floor(os.time() / slotSeconds) % #loop + 1
local loop: { WorldEvent } = {
	{
		id = "MeteorShower",
		name = "Meteor Shower",
		gemLuck = 2,
		node = "meteor",
		banner = "x2 chance of Rare or better",
	},
	{ id = "MinersFrenzy", name = "Miner's Frenzy", swingSpeed = 2, xp = 2, banner = "x2 mining speed and XP" },
	{
		id = "CrystalBloom",
		name = "Crystal Bloom",
		qualityLuck = 2,
		sizeLuck = 2,
		node = "bloom",
		banner = "x2 Quality and Size Luck",
	},
	{ id = "BloodMoon", name = "Blood Moon", mutationChance = 2, node = "blood", banner = "x2 Mutation Chance" },
}

return {
	loop = loop,
	slotSeconds = 15 * 60,
	spotlightWeightMultiplier = 2,
	-- About once an hour: a gap of 30 to 90 minutes (60 on average), then 3 minutes
	-- (tools/balance/sim3.py GEM_RUSH_GAP_SECONDS and GEM_RUSH_SECONDS).
	gemRush = { gemLuck = 2, seconds = 3 * 60, averageGapSeconds = 60 * 60 },
	-- How many of each player's rocks per cave layer (of 40) are the event's special node while
	-- an event with nodes runs (docs/gdd/02-numbers-and-balance.md, Other rates;
	-- tools/balance/sim3.py EVENT_NODES_PER_LAYER).
	eventNodesPerLayer = 3,
}
