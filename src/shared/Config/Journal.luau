--!strict
-- The Explorer's Journal (docs/gdd/08-caves.md, The Explorer's Journal). Every cave has 25
-- discoveries: 15 zones (3 per layer), 2 hidden areas, 5 Lost Miner's Notes, 1 Golden Duck,
-- 1 easter egg and 1 challenge. Discoveries survive rebirth and Ascension.
-- Layer 1 zones, hidden areas, eggs and challenges are the design's; the rest are placeholders
-- for the art pass. Numbers: tools/balance/exploration.py.
--
-- Discovery ids: "<cave>.zone.<n>", "<cave>.hidden.<n>", "<cave>.note.<n>", "<cave>.duck",
-- "<cave>.egg", "<cave>.challenge". Zone n is on layer ceil(n / 3).
-- The world marks each one (tools/studio/build_caves.luau): Zone and Hidden boxes carry a
-- "Discovery" attribute; notes, ducks and eggs are parts tagged "JournalItem"; a challenge is a
-- "ChallengeStart" and a "ChallengeFinish" part.

export type Kind = "zone" | "hidden" | "note" | "duck" | "egg" | "challenge"

export type Discovery = {
	id: string,
	cave: number,
	kind: Kind,
	index: number,
	name: string,
	layer: number,
	text: string?, -- a note's page, an egg's punchline, a challenge's goal
}

type CaveEntry = {
	zones: { string }, -- 15, three per layer
	hidden: { string },
	notes: { string },
	duck: string,
	egg: string,
	eggText: string,
	challenge: string,
}

