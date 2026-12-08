--!strict
-- One break's roll: tier ladder, pity and gem pick. The million-break test checks the roll
-- code against Luck.tierProbabilities, which tests in Luck.spec tie to the balance model.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Luck = require(ReplicatedStorage.Shared.Odds.Luck)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local RunTests = require(script.Parent.Parent.RunTests)

local BREAKS = 1_000_000

-- Shares of 5% or more must be within 1% (relative); rarer tiers within 4 standard deviations,
-- since 1% of a 1-in-1,000 share is far below the noise of a million breaks.
local function checkOdds(caveId: number, luck: number, seed: number)
	local rng = Random.new(seed)
	local counts: { [string]: number } = {}
	for _ = 1, BREAKS do
		local tier = Roll.tier(caveId, luck, rng)
		counts[tier] = (counts[tier] or 0) + 1
	end
	local expected = Luck.tierProbabilities(caveId, luck)
	for tier in counts do
		assert(expected[tier] and expected[tier] > 0, `cave {caveId} rolled {tier}, which it cannot drop`)
	end
	for tier, p in expected do
		if p > 0 then
			local observed = (counts[tier] or 0) / BREAKS
			if p >= 0.05 then
				assert(
					math.abs(observed - p) / p < 0.01,
					`cave {caveId} luck {luck} {tier}: expected {p}, got {observed} (over 1%)`
				)
			else
				local sigma = math.sqrt(p * (1 - p) / BREAKS)
				assert(
					math.abs(observed - p) <= 4 * sigma,
					`cave {caveId} luck {luck} {tier}: expected {p}, got {observed} (over 4 sigma)`
				)
			end
		end
	end
end

return function(t: RunTests.T)
	local expect = t.expect

	t.test("1,000,000 breaks in Cave 1 at luck 1 match the config odds", function()
		checkOdds(1, 1, 1)
	end)

	t.test("1,000,000 breaks in Cave 2 at luck 1 match the config odds (with Fool's)", function()
		checkOdds(2, 1, 2)
	end)

	t.test("1,000,000 breaks in Cave 6 at luck 10 match the config odds", function()
		checkOdds(6, 10, 3)
	end)

	t.test("Cave 1 only drops Common, Uncommon and Rare", function()
		local rng = Random.new(4)
		for _ = 1, 20_000 do
			local tier = Roll.tier(1, 250, rng)
			assert(tier == "Common" or tier == "Uncommon" or tier == "Rare", `rolled {tier}`)
		end
	end)

	t.test("pity forces a Rare on the 20th break without one", function()
		local counters = {}
		for i = 1, 19 do
			local tier, forced
			tier, forced, counters = Roll.applyPity(counters, 1, "Common")
			expect.equal(tier, "Common")
			expect.falsy(forced)
			expect.equal(counters.Rare, i)
		end
		local tier, forced, after = Roll.applyPity(counters, 1, "Uncommon")
		expect.equal(tier, "Rare")
		expect.truthy(forced)
		expect.equal(after.Rare, 0)
	end)

	t.test("a natural Rare resets the Rare counter", function()
		local _, forced, after = Roll.applyPity({ Rare = 15 }, 1, "Rare")
		expect.falsy(forced)
		expect.equal(after.Rare, 0)
	end)

	t.test("pity only counts tiers the cave can drop", function()
		local _, _, after = Roll.applyPity({}, 1, "Common")
		expect.equal(after.Rare, 1)
		expect.equal(after.Epic, nil)
		local _, _, deeper = Roll.applyPity({}, 4, "Common")
		expect.equal(deeper.Epic, 1)
	end)

	t.test("pity does not change the counters it was given", function()
		local counters = { Rare = 3 }
		Roll.applyPity(counters, 1, "Common")
		expect.equal(counters.Rare, 3)
	end)

	t.test("every tier a cave drops has at least one gem to pick", function()
		for caveId = 1, #Config.Caves.list do
			for tier in Config.Caves.list[caveId].oneIn do
				local ids = Roll.gemCandidates(caveId, tier)
				assert(#ids > 0, `cave {caveId} has no {tier} gems`)
			end
			assert(#(Roll.gemCandidates(caveId, "Common")) > 0, `cave {caveId} has no Commons`)
		end
	end)

	t.test("gems from the cave above drop at a quarter weight; prized at 0.2", function()
		local ids, weights = Roll.gemCandidates(2, "Common")
		for i, id in ids do
			local gem = Config.Gems.byId[id]
			local share = if gem.cave == 2 then 1 else Config.Caves.deeperDropWeight
			expect.near(weights[i], share * (if gem.prized then Config.Gems.prizedWeight else 1))
		end
	end)

	t.test("gem picks follow their weights", function()
		local rng = Random.new(5)
		local ids, weights = Roll.gemCandidates(2, "Common")
		local total = 0
		for _, w in weights do
			total += w
		end
		local counts: { [string]: number } = {}
		local n = 200_000
		for _ = 1, n do
			local id = Roll.gem(2, "Common", rng)
			counts[id] = (counts[id] or 0) + 1
		end
		for i, id in ids do
			local p = weights[i] / total
			local sigma = math.sqrt(p * (1 - p) / n)
			assert(math.abs((counts[id] or 0) / n - p) <= 4 * sigma, `{id}: expected {p}, got {(counts[id] or 0) / n}`)
		end
	end)

	t.test("Fool's rolls pick a fake, never the Perfect Forgery", function()
		local rng = Random.new(6)
		for _ = 1, 5_000 do
			local id = Roll.gem(2, "Fool", rng)
			expect.truthy(Config.Gems.foolsById[id])
			expect.falsy(id == "PerfectForgery")
		end
	end)
end
