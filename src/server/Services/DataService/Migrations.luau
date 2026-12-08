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
}

Migrations.currentVersion = 4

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