local caves: { CaveEntry } = {
	{
		zones = {
			-- In pit order (zone n is on layer ceil(n / 3)): the rim, terraces 2-4, the floor.
			"Crane Yard",
			"First Cut",
			"Sandstone Steps",
			"Pulley Hall",
			"Dusty Store",
			"Timber Run",
			"Waterfall Ledge",
			"Lamp Gallery",
			"Amber Seam",
			"Old Sump",
			"Echo Pit",
			"Foreman's Ledge",
			"Quarry Floor",
			"Bedrock Shelf",
			"Root Cellar",
		},
		hidden = { "The old crane cab", "The room behind the waterfall" }, -- the rim, terrace 3
		notes = {
			"Day one. The quarry gives up quartz like bread. I want what is under it.",
			"The crane men laugh at me. They say the rock ends at the bottom. It never ends.",
			"Found warm air coming out of a crack on the fifth step down. Rock is not warm.",
			"Bought a better pick with my first amber. The stone sings when you hit it right.",
			"I am going down. If you find this, follow the ramp. I left the lamps lit.",
		},
		duck = "A rubber duck on the scaffolding",
		egg = "Duck on the crane hook",
		eggText = "A rubber duck dangles from the crane hook. It squeaks when you poke it.",
		challenge = "Climb the scaffolding tower",
	},
	{
		zones = {
			"Root Maze",
			"Dripping Hall",
			"Glowworm Grotto",
			"Fern Hollow",
			"Puddle Walk",
			"Lichen Wall",
			"Moss Stair",
			"Tangle Bend",
			"Spring Pool",
			"Rootknot Deep",
			"Fungus Bank",
			"Still Water",
			"Green Bedrock",
			"Dark Loam",
			"Old Well",
		},
		hidden = { "A passage behind a curtain of roots", "The frog's sunken cellar" },
		notes = {
			"Moss everywhere. It eats the light from my lamp and gives it back green.",
			"The fool's gold here is cruel. I cheered at a Rare that cracked into glass.",
			"A mushroom spoke to me. I am tired. It did. It asked me a riddle.",
			"The roots go down further than the tunnels. Something drinks from below.",
			"Left the moss behind. The air smells like a thunderstorm and glass.",
		},
		duck = "A duck floating in a puddle",
		egg = "The frog choir",
		eggText = "Stand still for 10 seconds and the frogs start to sing.",
		challenge = "Escape the Root Maze",
	},
	{
		zones = {
			"Echo Hall",
			"Shard Bridge",
			"Prism Chamber",
			"Chime Gallery",
			"Glass Narrows",
			"Violet Hollow",
			"Mirror Pool",
			"Quartz Forest",
			"Singing Ledge",
			"Refraction Deep",
			"Halo Cave",
			"Crystal Throat",
			"Prism Bedrock",
			"Glass Root",
			"Hum Chamber",
		},
		hidden = { "The Prism Chamber vault", "The geode heart" },
		notes = {
			"The crystals hum when I walk past. Five of them sing different notes.",
			"I played them in order by accident. A wall opened. Light poured out.",
			"Cracked a geode as big as my head. Three gems, each better than the last.",
			"Saw myself in a crystal wearing a crown. Must be the lack of sleep.",
			"It is getting warm again. Below the glass, the rock glows red.",
		},
		duck = "A duck frozen inside a crystal",
		egg = "The crown reflection",
		eggText = "The crystal reflects you wearing a crown.",
		challenge = "Cross the Shard Bridge clean",
	},
	{
		zones = {
			"Lava Falls",
			"Forge Ruins",
			"Obsidian Altar",
			"Ash Run",
			"Cinder Hall",
			"Basalt Teeth",
			"Ember Tunnels",
			"Slag Pits",
			"Smoke Gallery",
			"Magma Deep",
			"Glass Shore",
			"Brimstone Hall",
			"Burning Bedrock",
			"Core Vent",
			"The Crucible",
		},
		hidden = { "The obsidian altar", "The sealed forge" },
		notes = {
			"Someone forged here before me. Their anvil is still warm.",
			"The heat slows my arms. I cool my hands in the green pools and dig on.",
			"Lava nodes pay double, but they eat gloves. I am down to one pair.",
			"A cart track crosses the lava. Whoever built it wanted to reach the altar.",
			"Below the fire, everything turns to ice. That makes no sense. I am going.",
		},
		duck = "A duck in a fireproof bucket",
		egg = "The marshmallow stick",
		eggText = "You toast a marshmallow over the lava. Perfectly golden.",
		challenge = "Lava-rock hopping course",
	},
	{
		zones = {
			"Ice Slide",
			"Frozen Lake",
			"Yeti Den",
			"Frost Gallery",
			"Snowdrift Hall",
			"Icicle Run",
			"Blue Hollow",
			"Glacier Stair",
			"Rime Chamber",
			"Frostbite Deep",
			"Hoarfrost Bend",
			"Silent Lake",
			"Permafrost",
			"White Bedrock",
			"The Cold Heart",
		},
		hidden = { "The frozen miner's cave", "The ice cellar" },
		notes = {
			"My breath freezes. My swings slow. Campfires are the only friends here.",
			"Found a miner frozen in the lake. His eyes are open. I swear he blinked.",
			"Frozen nodes need thawing first, but what comes out is worth the wait.",
			"Big footprints. Bigger than mine. They lead toward the den.",
			"There is water below. Salt water. How deep does this sea go?",
		},
		duck = "A duck wearing a scarf",
		egg = "The weekly snowman",
		eggText = "The snowman is wearing a new outfit this week.",
		challenge = "Timed ice slide race",
	},
	{
		zones = {
			"Coral Reef",
			"Shipwreck",
			"Siren's Cove",
			"Kelp Forest",
			"Bubble Hall",
			"Pearl Shoals",
			"Tide Pools",
			"Anchor Deep",
			"Sunken Stair",
			"Abyss Ledge",
			"Wreck Graveyard",
			"Whale Bones",
			"Trench Bedrock",
			"Black Water",
			"The Drowned Door",
		},
		hidden = { "The captain's cabin", "The siren's grotto" },
		notes = {
			"A ship. Down here. Under the mountain. It did not sail here.",
			"The tide comes every two minutes and takes the veins with it.",
			"I found a map piece. The captain tore his map in five.",
			"Clams hold pearls if you are patient. I am not patient.",
			"Past the wreck, old rails lead down. Someone mined here long ago.",
		},
		duck = "A duck in a diving helmet",
		egg = "Message in a bottle",
		eggText = "A message in a bottle. It says: thanks for playing this update!",
		challenge = "Swim the reef rings",
	},
	{
		zones = {
			"Rail Junction",
			"Foreman's Office",
			"Collapsed Shaft",
			"Lantern Row",
			"Ore Chutes",
			"Bunk Room",
			"Switch Yard",
			"Timber Maze",
			"Dead End",
			"Ghost Track",
			"Cave-in Hall",
			"Pump Room",
			"Bottom Station",
			"Last Shift",
			"The Sealed Tunnel",
		},
		hidden = { "The ghost miner's sealed tunnel", "The paymaster's safe" },
		notes = {
			"A whole mining company worked here. Then they all left at once.",
			"The lanterns turn green on their own. Something walks the tracks.",
			'The foreman\'s log ends mid-sentence: "we broke into something."',
			"A ghost asked me to find his pickaxe. I said yes. Was that wise?",
			"Below the last shaft, mushrooms as big as houses glow in the dark.",
		},
		duck = "A duck riding a minecart",
		egg = "The punch clock",
		eggText = "You clock in. Your shift starts now. Forever.",
		challenge = "Minecart time trial",
	},
	{
		zones = {
			"Canopy",
			"Spore Marsh",
			"Glow Garden",
			"Cap Bridge",
			"Mycelium Hall",
			"Puffball Field",
			"Gill Corridor",
			"Bounce Hollow",
			"Rot Pit",
			"Lantern Caps",
			"Spore Deep",
			"Moldwater",
			"Root Network",
			"Fungal Bedrock",
			"The Mother Cap",
		},
		hidden = { "The canopy vein", "The spore cellar" },
		notes = {
			"Ate a glowing mushroom. Felt lucky. Ate five. Felt very lucky.",
			"The mushrooms dance when I wave at them. I waved for an hour.",
			"Spore nodes burst into little rocks. Small, but quick to break.",
			"Bounce pads lead up into the canopy. The best veins grow up there.",
			"I smell smoke and gold below. Something big is sleeping.",
		},
		duck = "A duck under a mushroom cap",
		egg = "The dancing mushrooms",
		eggText = "The mushrooms dance along with you.",
		challenge = "Bounce-pad climb",
	},
	{
		zones = {
			"Gold Hall",
			"Bone Bridge",
			"Dragon's Bed",
			"Coin Slopes",
			"Goblet Gallery",
			"Scale Drifts",
			"Crown Room",
			"Treasure Stair",
			"Old Armory",
			"Hoard Deep",
			"Ember Hollow",
			"Claw Marks",
			"Gold Bedrock",
			"The Tail",
			"Sleeping Throat",
		},
		hidden = { "The dragon's vault", "The knight's tomb" },
		notes = {
			"A dragon. Asleep on a mountain of gold. I am mining very, very quietly.",
			"Every swing makes it stir. I watch its eye and stop when it twitches.",
			"Its vault opens once a day. I take one thing. Only one.",
			"I petted it. I could not help it. It purred. I think.",
			"Behind the dragon the world tears open. The rock floats. I can see stars.",
		},
		duck = "A golden duck in the hoard",
		egg = "Pet the dragon",
		eggText = "You pet the sleeping dragon. It might wake up...",
		challenge = "Sneak across the hoard",
	},
	{
		zones = {
			"Floating Isles",
			"Mirror Hall",
			"Gravity Well",
			"Torn Sky",
			"Static Field",
			"Inverted Hall",
			"Broken Stair",
			"Null Room",
			"Echo Rift",
			"Purple Deep",
			"Fractal Hall",
			"Loose Ground",
			"Void Bedrock",
			"The Seam",
			"Edge of Nothing",
		},
		hidden = { "The Glitch Room", "The unfinished room" },
		notes = {
			"Down became up. I fell onto the ceiling and kept mining.",
			"Gems come out glitched here. Some flicker between colours.",
			"A mirror door shows a room that should not exist.",
			'Found a grey room with a sign: "under construction". Who built this world?',
			"Through the rift: a night sky, and stars falling into a crater.",
		},
		duck = "An upside-down duck",
		egg = "The unfinished room",
		eggText = 'A grey, unfinished room. A sign: "Sorry, still building this one!"',
		challenge = "Gravity-flip parkour",
	},
	{
		zones = {
			"Impact Basin",
			"Observatory",
			"Star Garden",
			"Crater Rim",
			"Comet Tail",
			"Stardust Hall",
			"Shooting Range",
			"Glass Plains",
			"Moon Pool",
			"Meteor Deep",
			"Nebula Hall",
			"Cold Fire",
			"Star Bedrock",
			"The Fallen",
			"Sky Root",
		},
		hidden = { "The observatory dome", "The satellite crash site" },
		notes = {
			"The stars fall here every few minutes. Each one leaves a rock to mine.",
			"An observatory, deep underground. The telescope points down.",
			"Lined up the constellations. The dome opened onto a single star.",
			"A crashed satellite beeps when I stand near it. It is not from our world.",
			"Below the crater, a heartbeat. I can feel it in the rock. I am close.",
		},
		duck = "A duck in a space helmet",
		egg = "The beeping satellite",
		eggText = "The satellite beeps at you. Beep. Beep. Beep.",
		challenge = "Meteor-dodge run",
	},
	{
		zones = {
			"Vein Arteries",
			"Pulse Chamber",
			"The Heart",
			"Red Gallery",
			"Beat Hall",
			"Warm Stone",
			"Core Tunnels",
			"Valve Room",
			"Gold Vein",
			"Heart Deep",
			"Rhythm Stair",
			"Blood Glass",
			"Core Bedrock",
			"The Innermost",
			"First Miner's Rest",
		},
		hidden = { "The innermost chamber", "The First Miner's camp" },
		notes = {
			"The Heartstone. It beats. Mining in time with it doubles every strike.",
			"Few nodes here, and huge. Each one is a year of quarry work.",
			"I see now why the rock never ends. The world grows from here.",
			"I will rest here. Someone else will come. Maybe you.",
			"To whoever reads this: the luck was never in the rock. It was in going deeper.",
		},
		duck = "A duck on the First Miner's statue",
		egg = "The First Miner's statue",
		eggText = "The First Miner's statue. His last note rests at its feet.",
		challenge = "Reach the Heart on the beat",
	},
}

