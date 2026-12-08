--!strict
-- Companions and companion rolls. Source: docs/gdd/11-companions-and-rolls.md (list, odds,
-- levelling) and docs/gdd/02-numbers-and-balance.md (roll rates, worker shares and the numbers
-- set in tools/balance/companions.py: XP curve, caps, Diamond pity).
--
-- Each companion's `bonus` is its level-1 bonus by stat; level, shiny, Rainbow, the Golden Duck
-- and the Family Bond multiply it (Odds/Companions). `work` is a Worker's share of the owner's
-- mining speed. `fixed` bonuses never scale (a whole extra geode roll stays one roll).
-- `finder` lists what a Finder marks; glimmers and hidden pockets arrive with milestone 8.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret" | "Unique"

export type Companion = {
	id: string,
	name: string,
	rarity: Rarity,
	kind: "Booster" | "Finder" | "Worker",
	isWorker: boolean, -- Workers count toward the 2-worker limit (the Prism Phoenix too)
	bonus: { [string]: number }, -- stat -> level-1 amount
	fixed: { [string]: number }?, -- stat -> amount that does not scale
	work: number?, -- Workers: share of your mining speed at level 1
	crit: boolean?, -- Ancient Golem: some hits deal double damage
	finder: { [string]: number }?, -- sparkleStuds, sparkleLayer, glimmers, pocketStuds
	rollable: boolean, -- Earl never comes from a roll
	color: Color3, -- placeholder body colour
	text: string, -- what the bonus does, at level 1
}

local function c(props: { [string]: any }): Companion
	props.bonus = props.bonus or {}
	props.isWorker = props.work ~= nil
	if props.rollable == nil then
		props.rollable = true
	end
	return props :: any
end

