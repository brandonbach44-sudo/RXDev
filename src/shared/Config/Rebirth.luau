--!strict
-- Rebirth, Ascension and the token shop. Source: docs/gdd/02-numbers-and-balance.md.
-- Built in milestone 7; StatService already uses the luck formula.

local M = 1_000_000
local B = 1_000_000_000
local T = 1_000_000_000_000

return {
	-- Cost of the next rebirth, indexed by rebirths already done + 1 (before Ascension 1).
	costs = {
		28 * M,
		49 * M,
		250 * M,
		320 * M,
		1.9 * B,
		2.4 * B,
		3.0 * B,
		10 * B,
		14 * B,
		16 * B,
		150 * B,
		170 * B,
		210 * B,
		1.6 * T,
		1.8 * T,
		2.0 * T,
		2.2 * T,
		8.5 * T,
		9.1 * T,
		9.8 * T,
		10 * T,
		11 * T,
		50 * T,
		52 * T,
		54 * T,
	},
	-- After Ascension 1 the cost starts here and rises 5% to 10% per rebirth;
	-- the exact curve is set in milestone 7 from tools/balance.
	afterAscensionStartCost = 28 * T,
	requiresCave = 5,

	-- R = (1 + perRebirth * n ^ exponent) * (1 + perAscension * A)
	luck = { perRebirth = 0.25, exponent = 0.85, perAscension = 0.75 },

	ascension = { firstRequiresRebirths = 25, laterRequiresRebirths = 10, skillPoints = 4 },

	-- Pickaxe tiers below your best that a rebirth restarts you at.
	headStartGap = { base = 3, fromRebirth5 = 2, afterAscension = 1 },

	tokenShop = {
		{ id = "HeadStart", costs = { 10, 40 } },
		{ id = "EarlyAutomation", costs = { 15 } },
		{ id = "Bedroll", costs = { 10, 15, 20, 25 }, perLevel = 1 }, -- offline hours
		{ id = "SwiftClimb", costs = { 8, 12, 16, 20, 24 }, perLevel = 0.02 }, -- re-buy discount
		{ id = "BiggerDroneVault", costs = { 10, 15, 20 }, perLevel = 0.5 },
		{ id = "PityMemory", costs = { 15, 25 }, levels = { 0.25, 0.5 } },
		{ id = "GemMemory", costs = { 30 } },
	},
}
