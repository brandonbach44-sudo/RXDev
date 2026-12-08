--!strict
-- Profile schema migrations. Each step upgrades a profile from version n - 1 to version n.
-- To change the save format: add a step, bump currentVersion, update Template, and add a
-- test in tests/Cases that migrates a copy of the old shape.
--
-- Migrations run before Reconcile, so a step sees the profile exactly as it was saved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Migrations = {}

local steps: { [number]: (data: { [string]: any }) -> () } = {
	-- 0 -> 1: profiles saved before versioning existed. None were ever shipped, so there is
	-- nothing to move; the step only stamps the version.
	[1] = function(_data) end,
	-- 1 -> 2 (milestone 3): one-time unlocks such as Auto-Swing.
	[2] = function(data)
		if type(data.unlocks) ~= "table" then
			data.unlocks = {}
		end
	end,
	-- 2 -> 3 (milestone 4): collection book, Vault storage and pedestals.
	[3] = function(data)
		data.finds = if type(data.finds) == "table" then data.finds else {}
		data.collection = if type(data.collection) == "table" then data.collection else { masteryPoints = 0, sets = {} }
		data.keep = if type(data.keep) == "table" then data.keep else {}
		local start = Config.Economy.vault.storageStart
		if type(data.storageSize) ~= "number" or data.storageSize < start then
			data.storageSize = start
		end
		-- Pedestals were an empty list; they are now keyed by slot.
		if type(data.pedestals) ~= "table" or #data.pedestals > 0 then
			data.pedestals = {}
		end
		if type(data.vault) == "table" and data.vault.mode == nil then
			data.vault.mode = "manual"
		end
	end,
	-- 3 -> 4 (milestone 5): daily break count and the Mutation Book.
	[4] = function(data)
		if type(data.daily) ~= "table" then
			data.daily = { day = "", breaks = 0 }
		end
		if type(data.collection) == "table" and type(data.collection.mutations) ~= "table" then
			data.collection.mutations = {}
		end
	end,
	-- 4 -> 5 (milestone 6): companions keyed by id, the companion index, roll keep-list,
	-- geodes, drones, expedition finds and remembered income for offline earnings.
	[5] = function(data)
		local function ensure(key: string)
			if type(data[key]) ~= "table" then
				data[key] = {}
			end
		end
		for _, key in { "companions", "companionIndex", "geodes", "drones", "decor", "expeditions" } do
			ensure(key)
		end
		if type(data.equippedCompanions) ~= "table" then
			data.equippedCompanions = {}
		end
		if type(data.rolls) ~= "table" then
			data.rolls = { progress = 0, banked = {}, diamondPity = 0 }
		end
		if type(data.rolls.keep) ~= "table" then
			data.rolls.keep = {}
		end
		if type(data.stats) == "table" and type(data.stats.incomePerHour) ~= "number" then
			data.stats.incomePerHour = 0
		end
	end,
	-- Milestone 6: milestone 5 banked first-mutation companion rolls under "FirstMutation",
	-- which is not a roll kind; they become the roll kind they pay (a Gold Roll each).
	[6] = function(data)
		local banked = type(data.rolls) == "table" and data.rolls.banked
		if type(banked) == "table" and type(banked.FirstMutation) == "number" then
			local kind = Config.Collection.firstMutationRoll
			banked[kind] = (banked[kind] or 0) + banked.FirstMutation
			banked.FirstMutation = nil
		end
	end,
	-- 6 -> 7 (milestone 7): perks, rebirth and the token shop. The best pickaxe ever owned is
	-- the best one owned now; this run starts now.
	[7] = function(data)
		if type(data.tokenShop) ~= "table" then
			data.tokenShop = {}
		end
		if type(data.perkRespecs) ~= "number" then
			data.perkRespecs = 0
		end
		if type(data.run) ~= "table" then
			data.run = { bestRank = 0, breaks = 0, startedAt = 0 }
		end
		local best, bestOrder = Config.Pickaxes.starting, 0
		local owned = type(data.pickaxes) == "table" and data.pickaxes.owned
		if type(owned) == "table" then
			for id in owned do
				local pickaxe = Config.Pickaxes.byId[id]
				if pickaxe and pickaxe.order > bestOrder then
					best, bestOrder = id, pickaxe.order
				end
			end
		end
		if type(data.bestPickaxe) ~= "string" then
			data.bestPickaxe = best
		end
		if type(data.stats) == "table" then
			if type(data.stats.totalRebirths) ~= "number" then
				data.stats.totalRebirths = (type(data.rebirths) == "number" and data.rebirths or 0)
			end
			for _, key in { "xpEarned", "xpPerHour", "breaksPerHour" } do
				if type(data.stats[key]) ~= "number" then
					data.stats[key] = 0
				end
			end
		end
	end,
	-- 7 -> 8 (milestone 8): exploration data (Mimic Shards, challenge times). Journal ids
	-- were never written before, so the old journal table is kept as it is.
	[8] = function(data)
		if type(data.exploration) ~= "table" then
			data.exploration = { mimicShards = 0, challengeBest = {} }
		end
		if type(data.journal) ~= "table" then
			data.journal = {}
		end
	end,
}

Migrations.currentVersion = 8

-- Upgrades data in place. Returns the version it started from.
-- Errors on a profile newer than this server knows, so an old server never damages new data.
function Migrations.migrate(data: { [string]: any }): number
	local from = if type(data.version) == "number" then data.version else 0
	assert(
		from <= Migrations.currentVersion,
		`profile version {from} is newer than this server's {Migrations.currentVersion}`
	)
	for version = from + 1, Migrations.currentVersion do
		steps[version](data)
		data.version = version
	end
	return from
end

return Migrations
