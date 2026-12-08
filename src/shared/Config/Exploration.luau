--!strict
-- Places worth choosing, Mimics, Prospector's Ping, each cave's special node and the cave
-- mechanics (docs/gdd/04-mining-gameplay.md and docs/gdd/08-caves.md). The design leaves most of
-- these numbers open; they come from tools/balance/exploration.py (milestone 8), which checks
-- that they stay small next to plain mining, and are listed in docs/gdd/02-numbers-and-balance.md.

-- A cave's special node: 1 rock in `oneIn` in that cave is one (Geologist +10% a rank;
-- Treasure Nose +15% a rank for the `treasure` ones). Effects:
--   minTier: the find is at least this tier (or the cave's top tier)
--   xp: XP multiplier          value: sale value multiplier       heat: heat a hit adds (Cave 4)
--   thawHits: hits that only thaw it first                         tierSteps/stepChance: the
--   rolled tier may step up this many times, each at stepChance (never past the cave's top)
--   pearlChance: the find becomes the cave's pearl                 rolls: rolls on one break
--   burst/burstHealth: breaks into this many small rocks           cash: cash bonus x the find's value
--   rerollCommon: a Common rerolls once                            health: rock health multiplier
export type SpecialNode = {
	id: string,
	name: string,
	cave: number,
	oneIn: number,
	treasure: boolean?,
	color: Color3,
	minTier: string?,
	xp: number?,
	value: number?,
	heat: number?,
	thawHits: number?,
	tierSteps: number?,
	stepChance: number?,
	pearlChance: number?,
	pearl: string?,
	rolls: number?,
	burst: number?,
	burstHealth: number?,
	cash: number?,
	rerollCommon: boolean?,
	health: number?,
}

local specials: { SpecialNode } = {
	{
		id = "shiny",
		name = "Shiny node",
		cave = 1,
		oneIn = 50,
		minTier = "Uncommon",
		color = Color3.fromRGB(255, 250, 200),
	},
	{ id = "mossy", name = "Mossy node", cave = 2, oneIn = 40, xp = 2, color = Color3.fromRGB(90, 170, 70) },
	{
		id = "lava",
		name = "Lava node",
		cave = 4,
		oneIn = 40,
		value = 2,
		heat = 0.10,
		color = Color3.fromRGB(255, 100, 30),
	},
	{
		id = "frozen",
		name = "Frozen node",
		cave = 5,
		oneIn = 50,
		thawHits = 3,
		tierSteps = 1,
		stepChance = 0.3,
		color = Color3.fromRGB(170, 220, 255),
	},
	{
		id = "clam",
		name = "Clam node",
		cave = 6,
		oneIn = 80,
		treasure = true,
		pearlChance = 0.05,
		pearl = "AbyssPearl",
		color = Color3.fromRGB(240, 220, 230),
	},
	{
		id = "treasureChest",
		name = "Treasure chest",
		cave = 7,
		oneIn = 250,
		treasure = true,
		rolls = 5,
		color = Color3.fromRGB(200, 150, 60),
	},
	{
		id = "spore",
		name = "Spore node",
		cave = 8,
		oneIn = 80,
		burst = 4,
		burstHealth = 0.25,
		color = Color3.fromRGB(150, 255, 190),
	},
	{
		id = "goldPile",
		name = "Gold pile",
		cave = 9,
		oneIn = 40,
		treasure = true,
		cash = 1,
		color = Color3.fromRGB(255, 205, 60),
	},
	{
		id = "rift",
		name = "Rift node",
		cave = 10,
		oneIn = 40,
		rerollCommon = true,
		color = Color3.fromRGB(170, 80, 255),
	},
	{
		id = "meteor",
		name = "Meteor node",
		cave = 11,
		oneIn = 100,
		tierSteps = 2,
		stepChance = 0.1,
		color = Color3.fromRGB(255, 170, 90),
	},
	{
		id = "heart",
		name = "Heart node",
		cave = 12,
		oneIn = 500,
		rolls = 10,
		health = 4,
		color = Color3.fromRGB(255, 60, 80),
	},
}

local specialByCave: { [number]: SpecialNode } = {}
local specialById: { [string]: SpecialNode } = {}
for _, s in specials do
	specialByCave[s.cave] = s
	specialById[s.id] = s
end

return {
	-- Places worth choosing (Mining tab). Luck multipliers are Economy.spotMultipliers.
	vein = {
		perLayer = 1,
		points = { 5, 8 }, -- wall spawn points along the crack
		radiusStuds = 14,
		moveMinutes = 20, -- the vein closes and a new one opens elsewhere in the layer
	},
	glimmer = {
		meanMinutes = 15, -- about 4 an hour while you mine (Rock Reader: +10% a rank)
		seconds = 10,
	},
	pocket = {
		nodes = 10,
		refillMinutes = 60,
		wallHits = 15, -- the wall has this many rocks' worth of its layer's health
	},
	mimic = {
		seconds = 15, -- to catch it
		hopSeconds = 1.5, -- it runs to a new spot this often...
		hopSlow = 0.5, -- ...this much slower after each hit
		hopStuds = 10,
		minTier = "Epic",
		goldenOneIn = 20, -- of the Mimics on deep layers
		goldenFromLayer = 4,
		goldenMinTier = "Legendary",
		shards = 1,
		goldenShards = 2,
		companionShards = 25, -- 25 Mimic Shards make the Mimic companion
	},
	ping = {
		cooldown = 30,
		rangeStuds = 60,
		seconds = 10,
		-- Ping Master per rank: -5 s and +20 studs (perk stats pingCooldown and pingRange)
	},

	specials = specials,
	specialByCave = specialByCave,
	specialById = specialById,

	-- Cave mechanics, by Caves[n].mechanic.
	heat = { fillSeconds = 90, slow = 0.30, coolSeconds = 2 }, -- Cave 4: cool pools empty it
	cold = { fillSeconds = 120, slow = 0.30, warmSeconds = 2 }, -- Cave 5: campfires empty it
	tideSeconds = 120, -- Cave 6: high and low tide swap; veins are open at low tide
	haunted = { everyMinutes = 10, seconds = 60 }, -- Cave 7: haunted lanterns
	minecartSeconds = 4, -- Cave 7: a ride between two stations
	mushroom = { luck = 0.10, seconds = 60, maxStacks = 5, regrowSeconds = 45 }, -- Cave 8
	wake = { perHit = 0.0015, decayPerSecond = 0.004, roarCooldown = 300 }, -- Cave 9 (server-wide)
	gravity = { gravity = 0.35 }, -- Cave 10: gravity-flip rooms (placeholder: low gravity)
	meteorDrop = { everyMinutes = 10, nodes = 5, staySeconds = 120 }, -- Cave 11: extra rocks fall
	heartbeat = { beatSeconds = 1.2, window = 0.18, late = 0.25, damage = 2 }, -- Cave 12
	rocksPerLayer = { [12] = 20 } :: { [number]: number }, -- "few huge nodes"
	nodeScale = { [12] = 1.8 } :: { [number]: number }, -- drawn this much bigger

	-- How often the server checks zones, hidden areas, meters and areas.
	tickSeconds = 0.5,
	rangeStuds = 12, -- how close a Journal item, mushroom or station must be
}
