--!strict
-- Shared type definitions for config data and the saved player profile.

export type TierId =
	"Common"
	| "Fool"
	| "Uncommon"
	| "Rare"
	| "Epic"
	| "Legendary"
	| "Mythic"
	| "Exotic"
	| "Divine"
	| "Celestial"

export type Tier = {
	id: TierId,
	rank: number, -- 1 (Common) to 9 (Celestial); Fool's is 0
	name: string,
	badge: string, -- short label shown beside the colour, so tiers read without colour
	color: Color3,
	baseValue: number, -- before the cave multiplier
	luckExponent: number?, -- e in p = min(cap, L^e / X); nil for Common and Fool's
	maxChance: number?, -- cap on p for that tier
	hardnessBonus: number, -- added to the home cave's pickaxe hardness
	xp: number, -- XP per break, before the cave, size and quality multipliers
	pityLimit: number?, -- breaks until this tier is guaranteed; nil = no pity
	dustPerGem: number, -- Gem Dust when ground or shattered (times size and quality)
	polishBase: number, -- Gem Dust per polish attempt before the step multiplier
	variantRowPrisms: number?, -- Prisms for finishing this tier's Variant Book row
}

export type Gem = {
	id: string,
	name: string,
	tier: TierId,
	cave: number, -- home cave, 1 to 12
	value: number, -- sale value at Normal size and Standard quality
	prized: boolean,
	color: Color3,
	look: string,
	modelId: number?, -- nil until final art exists
}

export type FoolsGem = {
	id: string,
	name: string,
	disguise: TierId, -- the tier the reveal pretends to be
	value: number,
	oneIn: number?, -- only the Perfect Forgery has its own odds
	color: Color3,
}

-- The look of the blocker on the ramp into a cave (docs/gdd/08-caves.md, World layout and
-- travel). Placeholders build every theme the same way; the art pass gives each its model.
export type GateTheme =
	"caveInRubble"
	| "rootGate"
	| "crystalWall"
	| "cooledLava"
	| "iceWall"
	| "floodedGate"
	| "brokenTrack"
	| "fungusWall"
	| "chainedBoulder"
	| "voidSeal"
	| "meteorRubble"
	| "runeDoor"

export type Cave = {
	id: number,
	name: string,
	price: number,
	recommendedPickaxe: string,
	valueMultiplier: number,
	topTier: TierId,
	oneIn: { [string]: number }, -- tier id -> base "1 in X" per tier at luck x1
	foolsGems: boolean,
	rockHealth: number, -- layer 1; doubles each layer
	requiresRebirths: number,
	mechanic: string,
	specialNode: string,
	zones: { string }, -- layer 1 zone names
	gateTheme: GateTheme?, -- the blocker into this cave; nil for Cave 1, which has no gate
}

export type Pickaxe = {
	id: string,
	name: string,
	order: number,
	price: number,
	power: number,
	luck: number,
	hardness: number,
	sockets: number,
	enchantSlots: number,
	forgeGems: { [string]: number }, -- gemId -> count
}

