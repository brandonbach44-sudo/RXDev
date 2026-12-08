--!strict
-- Drones. Source: docs/gdd/10-equipment.md and docs/gdd/02-numbers-and-balance.md.
-- Built in milestone 6.

export type Drone = {
	id: string,
	name: string,
	unlockCave: number,
	price: number,
	rollSeconds: number,
	vaultSize: number,
	luck: number,
}

local list: { Drone } = {
	{
		id = "Rusty",
		name = "Rusty Drone",
		unlockCave = 3,
		price = 50_000,
		rollSeconds = 10,
		vaultSize = 100,
		luck = 0.5,
	},
	{
		id = "Drill",
		name = "Drill Drone",
		unlockCave = 5,
		price = 5_000_000,
		rollSeconds = 8,
		vaultSize = 300,
		luck = 0.75,
	},
	{
		id = "Crystal",
		name = "Crystal Drone",
		unlockCave = 7,
		price = 500_000_000,
		rollSeconds = 6,
		vaultSize = 1_000,
		luck = 1,
	},
	{
		id = "Dragon",
		name = "Dragon Drone",
		unlockCave = 9,
		price = 50_000_000_000,
		rollSeconds = 5,
		vaultSize = 3_000,
		luck = 1.25,
	},
	{
		id = "Void",
		name = "Void Drone",
		unlockCave = 11,
		price = 5_000_000_000_000,
		rollSeconds = 4,
		vaultSize = 10_000,
		luck = 1.5,
	},
}

local byId: { [string]: Drone } = {}
for _, drone in list do
	byId[drone.id] = drone
end

return {
	list = list,
	byId = byId,
	plotsPerCave = 2,
	offlineEfficiency = 0.5,
	tiersBelowTop = 1, -- a drone rolls capped one tier below its cave's top tier
}
