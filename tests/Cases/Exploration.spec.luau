--!strict
-- Milestone 8: the Explorer's Journal list, special nodes, spots, Mimic and special-node tier
-- rules, temporary rocks and moving Mimics in a field, and the cave mechanic secret rules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Luck = require(ReplicatedStorage.Shared.Odds.Luck)
local SecretOdds = require(ReplicatedStorage.Shared.Odds.Secrets)
local Field = require(ServerScriptService.Server.Services.NodeService.Field)
local RollService = require(ServerScriptService.Server.Services.RollService)
local StatService = require(ServerScriptService.Server.Services.StatService)
local Template = require(ServerScriptService.Server.Services.DataService.Template)
local RunTests = require(script.Parent.Parent.RunTests)

local function newField(points: number, decorate: ((any) -> ())?)
	local list, normals = {}, {}
	for i = 1, points do
		table.insert(list, Vector3.new(i * 3, 0, 0))
		table.insert(normals, Vector3.yAxis)
	end
	local id = 0
	return Field.new({
		points = list,
		normals = normals,
		rockHealth = 10,
		sparkleOneIn = 1_000_000,
		rng = Random.new(4),
		decorate = decorate,
		nextId = function()
			id += 1
			return id
		end,
	})
end

local function secretContext(extra: { [string]: any }): any
	local c: { [string]: any } = {
		cave = 6,
		layer = 1,
		now = os.time(),
		dailyBreaks = 100,
		secondsInCave = 0,
		pickaxeOrder = 1,
		rebirths = 0,
		ascensions = 0,
	}
	for k, v in extra do
		c[k] = v
	end
	return c
end

local function eligible(context: any, id: string): boolean
	for _, secret in SecretOdds.eligible(context) do
		if secret.id == id then
			return true
		end
	end
	return false
end

