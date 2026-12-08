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
	node: string?,
}

-- index = floor(os.time() / slotSeconds) % #loop + 1
local loop: { WorldEvent } = {
	{ id = "MeteorShower", name = "Meteor Shower", gemLuck = 2, node = "meteor" },
	{ id = "MinersFrenzy", name = "Miner's Frenzy", swingSpeed = 2, xp = 2 },
	{ id = "CrystalBloom", name = "Crystal Bloom", qualityLuck = 2, sizeLuck = 2, node = "bloom" },
	{ id = "BloodMoon", name = "Blood Moon", mutationChance = 2, node = "blood" },
}

return {
	loop = loop,
	slotSeconds = 15 * 60,
	spotlightWeightMultiplier = 2,
	gemRush = { gemLuck = 2, seconds = 3 * 60, averageGapSeconds = 60 * 60 },
}