local list: { Companion } = {
	-- stylua: ignore start
	c({ id = "RockBuddy", name = "Rock Buddy", rarity = "Common", kind = "Booster", bonus = { collectRadius = 0.05 }, color = Color3.fromRGB(150, 140, 130), text = "+5% collect radius" }),
	c({ id = "Mole", name = "Mole", rarity = "Common", kind = "Worker", work = 0.08, color = Color3.fromRGB(110, 85, 70), text = "Mines nearby rocks at 8% of your speed" }),
	c({ id = "CaveBat", name = "Cave Bat", rarity = "Common", kind = "Finder", bonus = { light = 5 }, finder = { sparkleStuds = 10 }, color = Color3.fromRGB(80, 70, 100), text = "+5 light; marks sparkle rocks within 10 studs" }),
	c({ id = "CrystalSnail", name = "Crystal Snail", rarity = "Uncommon", kind = "Booster", bonus = { sellBonus = 0.05 }, color = Color3.fromRGB(160, 220, 230), text = "+5% sale value" }),
	c({ id = "Firefly", name = "Firefly", rarity = "Uncommon", kind = "Booster", bonus = { xpBonus = 0.05, light = 5 }, color = Color3.fromRGB(240, 230, 120), text = "+5% XP and +5 light" }),
	c({ id = "PickBeetle", name = "Pick Beetle", rarity = "Uncommon", kind = "Worker", work = 0.12, color = Color3.fromRGB(70, 120, 80), text = "Mines at 12% of your speed" }),
	c({ id = "Olly", name = "Olly", rarity = "Uncommon", kind = "Booster", bonus = { backpackBonus = 0.08, gemLuck = 0.01 }, color = Color3.fromRGB(240, 200, 140), text = "+8% backpack capacity and +0.01 Gem Luck" }),
	c({ id = "LavaSalamander", name = "Lava Salamander", rarity = "Rare", kind = "Booster", bonus = { hotCaveDamage = 0.05 }, color = Color3.fromRGB(230, 100, 50), text = "+5% damage in Magma Veins and Heartstone Core" }),
	c({ id = "FrostFox", name = "Frost Fox", rarity = "Rare", kind = "Booster", bonus = { gemLuck = 0.02 }, color = Color3.fromRGB(200, 230, 255), text = "+0.02 Gem Luck" }),
	c({ id = "BurrowBadger", name = "Burrow Badger", rarity = "Rare", kind = "Worker", work = 0.16, color = Color3.fromRGB(90, 90, 90), text = "Mines at 16% of your speed" }),
	c({ id = "GemFerret", name = "Gem Ferret", rarity = "Rare", kind = "Finder", finder = { glimmers = 1 }, color = Color3.fromRGB(200, 160, 110), text = "Points to glimmers as they start" }),
	c({ id = "GemGolemJr", name = "Gem Golem Jr.", rarity = "Epic", kind = "Worker", work = 0.20, bonus = { power = 0.03 }, color = Color3.fromRGB(120, 160, 200), text = "Mines at 20% of your speed; +3% damage" }),
	c({ id = "GhostLantern", name = "Ghost Lantern", rarity = "Epic", kind = "Finder", finder = { pocketStuds = 40 }, color = Color3.fromRGB(180, 255, 220), text = "Reveals hidden pockets within 40 studs" }),
	c({ id = "CrystalSpiderling", name = "Crystal Spiderling", rarity = "Epic", kind = "Booster", fixed = { geodeRolls = 1 }, color = Color3.fromRGB(200, 140, 255), text = "Geodes give 4 rolls instead of 3" }),
	c({ id = "BabyDragon", name = "Baby Dragon", rarity = "Legendary", kind = "Booster", bonus = { gemLuck = 0.10, sellBonus = 0.10 }, color = Color3.fromRGB(230, 70, 80), text = "+0.10 Gem Luck, +10% cash" }),
	c({ id = "VoidCat", name = "Void Cat", rarity = "Legendary", kind = "Booster", bonus = { glitchedBonus = 0.10 }, color = Color3.fromRGB(60, 30, 90), text = "+10% Glitched chance" }),
	c({ id = "DrillBot", name = "Drill Bot", rarity = "Legendary", kind = "Worker", work = 0.25, color = Color3.fromRGB(180, 180, 190), text = "Mines at 25% of your speed" }),
	c({ id = "StarOwl", name = "Star Owl", rarity = "Mythic", kind = "Finder", bonus = { gemLuck = 0.20 }, finder = { sparkleLayer = 1 }, color = Color3.fromRGB(90, 110, 200), text = "+0.20 Gem Luck; marks every sparkle rock on the layer" }),
	c({ id = "HeartstoneSprite", name = "Heartstone Sprite", rarity = "Mythic", kind = "Booster", bonus = { gemLuck = 0.15 }, fixed = { heartRolls = 1 }, color = Color3.fromRGB(255, 90, 120), text = "+0.15 Gem Luck; +1 roll on heart nodes" }),
	c({ id = "AncientGolem", name = "Ancient Golem", rarity = "Mythic", kind = "Worker", work = 0.30, crit = true, color = Color3.fromRGB(110, 100, 80), text = "Mines at 30% of your speed, with crits" }),
	c({ id = "GoldenDuck", name = "Golden Duck", rarity = "Secret", kind = "Booster", fixed = { companionBonus = 0.10 }, color = Color3.fromRGB(255, 210, 60), text = "All other companion bonuses +10%" }),
	c({ id = "PrismPhoenix", name = "Prism Phoenix", rarity = "Secret", kind = "Worker", work = 0.25, bonus = { qualityLuck = 0.25 }, color = Color3.fromRGB(255, 150, 220), text = "Mines at 25% of your speed; +0.25 Quality Luck" }),
	c({ id = "Earl", name = "Earl", rarity = "Unique", kind = "Booster", bonus = { gemLuck = 0.20, sellBonus = 0.10 }, rollable = false, color = Color3.fromRGB(235, 140, 50), text = "+0.20 Gem Luck and +10% cash" }),
	-- stylua: ignore end
}

