--!strict
-- Luck formulas. Expected values come from tools/balance/sim3.py (tier_probs, rebirth_mult),
-- so the game's maths and the balance model are checked against each other.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Luck = require(ReplicatedStorage.Shared.Odds.Luck)
local Config = require(ReplicatedStorage.Shared.Config)

local function parts(overrides: { [string]: number }?): Luck.LuckParts
	local p: any = { gear = 0, perks = 0, boosts = 0, rebirths = 0, ascensions = 0, streakDays = 0 }
	if overrides then
		for k, v in overrides do
			p[k] = v
		end
	end
	return p
end

local RunTests = require(script.Parent.Parent.RunTests)

return function(t: RunTests.T)
	local expect = t.expect

	-- R matches the Numbers and Balance table.
	t.test("rebirth multiplier matches the balance model", function()
		expect.near(Luck.rebirthMultiplier(0, 0), 1)
		expect.near(Luck.rebirthMultiplier(1, 0), 1.25)
		expect.near(Luck.rebirthMultiplier(5, 0), 1.981894, 1e-6)
		expect.near(Luck.rebirthMultiplier(10, 0), 2.769864, 1e-6)
		expect.near(Luck.rebirthMultiplier(25, 0), 4.856462, 1e-6)
		expect.near(Luck.rebirthMultiplier(1, 5), 5.9375)
		expect.near(Luck.rebirthMultiplier(1, 10), 10.625)
	end)

	-- A brand-new player has Gem Luck 1.
	t.test("new player has Gem Luck 1", function()
		expect.near(Luck.gemLuck(parts()), 1)
	end)

	-- (1 + G + S + B) * R: gear, perks and boosts add, rebirth multiplies.
	t.test("gear, perks and boosts add before rebirth multiplies", function()
		expect.near(Luck.gemLuck(parts({ gear = 0.35, perks = 0.1, boosts = 0.25, rebirths = 1 })), 1.7 * 1.25)
	end)

	-- Perk luck S is capped at 1.5.
	t.test("perk luck is capped at 1.5", function()
		expect.near(Luck.gemLuck(parts({ perks = 9 })), 2.5)
	end)

	-- The 250 cap applies before Hot Streak, events and spots.
	t.test("luck cap of 250 applies before Hot Streak", function()
		expect.near(Luck.gemLuck(parts({ gear = 1000 })), 250)
		expect.near(Luck.gemLuck(parts({ gear = 1000, streakDays = 10 })), 300)
	end)

	-- Hot Streak: +2% a day, up to +20%.
	t.test("Hot Streak gives +2% a day up to +20%", function()
		expect.near(Luck.hotStreakMultiplier(0), 1)
		expect.near(Luck.hotStreakMultiplier(3), 1.06)
		expect.near(Luck.hotStreakMultiplier(10), 1.2)
		expect.near(Luck.hotStreakMultiplier(40), 1.2)
	end)

	-- Spot and event: layer 5 is +40%, a sparkle rock x2, an event multiplies on top.
	t.test("context multiplies by layer, spot and event", function()
		expect.near(Luck.contextMultiplier(nil), 1)
		expect.near(Luck.contextMultiplier({ layer = 5 }), 1.4)
		expect.near(Luck.contextMultiplier({ layer = 2, spot = "sparkle", eventMultiplier = 2 }), 1.1 * 2 * 2)
	end)

	-- Cave 1 at luck 1: Rare 1 in 15, Uncommon 14/15 x 1/4, no Fool's gems.
	t.test("Cave 1 odds at luck 1 match the balance model", function()
		local p = Luck.tierProbabilities(1, 1)
		expect.near(p.Rare, 0.066666666667, 1e-9)
		expect.near(p.Uncommon, 0.233333333333, 1e-9)
		expect.near(p.Fool, 0)
		expect.near(p.Common, 0.7, 1e-9)
	end)

	-- Cave 3 at luck 1.6 (end of run 1).
	t.test("Cave 3 odds at luck 1.6 match the balance model", function()
		local p = Luck.tierProbabilities(3, 1.6)
		expect.near(p.Epic, 0.009263875905, 1e-9)
		expect.near(p.Rare, 0.131349973065, 1e-9)
		expect.near(p.Uncommon, 0.271761762686, 1e-9)
		expect.near(p.Fool, 0.048968699029, 1e-9)
		expect.near(p.Common, 0.538655689315, 1e-9)
	end)

	-- Cave 12 at luck 47 (Cave 12 arrival).
	t.test("Cave 12 odds at luck 47 match the balance model", function()
		local p = Luck.tierProbabilities(12, 47)
		expect.near(p.Celestial, 4.7e-06, 1e-12)
		expect.near(p.Divine, 7.7539129e-05, 1e-12)
		expect.near(p.Exotic, 0.001279123112, 1e-9)
		expect.near(p.Legendary, 0.106268052836, 1e-9)
		expect.near(p.Common, 0.217821792902, 1e-9)
	end)

	-- Odds always add up to 1 and none is negative, in every cave, at any luck.
	t.test("tier odds always add up to 1", function()
		for _, cave in Config.Caves.list do
			for _, luck in { 1, 1.6, 10, 47, 250, 1e6 } do
				local total = 0
				for _, p in Luck.tierProbabilities(cave.id, luck) do
					expect.truthy(p >= 0)
					total += p
				end
				expect.near(total, 1, 1e-9)
			end
		end
	end)

	-- The maximum chances keep Commons possible however lucky a player is.
	t.test("Commons stay possible at any luck", function()
		local p = Luck.tierProbabilities(12, 1e6)
		expect.near(p.Common, 0.080405325, 1e-9)
		expect.near(p.Celestial, 0.1, 1e-12)
	end)

	-- More luck never makes a cave's top tier less likely.
	t.test("the top tier never gets less likely as luck rises", function()
		for _, cave in Config.Caves.list do
			local last = 0
			for _, luck in { 1, 2, 5, 10, 50, 100, 250, 1000 } do
				local p = Luck.tierProbabilities(cave.id, luck)[cave.topTier] :: number
				expect.truthy(p >= last)
				last = p
			end
		end
	end)
end