-- One gem's page in the collection book. `seen` marks a gem that shattered before it was
-- ever kept (shown grey). `bestKey` is the most valuable copy found; mastery stars come
-- from `found`.
export type BookEntry = {
	found: number,
	seen: boolean?,
	firstFoundAt: number?,
	bestKey: string?,
	mutations: { [string]: boolean }?, -- mutations found on this gem (the Mutation Book's spread goals)
}

-- Where and when a gem key (an exact gem, size, quality and mutation) was first found, and the
-- odds of that find at the time: what a pedestal label shows.
export type FindInfo = {
	cave: number,
	layer: number,
	at: number, -- os.time
	oneIn: number,
}

export type Profile = {
	version: number,
	currency: { cash: number, prisms: number, dust: number, shards: number, rebirthTokens: number },
	level: number,
	xp: number,
	perkPoints: number,
	perks: { [string]: number },
	perkLoadouts: { { [string]: number } }, -- saved loadouts (3 from Rebirth 5)
	perkRespecs: number, -- respecs done (the first is free)
	rebirths: number, -- since the last Ascension
	ascensions: number,
	tokenShop: { [string]: number }, -- token upgrade id -> level (reset by Ascension)
	-- This run (since the last rebirth): best tier rank found and breaks made.
	run: { bestRank: number, breaks: number, startedAt: number },
	bestPickaxe: string, -- best pickaxe ever owned, for Head Start and Swift Climb
	caves: { [string]: { owned: boolean, layers: number } }, -- keyed by tostring(caveId)
	pickaxes: {
		owned: { [string]: boolean },
		equipped: string,
		levels: { [string]: number },
		enchants: { { id: string, level: number } },
		sockets: { string },
		awakened: boolean,
	},
	gear: { helmet: string, backpack: string, gloves: string, boots: string },
	charms: { owned: { [string]: number }, equipped: { string } },
	backpack: { [string]: number },
	storage: { [string]: number },
	storageSize: number,
	locked: { [string]: boolean },
	pedestals: { [string]: string }, -- pedestal slot (tostring) -> gem key on display
	signatureGem: string?, -- gem key; nil means "my rarest find"
	keep: { [string]: number }, -- backpack copies the keep-best rules send to the Vault on sale
	daily: { day: string, breaks: number }, -- breaks so far on this UTC day (Dawnstone)
	book: { [string]: BookEntry }, -- keyed by gem id
	finds: { [string]: FindInfo }, -- keyed by gem key, first copy only
	-- sets: set id -> time done; mutations: mutation id -> time first found (the Mutation Book)
	collection: { masteryPoints: number, sets: { [string]: number }, mutations: { [string]: number } },
	unlocks: { [string]: boolean }, -- one-time unlocks such as "autoSwing"
	secrets: { [string]: number },
	pity: { [string]: number },
	journal: { [string]: boolean },
	companions: { [string]: OwnedCompanion }, -- keyed by companion id; duplicates merge
	equippedCompanions: { string },
	companionIndex: { [string]: { normal: boolean?, shiny: boolean?, rainbow: boolean? } },
	expeditions: { Expedition },
	-- progress: breaks toward milestone rolls (worker breaks add half); banked: unopened rolls;
	-- keep: roll kinds auto-hatch leaves banked for later
	rolls: { progress: number, banked: { [string]: number }, diamondPity: number, keep: { [string]: boolean } },
	geodes: { [string]: number }, -- tostring(cave) -> closed geodes from that cave
	drones: { [string]: { DronePlot } }, -- tostring(cave) -> plots
	decor: { [string]: number }, -- expedition-only finds (Vault decorations)
	wheels: { daysPlayed: number, lastDay: string, streak: number, shieldUsedWeek: string, spins: { [string]: any } },
	quests: { daily: { any }, weekly: { any }, requests: { any }, resetAt: number },
	achievements: { [string]: boolean },
	codes: { [string]: boolean },
	cosmetics: {
		auras: { [string]: boolean },
		aura: string?,
		outfits: { [string]: boolean },
		worn: { [string]: string },
		titles: { [string]: boolean },
		title: string?,
	},
	vault: { theme: string, likes: number, score: number, mode: string }, -- mode: manual, value, rarest
	battlePass: { season: number, xp: number, premium: boolean, claimed: { [string]: boolean } },
	receipts: { [string]: boolean },
	settings: { [string]: any },
	stats: {
		breaks: number,
		cashEarned: number,
		rarestOdds: number,
		playSeconds: number,
		incomePerHour: number, -- recent active income, for offline earnings
		totalRebirths: number, -- every rebirth and Ascension, never reset
		xpEarned: number, -- all XP ever earned
		xpPerHour: number, -- recent XP per hour played (Dream Miner)
		breaksPerHour: number, -- recent breaks per hour played (Dream Miner)
	},
	-- Exploration (milestone 8): Mimic Shards and best challenge times (seconds) by discovery id.
	-- Journal discoveries found are in `journal` (discovery id -> true).
	exploration: { mimicShards: number, challengeBest: { [string]: number } },
	lastLogout: number,
}

export type OwnedCompanion = {
	id: string,
	level: number,
	xp: number,
	shiny: boolean,
	rainbow: boolean,
	spares: number, -- maxed duplicates waiting for Rainbow fusion
}

export type Expedition = {
	companion: string,
	cave: number,
	length: string, -- Config.Expeditions length id
	endsAt: number, -- os.time
}

-- One drone plot. `fuel` is in rolls; `vault` holds the drone's finds until collected;
-- `at` is the time the drone was last caught up to (os.time).
export type DronePlot = {
	drone: string?,
	fuel: number,
	vault: { [string]: number },
	stored: number,
	at: number,
}

-- Derived stats, recomputed by StatService whenever the profile changes.
export type Stats = {
	gemLuck: number, -- L before event (E) and spot (C) multipliers
	sizeLuck: number,
	qualityLuck: number,
	mutationChance: number, -- M: the sum of Mutation Chance bonuses
	power: number,
	swingSeconds: number,
	hardness: number,
	sellBonus: number,
	backpackCapacity: number,
	walkSpeedBonus: number,
	light: number,
	secretChance: number, -- bonus on every secret gem's chance (Riddle Locket, Prospect Echo, Secret Seeker)
	xpBonus: number, -- extra XP share (companions)
	glitchedBonus: number, -- extra Glitched weight share, where Glitched can roll (Void Cat)
	geodeRolls: number, -- rolls per geode
	hotCaveDamage: number, -- extra damage in hot caves (Lava Salamander)
	collectRadius: number, -- share bonus (shown; Auto-Collect arrives later)
	companionLuck: number, -- the companions' part of B, already in gemLuck
	-- Perks (docs/gdd/15-skill-tree.md). Each is the sum of its perks' ranks; see Config.Perks.
	perkLuck: number, -- S, before its cap
	depthLuck: number, -- extra luck per depth layer (Depth Sense, Deep Delver)
	glimmerChance: number,
	foolsSell: number, -- Fool's gems sell for x(1 + this)
	pityReduction: number,
	secondLook: number,
	luckyStreak: number, -- 1 with the Lucky Streak capstone
	lowQualityCut: number,
	giantChance: number,
	prismLuck: number,
	polishBonus: number,
	doubleMutation: number,
	critChance: number,
	holdSteady: number,
	shockwave: number,
	specialNodes: number,
	guardianDamage: number,
	doubleStrike: number,
	pocketChange: number,
	bulkSell: number,
	upgradeDiscount: number,
	grinderDust: number,
	offlineRate: number,
	offlineHours: number,
	appraiserDiscount: number,
	interest: number,
	fuelSaver: number,
	midas: number,
	friendLuck: number,
	dronePlots: number,
	hazardWard: number,
	charmSlots: number,
	pingCooldown: number,
	pingRange: number,
	treasureChance: number,
	eventDuration: number,
	droneSpeed: number,
	companionBond: number,
	layerDiscount: number,
	keys: { [string]: boolean }, -- unlocks from KEY perks
	-- Exploration (milestone 8)
	journalLuck: number, -- +1% Gem Luck per fully discovered cave (already in gemLuck)
	charmStats: { [string]: number }, -- equipped charms' stats (heatImmunity, mushroomStacks, ...)
	hazardSlow: number, -- heat or cold: share of walk and swing speed lost right now
}

-- Where a break happens, for the luck multipliers that depend on the spot.
export type LuckContext = {
	layer: number?,
	spot: ("vein" | "pocket" | "sparkle" | "glimmer")?,
	spots: { string }?, -- several spots at once (a sparkle rock on a vein that glimmers)
	eventMultiplier: number?,
	depthBonus: number?, -- extra luck per layer from perks
}

return {}
