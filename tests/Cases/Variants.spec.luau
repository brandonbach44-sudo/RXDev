--!strict
-- Milestone 5: size, quality and mutation rolls (a million each against config), mutation
-- conditions, secret conditions, the shared world clock and Spotlight gems.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Variants = require(ReplicatedStorage.Shared.Odds.Variants)
local SecretOdds = require(ReplicatedStorage.Shared.Odds.Secrets)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local RunTests = require(script.Parent.Parent.RunTests)

local ROLLS = 1_000_000

-- Same rule as the tier odds test: shares of 5% or more within 1% (relative), rarer ones within
-- 4 standard deviations of a million rolls.
local function close(label: string, observed: number, p: number)
	if p >= 0.05 then
		assert(math.abs(observed - p) / p < 0.01, `{label}: expected {p}, got {observed} (over 1%)`)
	else
		local sigma = math.sqrt(p * (1 - p) / ROLLS)
		assert(math.abs(observed - p) <= 4 * sigma + 1e-12, `{label}: expected {p}, got {observed} (over 4 sigma)`)
	end
end

local function checkList(label: string, list: { any }, chances: { number }, roll: (Random) -> string, seed: number)
	local rng = Random.new(seed)
	local counts: { [string]: number } = {}
	for _ = 1, ROLLS do
		local id = roll(rng)
		counts[id] = (counts[id] or 0) + 1
	end
	for i, entry in list do
		close(`{label} {entry.id}`, (counts[entry.id] or 0) / ROLLS, chances[i])
	end
end

