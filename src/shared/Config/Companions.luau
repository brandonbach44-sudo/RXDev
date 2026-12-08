--!strict
-- Companions and roll milestones. Roll rates: docs/gdd/02-numbers-and-balance.md.
-- The companion list and odds are filled in milestone 6 from docs/gdd/11-companions-and-rolls.md.

return {
	-- A roll of each kind is earned every N breaks.
	rollEvery = {
		Stone = 25,
		Iron = 100,
		Gold = 250,
		Diamond = 1_000,
		Mythic = 5_000,
		Celestial = 25_000,
	},
	workerShare = { min = 0.08, max = 0.30 }, -- share of your mining speed, at half luck
	list = {} :: { any },
}
