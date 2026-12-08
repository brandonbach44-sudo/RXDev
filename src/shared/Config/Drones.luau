--!strict
-- Drones. Source: docs/gdd/10-equipment.md and docs/gdd/02-numbers-and-balance.md.
-- A drone can go on a plot in any cave the player owns, once they own its unlock cave; it rolls
-- that cave's table with x`luck` of the owner's Gem Luck.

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
	-- Fuel (tools/balance/companions.py): one Common gem of any cave runs a drone for 5 rolls,
	-- and the tank holds as many Commons as the drone's vault holds gems.
	rollsPerCommon = 5,
	tankPerVault = 1,
	tickSeconds = 5, -- how often the server catches drones up while their owner is online
}
