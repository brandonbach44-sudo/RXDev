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
	perkLoadouts: { { [string]: number } },
	rebirths: number,
	ascensions: number,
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
	companions: { [string]: any },
	equippedCompanions: { string },
	expeditions: { any },
	rolls: { progress: number, banked: { [string]: number }, diamondPity: number },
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
	stats: { breaks: number, cashEarned: number, rarestOdds: number, playSeconds: number },
	lastLogout: number,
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
}

-- Where a break happens, for the luck multipliers that depend on the spot.
export type LuckContext = {
	layer: number?,
	spot: ("vein" | "pocket" | "sparkle" | "glimmer")?,
	eventMultiplier: number?,
}

return {}
