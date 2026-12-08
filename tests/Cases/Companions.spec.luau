--!strict
-- Milestone 6: roll milestones, companion odds and levelling, bonuses and caps, drone maths,
-- offline earnings, geode steps and the save migration.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local CompanionOdds = require(ReplicatedStorage.Shared.Odds.Companions)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local Services = ServerScriptService.Server.Services
local AutomationService = require(Services.AutomationService)
local CompanionService = require(Services.CompanionService)
local RollService = require(Services.RollService)
local BookService = require(Services.BookService)
local Finds = require(Services.Finds)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)
local StatService = require(Services.StatService)
local Template = require(Services.DataService.Template)
local Migrations = require(Services.DataService.Migrations)
local RunTests = require(script.Parent.Parent.RunTests)

local Companions = Config.Companions

local function owned(id: string, level: number?, shiny: boolean?): CompanionOdds.Owned
	return { id = id, level = level or 1, xp = 0, shiny = shiny == true, rainbow = false, spares = 0 }
end

return function(t: RunTests.T)
	local expect = t.expect

	t.test("100 breaks earn 4 Stone Rolls and 1 Iron Roll", function()
		local earned = CompanionOdds.earned(0, 100)
		expect.equal(earned.Stone, 4)
		expect.equal(earned.Iron, 1)
		expect.equal(earned.Gold, nil)
		-- Breaks 1 to 100 one at a time give the same.
		local total: { [string]: number } = {}
		for n = 1, 100 do
			for kind, count in CompanionOdds.earned(n - 1, n) do
				total[kind] = (total[kind] or 0) + count
			end
		end
		expect.equal(total.Stone, 4)
		expect.equal(total.Iron, 1)
	end)

	t.test("worker breaks count half toward milestones", function()
		local progress, stones = 0, 0
		for _ = 1, 50 do
			local after = progress + Companions.workerBreakWeight
			stones += CompanionOdds.earned(progress, after).Stone or 0
			progress = after
		end
		expect.equal(stones, 1) -- 50 worker breaks = 25 hand breaks
	end)

	t.test("bigger milestones: 250 Gold, 1,000 Diamond, 25,000 Celestial", function()
		local earned = CompanionOdds.earned(0, 25_000)
		expect.equal(earned.Gold, 100)
		expect.equal(earned.Diamond, 25)
		expect.equal(earned.Mythic, 5)
		expect.equal(earned.Celestial, 1)
	end)

	t.test("23 companions; each roll's odds add to 100% and split evenly by rarity", function()
		expect.equal(#Companions.list, 23)
		for _, kind in Companions.rollKinds do
			local total = 0
			for _, line in CompanionOdds.lines(kind) do
				total += line.chance
				expect.truthy(line.id ~= "Earl")
			end
			expect.near(total, 1, 1e-9)
		end
		for _, line in CompanionOdds.lines("Stone") do
			if line.rarity == "Common" then
				expect.near(line.chance, 0.70 / 3, 1e-9) -- 23.3% each
			end
		end
		for _, line in CompanionOdds.lines("Diamond") do
			if line.rarity == "Mythic" then
				expect.near(1 / line.chance, 150, 1e-6)
			end
		end
	end)

	t.test("a seeded roll matches the odds within a few percent", function()
		local rng = Random.new(6)
		local n, counts = 200_000, {} :: { [string]: number }
		for _ = 1, n do
			local _, rarity = CompanionOdds.roll("Iron", rng)
			counts[rarity] = (counts[rarity] or 0) + 1
		end
		for rarity, percent in Companions.rollOdds.Iron do
			if percent >= 1 then
				expect.near((counts[rarity] or 0) / n, percent / 100, 0.005)
			end
		end
	end)

	t.test("Diamond pity forces Legendary or better", function()
		local rng = Random.new(1)
		for _ = 1, 500 do
			local _, rarity = CompanionOdds.roll("Diamond", rng, true)
			expect.truthy(Companions.rarityRank[rarity] >= Companions.rarityRank.Legendary)
		end
	end)

	t.test("levelling: XP carries over and stops at level 25", function()
		local level, xp = CompanionOdds.addXP(1, 0, Companions.xpToNext(1) + 5)
		expect.equal(level, 2)
		expect.equal(xp, 5)
		level, xp = CompanionOdds.addXP(24, 0, 10 ^ 9)
		expect.equal(level, Companions.maxLevel)
		expect.equal(xp, 0)
		expect.near(CompanionOdds.levelMultiplier(25), 1 + 0.04 * 24)
	end)

	t.test("bonuses: level, shiny, Golden Duck and the Family Bond multiply", function()
		local set = { FrostFox = owned("FrostFox", 1) }
		expect.near(CompanionOdds.bonuses(set, { "FrostFox" }).stats.gemLuck, 0.02)
		set.FrostFox = owned("FrostFox", 11, true)
		expect.near(CompanionOdds.bonuses(set, { "FrostFox" }).stats.gemLuck, 0.02 * 1.4 * 1.25)
		set.GoldenDuck = owned("GoldenDuck")
		expect.near(CompanionOdds.bonuses(set, { "FrostFox", "GoldenDuck" }).stats.gemLuck, 0.02 * 1.4 * 1.25 * 1.1)
		local family = { Olly = owned("Olly"), Earl = owned("Earl") }
		local both = CompanionOdds.bonuses(family, { "Olly", "Earl" }).stats
		expect.near(both.gemLuck, (0.01 + 0.20) * 1.25)
		expect.near(both.backpackBonus, 0.08 * 1.25)
	end)

	t.test("caps: companion Gem Luck at +0.9, each worker at 30%", function()
		local big = {
			StarOwl = owned("StarOwl", 25, true),
			Earl = owned("Earl", 25),
			HeartstoneSprite = owned("HeartstoneSprite", 25, true),
		}
		local bonuses = CompanionOdds.bonuses(big, { "StarOwl", "Earl", "HeartstoneSprite" })
		expect.equal(bonuses.stats.gemLuck, Companions.companionLuckCap)
		local workers = CompanionOdds.bonuses({ AncientGolem = owned("AncientGolem", 25, true) }, { "AncientGolem" })
		expect.equal(workers.workers[1].share, Companions.workerCap)
		expect.truthy(workers.workers[1].crit)
		local mole = CompanionOdds.bonuses({ Mole = owned("Mole") }, { "Mole" })
		expect.near(mole.workers[1].share, 0.08)
	end)

	t.test("StatService adds companion bonuses to the derived stats", function()
		local profile = Template.new()
		local base = StatService.compute(profile)
		profile.companions.CrystalSnail = owned("CrystalSnail") :: any
		profile.companions.Olly = owned("Olly") :: any
		profile.companions.CrystalSpiderling = owned("CrystalSpiderling") :: any
		profile.equippedCompanions = { "CrystalSnail", "Olly", "CrystalSpiderling" }
		local stats = StatService.compute(profile)
		expect.near(stats.sellBonus - base.sellBonus, 0.05)
		expect.equal(stats.backpackCapacity, math.floor(base.backpackCapacity * 1.08))
		expect.equal(stats.geodeRolls, Config.Economy.geodes.rolls + 1)
		expect.truthy(stats.gemLuck > base.gemLuck)
	end)

	t.test("expedition rolls grow with rarity and level", function()
		local length = Config.Expeditions.byId["8h"]
		local common = CompanionService.expeditionRolls(owned("Mole"), length)
		local mythic = CompanionService.expeditionRolls(owned("StarOwl", 25), length)
		expect.equal(common, 45)
		expect.equal(mythic, math.floor(45 * 2 * 1.96 + 0.5))
	end)

	t.test("drones: rolls limited by time, fuel and vault, then stop without a backlog", function()
		local drone = Config.Drones.byId.Rusty
		local plot = { fuel = 1000, vault = {}, stored = 0, at = 0 }
		local rolls, at = AutomationService.rollsDue(plot, drone, 105, 1)
		expect.equal(rolls, 10)
		expect.equal(at, 100) -- 5 seconds carry over
		rolls = AutomationService.rollsDue(plot, drone, 3600, 0.5)
		expect.equal(rolls, 100) -- 180 due at half efficiency, but the vault holds 100
		plot.fuel = 7
		rolls, at = AutomationService.rollsDue(plot, drone, 3600, 1)
		expect.equal(rolls, 7)
		expect.equal(at, 3600) -- out of fuel: no backlog
		expect.equal(AutomationService.tankRolls(drone), 100 * Config.Drones.rollsPerCommon)
	end)

	t.test("drones roll one tier below the cave's top", function()
		local rng = Random.new(3)
		local top = Config.Caves.list[1].topTier -- Rare
		for _ = 1, 20_000 do
			expect.truthy(Roll.tier(1, 50, rng, 1) ~= top)
		end
	end)

	t.test("offline cash: 5% an hour, capped at 2 hours, nothing under 5 minutes", function()
		expect.equal(AutomationService.offlineCash(10_000, 299), 0)
		expect.equal(AutomationService.offlineCash(10_000, 3600), 500)
		expect.equal(AutomationService.offlineCash(10_000, 10 * 3600), 1000)
	end)

	t.test("geode steps move one size or quality up, never into Glitched", function()
		expect.equal(select(1, RollService.stepUp("size", "Normal", "Standard")), "Large")
		expect.equal(select(2, RollService.stepUp("quality", "Normal", "Standard")), "Polished")
		expect.equal(select(2, RollService.stepUp("quality", "Normal", "Prismatic")), "Prismatic")
		expect.equal(select(2, RollService.stepUp("quality", "Normal", "Glitched")), "Glitched")
	end)

	t.test("drone vault gems are recorded in the book like any other find", function()
		local profile = Template.new()
		local common, uncommon
		for _, gem in Config.Gems.list do
			if gem.cave == 1 and gem.tier == "Common" and not common then
				common = gem
			elseif gem.cave == 1 and gem.tier == "Uncommon" and not uncommon then
				uncommon = gem
			end
		end
		assert(common and uncommon, "Cave 1 needs a Common and an Uncommon")
		local mutation = Config.Mutations.list[1].id
		local plain = GemKey.encode(common.id, Config.Sizes.default, Config.Qualities.default)
		local mutated = GemKey.encode(uncommon.id, Config.Sizes.default, Config.Qualities.default, { mutation })
		-- The Uncommon was only Seen (it shattered once); the Common was never met.
		profile.book[uncommon.id] = { found = 0, seen = true } :: any
		local plot = { drone = "Rusty", fuel = 0, vault = { [plain] = 12, [mutated] = 1 }, stored = 13, at = 0 }
		local moved, count = AutomationService.takeFromVault(plot :: any, 100)
		expect.equal(count, 13)
		expect.equal(plot.stored, 0)
		expect.equal(next(plot.vault), nil)
		local prismsBefore = profile.currency.prisms
		local newMutations, prisms = 0, 0
		for key, n in moved do
			local recorded = BookService.applyFind(profile, key, { cave = 1, layer = 1, oneIn = 40 }, n)
			assert(recorded, "a drone gem must be recorded")
			expect.truthy(recorded.firstFind)
			newMutations += recorded.newMutations
			prisms += recorded.prisms
		end
		-- Counts, first-find Prisms (+ the first-mutation Prisms), the Seen page turned found.
		expect.equal(profile.book[common.id].found, 12)
		expect.equal(profile.book[uncommon.id].found, 1)
		expect.equal(profile.book[uncommon.id].seen, nil)
		expect.truthy((profile.book[uncommon.id].mutations :: any)[mutation])
		local expected = Config.Collection.firstFindPrisms.Common
			+ Config.Collection.firstFindPrisms.Uncommon
			+ Config.Collection.firstMutationPrisms
		expect.equal(prisms, expected)
		expect.equal(profile.currency.prisms - prismsBefore, expected)
		expect.equal(newMutations, 1) -- CompanionService turns this into a Gold Roll
		expect.truthy(profile.finds[plain] ~= nil)
		expect.truthy(profile.collection.mutations[mutation] ~= nil)
		-- 12 copies at once reach the same mastery star as 12 one at a time.
		local batchStars = Config.Collection.starsFor(profile.book[common.id].found)
		local oneByOneStars = Config.Collection.starsFor(12)
		expect.equal(batchStars, oneByOneStars)
	end)

	t.test("a batch keeps one copy for a first find, every copy for a kept tier", function()
		local profile = Template.new()
		local common, epic
		for _, gem in Config.Gems.list do
			if gem.tier == "Common" and not gem.prized and not common then
				common = gem
			elseif gem.tier == "Epic" and not gem.prized and not epic then
				epic = gem
			end
		end
		assert(common and epic, "need a Common and an Epic gem")
		local commonInfo =
			GemInfo.describe(GemKey.encode(common.id, Config.Sizes.default, Config.Qualities.default)) :: GemInfo.Info
		local epicInfo =
			GemInfo.describe(GemKey.encode(epic.id, Config.Sizes.default, Config.Qualities.default)) :: GemInfo.Info
		local first = { firstFind = true, newRecord = false } :: any
		expect.equal(Finds.keepCount(profile, commonInfo, 12, first), 1)
		expect.equal(Finds.keepCount(profile, commonInfo, 12, nil), 0)
		expect.equal(Finds.keepCount(profile, epicInfo, 3, nil), 3)
	end)

	t.test("migration 5 -> 6 turns banked first-mutation rolls into Gold Rolls", function()
		local old: { [string]: any } = {
			version = 5,
			rolls = { progress = 0, banked = { FirstMutation = 3, Gold = 1 }, diamondPity = 0, keep = {} },
		}
		Migrations.migrate(old)
		expect.equal(old.version, Migrations.currentVersion)
		expect.equal(old.rolls.banked.FirstMutation, nil)
		expect.equal(old.rolls.banked[Config.Collection.firstMutationRoll], 4)
		expect.truthy(table.find(Companions.rollKinds, Config.Collection.firstMutationRoll) ~= nil)
	end)

	t.test("migration 4 -> 5 adds the companion, geode and drone fields", function()
		local old: { [string]: any } =
			{ version = 4, rolls = { progress = 12, banked = {}, diamondPity = 0 }, stats = {} }
		Migrations.migrate(old)
		expect.equal(old.version, Migrations.currentVersion)
		expect.equal(old.rolls.progress, 12)
		expect.equal(type(old.rolls.keep), "table")
		expect.equal(type(old.geodes), "table")
		expect.equal(type(old.drones), "table")
		expect.equal(type(old.companionIndex), "table")
		expect.equal(old.stats.incomePerHour, 0)
	end)
end
