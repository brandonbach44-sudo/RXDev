--!strict
-- The 98 real gems and 13 Fool's gems. Source: docs/gdd/05-gems.md and tools/balance/gems.py.
-- Value is derived, never typed in: tier base x home cave multiplier, x5 for Prized gems
-- (docs/gdd/02-numbers-and-balance.md). Colours are placeholder art taken from each gem's look.
local Types = require(script.Parent.Parent.Types)
local Tiers = require(script.Parent.Tiers)
local Caves = require(script.Parent.Caves)

type Gem = Types.Gem
type FoolsGem = Types.FoolsGem

local PRIZED_VALUE_MULTIPLIER = 5
local PRIZED_WEIGHT = 0.2 -- a Prized gem is 5 times rarer than its tier-mates

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- name, tier, home cave, colour, look, prized
type Row = { any }
local rows: { Row } = {
	-- 1 Sunlit Quarry
	{ "Quartz", "Common", 1, rgb(240, 240, 245), "Clear white point" },
	{ "Calcite", "Common", 1, rgb(245, 190, 140), "Pale orange chunk" },
	{ "Agate", "Common", 1, rgb(200, 170, 130), "Tan bands" },
	{ "Tiger's Eye", "Common", 1, rgb(190, 140, 40), "Gold stripes" },
	{ "Amethyst", "Uncommon", 1, rgb(150, 90, 200), "Purple cluster" },
	{ "Citrine", "Uncommon", 1, rgb(240, 190, 60), "Honey yellow" },
	{ "Topaz", "Rare", 1, rgb(120, 200, 245), "Sky blue cut" },
	-- 2 Mossy Tunnels
	{ "Jasper", "Common", 2, rgb(170, 60, 45), "Brick red" },
	{ "Hematite", "Common", 2, rgb(130, 130, 140), "Mirror grey" },
	{ "Peridot", "Uncommon", 2, rgb(170, 220, 60), "Lime green" },
	{ "Malachite", "Uncommon", 2, rgb(30, 150, 90), "Swirled green" },
	{ "Moonstone", "Rare", 2, rgb(200, 220, 245), "Milky blue glow" },
	{ "Aquamarine", "Rare", 2, rgb(90, 200, 220), "Sea blue" },
	-- 3 Crystal Caverns
	{ "Fluorite", "Common", 3, rgb(140, 110, 190), "Purple-green layers" },
	{ "Selenite", "Common", 3, rgb(235, 235, 225), "Frosted wand" },
	{ "Garnet", "Uncommon", 3, rgb(140, 20, 35), "Deep red" },
	{ "Lapis Lazuli", "Uncommon", 3, rgb(35, 60, 150), "Navy, gold flecks" },
	{ "Opal", "Rare", 3, rgb(230, 220, 240), "Rainbow flash" },
	{ "Iolite", "Rare", 3, rgb(100, 100, 210), "Violet-blue" },
	{ "Sapphire", "Epic", 3, rgb(30, 70, 200), "Royal blue cut" },
	{ "Prism Quartz", "Epic", 3, rgb(225, 240, 255), "Clear with rainbow core", true },
	-- 4 Magma Veins
	{ "Obsidian", "Common", 4, rgb(30, 25, 35), "Glossy black" },
	{ "Basalt Glass", "Common", 4, rgb(60, 45, 40), "Dark with orange cracks" },
	{ "Carnelian", "Uncommon", 4, rgb(220, 80, 40), "Orange-red" },
	{ "Fire Agate", "Uncommon", 4, rgb(170, 100, 50), "Bronze shimmer" },
	{ "Sunstone", "Rare", 4, rgb(220, 120, 70), "Copper glitter" },
	{ "Ruby", "Epic", 4, rgb(210, 20, 50), "Cherry red cut" },
	{ "Spinel", "Epic", 4, rgb(255, 60, 160), "Hot pink", true },
	{ "Magmaheart", "Legendary", 4, rgb(255, 100, 20), "Glowing lava core" },
	-- 5 Frostbite Depths
	{ "Ice Quartz", "Common", 5, rgb(200, 235, 255), "Icy shard" },
	{ "Blue Lace Agate", "Uncommon", 5, rgb(160, 200, 235), "Pale blue lace" },
	{ "Kyanite", "Rare", 5, rgb(50, 110, 200), "Blue blades" },
	{ "Zircon", "Rare", 5, rgb(220, 245, 255), "Icy brilliance", true },
	{ "Tanzanite", "Epic", 5, rgb(90, 70, 200), "Blue-violet" },
	{ "Diamond", "Legendary", 5, rgb(245, 250, 255), "Classic white brilliant" },
	{ "Glacier Pearl", "Legendary", 5, rgb(225, 240, 250), "Frosted pearl", true },
	-- 6 Sunken Grotto
	{ "Coral Stone", "Common", 6, rgb(250, 140, 150), "Pink branches" },
	{ "Turquoise", "Uncommon", 6, rgb(60, 200, 190), "Teal with veins" },
	{ "Tourmaline", "Rare", 6, rgb(230, 120, 160), "Pink-green bicolour" },
	{ "Emerald", "Epic", 6, rgb(20, 160, 80), "Deep green step cut" },
	{ "Abyss Pearl", "Epic", 6, rgb(40, 40, 55), "Black pearl", true },
	{ "Black Opal", "Legendary", 6, rgb(40, 40, 70), "Dark with colour fire" },
	{ "Paraiba Tourmaline", "Legendary", 6, rgb(0, 230, 220), "Neon teal", true },
	-- 7 Abandoned Mineshaft
	{ "Bloodstone", "Common", 7, rgb(40, 90, 50), "Green, red flecks" },
	{ "Smoky Quartz", "Uncommon", 7, rgb(120, 95, 75), "Brown haze" },
	{ "Chrysoberyl", "Rare", 7, rgb(220, 200, 70), "Cat's-eye yellow" },
	{ "Alexandrite", "Epic", 7, rgb(60, 140, 110), "Shifts green to red" },
	{ "Imperial Topaz", "Epic", 7, rgb(250, 170, 90), "Peach-gold", true },
	{ "Demantoid", "Legendary", 7, rgb(90, 200, 60), "Fiery green" },
	{ "Painite", "Mythic", 7, rgb(170, 60, 30), "Dark orange-red" },
	{ "Ghostlight", "Mythic", 7, rgb(220, 240, 200), "Pale lantern glow", true },
	-- 8 Fungal Hollow
	{ "Glowcap Crystal", "Common", 8, rgb(120, 255, 120), "Bioluminescent green" },
	{ "Prehnite", "Uncommon", 8, rgb(190, 235, 190), "Soft mint" },
	{ "Sporeglass", "Rare", 8, rgb(200, 230, 170), "Floating spore specks" },
	{ "Jadeite", "Epic", 8, rgb(60, 170, 90), "Leaf green" },
	{ "Imperial Jade", "Legendary", 8, rgb(0, 160, 90), "Glassy emerald green" },
	{ "Red Beryl", "Mythic", 8, rgb(210, 30, 90), "Raspberry red" },
	{ "Benitoite", "Mythic", 8, rgb(40, 100, 255), "Electric blue", true },
	-- 9 Dragon's Hoard
	{ "Ember Shard", "Common", 9, rgb(240, 110, 30), "Smouldering orange" },
	{ "Gold Nugget", "Uncommon", 9, rgb(240, 200, 50), "Lumpy gold" },
	{ "Fire Opal", "Rare", 9, rgb(255, 120, 40), "Orange flame play" },
	{ "Dragonscale Ruby", "Epic", 9, rgb(190, 20, 30), "Scaled red" },
	{ "Padparadscha", "Legendary", 9, rgb(255, 140, 120), "Sunset pink-orange" },
	{ "Musgravite", "Mythic", 9, rgb(130, 115, 150), "Grey-violet" },
	{ "Dragon's Eye", "Exotic", 9, rgb(255, 170, 30), "Slit-pupil amber orb" },
	{ "Emberheart", "Exotic", 9, rgb(255, 70, 20), "Beating flame core", true },
	-- 10 Void Rift
	{ "Void Pebble", "Common", 10, rgb(25, 20, 35), "Matte black, purple rim" },
	{ "Shadow Quartz", "Uncommon", 10, rgb(80, 75, 95), "Smoke inside" },
	{ "Nullstone", "Rare", 10, rgb(15, 15, 20), "Absorbs light" },
	{ "Riftglass", "Epic", 10, rgb(150, 60, 220), "Cracked, glitch edges" },
	{ "Eclipse Diamond", "Legendary", 10, rgb(30, 30, 40), "Black diamond, bright ring" },
	{ "Taaffeite", "Mythic", 10, rgb(200, 150, 190), "Mauve" },
	{ "Grandidierite", "Mythic", 10, rgb(80, 190, 170), "Blue-green", true },
	{ "Voidglass", "Exotic", 10, rgb(50, 20, 90), "Starfield inside" },
	{ "Stormglass", "Exotic", 10, rgb(150, 180, 255), "Lightning inside", true },
	-- 11 Skyfall Crater
	{ "Meteorite Chip", "Common", 11, rgb(100, 90, 85), "Pitted iron" },
	{ "Moldavite", "Uncommon", 11, rgb(80, 130, 50), "Bottle green, wrinkled" },
	{ "Tektite", "Rare", 11, rgb(30, 25, 25), "Black teardrop" },
	{ "Starlight Sapphire", "Epic", 11, rgb(70, 90, 210), "Six-ray star" },
	{ "Comet Diamond", "Legendary", 11, rgb(210, 240, 255), "Icy tail trail" },
	{ "Nebula Opal", "Mythic", 11, rgb(120, 60, 180), "Swirling galaxy" },
	{ "Starfall Shard", "Exotic", 11, rgb(255, 245, 180), "Falling-star sparkle" },
	{ "Frostmoon Pearl", "Exotic", 11, rgb(240, 245, 255), "Moon-white glow", true },
	{ "Sunstone Crown", "Divine", 11, rgb(255, 210, 80), "Crown of gold crystal" },
	{ "Aurora Prism", "Divine", 11, rgb(120, 255, 200), "Shifting aurora", true },
	-- 12 Heartstone Core
	{ "Core Ember", "Common", 12, rgb(255, 240, 220), "White-hot chunk" },
	{ "Magma Pearl", "Uncommon", 12, rgb(255, 130, 40), "Glowing orange pearl" },
	{ "Primal Garnet", "Rare", 12, rgb(120, 10, 20), "Ancient deep red" },
	{ "Worldroot Emerald", "Epic", 12, rgb(30, 140, 60), "Roots inside" },
	{ "Titan's Diamond", "Legendary", 12, rgb(250, 250, 255), "Huge brilliant" },
	{ "Ancient Painite", "Mythic", 12, rgb(190, 90, 40), "Fossil glow" },
	{ "Leviathan Scale", "Exotic", 12, rgb(80, 200, 210), "Iridescent scale" },
	{ "Phoenix Tear", "Divine", 12, rgb(255, 90, 40), "Flame droplet" },
	{ "Titan's Core", "Divine", 12, rgb(255, 200, 150), "Pulsing orb" },
	{ "Leviathan Pearl", "Divine", 12, rgb(40, 120, 200), "Ocean in a pearl", true },
	{ "Heartstone of the Deep", "Celestial", 12, rgb(255, 40, 90), "Beating heart crystal" },
	{ "Genesis Crystal", "Celestial", 12, rgb(255, 255, 230), "Swirling creation light" },
	{ "The Last Star", "Celestial", 12, rgb(255, 250, 200), "A tiny star" },
}

