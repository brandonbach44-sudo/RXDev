--!strict
-- Rebirth, Ascension, the token shop and the perk respec price.
-- Source: docs/gdd/02-numbers-and-balance.md; costs after Ascension 1 and the respec price come
-- from tools/balance/rebirth_costs.py (python3 rebirth_costs.py --luau).
--
-- An Ascension takes the place of a rebirth: in Ascension 0 the 25th reset is the Ascension, and
-- in every later Ascension the 10th is. It pays that reset's cost.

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
	-- Ascensions 1 to 10: the cost of each of their 10 resets (indexed by rebirths done + 1).
	afterAscension = {
		{ 28 * T, 33 * T, 37 * T, 40 * T, 43 * T, 45 * T, 48 * T, 50 * T, 53 * T, 55 * T },
		{ 36 * T, 42 * T, 47 * T, 51 * T, 55 * T, 58 * T, 62 * T, 65 * T, 68 * T, 72 * T },
		{ 43 * T, 51 * T, 56 * T, 61 * T, 66 * T, 71 * T, 75 * T, 79 * T, 83 * T, 87 * T },
		{ 50 * T, 59 * T, 65 * T, 72 * T, 77 * T, 82 * T, 87 * T, 92 * T, 96 * T, 101 * T },
		{ 57 * T, 67 * T, 74 * T, 81 * T, 87 * T, 93 * T, 99 * T, 104 * T, 109 * T, 114 * T },
		{ 63 * T, 74 * T, 83 * T, 90 * T, 97 * T, 104 * T, 110 * T, 116 * T, 122 * T, 128 * T },
		{ 69 * T, 81 * T, 91 * T, 99 * T, 107 * T, 114 * T, 121 * T, 128 * T, 133 * T, 139 * T },
		{ 75 * T, 88 * T, 98 * T, 107 * T, 116 * T, 124 * T, 131 * T, 138 * T, 144 * T, 150 * T },
		{ 81 * T, 95 * T, 106 * T, 116 * T, 125 * T, 133 * T, 140 * T, 147 * T, 154 * T, 160 * T },
		{ 86 * T, 102 * T, 113 * T, 124 * T, 133 * T, 142 * T, 149 * T, 157 * T, 164 * T, 171 * T },
	},
	-- Past Ascension 10 each Ascension's costs are the Ascension 10 row x beyondGrowth ^ (A - 10).
	beyondGrowth = 1.086,
	requiresCave = 5,

	-- Respec: the first is free, then base x level ^ exponent cash.
	respec = { base = 500, exponent = 2 },

	-- Tokens per rebirth: the tier number of the best gem found this run (Common 1 to
	-- Celestial 9) plus perCave for every cave opened.
	tokens = { perCave = 1 },

	-- R = (1 + perRebirth * n ^ exponent) * (1 + perAscension * A)
	luck = { perRebirth = 0.25, exponent = 0.85, perAscension = 0.75 },

	-- The perk points an Ascension gives stop at maxSkillPoints (Ascension 25).
	ascension = { firstRequiresRebirths = 25, laterRequiresRebirths = 10, skillPoints = 4, maxSkillPoints = 100 },

	-- Pickaxe tiers below your best that a rebirth restarts you at.
	headStartGap = { base = 3, fromRebirth5 = 2, afterAscension = 1 },

	-- Without Head Start a rebirth restarts at the starting pickaxe; level 1 restarts `base` tiers
	-- below your best and level 2 `fromRebirth5`. After any Ascension it is `afterAscension` below,
	-- bought or not.
	tokenShop = {
		{
			id = "HeadStart",
			name = "Head Start",
			costs = { 10, 40 },
			text = "Restart 3, then 2, pickaxe tiers below your best",
		},
		{ id = "EarlyAutomation", name = "Early Automation", costs = { 15 }, text = "Auto-Swing from minute one" },
		{ id = "Bedroll", name = "Bedroll", costs = { 10, 15, 20, 25 }, perLevel = 1, text = "+1 offline hour" },
		{
			id = "SwiftClimb",
			name = "Swift Climb",
			costs = { 8, 12, 16, 20, 24 },
			perLevel = 0.02,
			text = "Pickaxes below your best cost 2% less",
		},
		{
			id = "BiggerDroneVault",
			name = "Bigger Drone Vault",
			costs = { 10, 15, 20 },
			perLevel = 0.5,
			text = "+50% drone vault",
		},
		{
			id = "PityMemory",
			name = "Pity Memory",
			costs = { 15, 25 },
			levels = { 0.25, 0.5 },
			text = "Keep 25%, then 50%, of your pity counters",
		},
		{ id = "GemMemory", name = "Gem Memory", costs = { 30 }, text = "Keep one gem of your best tier" },
	},
}
