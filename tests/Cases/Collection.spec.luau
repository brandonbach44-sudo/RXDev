--!strict
-- Milestone 4: the collection book, mastery, sets, keep-best, Best-of pedestals, the Signature
-- Gem, exact-find odds and the save migration.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)
local Services = ServerScriptService.Server.Services
local BookService = require(Services.BookService)
local InventoryService = require(Services.InventoryService)
local Template = require(Services.DataService.Template)
local Migrations = require(Services.DataService.Migrations)
local RunTests = require(script.Parent.Parent.RunTests)

local function key(gemId: string, size: string?, quality: string?): string
	return GemKey.encode(gemId, size or Config.Sizes.default, quality or Config.Qualities.default)
end

local function foundAll(book: { [string]: any }, predicate: (any) -> boolean)
	for _, gem in Config.Gems.list do
		if predicate(gem) then
			book[gem.id] = { found = 1 }
		end
	end
end

return function(t: RunTests.T)
	local expect = t.expect

	t.test("first-find Prisms add up to the balance model's 6,290 for all 98 gems", function()
		local total = 0
		for _, gem in Config.Gems.list do
			total += Config.Collection.firstFindPrisms[gem.tier]
		end
		expect.equal(total, 6290)
	end)

	t.test("mastery stars: Bronze at 10 up to Master at 100,000", function()
		expect.equal((Config.Collection.starsFor(9)), 0)
		local count, star = Config.Collection.starsFor(10)
		expect.equal(count, 1)
		expect.equal((star :: any).id, "Bronze")
		expect.equal((Config.Collection.starsFor(100_000)), 5)
		expect.near(Config.Collection.masteryValue(1_000), 0.20)
		expect.near(Config.Collection.masteryValue(5), 0)
	end)

	t.test("total stars count every star of every gem", function()
		expect.equal(
			BookService.totalStars({ Quartz = { found = 150 }, Topaz = { found = 10 }, Agate = { found = 3 } }),
			3
		)
	end)

	t.test("a cave set finishes when every native gem is found, with +2% sale value", function()
		local book = {}
		foundAll(book, function(gem)
			return gem.cave == 1 and gem.id ~= "Topaz"
		end)
		expect.equal(table.find(BookService.finishedSets(book), "cave:1"), nil)
		book.Topaz = { found = 1 }
		expect.truthy(table.find(BookService.finishedSets(book), "cave:1"))
		local profile = Template.new()
		profile.collection.sets["cave:1"] = 1
		profile.collection.sets["tier:Celestial"] = 1
		local bonuses = BookService.setBonuses(profile)
		expect.near(bonuses.sellBonus, 0.02)
		expect.near(bonuses.gemLuck, 0.02)
	end)

	t.test("tier sets give +0.5% (Common to Rare) up to +2% (Celestial) luck", function()
		expect.near(Config.Collection.tierSetLuck.Common, 0.005)
		expect.near(Config.Collection.tierSetLuck.Mythic, 0.01)
		expect.near(Config.Collection.tierSetLuck.Divine, 0.015)
		expect.near(Config.Collection.tierSetLuck.Celestial, 0.02)
		local book = {}
		foundAll(book, function(gem)
			return gem.tier == "Celestial"
		end)
		expect.truthy(table.find(BookService.finishedSets(book), "tier:Celestial"))
	end)

	t.test("keep-best keeps first finds, records, Epic and up and Prized gems, not the rest", function()
		local profile = Template.new()
		local common = GemInfo.describe(key("Quartz")) :: GemInfo.Info
		local epic = GemInfo.describe(key("Sapphire")) :: GemInfo.Info
		local prized = GemInfo.describe(key("Zircon")) :: GemInfo.Info
		local fool = GemInfo.describe(key("GlassRuby")) :: GemInfo.Info
		expect.falsy(InventoryService.keepBestRule(profile, common, false, false))
		expect.truthy(InventoryService.keepBestRule(profile, common, true, false))
		expect.truthy(InventoryService.keepBestRule(profile, common, false, true))
		expect.truthy(InventoryService.keepBestRule(profile, epic, false, false))
		expect.truthy(InventoryService.keepBestRule(profile, prized, false, false))
		expect.falsy(InventoryService.keepBestRule(profile, fool, true, false))
		profile.settings.keepBest = false
		expect.falsy(InventoryService.keepBestRule(profile, epic, true, true))
	end)

	t.test("Best-of picks one copy each, most valuable or rarest first", function()
		local pool = { [key("Quartz")] = 9, [key("Topaz")] = 1, [key("Amethyst")] = 2 }
		local byValue = InventoryService.bestOf(pool, {}, "value", 2)
		expect.equal(byValue[1], key("Topaz"))
		expect.equal(byValue[2], key("Amethyst"))
		local finds = {
			[key("Quartz")] = { cave = 1, layer = 1, at = 0, oneIn = 900 },
			[key("Topaz")] = { cave = 1, layer = 1, at = 0, oneIn = 30 },
		}
		local byRarity = InventoryService.bestOf(pool, finds, "rarest", 5)
		expect.equal(byRarity[1], key("Quartz"))
		expect.equal(#byRarity, 3)
	end)

	t.test("the Signature Gem defaults to the rarest find and follows a choice", function()
		local profile = Template.new()
		expect.equal(InventoryService.signatureOf(profile), nil)
		profile.finds[key("Quartz")] = { cave = 1, layer = 1, at = 0, oneIn = 5 }
		profile.finds[key("Topaz")] = { cave = 1, layer = 1, at = 0, oneIn = 40 }
		expect.equal(InventoryService.signatureOf(profile), key("Topaz"))
		profile.signatureGem = key("Quartz")
		expect.equal(InventoryService.signatureOf(profile), key("Quartz"))
		profile.signatureGem = key("Ruby") -- never found: falls back to the rarest
		expect.equal(InventoryService.signatureOf(profile), key("Topaz"))
	end)

	t.test("storage counts gems, not slots", function()
		expect.equal(InventoryService.storageUsed({ [key("Quartz", "Giant")] = 3, [key("Topaz")] = 2 }), 5)
	end)

	t.test("gem odds add up to 1 over every gem a cave can drop", function()
		for _, caveId in { 1, 2, 3, 6 } do
			for _, luck in { 1, 5 } do
				local total = 0
				for _, gem in Config.Gems.list do
					total += Roll.gemChance(caveId, luck, gem.id)
				end
				for _, fool in Config.Gems.fools do
					if not fool.oneIn then
						total += Roll.gemChance(caveId, luck, fool.id)
					end
				end
				expect.near(total, 1, 1e-6)
			end
		end
	end)

	t.test("exact-find odds multiply in the size and quality chances", function()
		local plain = Roll.gemChance(1, 1, "Topaz")
		local normal = Roll.findChance(1, 1, "Topaz", "Normal", "Standard")
		expect.near(normal, plain * 0.45 * 0.5548, 1e-9)
		expect.near(Roll.findChance(1, 1, "Topaz", "Normal", "Glitched"), plain * 0.45 * 0.0002, 1e-12)
	end)

	t.test("migration 3 adds the collection, keep-best and storage of 500", function()
		local old: { [string]: any } = { version = 2, storageSize = 0, pedestals = {}, vault = { theme = "default" } }
		Migrations.migrate(old)
		expect.equal(old.version, Migrations.currentVersion)
		expect.equal(old.storageSize, Config.Economy.vault.storageStart)
		expect.equal(type(old.finds), "table")
		expect.equal(old.collection.masteryPoints, 0)
		expect.equal(old.vault.mode, "manual")
		local fresh = Template.new()
		expect.equal(fresh.storageSize, 500)
		expect.equal(fresh.vault.mode, "manual")
	end)
end