-- "Tiger's Eye" -> "TigersEye". Ids never contain "|" or "+", which gem keys use as separators.
local function toId(name: string): string
	return (string.gsub(name, "[^%w]", ""))
end

local list: { Gem } = {}
local byId: { [string]: Gem } = {}
for _, row in rows do
	local name: string, tierId: Types.TierId, caveId: number = row[1], row[2], row[3]
	local prized = row[6] == true
	local gem: Gem = {
		id = toId(name),
		name = name,
		tier = tierId,
		cave = caveId,
		value = Tiers.byId[tierId].baseValue * Caves.list[caveId].valueMultiplier * (if prized
			then PRIZED_VALUE_MULTIPLIER
			else 1),
		prized = prized,
		color = row[4],
		look = row[5],
		modelId = nil,
	}
	table.insert(list, gem)
	byId[gem.id] = gem
end

-- Fool's gems: from Cave 2 on, 1 in 12 of the breaks that miss every ladder tier.
-- They sell for a flat 10 (tools/balance FOOL_VALUE). The Perfect Forgery is the one
-- that pays: 1 in 1,000,000, worth 1,000,000.
local foolRows: { { any } } = {
	{ "Glass Ruby", "Epic", rgb(230, 60, 80) },
	{ "Pyrite", "Rare", rgb(210, 180, 70) },
	{ "Cubic Zirconia", "Legendary", rgb(245, 245, 255) },
	{ "Dyed Quartz", "Uncommon", rgb(120, 200, 120) },
	{ "Painted Pebble", "Common", rgb(160, 160, 160) },
	{ "Paste Diamond", "Legendary", rgb(235, 240, 250) },
	{ "Sugar Crystal", "Rare", rgb(250, 250, 240) },
	{ "Resin Amber", "Epic", rgb(230, 150, 40) },
	{ "Bottle-Glass Emerald", "Epic", rgb(40, 160, 80) },
	{ "Mica Flake", "Uncommon", rgb(190, 180, 160) },
	{ "Rock Candy", "Mythic", rgb(255, 150, 200) },
	{ "Rusty Bolt", "Divine", rgb(150, 80, 40) },
}

local fools: { FoolsGem } = {}
for _, row in foolRows do
	table.insert(fools, {
		id = toId(row[1]),
		name = row[1],
		disguise = row[2],
		value = Tiers.fool.baseValue,
		color = row[3],
	})
end
table.insert(fools, {
	id = "PerfectForgery",
	name = "Perfect Forgery",
	disguise = "Legendary",
	value = 1_000_000,
	oneIn = 1_000_000,
	color = rgb(255, 255, 255),
})

local foolsById: { [string]: FoolsGem } = {}
for _, f in fools do
	foolsById[f.id] = f
end

-- gems[cave][tier] = gems native to that cave and tier
local byCaveTier: { [number]: { [string]: { Gem } } } = {}
for _, gem in list do
	local cave = byCaveTier[gem.cave] or {}
	byCaveTier[gem.cave] = cave
	local bucket = cave[gem.tier] or {}
	cave[gem.tier] = bucket
	table.insert(bucket, gem)
end

return {
	list = list,
	byId = byId,
	byCaveTier = byCaveTier,
	fools = fools,
	foolsById = foolsById,
	prizedWeight = PRIZED_WEIGHT,
	prizedValueMultiplier = PRIZED_VALUE_MULTIPLIER,
	toId = toId,
}
