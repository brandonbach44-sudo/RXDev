--!strict
-- DataService template and migrations, and StatService.compute on profiles built from them.
-- The live save-and-rejoin check runs in Play through ServerStorage.DevCommands (DevService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Template = require(Services.DataService.Template)
local Migrations = require(Services.DataService.Migrations)
local StatService = require(Services.StatService)
local Config = require(ReplicatedStorage.Shared.Config)

local RunTests = require(script.Parent.Parent.RunTests)

return function(t: RunTests.T)
	local expect = t.expect

	t.test("new profile starts at the current version with Cave 1 open", function()
		local p = Template.new()
		expect.equal(p.version, Migrations.currentVersion)
		expect.equal(p.currency.cash, 0)
		expect.truthy(p.caves["1"].owned)
		expect.equal(p.pickaxes.equipped, "Wooden")
	end)

	t.test("each new profile is a separate copy", function()
		local a, b = Template.new(), Template.new()
		a.currency.cash = 50
		expect.equal(b.currency.cash, 0)
	end)

	-- A profile saved before versioning has no version field.
	t.test("migrate upgrades an unversioned profile to the current version", function()
		local old: { [string]: any } = { currency = { cash = 10 } }
		expect.equal(Migrations.migrate(old), 0)
		expect.equal(old.version, Migrations.currentVersion)
		expect.equal(old.currency.cash, 10)
	end)

	t.test("migrate leaves a current profile alone", function()
		local p: { [string]: any } = { version = Migrations.currentVersion }
		expect.equal(Migrations.migrate(p), Migrations.currentVersion)
		expect.equal(p.version, Migrations.currentVersion)
	end)

	t.test("migrate refuses a profile newer than the server", function()
		expect.throws(function()
			Migrations.migrate({ version = Migrations.currentVersion + 1 })
		end)
	end)

	-- A fresh player: luck 1, Wooden power 1, 0.5 s swings, hardness 1, a 20-gem Pouch.
	t.test("stats of a new player", function()
		local s = StatService.compute(Template.new())
		expect.near(s.gemLuck, 1)
		expect.near(s.sizeLuck, 1)
		expect.near(s.qualityLuck, 1)
		expect.near(s.mutationChance, 0)
		expect.near(s.power, 1)
		expect.near(s.swingSeconds, 0.5)
		expect.equal(s.hardness, 1)
		expect.equal(s.backpackCapacity, 20)
		expect.equal(s.light, 20)
	end)

	-- Steel at level 10 with a Miner's Lamp and Leather Gloves, after 1 rebirth.
	t.test("stats add pickaxe, level, gear and rebirth", function()
		local p = Template.new()
		p.pickaxes.owned.Steel = true
		p.pickaxes.equipped = "Steel"
		p.pickaxes.levels.Steel = 10
		p.gear.helmet = "MinersLamp"
		p.gear.gloves = "LeatherGloves"
		p.gear.backpack = "Rucksack"
		p.rebirths = 1
		local s = StatService.compute(p)
		expect.near(s.gemLuck, (1 + 0.35 + 0.02) * 1.25)
		expect.near(s.power, 50 * 2)
		expect.near(s.swingSeconds, 0.5 / 1.1)
		expect.equal(s.hardness, 6) -- Steel 5, +1 at level 10
		expect.equal(s.backpackCapacity, 120)
	end)

	-- Fortune V adds 0.20 Gem Luck; Lustre III adds 15% Quality Luck; a level 3 Lucky Coin adds 0.14.
	t.test("stats add enchants and charms", function()
		local p = Template.new()
		p.pickaxes.enchants = { { id = "Fortune", level = 5 }, { id = "Lustre", level = 3 } }
		p.charms.owned.LuckyCoin = 3
		p.charms.equipped = { "LuckyCoin" }
		local s = StatService.compute(p)
		expect.near(s.gemLuck, 1 + 0.20 + 0.10 * 1.4)
		expect.near(s.qualityLuck, 1.15)
	end)

	-- An equipped charm the player does not own gives nothing.
	t.test("unowned charms and unknown items give nothing", function()
		local p = Template.new()
		p.charms.equipped = { "LuckyCoin" }
		p.pickaxes.equipped = "NoSuchPickaxe"
		local s = StatService.compute(p)
		expect.near(s.gemLuck, 1)
		expect.near(s.power, Config.Pickaxes.byId.Wooden.power)
	end)

	t.test("Hot Streak multiplies Gem Luck", function()
		local p = Template.new()
		p.wheels.streak = 10
		expect.near(StatService.compute(p).gemLuck, 1.2)
	end)
end
