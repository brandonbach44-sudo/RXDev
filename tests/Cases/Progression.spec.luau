--!strict
-- Milestone 3: hardness and shattering, XP and levels, gates and camps, friends luck,
-- forge gems and the save migration.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)
local Services = ServerScriptService.Server.Services
local LevelService = require(Services.LevelService)
local TravelService = require(Services.TravelService)
local SocialService = require(Services.SocialService)
local InventoryService = require(Services.InventoryService)
local RollService = require(Services.RollService)
local Template = require(Services.DataService.Template)
local Migrations = require(Services.DataService.Migrations)
local RunTests = require(script.Parent.Parent.RunTests)

local function key(gemId: string, size: string?, quality: string?): string
	return GemKey.encode(gemId, size or Config.Sizes.default, quality or Config.Qualities.default)
end

return function(t: RunTests.T)
	local expect = t.expect

	t.test("gem hardness matches the Gems tab table", function()
		local cases: { [string]: number } = {
			Topaz = 1,
			Sapphire = 3,
			Magmaheart = 5,
			Diamond = 6,
			Painite = 7,
			DragonsEye = 9,
			AuroraPrism = 11,
			TheLastStar = 12,
		}
		for gemId, hardness in cases do
			expect.truthy(Config.Gems.byId[gemId])
			expect.equal(Roll.hardness(gemId, Config.Gems.byId[gemId].cave), hardness)
		end
	end)

	t.test("the recommended pickaxe never shatters Common to Epic gems in its cave", function()
		for _, cave in Config.Caves.list do
			local pickaxe = Config.Pickaxes.byId[cave.recommendedPickaxe]
			for _, tierId in { "Common", "Uncommon", "Rare", "Epic" } do
				local ids = Roll.gemCandidates(cave.id, tierId)
				for _, gemId in ids do
					expect.truthy(Roll.hardness(gemId, cave.id) <= pickaxe.hardness)
				end
			end
		end
	end)

	t.test("a Wooden pickaxe shatters Cave 2's own gems; Stone keeps them", function()
		local mossy = Config.Gems.byCaveTier[2].Common[1]
		expect.equal(Roll.hardness(mossy.id, 2), 2)
		expect.truthy(Roll.hardness(mossy.id, 2) > Config.Pickaxes.byId.Wooden.hardness)
		expect.falsy(Roll.hardness(mossy.id, 2) > Config.Pickaxes.byId.Stone.hardness)
	end)

	t.test("the shatter message names the first pickaxe that keeps the gem", function()
		local keeper, needsMax = Config.Pickaxes.keeperFor(2)
		expect.equal((keeper :: any).id, "Stone")
		expect.falsy(needsMax)
		local top, max = Config.Pickaxes.keeperFor(11)
		expect.equal((top :: any).id, "Starforged")
		expect.truthy(max)
		expect.equal(Config.Pickaxes.keeperFor(12), nil)
	end)

	t.test("the Wooden pickaxe has no upgrades; Stone's first level costs 2% of its price", function()
		expect.falsy(Config.Pickaxes.canUpgrade("Wooden"))
		expect.truthy(Config.Pickaxes.canUpgrade("Stone"))
		expect.equal(Config.Pickaxes.upgradeCost("Stone", 1), 40)
	end)

	t.test("shattered gems pay the tier's Dust times size and quality", function()
		expect.equal(RollService.dustFor(key("Topaz")), 10)
		expect.equal(RollService.dustFor(key("Topaz", "Huge", "Polished")), 60)
		expect.equal(RollService.dustFor(key("Topaz", "Tiny", "Cracked")), 1) -- at least 1
	end)

	t.test("XP is tier XP x (1 + 0.25 x cave) x size x quality", function()
		expect.equal(LevelService.xpFor(key("Topaz"), 1), 12) -- 10 x 1.25
		expect.equal(LevelService.xpFor(key("Sapphire"), 3), 70) -- 40 x 1.75
		expect.equal(LevelService.xpFor(key("Topaz", "Huge"), 1), 37) -- 10 x 1.25 x 3
	end)

	t.test("levels need 100 x level^1.6 XP and give a perk point each", function()
		expect.equal(Config.Levels.xpToNext(1), 100)
		expect.equal(Config.Levels.xpToNext(10), math.floor(100 * 10 ^ 1.6 + 0.5))
		local level, xp, gained = LevelService.apply(1, 0, 99)
		expect.equal(level, 1)
		expect.equal(xp, 99)
		expect.equal(gained, 0)
		level, xp, gained = LevelService.apply(1, 99, 1 + Config.Levels.xpToNext(2) + 5)
		expect.equal(level, 3)
		expect.equal(xp, 5)
		expect.equal(gained, 2)
	end)

	t.test("XP stops at the level cap", function()
		local level, xp = LevelService.apply(Config.Levels.cap, 0, 1e12)
		expect.equal(level, Config.Levels.cap)
		expect.equal(xp, 0)
	end)

	t.test("players past an unbought gate go back to the camp before it", function()
		local profile = Template.new()
		expect.equal(TravelService.allowedCamp(profile, 1, 1), nil)
		expect.equal(TravelService.allowedCamp(profile, 1, 2), 1) -- unbought layer: own camp
		expect.equal(TravelService.allowedCamp(profile, 2, 1), 1) -- unbought cave: camp above
		expect.equal(TravelService.allowedCamp(profile, 3, 1), 1)
		profile.caves["2"] = { owned = true, layers = 2 }
		expect.equal(TravelService.allowedCamp(profile, 2, 2), nil)
		expect.equal(TravelService.allowedCamp(profile, 2, 3), 2)
		expect.equal(TravelService.allowedCamp(profile, 3, 1), 2)
	end)

	t.test("friends luck: +3% per friend, up to 3; Good Company +1% per friend per rank", function()
		expect.near(SocialService.friendBonus(0, 0), 0)
		expect.near(SocialService.friendBonus(1, 0), 0.03)
		expect.near(SocialService.friendBonus(5, 0), 0.09)
		expect.near(SocialService.friendBonus(3, 3), 0.18)
		expect.near(SocialService.friendBonus(3, 9), 0.18) -- ranks are capped
	end)

	t.test("forge gems come from the cheapest unlocked copies and must all be there", function()
		local cheap, dear = key("Garnet", "Small"), key("Garnet", "Huge")
		local bag = { [cheap] = 20, [dear] = 10, [key("Topaz")] = 10 }
		expect.equal(InventoryService.countGem(bag, {}, "Garnet"), 30)
		expect.equal(InventoryService.countGem(bag, { [dear] = true }, "Garnet"), 20)
		local pick = InventoryService.pickGem(bag, {}, "Garnet", 25) :: { [string]: number }
		expect.equal(pick[cheap], 20)
		expect.equal(pick[dear], 5)
		expect.equal(InventoryService.pickGem(bag, { [dear] = true }, "Garnet", 25), nil)

		local data = { backpack = table.clone(bag), locked = {}, keep = {} }
		local changes = InventoryService.takeGems(data, { Garnet = 25, Topaz = 10 }) :: { [string]: number }
		expect.equal(data.backpack[cheap], nil)
		expect.equal(data.backpack[dear], 5)
		expect.equal(changes[key("Topaz")], 0)
		local short = { backpack = table.clone(bag), locked = {}, keep = {} }
		expect.equal(InventoryService.takeGems(short, { Garnet = 25, Topaz = 11 }), nil)
		expect.equal(short.backpack[cheap], 20) -- nothing taken when anything is short
	end)

	t.test("migration 2 adds unlocks to an old profile", function()
		local old: { [string]: any } = { version = 1 }
		Migrations.migrate(old)
		expect.equal(old.version, Migrations.currentVersion)
		expect.equal(type(old.unlocks), "table")
		expect.equal(type(Template.new().unlocks), "table")
	end)
end
