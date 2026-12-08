--!strict
-- A new player's profile. ProfileStore copies this for new players, and Reconcile fills any
-- missing keys from it when a saved profile is loaded.
-- Dictionaries that look like arrays (caves, claimed tiers) use string keys so they save as JSON.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Config = require(ReplicatedStorage.Shared.Config)
local Migrations = require(script.Parent.Migrations)

local Template = {}

function Template.new(): Types.Profile
	local startingPickaxe = Config.Pickaxes.starting
	local gear = Config.Gear.starting
	return {
		version = Migrations.currentVersion,
		currency = { cash = 0, prisms = 0, dust = 0, shards = 0, rebirthTokens = 0 },
		level = 1,
		xp = 0,
		perkPoints = 0,
		perks = {},
		perkLoadouts = {},
		perkRespecs = 0,
		rebirths = 0,
		ascensions = 0,
		tokenShop = {},
		run = { bestRank = 0, breaks = 0, startedAt = 0 },
		bestPickaxe = startingPickaxe,
		caves = { ["1"] = { owned = true, layers = 1 } },
		pickaxes = {
			owned = { [startingPickaxe] = true },
			equipped = startingPickaxe,
			levels = { [startingPickaxe] = 0 },
			enchants = {},
			sockets = {},
			awakened = false,
		},
		gear = { helmet = gear.helmet, backpack = gear.backpack, gloves = gear.gloves, boots = gear.boots },
		charms = { owned = {}, equipped = {} },
		backpack = {},
		storage = {},
		storageSize = Config.Economy.vault.storageStart,
		locked = {},
		pedestals = {},
		book = {},
		finds = {},
		collection = { masteryPoints = 0, sets = {}, mutations = {} },
		keep = {},
		daily = { day = "", breaks = 0 },
		unlocks = {},
		secrets = {},
		pity = {},
		journal = {},
		companions = {},
		equippedCompanions = {},
		companionIndex = {},
		expeditions = {},
		rolls = { progress = 0, banked = {}, diamondPity = 0, keep = {} },
		geodes = {},
		drones = {},
		decor = {},
		wheels = { daysPlayed = 0, lastDay = "", streak = 0, shieldUsedWeek = "", spins = {} },
		quests = { daily = {}, weekly = {}, requests = {}, resetAt = 0 },
		achievements = {},
		codes = {},
		cosmetics = { auras = {}, outfits = {}, worn = {}, titles = {} },
		vault = { theme = "default", likes = 0, score = 0, mode = "manual" },
		battlePass = { season = 0, xp = 0, premium = false, claimed = {} },
		receipts = {},
		settings = {},
		stats = {
			breaks = 0,
			cashEarned = 0,
			rarestOdds = 0,
			playSeconds = 0,
			incomePerHour = 0,
			totalRebirths = 0,
			xpEarned = 0,
			xpPerHour = 0,
			breaksPerHour = 0,
		},
		exploration = { mimicShards = 0, challengeBest = {} },
		lastLogout = 0,
	}
end

return Template
