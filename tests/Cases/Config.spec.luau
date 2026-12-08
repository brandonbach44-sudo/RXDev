--!strict
-- Config check: every reference in the config points to something real, and the numbers
-- match docs/gdd/02-numbers-and-balance.md and docs/gdd/05-gems.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)

local RunTests = require(script.Parent.Parent.RunTests)

return function(t: RunTests.T)
	local expect = t.expect
	local Tiers, Caves, Gems, Pickaxes = Config.Tiers, Config.Caves, Config.Gems, Config.Pickaxes

	-- Every gem references a real tier and a real cave.
	t.test("every gem references a real tier and cave", function()
		for _, gem in Gems.list do
			expect.truthy(Tiers.byId[gem.tier] and gem.tier ~= "Fool")
			expect.truthy(Caves.list[gem.cave])
		end
	end)

	-- The launch catalog: 98 real gems, 13 fakes, no duplicate ids.
	t.test("catalog has 98 unique gems and 13 Fool's gems", function()
		expect.equal(#Gems.list, 98)
		expect.equal(#Gems.fools, 13)
		local seen = {}
		for _, gem in Gems.list do
			expect.falsy(seen[gem.id])
			seen[gem.id] = true
		end
		for _, fool in Gems.fools do
			expect.falsy(seen[fool.id])
			seen[fool.id] = true
		end
	end)

	-- Gem ids are usable in "gemId|size|quality|mutation" keys.
	t.test("every gem id round-trips through a gem key", function()
		for _, gem in Gems.list do
			local parts = GemKey.decode(GemKey.encode(gem.id, "Normal", "Standard"))
			expect.equal(parts and parts.gemId, gem.id)
		end
	end)

	-- Each cave can roll a gem for every tier its odds table contains.
	t.test("every tier a cave can roll has a gem from that cave", function()
		for _, cave in Caves.list do
			expect.truthy(Gems.byCaveTier[cave.id].Common)
			for tierId in cave.oneIn do
				local bucket = Gems.byCaveTier[cave.id][tierId]
				if not bucket then
					error(`cave {cave.id} rolls {tierId} but has no {tierId} gem`)
				end
			end
		end
	end)

	-- A cave's top tier is the rarest tier in its odds table.
	t.test("each cave's top tier is the rarest tier it can roll", function()
		for _, cave in Caves.list do
			local rarest
			for _, tierId in Tiers.ladder do
				if cave.oneIn[tierId] then
					rarest = tierId
					break
				end
			end
			expect.equal(rarest, cave.topTier)
		end
	end)

	-- 15 Prized gems, none of them Celestial, from Cave 3 down.
	t.test("there are 15 Prized gems, none Celestial or above Cave 3", function()
		local count = 0
		for _, gem in Gems.list do
			if gem.prized then
				count += 1
				expect.truthy(gem.tier ~= "Celestial")
				expect.truthy(gem.cave >= 3)
			end
		end
		expect.equal(count, 15)
	end)

	-- Value = tier base x home cave multiplier, x5 for Prized (spot checks from the Gems tab).
	t.test("gem values match the Gems tab", function()
		local expected: { [string]: number } = {
			Quartz = 5,
			Topaz = 150,
			Moonstone = 450,
			Sapphire = 9_000,
			PrismQuartz = 45_000,
			Spinel = 135_000,
			Diamond = 600_000,
			Benitoite = 750_000_000,
			Stormglass = 90_000_000_000,
			LeviathanPearl = 15_000_000_000_000,
			TheLastStar = 150_000_000_000_000,
		}
		for id, value in expected do
			expect.equal(Gems.byId[id].value, value)
		end
	end)

	-- Hardness spot checks from the Gems tab table.
	t.test("gem hardness matches the Gems tab", function()
		local expected: { [string]: number } = {
			Topaz = 1,
			Sapphire = 3,
			Magmaheart = 5,
			Diamond = 6,
			Painite = 7,
			DragonsEye = 9,
			AuroraPrism = 11,
			TheLastStar = 12,
		}
		for id, hardness in expected do
			local gem = Gems.byId[id]
			expect.equal(Pickaxes.gemHardness(gem.cave, gem.tier), hardness)
		end
	end)

	-- The recommended pickaxe never shatters Common to Epic gems in its own cave.
	t.test("recommended pickaxe keeps Common to Epic gems in its cave", function()
		for _, cave in Caves.list do
			local pickaxe = Pickaxes.byId[cave.recommendedPickaxe]
			expect.truthy(pickaxe)
			for _, tierId in { "Common", "Uncommon", "Rare", "Epic" } do
				expect.truthy(Pickaxes.gemHardness(cave.id, tierId) <= pickaxe.hardness)
			end
		end
	end)

	-- Every forge recipe names real gems.
	t.test("forge recipes use real gems", function()
		for _, pickaxe in Pickaxes.list do
			for gemId, count in pickaxe.forgeGems do
				if not Gems.byId[gemId] then
					error(`{pickaxe.id} recipe uses unknown gem {gemId}`)
				end
				expect.truthy(count > 0)
			end
		end
	end)

	-- Consumable recipes name real tiers, gems or consumables.
	t.test("consumable recipes use real ingredients", function()
		for _, item in Config.Consumables.list do
			for ingredient in item.recipe do
				local known = Tiers.byId[ingredient] or Gems.byId[ingredient] or Config.Consumables.byId[ingredient]
				if not known then
					error(`{item.id} recipe uses unknown ingredient {ingredient}`)
				end
			end
		end
	end)

	-- Prices only go up: pickaxes, caves and gear in each slot.
	t.test("pickaxe, cave and gear prices rise", function()
		local function rising(items: { any }, label: string)
			for i = 2, #items do
				if not (items[i].price > items[i - 1].price) then
					error(`{label} {i} costs no more than {i - 1}`)
				end
			end
		end
		rising(Pickaxes.list, "pickaxe")
		rising(Caves.list, "cave")
		rising(Config.Gear.helmets, "helmet")
		rising(Config.Gear.backpacks, "backpack")
		rising(Config.Gear.gloves, "gloves")
		rising(Config.Gear.boots, "boots")
	end)

	-- Rebirth costs never drop.
	t.test("rebirth costs never drop", function()
		local costs = Config.Rebirth.costs
		expect.equal(#costs, 25)
		for i = 2, #costs do
			expect.truthy(costs[i] >= costs[i - 1])
		end
	end)

	-- Size and quality chances each add up to 100%.
	t.test("size and quality weights add up to 100", function()
		local sizes, qualities = 0, 0
		for _, size in Config.Sizes.list do
			sizes += size.weight
		end
		for _, quality in Config.Qualities.list do
			qualities += quality.weight
		end
		expect.near(sizes, 100, 1e-9)
		expect.near(qualities, 100, 1e-9)
	end)

	-- Mutations: 16, each with a known rarity weight.
	t.test("16 mutations, each with a rarity weight", function()
		expect.equal(#Config.Mutations.list, 16)
		for _, mutation in Config.Mutations.list do
			expect.truthy(Config.Mutations.rarityWeights[mutation.rarity])
		end
	end)

	-- Starting items exist.
	t.test("starting pickaxe and gear exist", function()
		expect.truthy(Pickaxes.byId[Pickaxes.starting])
		local start = Config.Gear.starting
		expect.truthy(Config.Gear.helmetsById[start.helmet])
		expect.truthy(Config.Gear.backpacksById[start.backpack])
		expect.truthy(Config.Gear.glovesById[start.gloves])
		expect.truthy(Config.Gear.bootsById[start.boots])
	end)

	-- Rock health is 4 hits for the recommended pickaxe at level 0.
	t.test("layer 1 rock health is 4x the recommended pickaxe's power", function()
		for _, cave in Caves.list do
			expect.equal(cave.rockHealth, 4 * Pickaxes.byId[cave.recommendedPickaxe].power)
		end
	end)
end
