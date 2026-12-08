--!strict
-- A player's rock field: spawning on free points, damage, breaking and respawning.
local ServerScriptService = game:GetService("ServerScriptService")

local Field = require(ServerScriptService.Server.Services.NodeService.Field)
local RunTests = require(script.Parent.Parent.RunTests)

local function newField(points: number, seed: number, sparkleOneIn: number?)
	local list = {}
	for i = 1, points do
		table.insert(list, Vector3.new(i * 10, 0, 0))
	end
	local id = 0
	return Field.new({
		points = list,
		rockHealth = 4,
		sparkleOneIn = sparkleOneIn or 20,
		rng = Random.new(seed),
		nextId = function()
			id += 1
			return id
		end,
	})
end

return function(t: RunTests.T)
	local expect = t.expect

	t.test("spawns 40 rocks on 40 different points", function()
		local field = newField(90, 1)
		local nodes = field:spawn(40)
		expect.equal(#nodes, 40)
		expect.equal(field:count(), 40)
		local used = {}
		for _, node in nodes do
			expect.falsy(used[node.point])
			used[node.point] = true
			expect.equal(node.hp, 4)
		end
	end)

	t.test("stops at the number of spawn points", function()
		local field = newField(5, 2)
		expect.equal(#field:spawn(40), 5)
		expect.equal(field:spawnOne(), nil)
	end)

	t.test("damage lowers health; the last hit breaks and frees the point", function()
		local field = newField(1, 3)
		local node = field:spawn(1)[1]
		local after, broke = field:damage(node.id, 3)
		expect.equal((after :: any).hp, 1)
		expect.falsy(broke)
		local _, brokeNow = field:damage(node.id, 3)
		expect.truthy(brokeNow)
		expect.equal(field:get(node.id), nil)
		expect.equal(field:count(), 0)
		expect.truthy(field:spawnOne()) -- the point is free again
	end)

	t.test("hits on unknown or broken rocks do nothing", function()
		local field = newField(3, 4)
		local node = field:spawn(1)[1]
		field:damage(node.id, 99)
		local again, broke = field:damage(node.id, 1)
		expect.equal(again, nil)
		expect.falsy(broke)
		expect.equal((field:damage(12345, 1)), nil)
	end)

	t.test("a respawn avoids the point that just broke when another is free", function()
		for seed = 1, 50 do
			local field = newField(2, seed)
			local node = field:spawn(1)[1]
			field:damage(node.id, 99)
			local respawned = field:spawnOne(node.point) :: Field.Node
			assert(respawned.point ~= node.point, "respawned on the same point")
		end
	end)

	t.test("about 1 rock in 20 sparkles", function()
		local sparkles, n = 0, 0
		for seed = 1, 400 do
			for _, node in newField(50, seed):spawn(50) do
				n += 1
				if node.sparkle then
					sparkles += 1
				end
			end
		end
		local p = 1 / 20
		local sigma = math.sqrt(p * (1 - p) / n)
		assert(math.abs(sparkles / n - p) <= 4 * sigma, `sparkle share {sparkles / n}`)
	end)
end
