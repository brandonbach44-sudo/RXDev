--!strict
-- Companion expeditions. Source: docs/gdd/11-companions-and-rolls.md (Expeditions) with the
-- numbers set in tools/balance/companions.py (docs/gdd/02-numbers-and-balance.md).
-- A spare companion goes to any cave you own and brings back gem rolls from that cave at half
-- your Gem Luck, times its rarity and level; longer trips add geodes, a companion roll and
-- (8 hours) a chance at an expedition-only find.

export type Length = {
	id: string,
	name: string,
	seconds: number,
	rolls: number,
	dust: number,
	geodes: number,
	rollChance: number,
	rollKind: string?,
	findChance: number,
}

local lengths: { Length } = {
	{ id = "1h", name = "1 hour", seconds = 3600, rolls = 8, dust = 20, geodes = 0, rollChance = 0, findChance = 0 },
	{
		id = "4h",
		name = "4 hours",
		seconds = 4 * 3600,
		rolls = 25,
		dust = 60,
		geodes = 1,
		rollChance = 0.25,
		rollKind = "Iron",
		findChance = 0,
	},
	{
		id = "8h",
		name = "8 hours",
		seconds = 8 * 3600,
		rolls = 45,
		dust = 100,
		geodes = 2,
		rollChance = 0.70,
		rollKind = "Gold",
		findChance = 0.02,
	},
}

local byId: { [string]: Length } = {}
for _, length in lengths do
	byId[length.id] = length
end

return {
	lengths = lengths,
	byId = byId,
	luck = 0.5, -- finds roll at half your Gem Luck
	-- More gems from rarer companions; the companion's level multiplies this too.
	rarityMultiplier = {
		Common = 1.0,
		Uncommon = 1.15,
		Rare = 1.3,
		Epic = 1.5,
		Legendary = 1.75,
		Mythic = 2.0,
		Secret = 2.25,
		Unique = 2.5,
	} :: { [string]: number },
	slots = 2,
	slotAtRebirths = 5, -- a third slot
	slotAtAscensions = 1, -- a fourth slot
	-- Expedition-only finds: Vault decorations (shown in the Vault from milestone 10).
	finds = { "OldLantern", "MinersMap", "AmmoniteFossil", "RustyHelmet", "TornJournalPage" },
}