return function(t: RunTests.T)
	local expect = t.expect

	t.test("sizes at Size Luck 1 match the config weights", function()
		local chances = Variants.sizeChances(1)
		for i, size in Config.Sizes.list do
			expect.near(chances[i], size.weight / 100, 1e-9)
		end
		checkList("size L1", Config.Sizes.list, chances, function(rng)
			return Variants.rollSize(1, rng)
		end, 11)
	end)

	t.test("1,000,000 sizes at Size Luck 2 (Crystal Bloom) match the luck formula", function()
		checkList("size L2", Config.Sizes.list, Variants.sizeChances(2), function(rng)
			return Variants.rollSize(2, rng)
		end, 12)
	end)

	t.test("qualities: Glitched never rolls outside Void Rift without an unlock", function()
		local chances = Variants.qualityChances(1, { cave = 1 })
		for i, quality in Config.Qualities.list do
			if quality.id == "Glitched" then
				expect.equal(chances[i], 0)
			end
		end
		checkList("quality L1 cave 1", Config.Qualities.list, chances, function(rng)
			return Variants.rollQuality(1, { cave = 1 }, rng)
		end, 13)
	end)

	t.test("1,000,000 qualities in Void Rift at Quality Luck 2 match, Glitched x3", function()
		local context = { cave = 10 }
		local chances = Variants.qualityChances(2, context)
		local plain = Variants.qualityChances(2, { cave = 1, glitchTheory = true })
		local glitched = #Config.Qualities.list
		expect.truthy(chances[glitched] > 2.9 * plain[glitched] * 0.99)
		checkList("quality L2 cave 10", Config.Qualities.list, chances, function(rng)
			return Variants.rollQuality(2, context, rng)
		end, 14)
	end)

	t.test("1,000,000 breaks mutate at 1% (2% in a Blood Moon), split by rarity weight", function()
		local context: Variants.MutationContext = { cave = 4, layer = 5, event = "BloodMoon" }
		local ids, weights = Variants.possibleMutations(context)
		-- Magma Veins layer 5: Gilded (always), Molten (the cave's own) and Fossil (layer 5).
		expect.equal(#ids, 3)
		local total = 0
		for _, w in weights do
			total += w
		end
		local chance = Variants.mutationChance(0, 2)
		expect.near(chance, 0.02)
		local rng = Random.new(15)
		local counts: { [string]: number } = {}
		local none = 0
		for _ = 1, ROLLS do
			local id = Variants.rollMutation(context, 0, 2, rng)
			if id then
				counts[id] = (counts[id] or 0) + 1
			else
				none += 1
			end
		end
		close("no mutation", none / ROLLS, 1 - chance)
		for i, id in ids do
			close(`mutation {id}`, (counts[id] or 0) / ROLLS, chance * weights[i] / total)
		end
	end)

	t.test("mutation conditions follow the Variants and Mutations tab", function()
		local function possible(context: Variants.MutationContext): { [string]: boolean }
			local out = {}
			for _, id in (Variants.possibleMutations(context)) do
				out[id] = true
			end
			return out
		end
		local quarry = possible({ cave = 1, layer = 1 })
		expect.truthy(quarry.Gilded)
		expect.falsy(quarry.Molten)
		expect.falsy(quarry.Fossil)
		expect.truthy(possible({ cave = 5, layer = 1 }).Frozen)
		expect.truthy(possible({ cave = 1, layer = 1, enchants = { Frostbite = true } }).Frozen)
		expect.truthy(possible({ cave = 2, layer = 1, event = "CrystalBloom", node = "bloom" }).Bloomed)
		expect.falsy(possible({ cave = 2, layer = 1, event = "CrystalBloom" }).Bloomed)
		expect.truthy(possible({ cave = 3, layer = 1, event = "MeteorShower", node = "meteor" }).Starlit)
		expect.truthy(possible({ cave = 11, layer = 1 }).Starlit)
		expect.falsy(possible({ cave = 3, layer = 1, event = "BloodMoon", node = "blood" }).Cursed)
		expect.truthy(
			possible({ cave = 3, layer = 1, event = "BloodMoon", node = "blood", perks = { DarkArts = 1 } }).Cursed
		)
		expect.truthy(possible({ cave = 2, layer = 3, perks = { Archaeologist = 1 } }).Fossil)
		expect.truthy(possible({ cave = 2, layer = 1, ascensions = 1 }).Ascended)
		local _, hoard = Variants.possibleMutations({ cave = 9, layer = 1 })
		expect.equal(hoard[1], 40 * 3) -- Gilded is three times as likely in Dragon's Hoard
	end)

	t.test("secret conditions: Dawnstone, bloom nodes, Patience Pearl, Iron for Skystone Agate", function()
		local base: SecretOdds.SecretContext = {
			cave = 2,
			layer = 1,
			now = 0,
			dailyBreaks = 50,
			secondsInCave = 0,
			pickaxeOrder = 2,
			rebirths = 0,
			ascensions = 0,
		}
		local function ids(context: SecretOdds.SecretContext): { [string]: boolean }
			local out = {}
			for _, secret in SecretOdds.eligible(context) do
				out[secret.id] = true
			end
			return out
		end
		expect.equal(next(ids(base)), nil)
		local dawn = table.clone(base)
		dawn.dailyBreaks = 10
		expect.truthy(ids(dawn).Dawnstone)
		local bloom = table.clone(base)
		bloom.event, bloom.node = "CrystalBloom", "bloom"
		expect.truthy(ids(bloom).MidnightOpal)
		expect.falsy(ids(bloom).AuroraShard) -- Frostbite Depths only
		local patient = table.clone(base)
		patient.secondsInCave = 30 * 60
		expect.truthy(ids(patient).PatiencePearl)
		local meteor = table.clone(base)
		meteor.event, meteor.node = "MeteorShower", "meteor"
		expect.falsy(ids(meteor).SkystoneAgate)
		meteor.pickaxeOrder = 4
		expect.truthy(ids(meteor).SkystoneAgate)
		expect.falsy(ids(base).FoundersGem) -- no launch week set
	end)

	t.test("a secret sells like its value class x 3 in the cave it came from", function()
		local info = GemInfo.describe("Dawnstone:3|Normal|Standard|none") :: GemInfo.Info
		expect.truthy(info.secret)
		expect.equal(info.tier.id, "Epic")
		expect.equal(info.value, Config.Tiers.byId.Epic.baseValue * Config.Caves.list[3].valueMultiplier * 3)
		expect.equal(Roll.hardness("Dawnstone:3", 3), Config.Pickaxes.gemHardness(3, "Epic"))
		expect.equal(GemInfo.describe("Dawnstone:99|Normal|Standard|none"), nil)
	end)

	t.test("every server shows the same event: the loop is a pure function of UTC time", function()
		local t0 = 1_800_000_000
		local a, b = WorldClock.at(t0), WorldClock.at(t0)
		expect.equal(a.event.id, b.event.id)
		expect.equal(a.endsAt - a.startsAt, Config.Events.slotSeconds)
		-- Four events in order, then repeat.
		local start = a.startsAt
		local seen = {}
		for i = 0, 4 do
			seen[i] = WorldClock.at(start + i * Config.Events.slotSeconds).event.id
		end
		expect.equal(seen[4], seen[0])
		expect.truthy(seen[0] ~= seen[1] and seen[1] ~= seen[2] and seen[2] ~= seen[3])
		expect.equal(WorldClock.at(start + Config.Events.slotSeconds - 1).event.id, seen[0])
		-- The loop order is Meteor Shower, Miner's Frenzy, Crystal Bloom, Blood Moon.
		local order = {}
		for _, event in Config.Events.loop do
			table.insert(order, event.id)
		end
		expect.equal(table.concat(order, ","), "MeteorShower,MinersFrenzy,CrystalBloom,BloodMoon")
	end)

	t.test("Spotlight gems are the same everywhere for a slot and come from the cave", function()
		local t0 = 1_800_000_000
		local pick = WorldClock.spotlight(2, t0)
		expect.equal(WorldClock.spotlight(2, t0 + 60), pick)
		expect.equal(Config.Gems.byId[pick :: string].cave, 2)
		local _, weights = Roll.gemCandidates(2, Config.Gems.byId[pick :: string].tier, pick)
		local ids = Roll.gemCandidates(2, Config.Gems.byId[pick :: string].tier, pick)
		for i, id in ids do
			if id == pick then
				expect.equal(weights[i], Config.Events.spotlightWeightMultiplier)
			end
		end
	end)
end