return function(t: RunTests.T)
	local expect = t.expect

	t.test("every cave has 25 Journal discoveries with unique ids on real layers", function()
		local seen = {}
		for cave = 1, #Config.Caves.list do
			local list = Config.Journal.byCave[cave]
			expect.equal(#list, Config.Journal.perCave)
			local kinds: { [string]: number } = {}
			for _, d in list do
				expect.falsy(seen[d.id])
				seen[d.id] = true
				expect.truthy(d.layer >= 1 and d.layer <= 5)
				kinds[d.kind] = (kinds[d.kind] or 0) + 1
			end
			expect.equal(kinds.zone, 15)
			expect.equal(kinds.hidden, 2)
			expect.equal(kinds.note, 5)
			expect.equal(kinds.duck, 1)
			expect.equal(kinds.egg, 1)
			expect.equal(kinds.challenge, 1)
			-- Layer 1 zones are the cave config's.
			for i, name in Config.Caves.list[cave].zones do
				expect.equal(Config.Journal.byId[`{cave}.zone.{i}`].name, name)
			end
		end
	end)

	t.test("each cave but the Crystal Caverns has its special node, matching the cave config", function()
		for cave, def in Config.Caves.list do
			local special = Config.Exploration.specialByCave[cave]
			if def.specialNode == "geode" then
				expect.falsy(special) -- geodes are GeodeService's
			else
				expect.truthy(special)
				expect.equal((special :: any).id, def.specialNode)
			end
		end
	end)

	t.test("spots multiply: sparkle x vein x glimmer", function()
		local all = Luck.contextMultiplier({ layer = 1, spot = "sparkle", spots = { "vein", "glimmer" } })
		local s = Config.Economy.spotMultipliers
		expect.near(all, s.sparkle * s.vein * s.glimmer, 1e-9)
		expect.near(Luck.contextMultiplier({ layer = 1, spots = { "pocket" } }), s.pocket, 1e-9)
	end)

	t.test("Mimic floors: Epic or better, or the cave's top tier when it is lower", function()
		expect.equal(RollService.floorTier(1, "Common", "Epic"), "Rare")
		expect.equal(RollService.floorTier(3, "Common", "Epic"), "Epic")
		expect.equal(RollService.floorTier(7, "Uncommon", "Legendary"), "Legendary")
		expect.equal(RollService.floorTier(7, "Mythic", "Epic"), "Mythic")
		expect.equal(RollService.floorTier(1, "Common", "Uncommon"), "Uncommon")
	end)

	t.test("tier steps never pass the cave's top and stop at a miss", function()
		local r = Random.new(1)
		expect.equal(RollService.raiseTier(5, "Epic", 1, 1, r), "Legendary")
		expect.equal(RollService.raiseTier(5, "Legendary", 2, 1, r), "Legendary")
		expect.equal(RollService.raiseTier(11, "Common", 2, 1, r), "Rare")
		expect.equal(RollService.raiseTier(11, "Common", 2, 0, r), "Common")
		expect.equal(RollService.raiseTier(11, "Fool", 2, 1, r), "Fool")
	end)

	t.test("a field marks rocks through decorate, moves them and keeps temporary rocks off the points", function()
		local field = newField(10, function(node)
			node.mimic = true
		end)
		local nodes = field:spawn(5)
		expect.truthy(nodes[1].mimic)
		local free = field:freeNear(nodes[1].position, 1000)
		expect.equal(#free, 5)
		local from = nodes[1].point
		expect.truthy(field:move(nodes[1].id, free[1]))
		expect.equal(nodes[1].point, free[1])
		-- The old point is free again; the new one is taken.
		expect.truthy(table.find(field:freeNear(nodes[1].position, 1000), from) ~= nil)
		expect.falsy(field:move(nodes[2].id, free[1]))
		local temp = field:addTemp(Vector3.new(0, 5, 0), Vector3.yAxis, 3)
		expect.equal(temp.point, 0)
		expect.truthy(temp.temp)
		local _, broke = field:damage(temp.id, 3)
		expect.truthy(broke)
		expect.equal(#field:freeNear(Vector3.zero, 1000), 5) -- a temporary rock never held a point
		expect.truthy(field:remove(nodes[2].id))
		expect.equal(#field:freeNear(Vector3.zero, 1000), 6)
	end)

	t.test("cave mechanic secrets need their mechanic", function()
		expect.falsy(eligible(secretContext({ highTide = false }), "RaindropDiamond"))
		expect.truthy(eligible(secretContext({ highTide = true }), "RaindropDiamond"))
		expect.falsy(eligible(secretContext({ cave = 12, perfectHeartbeats = 49 }), "HeartbeatRuby"))
		expect.truthy(eligible(secretContext({ cave = 12, perfectHeartbeats = 50 }), "HeartbeatRuby"))
		expect.falsy(eligible(secretContext({ cave = 11, place = "11.hidden.1", charms = {} }), "ConstellationStone"))
		expect.truthy(
			eligible(
				secretContext({ cave = 11, place = "11.hidden.1", charms = { StarCompass = true } }),
				"ConstellationStone"
			)
		)
	end)

	t.test("a fully discovered cave adds 1% Gem Luck", function()
		local profile = Template.new()
		local before = StatService.compute(profile)
		for _, d in Config.Journal.byCave[2] do
			profile.journal[d.id] = true
		end
		local after = StatService.compute(profile)
		expect.equal(StatService.journalCaves(profile), 1)
		expect.near(after.journalLuck, Config.Journal.fullCaveGemLuck, 1e-9)
		expect.truthy(after.gemLuck > before.gemLuck)
		profile.journal["3.zone.1"] = true
		expect.equal(StatService.journalCaves(profile), 1) -- one zone is not the cave
	end)

	t.test("heat and cold slow walking and swings by the hazard share", function()
		local profile = Template.new()
		local calm = StatService.compute(profile)
		local hot = StatService.compute(profile, nil, 1, 0.3)
		expect.near(hot.swingSeconds, calm.swingSeconds / 0.7, 1e-9)
		expect.near(1 + hot.walkSpeedBonus, (1 + calm.walkSpeedBonus) * 0.7, 1e-9)
	end)
end
