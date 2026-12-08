--!strict
-- Milestone 7: the skill tree, perk stats and key unlocks, respec prices, rebirth and Ascension.
-- "Every perk changes the stat it names" is the first big test: each perk at max rank, alone on
-- a fresh profile, must change its own stats and nothing else.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Luck = require(ReplicatedStorage.Shared.Odds.Luck)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local Variants = require(ReplicatedStorage.Shared.Odds.Variants)
local SecretOdds = require(ReplicatedStorage.Shared.Odds.Secrets)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local Prices = require(ReplicatedStorage.Shared.Prices)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)
local Services = ServerScriptService.Server.Services
local StatService = require(Services.StatService)
local AutomationService = require(Services.AutomationService)
local RebirthService = require(Services.RebirthService)
local Template = require(Services.DataService.Template)
local Migrations = require(Services.DataService.Migrations)
local RunTests = require(script.Parent.Parent.RunTests)

local Perks = Config.Perks

-- Stats a perk effect shows up in, besides the effect's own name.
local DERIVED: { [string]: { string } } = {
	perkLuck = { "gemLuck" },
	swingSpeed = { "swingSeconds" },
	backpackBonus = { "backpackCapacity" },
	walkSpeed = { "walkSpeedBonus" },
}
-- Effect names that are not Stats fields themselves.
local ONLY_DERIVED = { swingSpeed = true, backpackBonus = true, walkSpeed = true }

local function statsWith(perks: { [string]: number }): { [string]: any }
	local profile = Template.new()
	profile.perks = perks
	return StatService.compute(profile) :: any
end

local function key(gemId: string): string
	return GemKey.encode(gemId, Config.Sizes.default, Config.Qualities.default)
end

