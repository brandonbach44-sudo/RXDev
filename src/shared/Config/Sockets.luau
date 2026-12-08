--!strict
-- Gem sockets: which stat each gem family boosts. Source: docs/gdd/00-overview.md.
-- The design gives no numbers yet; per-tier bonus sizes are set in milestone 12 through
-- tools/balance before they go here. Mutation socket bonuses live in Mutations.

return {
	families = {
		Ruby = "sellBonus",
		Sapphire = "swingSpeed",
		Emerald = "gemLuck",
		Diamond = "doubleRollChance",
		Amethyst = "xpBonus",
		Topaz = "backpackCapacity",
	},
	bonusByTier = {} :: { [string]: number }, -- milestone 12
}
