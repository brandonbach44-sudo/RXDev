--!strict
-- Global constants. Source: docs/gdd/02-numbers-and-balance.md and docs/gdd/01-build-plan.md.

return {
	-- Luck: L = min((1 + G + S + B) * R, cap) * H * E * C
	luckCap = 250,
	perkLuckCap = 1.5, -- S
	hotStreak = { perDay = 0.02, max = 0.20 }, -- H
	spotMultipliers = { vein = 1.25, pocket = 1.5, sparkle = 2, glimmer = 3 }, -- C
	social = {
		friendLuck = 0.03,
		friendMax = 3,
		goodCompanyPerRank = 0.01,
		goodCompanyRanks = 3,
		friendActiveSeconds = 120,
		partyLuck = 0.05,
		partyMax = 4,
	},

	-- Mining
	swingSeconds = 0.5,
	focus = { qualityAndSizeLuck = 0.10, seconds = 5 }, -- after a manual hit

	-- Servers and personal rocks
	serverSize = 12,
	rocksPerPlayer = 40,
	maxLoadedRocks = 60,
	rockRespawnSeconds = { min = 5, max = 10 },
	-- Where a broken rock regrows (docs/gdd/04): never within clearStuds of any player's
	-- character; at least preferStuds from the player who broke it when the layer has such a
	-- spot free; with no spot clear, it tries again every retrySeconds.
	respawn = { clearStuds = 6, preferStuds = 20, retrySeconds = 1 },
	hitRangeStuds = 12,
	hitsPerSecond = 10,
	othersSeeStuds = 150, -- other players' swings, hit chips and finds show within this range

	-- Offline earnings (docs/gdd/04-mining-gameplay.md). Recent active income is the cash sold
	-- per hour played, each session weighing `incomeMemory`; under `minAwaySeconds` pays nothing.
	offline = {
		rate = 0.05,
		capHours = 2,
		droneEfficiency = 0.5,
		minAwaySeconds = 300,
		incomeMemory = 0.5,
		minSessionSeconds = 120, -- shorter sessions do not change the remembered income
	},

	-- Storage and saving
	autosaveSeconds = 60,
	-- The Vault (docs/gdd/13-vault-and-style.md). Milestone 4 ships the base sizes; chest and
	-- pedestal upgrades are priced and built in milestone 10.
	vault = {
		storageStart = 500,
		storageMax = 25_000,
		pedestalsStart = 5,
		pedestalsMax = 50,
		glassCaseFromRank = 5, -- Legendary and better get a glass case on their pedestal
		maxKeysPerRequest = 200, -- most gem keys one SendToVault request may carry
	},
	mimicOneIn = 500,
	sparkleOneIn = 20, -- about 1 rock in 20 sparkles and rolls with x2 Gem Luck
	sellRangeStuds = 14, -- how close to a sell cart or the Appraiser a sale must be
	standRangeStuds = 16, -- how close to the Forge, a gate or a lift rope a request must be

	-- Automation (docs/gdd/04-mining-gameplay.md, From hand mining to full automation)
	autoSwing = { price = 25_000 },
	-- Auto-Miner: Cave 3 and 250K, swings at 70% speed; Stay Here keeps within 20 studs.
	-- Value per Second and Collector need the Smart Targeting perk (milestone 7).
	autoMiner = {
		price = 250_000,
		cave = 3,
		swingSpeed = 0.7,
		stayStuds = 20,
		modes = { "Nearest", "SparkleFirst", "StayHere", "ValuePerSecond", "Collector" },
		perkModes = { ValuePerSecond = "SmartTargeting", Collector = "SmartTargeting" },
		modeNames = {
			Nearest = "Nearest",
			SparkleFirst = "Sparkle First",
			StayHere = "Stay Here",
			ValuePerSecond = "Value per Second",
			Collector = "Collector",
		},
	},

	-- Geodes (docs/gdd/04-mining-gameplay.md; rates in tools/balance/companions.py). A geode
	-- node drops a closed geode of its cave; cracking it gives `rolls` rolls on that cave's odds
	-- with x`luck` Gem Luck, at the Geode Station.
	geodes = {
		nodeOneIn = 120,
		nodeOneInByCave = { [3] = 75 } :: { [number]: number }, -- Crystal Caverns' special node
		rolls = 3,
		luck = 1.25,
		stepChance = 0.25, -- Crystal Geode: +1 size step; Star Geode: +1 quality step
		kinds = {
			{ id = "Stone", name = "Stone Geode", fromCave = 1, toCave = 4, color = Color3.fromRGB(150, 140, 130) },
			{
				id = "Crystal",
				name = "Crystal Geode",
				fromCave = 5,
				toCave = 8,
				step = "size",
				color = Color3.fromRGB(170, 120, 255),
			},
			{
				id = "Star",
				name = "Star Geode",
				fromCave = 9,
				toCave = 12,
				step = "quality",
				color = Color3.fromRGB(255, 220, 120),
			},
		},
		maxPerCrack = 10, -- geodes one crack request may open
	},

	-- Travel: the server checks positions this often and returns anyone past a gate they
	-- have not bought to the camp before it (docs/gdd/08-caves.md, World layout and travel).
	gateCheckSeconds = 1,
	friendCheckSeconds = 10, -- how often friends-in-server luck is recounted
}
