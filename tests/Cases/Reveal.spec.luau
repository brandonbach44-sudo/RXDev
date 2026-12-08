--!strict
-- Celebration levels and gem descriptions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Celebration = require(ReplicatedStorage.Shared.Odds.Celebration)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)
local RunTests = require(script.Parent.Parent.RunTests)

local function plainKey(caveId: number, tier: string): string
	local ids = Roll.gemCandidates(caveId, tier)
	return GemKey.encode(ids[1], Config.Sizes.default, Config.Qualities.default)
end

return function(t: RunTests.T)
	local expect = t.expect

	t.test("a plain Common in Cave 1 is level 0", function()
		local info = GemInfo.describe(plainKey(1, "Common")) :: GemInfo.Info
		expect.equal(Celebration.level(1, 1, info.value, { tier = "Common" }), 0)
	end)

	t.test("a value at a cutoff reaches that level, just below does not", function()
		local cutoffs = Config.Celebration.cutoffs[1][1]
		expect.equal(Celebration.valueLevel(1, 1, cutoffs[1]), 1)
		expect.equal(Celebration.valueLevel(1, 1, cutoffs[1] - 1), 0)
		expect.equal(Celebration.valueLevel(1, 1, cutoffs[3]), 3)
	end)

	t.test("higher luck uses its own bucket (cutoffs never fall as luck rises)", function()
		for caveId = 1, #Config.Caves.list do
			local rows = Config.Celebration.cutoffs[caveId]
			for b = 2, #rows do
				for level = 1, 6 do
					assert(rows[b][level] >= rows[b - 1][level], `cave {caveId} bucket {b} level {level}`)
				end
			end
		end
		local low = Config.Celebration.cutoffs[1][1][1]
		expect.equal(Celebration.valueLevel(1, 1.5, low), 1) -- 1.5 still uses the luck-1 bucket
	end)

	t.test("a Cave 1 Rare celebrates at level 1 or more for a new player", function()
		local info = GemInfo.describe(plainKey(1, "Rare")) :: GemInfo.Info
		assert(Celebration.level(1, 1, info.value, { tier = "Rare" }) >= 1, "Rare should be at least level 1")
	end)

	t.test("trait floors", function()
		expect.equal(Celebration.floor({ size = "Colossal" }), 3)
		expect.equal(Celebration.floor({ size = "Giant" }), 2)
		expect.equal(Celebration.floor({ quality = "Prismatic" }), 2)
		expect.equal(Celebration.floor({ mutations = { "Rainbow" } }), 3)
		expect.equal(Celebration.floor({ prized = true }), 4)
		expect.equal(Celebration.floor({ tier = "Celestial" }), 6)
		expect.equal(Celebration.floor({ perfectForgery = true }), 6)
		expect.equal(Celebration.floor({ size = "Large", quality = "Polished" }), 0)
		expect.equal(Celebration.level(1, 1, 0, { tier = "Divine" }), 5)
	end)

	t.test("GemInfo describes a plain gem from its key", function()
		local ids = Roll.gemCandidates(1, "Uncommon")
		local gem = Config.Gems.byId[ids[1]]
		local info = GemInfo.describe(plainKey(1, "Uncommon")) :: GemInfo.Info
		expect.equal(info.gemId, gem.id)
		expect.equal(info.tier.id, "Uncommon")
		expect.equal(info.value, gem.value)
		expect.equal(info.slots, 1)
		expect.falsy(info.fool)
		expect.equal(info.tier.badge, "U")
	end)

	t.test("GemInfo rejects unknown gems and broken keys", function()
		expect.equal(GemInfo.describe("NotAGem|Normal|Standard|"), nil)
		expect.equal(GemInfo.describe("garbage"), nil)
	end)

	t.test("every tier has a badge, so tiers never rely on colour alone", function()
		for _, tier in Config.Tiers.list do
			assert(type(tier.badge) == "string" and #tier.badge > 0, `{tier.id} has no badge`)
		end
	end)

	t.test("slotsUsed counts every gem in the bag", function()
		local key = plainKey(1, "Common")
		expect.equal(GemInfo.slotsUsed({ [key] = 7 }), 7)
		expect.equal(GemInfo.slotsUsed({}), 0)
	end)
end
