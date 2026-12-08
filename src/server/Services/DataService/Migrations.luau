--!strict
-- Profile schema migrations. Each step upgrades a profile from version n - 1 to version n.
-- To change the save format: add a step, bump currentVersion, update Template, and add a
-- test in tests/Cases that migrates a copy of the old shape.
--
-- Migrations run before Reconcile, so a step sees the profile exactly as it was saved.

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
}

Migrations.currentVersion = 2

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
