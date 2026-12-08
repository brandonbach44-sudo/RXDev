--!strict
-- The skill tree: 5 branches of perks with tier, ranks, cost, effect and key unlock id.
-- Placeholder: filled in milestone 7 from docs/gdd/15-skill-tree.md.

return {
	branches = { "Prospector", "Gemcutter", "Miner", "Merchant", "Explorer" },
	list = {} :: { any },
	pointsPerLevel = 1,
	levelCap = 200,
}