local list: { Discovery } = {}
local byId: { [string]: Discovery } = {}
local byCave: { [number]: { Discovery } } = {}

local function add(d: Discovery)
	table.insert(list, d)
	byId[d.id] = d
	byCave[d.cave] = byCave[d.cave] or {}
	table.insert(byCave[d.cave], d)
end

-- Hidden area n sits on layer 1 (n = 1) or layer 3 (n = 2); notes go one per layer, the fifth on
-- layer 1; the duck, egg and challenge are on layer 1.
for cave, entry in caves do
	for i, name in entry.zones do
		add({ id = `{cave}.zone.{i}`, cave = cave, kind = "zone", index = i, name = name, layer = math.ceil(i / 3) })
	end
	for i, name in entry.hidden do
		add({
			id = `{cave}.hidden.{i}`,
			cave = cave,
			kind = "hidden",
			index = i,
			name = name,
			layer = if i == 1 then 1 else 3,
		})
	end
	for i, text in entry.notes do
		add({
			id = `{cave}.note.{i}`,
			cave = cave,
			kind = "note",
			index = i,
			name = `Lost Miner's Note {(cave - 1) * 5 + i}`,
			layer = if i <= 4 then i + 1 else 1,
			text = text,
		})
	end
	add({ id = `{cave}.duck`, cave = cave, kind = "duck", index = 1, name = entry.duck, layer = 1 })
	add({ id = `{cave}.egg`, cave = cave, kind = "egg", index = 1, name = entry.egg, layer = 1, text = entry.eggText })
	add({
		id = `{cave}.challenge`,
		cave = cave,
		kind = "challenge",
		index = 1,
		name = entry.challenge,
		layer = 1,
		text = "Reach the finish before the time runs out.",
	})
end

return {
	list = list,
	byId = byId,
	byCave = byCave,
	perCave = 25,
	fullCaveGemLuck = 0.01, -- fully discovering a cave: +1% Gem Luck, permanently
	rewards = {
		zonePrisms = 25,
		notePrisms = 10,
		hiddenRolls = 3, -- a hidden area's chest: bonus rolls on the cave's table...
		hiddenLuck = 1.25, -- ...at x1.25 Gem Luck
		duckTrophy = "DuckTrophy", -- decor id, one per duck
		duckHunterTitle = "Duck Hunter", -- all 12 ducks: the title and the Golden Duck companion
		duckCompanion = "GoldenDuck",
		notesTitle = "Lore Keeper", -- all 60 notes: the title and a lantern cosmetic
		notesOutfit = "MinersLantern",
	},
	challengeSeconds = 90,
	kindNames = {
		zone = "Zones",
		hidden = "Hidden areas",
		note = "Lost Miner's Notes",
		duck = "Golden Duck",
		egg = "Easter egg",
		challenge = "Challenge",
	},
}