local byId: { [string]: Companion } = {}
local byRarity: { [string]: { Companion } } = {}
for _, companion in list do
	byId[companion.id] = companion
	if companion.rollable then
		byRarity[companion.rarity] = byRarity[companion.rarity] or {}
		table.insert(byRarity[companion.rarity], companion)
	end
end

local rarities = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Unique" }
local rarityRank: { [string]: number } = {}
for i, id in rarities do
	rarityRank[id] = i
end

-- Roll kinds in order; `every` breaks earn one (docs/gdd/02-numbers-and-balance.md).
local rollKinds = { "Stone", "Iron", "Gold", "Diamond", "Mythic", "Celestial" }

return {
	list = list,
	byId = byId,
	byRarity = byRarity,
	rarities = rarities,
	rarityRank = rarityRank,
	rarityColors = {
		Common = Color3.fromRGB(190, 190, 190),
		Uncommon = Color3.fromRGB(90, 200, 120),
		Rare = Color3.fromRGB(80, 160, 255),
		Epic = Color3.fromRGB(180, 90, 255),
		Legendary = Color3.fromRGB(255, 180, 40),
		Mythic = Color3.fromRGB(255, 70, 90),
		Secret = Color3.fromRGB(40, 40, 40),
		Unique = Color3.fromRGB(255, 140, 40),
	} :: { [string]: Color3 },

	rollKinds = rollKinds,
	rollEvery = {
		Stone = 25,
		Iron = 100,
		Gold = 250,
		Diamond = 1_000,
		Mythic = 5_000,
		Celestial = 25_000,
	} :: { [string]: number },
	-- Percent per rarity for each roll kind. Gem Luck never changes these.
	rollOdds = {
		Stone = { Common = 70, Uncommon = 25, Rare = 4.5, Epic = 0.45, Legendary = 0.05 },
		Iron = { Common = 45, Uncommon = 35, Rare = 15, Epic = 4.5, Legendary = 0.45, Mythic = 0.05 },
		Gold = { Common = 25, Uncommon = 35, Rare = 25, Epic = 12, Legendary = 2.8, Mythic = 0.2 },
		Diamond = { Uncommon = 20, Rare = 35, Epic = 30, Legendary = 13, Mythic = 2 },
		Mythic = { Rare = 15, Epic = 40, Legendary = 35, Mythic = 9.9, Secret = 0.1 },
		Celestial = { Epic = 20, Legendary = 50, Mythic = 28, Secret = 2 },
	} :: { [string]: { [string]: number } },
	-- Every 10th Diamond Roll without a Legendary or better is guaranteed one.
	diamondPity = 10,
	workerBreakWeight = 0.5, -- a worker's break counts half toward roll milestones

	shinyOneIn = 50,
	shinyMultiplier = 1.25,
	rainbowMultiplier = 1.5,
	rainbowCopies = 5, -- the maxed companion plus 4 spare maxed copies
	familyBond = 0.25, -- Olly and Earl both equipped: both bonuses +25%
	maxLevel = 25,
	levelBonus = 0.04, -- each level above 1 adds 4% of the level-1 bonus or work speed
	-- Companion XP from `level` to `level + 1`; a duplicate always adds a whole level.
	xpToNext = function(level: number): number
		return 40 * level * level
	end,
	maxFeedPerRequest = 500, -- gems one feed request may use

	slots = 3,
	slotsAtAscension5 = 4,
	maxWorkers = 2,
	workerCap = 0.30, -- one worker never mines faster than 30% of you
	companionLuckCap = 0.90, -- booster companions add at most +0.9 Gem Luck
	workerRangeStuds = 15,
	workerLuck = 0.5, -- worker finds roll at half your luck
	workerCrit = { chance = 0.10, multiplier = 2 },
	hotCaves = { [4] = true, [12] = true }, -- Lava Salamander's caves
}