return function(t: RunTests.T)
	local expect = t.expect

	t.test("the tree has 68 perks costing 498 points, split as the Skill Tree tab says", function()
		expect.equal(#Perks.list, 68)
		expect.equal(Perks.fullCost(), 498)
		local totals: { [string]: number } = {}
		for _, perk in Perks.list do
			totals[perk.branch] = (totals[perk.branch] or 0) + perk.ranks * perk.cost
		end
		expect.equal(totals.Prospector, 97)
		expect.equal(totals.Gemcutter, 106)
		expect.equal(totals.Miner, 91)
		expect.equal(totals.Merchant, 90)
		expect.equal(totals.Explorer, 114)
		-- Each branch has exactly one capstone, at tier 5, costing 10.
		for _, branch in Perks.branches do
			local capstones = 0
			for _, perk in Perks.byBranch[branch] do
				if perk.tier == 5 then
					capstones += 1
					expect.equal(perk.cost * perk.ranks, 10)
				end
			end
			expect.equal(capstones, 1)
		end
	end)

	t.test("the Prospector branch gives +1.10 Gem Luck, under the +1.5 cap", function()
		local full = {}
		for _, perk in Perks.byBranch.Prospector do
			full[perk.id] = perk.ranks
		end
		expect.near(Perks.totals(full).perkLuck, 1.10, 1e-9)
		expect.truthy(Config.Economy.perkLuckCap >= 1.10)
	end)

	t.test("every perk at max rank changes exactly the stats it names", function()
		local base = statsWith({})
		for _, perk in Perks.list do
			local stats = statsWith({ [perk.id] = perk.ranks })
			local allowed: { [string]: boolean } = { keys = perk.key ~= nil }
			for stat, amount in perk.effects do
				allowed[stat] = true
				local derivedList: { string } = DERIVED[stat] or {}
				for _, derived in derivedList do
					allowed[derived] = true
				end
				-- The named stat moved by ranks x amount (stats that are only derived are checked
				-- by moving at all).
				if not ONLY_DERIVED[stat] then
					local expected = amount * perk.ranks
					if stat == "hardness" or stat == "sizeLuck" or stat == "qualityLuck" then
						expect.near(stats[stat] - base[stat], expected, 1e-9)
					elseif stat == "power" then
						expect.near(stats.power / base.power, 1 + expected, 1e-9)
					elseif stat == "pityReduction" then
						expect.near(stats[stat], math.min(expected, Perks.pityReductionMax), 1e-9)
					else
						expect.near(stats[stat] - (base[stat] or 0), expected, 1e-9)
					end
				end
			end
			for field, value in stats do
				-- Table stats (charmStats) compare by contents.
				local same = value == base[field]
				if type(value) == "table" and type(base[field]) == "table" then
					same = true
					for k, v in value do
						same = same and base[field][k] == v
					end
					for k in base[field] do
						same = same and value[k] ~= nil
					end
				end
				if field ~= "keys" and not allowed[field] and not same then
					error(`{perk.id} changed {field} ({base[field]} -> {value})`)
				end
			end
			for stat in perk.effects do
				local moved = false
				local fields: { string } = { stat }
				for _, derived in DERIVED[stat] or {} :: { string } do
					table.insert(fields, derived)
				end
				for _, field in fields do
					moved = moved or stats[field] ~= base[field]
				end
				if not moved then
					error(`{perk.id} did not change {stat}`)
				end
			end
			if perk.key then
				expect.truthy(stats.keys[perk.key])
			else
				expect.equal(next(stats.keys), nil)
			end
		end
	end)

	t.test("Gem Luck from perks reaches the luck formula, capped at +1.5", function()
		local base = statsWith({})
		local stats = statsWith({ KeenEye = 5 })
		expect.near(stats.gemLuck - base.gemLuck, 0.10, 1e-9)
		local parts = { gear = 0, perks = 3, boosts = 0, rebirths = 0, ascensions = 0, streakDays = 0 }
		expect.near(Luck.gemLuck(parts), 1 + Config.Economy.perkLuckCap, 1e-9)
	end)

	t.test("tiers open at 5, 15, 30 and 50 points spent above them", function()
		expect.falsy(Perks.tierOpen({ KeenEye = 4 }, "Prospector", 2))
		expect.truthy(Perks.tierOpen({ KeenEye = 5 }, "Prospector", 2))
		expect.falsy(Perks.valid({ LuckyHands = 1 }))
		expect.truthy(Perks.valid({ KeenEye = 5, LuckyHands = 1 }))
		-- Points in another branch never open this one.
		expect.falsy(Perks.tierOpen({ Polisher = 5 }, "Prospector", 2))
		-- Tier 3 needs 15 in tiers 1 and 2; ranks in tier 3 itself do not count.
		expect.truthy(Perks.valid({ KeenEye = 5, RockReader = 3, LuckyHands = 4, FortunesFavour = 5 }))
		expect.falsy(Perks.valid({ KeenEye = 5, LuckyHands = 3, FortunesFavour = 5 }))
		expect.falsy(Perks.valid({ KeenEye = 6 }))
		expect.falsy(Perks.valid({ NotAPerk = 1 }))
	end)

	---------------------------------------------------------------- key unlocks

	t.test("Glitch Theory lets Glitched roll outside Void Rift", function()
		expect.equal(Variants.glitchedMultiplier({ cave = 1 }), 0)
		expect.truthy(Variants.glitchedMultiplier({ cave = 1, glitchTheory = true }) > 0)
	end)

	t.test("Dark Arts, Archaeologist, Double Strike and Event Attunement open their mutations", function()
		local function possible(context: any, id: string): boolean
			local ids = Variants.possibleMutations(context)
			return table.find(ids, id) ~= nil
		end
		local blood = { cave = 1, layer = 1, node = "blood", event = "BloodMoon", perks = {} }
		expect.falsy(possible(blood, "Cursed"))
		blood.perks = { DarkArts = 1 }
		expect.truthy(possible(blood, "Cursed"))

		local deep = { cave = 1, layer = 3, perks = {} }
		expect.falsy(possible(deep, "Fossil"))
		deep.perks = { Archaeologist = 1 }
		expect.truthy(possible(deep, "Fossil"))

		expect.falsy(possible({ cave = 1, layer = 1, perks = {} }, "Twin"))
		expect.truthy(possible({ cave = 1, layer = 1, perks = { DoubleStrike = 1 } }, "Twin"))

		local plain = { cave = 1, layer = 1, event = "CrystalBloom", perks = {} } :: any
		expect.falsy(possible(plain, "Bloomed"))
		plain.attuned = true
		expect.truthy(possible(plain, "Bloomed"))
	end)

	t.test("Double Mutation rolls a second, different mutation", function()
		local context = { cave = 5, layer = 5, perks = {} } -- Frozen (Cave 5) and Fossil (layer 5)
		local rng = Random.new(7)
		local seen = false
		for _ = 1, 2000 do
			local second = Variants.rollSecondMutation(context, "Frozen", 1, 100, 1, rng)
			if second then
				seen = true
				expect.truthy(second ~= "Frozen")
			end
		end
		expect.truthy(seen)
		expect.equal(Variants.rollSecondMutation(context, "Frozen", 0, 100, 1, rng), nil)
	end)

	t.test("the perk secrets need their perk's condition", function()
		local function eligible(extra: { [string]: any }): { [string]: boolean }
			local context: any = {
				cave = 1,
				layer = 1,
				now = 0,
				dailyBreaks = 999,
				secondsInCave = 0,
				pickaxeOrder = 1,
				rebirths = 0,
				ascensions = 0,
			}
			for k, v in extra do
				context[k] = v
			end
			local out = {}
			for _, secret in SecretOdds.eligible(context) do
				out[secret.id] = true
			end
			return out
		end
		expect.falsy(eligible({}).ShatteredStar)
		expect.truthy(eligible({ secondLook = true }).ShatteredStar)
		expect.truthy(eligible({ luckyStreakFull = true }).FourLeafEmerald)
		expect.truthy(eligible({ twinSame = true }).Twinflame)
		expect.falsy(eligible({ tier = "Common", quality = "Glitched" }).GlitchInTheGem)
		expect.truthy(eligible({ glitchTheory = true, tier = "Common", quality = "Glitched" }).GlitchInTheGem)
		expect.falsy(eligible({ glitchTheory = true, tier = "Rare", quality = "Glitched" }).GlitchInTheGem)
		expect.truthy(eligible({ rebirths = 10, breaksSinceRebirth = 3 }).RebirthStone)
	end)

	t.test("Smart Targeting is the perk the Auto-Miner's extra modes check", function()
		for _, perkId: string in Config.Economy.autoMiner.perkModes :: { [string]: string } do
			local perk = Perks.byId[perkId]
			expect.truthy(perk and perk.key == "SmartTargeting")
		end
	end)

	t.test("Drone Engineer, Overclock, Fuel Saver and Bigger Drone Vault change drones", function()
		local profile = Template.new()
		local base = AutomationService.droneMods(profile)
		expect.equal(base.plots, Config.Drones.plotsPerCave)
		profile.perks = { DroneEngineer = 1, DroneOverclock = 5, FuelSaver = 3 }
		profile.tokenShop = { BiggerDroneVault = 2 }
		local mods = AutomationService.droneMods(profile)
		expect.equal(mods.plots, Config.Drones.plotsPerCave + 1)
		expect.near(mods.speed, 1.25, 1e-9)
		expect.near(mods.burn, 0.55, 1e-9)
		expect.near(mods.vault, 2, 1e-9)
		local drone = Config.Drones.byId.Rusty
		local plot = { fuel = 11, vault = {}, stored = 0, at = 0 }
		-- 100 s: 10 rolls at base, 12 with Overclock; fuel 11 lasts 20 rolls with Fuel Saver.
		expect.equal((AutomationService.rollsDue(plot, drone, 100, 1)), 10)
		expect.equal((AutomationService.rollsDue(plot, drone, 100, 1, mods)), 12)
		expect.equal((AutomationService.rollsDue(plot, drone, 1000, 1)), 11)
		expect.equal((AutomationService.rollsDue(plot, drone, 1000, 1, mods)), 20)
	end)

	t.test("Night Shift, Long Nap and Bedroll raise offline rate and hours", function()
		local profile = Template.new()
		local rate, hours = AutomationService.offlineTerms(profile)
		expect.near(rate, 0.05, 1e-9)
		expect.equal(hours, 2)
		profile.perks = { NightShift = 4, LongNap = 4 }
		profile.tokenShop = { Bedroll = 1 }
		rate, hours = AutomationService.offlineTerms(profile)
		expect.near(rate, 0.15, 1e-9)
		expect.equal(hours, 11)
	end)

	---------------------------------------------------------------- stat perk effects

	t.test("Pity Pact shortens pity, Depth Sense adds layer luck, Lucky Streak caps at +25%", function()
		local rare = Config.Tiers.byId.Rare
		expect.equal(Roll.pityLimit(rare, 0), rare.pityLimit)
		expect.equal(Roll.pityLimit(rare, 0.15), math.ceil((rare.pityLimit :: number) * 0.85))
		local plain = Luck.contextMultiplier({ layer = 3 })
		local sensed = Luck.contextMultiplier({ layer = 3, depthBonus = 0.09 })
		expect.near(sensed - plain, 0.18, 1e-9)
		expect.near(Perks.streakMultiplier(10), 1.10, 1e-9)
		expect.near(Perks.streakMultiplier(100), 1.25, 1e-9)
	end)

	t.test("Steady Hands, Giant Slayer and Prism Mastery shape sizes and qualities", function()
		local base = Variants.qualityChances(1, { cave = 1 })
		local steady = Variants.qualityChances(1, { cave = 1, lowQualityCut = 0.6 })
		expect.truthy(steady[1] < base[1] and steady[2] < base[2])
		local prism = Variants.qualityChances(1, { cave = 1, prismLuck = 0.5 })
		local prismatic = table.find(
			(function()
				local ids = {}
				for _, q in Config.Qualities.list do
					table.insert(ids, q.id)
				end
				return ids
			end)(),
			"Prismatic"
		) :: number
		expect.truthy(prism[prismatic] > base[prismatic])
		local sizes = Variants.sizeChances(1)
		local giant = Variants.sizeChances(1, 0.3)
		expect.truthy(giant[#giant] > sizes[#sizes])
	end)

	t.test("Hold Steady ramps over 3 seconds", function()
		expect.equal(Perks.holdRamp(0, 5), 0)
		expect.near(Perks.holdRamp(0.15, 1.5), 0.075, 1e-9)
		expect.near(Perks.holdRamp(0.15, 10), 0.15, 1e-9)
	end)

	t.test("Cheapskate, Swift Climb and Deep Delver lower prices", function()
		expect.equal(Prices.gear(1000, 0.15), 850)
		expect.equal(Prices.upgrade("Stone", 1, 0), Config.Pickaxes.upgradeCost("Stone", 1))
		expect.equal(Prices.layer(2, 2, 0.5), math.floor(Config.Caves.layerPrice(2, 2) * 0.5))
		local owner = { bestPickaxe = "Iron", tokenShop = { SwiftClimb = 5 } }
		local stone = Config.Pickaxes.byId.Stone
		expect.equal(Prices.pickaxe(owner, "Stone"), math.floor(stone.price * 0.9))
		expect.equal(Prices.pickaxe(owner, "Iron"), Config.Pickaxes.byId.Iron.price) -- not below the best
	end)

	---------------------------------------------------------------- respec and rebirth rules

	t.test("the first respec is free; later ones rise with level", function()
		expect.equal(RebirthRules.respecCost(50, 0), 0)
		expect.equal(RebirthRules.respecCost(50, 1), 500 * 50 ^ 2)
		expect.truthy(RebirthRules.respecCost(100, 1) > RebirthRules.respecCost(50, 1))
	end)

	t.test("rebirth costs follow the table, and the 25th reset is Ascension 1", function()
		expect.equal(RebirthRules.cost(0, 0), 28_000_000)
		expect.equal(RebirthRules.cost(24, 0), 54_000_000_000_000)
		expect.falsy(RebirthRules.ascensionNext(23, 0))
		expect.truthy(RebirthRules.ascensionNext(24, 0))
		expect.truthy(RebirthRules.ascensionNext(9, 1))
		expect.equal(RebirthRules.cost(0, 1), 28_000_000_000_000)
		expect.equal(RebirthRules.cost(0, 10), 86_000_000_000_000)
		expect.truthy(RebirthRules.cost(0, 11) > RebirthRules.cost(0, 10))
		-- Costs never drop within an Ascension.
		for a = 0, 12 do
			for n = 1, RebirthRules.resetsPerAscension(a) - 1 do
				expect.truthy(RebirthRules.cost(n, a) >= RebirthRules.cost(n - 1, a))
			end
		end
	end)

	t.test("the screen's luck gain is the formula's next step", function()
		local now, after = RebirthRules.luckAfter(0, 0)
		expect.near(now, 1, 1e-9)
		expect.near(after, 1.25, 1e-9)
		local _, ascend = RebirthRules.luckAfter(24, 0)
		expect.near(ascend, 1.75, 1e-9)
	end)

	t.test("Head Start restarts 3, then 2, tiers below the best; 1 after any Ascension", function()
		expect.equal(RebirthRules.headStart("Cobalt", 0, 0), Config.Pickaxes.starting)
		local cobalt = Config.Pickaxes.byId.Cobalt.order
		local function order(id: string): number
			return Config.Pickaxes.byId[id].order
		end
		expect.equal(order(RebirthRules.headStart("Cobalt", 0, 1)), cobalt - 3)
		expect.equal(order(RebirthRules.headStart("Cobalt", 0, 2)), cobalt - 2)
		expect.equal(order(RebirthRules.headStart("Cobalt", 1, 0)), cobalt - 1)
		expect.equal(RebirthRules.headStart("Stone", 0, 1), Config.Pickaxes.starting)
	end)

	-- A profile mid-game: Cave 5, gear, perks, gems, companions, drones and currencies.
	local function midGame(): any
		local p: any = Template.new()
		for cave = 1, 5 do
			p.caves[tostring(cave)] = { owned = true, layers = 2 }
		end
		p.currency = { cash = 50_000_000, prisms = 40, dust = 900, shards = 3, rebirthTokens = 4 }
		p.pickaxes.owned = { Wooden = true, Stone = true, Copper = true, Iron = true, Steel = true }
		p.pickaxes.levels = { Steel = 7 }
		p.pickaxes.equipped = "Steel"
		p.pickaxes.enchants = { { id = "Fortune", level = 2 } }
		p.bestPickaxe = "Steel"
		p.gear = { helmet = "MinersLamp", backpack = "Satchel", gloves = "LeatherGloves", boots = "WorkBoots" }
		p.unlocks = { autoSwing = true, autoMiner = true }
		p.perks = { KeenEye = 5 }
		p.perkPoints = 7
		p.level = 30
		p.backpack = { [key("Topaz")] = 12, [key("Sapphire")] = 2 }
		p.locked = { [key("Sapphire")] = true }
		p.storage = { [key("Ruby")] = 1 }
		p.book = { Topaz = { found = 12 } }
		p.pity = { Rare = 30, Epic = 200 }
		p.companions =
			{ RockBuddy = { id = "RockBuddy", level = 3, xp = 0, shiny = false, rainbow = false, spares = 0 } }
		p.drones = { ["3"] = { { drone = "Rusty", fuel = 5, vault = {}, stored = 0, at = 0 } } }
		p.geodes = { ["2"] = 3 }
		p.run = { bestRank = 5, breaks = 400, startedAt = 0 }
		return p
	end

	t.test("a rebirth resets cash, pickaxes, gear, unlocks, bag and pity, and keeps the rest", function()
		local p = midGame()
		local changes, tokens = RebirthService.reset(p, false, 100)
		-- Tokens: best tier (Legendary 5) + 5 caves.
		expect.equal(tokens, 10)
		expect.equal(p.currency.rebirthTokens, 14)
		-- Resets
		expect.equal(p.currency.cash, 0)
		expect.equal(p.pickaxes.equipped, Config.Pickaxes.starting) -- no Head Start bought
		expect.falsy(p.pickaxes.owned.Steel)
		expect.equal(p.pickaxes.levels.Steel, nil)
		expect.equal(p.gear.helmet, Config.Gear.starting.helmet)
		expect.equal(p.gear.boots, Config.Gear.starting.boots)
		expect.equal(p.unlocks.autoSwing, nil)
		expect.equal(p.unlocks.autoMiner, nil)
		expect.equal(p.backpack[key("Topaz")], nil)
		expect.equal(changes[key("Topaz")], 0)
		expect.equal(next(p.pity), nil)
		expect.equal(p.run.bestRank, 0)
		expect.equal(p.run.breaks, 0)
		expect.equal(p.rebirths, 1)
		expect.equal(p.stats.totalRebirths, 1)
		-- Keeps
		expect.equal(p.backpack[key("Sapphire")], 2) -- locked
		expect.equal(p.storage[key("Ruby")], 1)
		expect.truthy(p.caves["5"].owned)
		expect.equal(p.caves["5"].layers, 2)
		expect.equal(p.perks.KeenEye, 5)
		expect.equal(p.perkPoints, 7)
		expect.equal(p.level, 30)
		expect.equal(p.book.Topaz.found, 12)
		expect.truthy(p.companions.RockBuddy)
		expect.equal(p.drones["3"][1].drone, "Rusty")
		expect.equal(p.geodes["2"], 3)
		expect.equal(p.pickaxes.enchants[1].id, "Fortune")
		expect.equal(p.currency.prisms, 40)
		expect.equal(p.currency.dust, 900)
		expect.equal(p.currency.shards, 3)
		expect.equal(p.bestPickaxe, "Steel")
		expect.equal(p.ascensions, 0)
	end)

	t.test("token upgrades: Head Start, Early Automation, Pity Memory and Gem Memory", function()
		local p = midGame()
		p.tokenShop = { HeadStart = 1, EarlyAutomation = 1, PityMemory = 2, GemMemory = 1 }
		RebirthService.reset(p, false)
		local steel = Config.Pickaxes.byId.Steel.order
		expect.equal(Config.Pickaxes.byId[p.pickaxes.equipped].order, math.max(1, steel - 3))
		expect.truthy(p.unlocks.autoSwing)
		expect.equal(p.unlocks.autoMiner, nil)
		expect.equal(p.pity.Rare, 15)
		expect.equal(p.pity.Epic, 100)
		-- Gem Memory keeps one copy of the best unlocked gem (Topaz is the only one).
		expect.equal(p.backpack[key("Topaz")], 1)
		expect.equal(p.tokenShop.HeadStart, 1) -- the shop stays through a rebirth
	end)

	t.test("an Ascension also resets n, tokens and the shop, and gives 4 perk points", function()
		local p = midGame()
		p.rebirths = 24
		p.stats.totalRebirths = 24
		p.tokenShop = { HeadStart = 2, EarlyAutomation = 1 }
		local _, tokens = RebirthService.reset(p, true)
		expect.equal(tokens, 0)
		expect.equal(p.rebirths, 0)
		expect.equal(p.ascensions, 1)
		expect.equal(p.currency.rebirthTokens, 0)
		expect.equal(next(p.tokenShop), nil)
		expect.equal(p.perkPoints, 11)
		expect.equal(p.stats.totalRebirths, 25)
		expect.equal(p.unlocks.autoSwing, nil) -- the shop is gone, so Early Automation is too
		local steel = Config.Pickaxes.byId.Steel.order
		expect.equal(Config.Pickaxes.byId[p.pickaxes.equipped].order, steel - 1) -- 1 below after Ascension
		expect.equal(RebirthService.ascensionPoints(25), 0) -- capped at 100 points
	end)

	t.test("migration 6 -> 7 adds the token shop, the run and the best pickaxe", function()
		local old: { [string]: any } = {
			version = 6,
			rebirths = 2,
			pickaxes = { owned = { Wooden = true, Iron = true, Stone = true } },
			stats = { breaks = 5 },
		}
		Migrations.migrate(old)
		expect.equal(old.version, Migrations.currentVersion)
		expect.equal(old.bestPickaxe, "Iron")
		expect.equal(old.perkRespecs, 0)
		expect.equal(old.run.bestRank, 0)
		expect.equal(old.stats.totalRebirths, 2)
		expect.equal(old.stats.xpEarned, 0)
		expect.truthy(type(old.tokenShop) == "table")
	end)
end
