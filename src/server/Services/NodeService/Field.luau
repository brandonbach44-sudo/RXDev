--!strict
-- One player's rocks on one cave layer: which spawn points hold a rock, rock health,
-- sparkle rocks, geode nodes, damage and breaking. Pure data, no instances, so tests can drive it.
-- NodeService marks special nodes and Mimics through `decorate`; temporary rocks (spore bursts,
-- falling meteors) sit off the spawn points (point 0) and never respawn.

export type Node = {
	id: number,
	point: number, -- index into the layer's spawn points
	position: Vector3,
	hp: number,
	maxHp: number,
	sparkle: boolean,
	geode: boolean, -- a geode node: drops a closed geode instead of a gem
	normal: Vector3, -- the surface's outward direction
	special: string?, -- the cave's special node id (Config.Exploration.specials)
	mimic: boolean?, -- a Mimic: runs when hit
	golden: boolean?, -- a Golden Mimic
	thaw: number?, -- frozen node: hits left that only thaw it
	temp: boolean?, -- off the spawn points; gone once broken
}

export type Options = {
	points: { Vector3 },
	normals: { Vector3 }?,
	rockHealth: number,
	sparkleOneIn: number,
	geodeOneIn: number?,
	geodeBoost: (() -> number)?, -- extra share of geode nodes (Geologist), read at each spawn
	nextId: () -> number, -- ids are unique per player across all of their fields
	rng: Random,
	decorate: ((Node) -> ())?, -- marks special nodes and Mimics on each new rock
}

export type Field = {
	spawnOne: (self: Field, avoidPoint: number?) -> Node?,
	spawn: (self: Field, count: number) -> { Node },
	get: (self: Field, id: number) -> Node?,
	damage: (self: Field, id: number, amount: number) -> (Node?, boolean),
	list: (self: Field) -> { Node },
	count: (self: Field) -> number,
	addTemp: (self: Field, position: Vector3, normal: Vector3, hp: number) -> Node,
	move: (self: Field, id: number, point: number) -> boolean,
	remove: (self: Field, id: number) -> Node?,
	freeNear: (self: Field, position: Vector3, radius: number) -> { number },
}

local Field = {}

function Field.new(options: Options): Field
	local nodes: { [number]: Node } = {}
	local taken: { [number]: boolean } = {}
	local self = {}

	-- Places one rock on a random free spawn point (not `avoidPoint` if another is free).
	function self.spawnOne(_self: Field, avoidPoint: number?): Node?
		local free = {}
		for i in options.points do
			if not taken[i] and i ~= avoidPoint then
				table.insert(free, i)
			end
		end
		if #free == 0 and avoidPoint and not taken[avoidPoint] then
			free = { avoidPoint }
		end
		if #free == 0 then
			return nil
		end
		local point = free[options.rng:NextInteger(1, #free)]
		local node: Node = {
			id = options.nextId(),
			point = point,
			position = options.points[point],
			hp = options.rockHealth,
			maxHp = options.rockHealth,
			sparkle = options.rng:NextInteger(1, options.sparkleOneIn) == 1,
			geode = false,
			normal = if options.normals then options.normals[point] else Vector3.yAxis,
		}
		-- A geode node is never also a sparkle rock: it shows its own round, lumpy look.
		local geodeChance = if options.geodeOneIn
			then (1 + (if options.geodeBoost then options.geodeBoost() else 0)) / options.geodeOneIn
			else 0
		if geodeChance > 0 and options.rng:NextNumber() < geodeChance then
			node.geode, node.sparkle = true, false
		end
		if options.decorate then
			options.decorate(node)
		end
		taken[point] = true
		nodes[node.id] = node
		return node
	end

	-- A rock off the spawn points (point 0): a spore burst's small rock or a fallen meteor.
	function self.addTemp(_self: Field, position: Vector3, normal: Vector3, hp: number): Node
		local node: Node = {
			id = options.nextId(),
			point = 0,
			position = position,
			hp = hp,
			maxHp = hp,
			sparkle = false,
			geode = false,
			normal = normal,
			temp = true,
		}
		nodes[node.id] = node
		return node
	end

	-- Moves a rock to a free spawn point (a Mimic running). False if the point is taken.
	function self.move(_self: Field, id: number, point: number): boolean
		local node = nodes[id]
		if not node or taken[point] or not options.points[point] then
			return false
		end
		if node.point > 0 then
			taken[node.point] = nil
		end
		node.point = point
		node.position = options.points[point]
		node.normal = if options.normals then options.normals[point] else node.normal
		taken[point] = true
		return true
	end

	-- Takes a rock away without breaking it (an escaped Mimic, a faded meteor).
	function self.remove(_self: Field, id: number): Node?
		local node = nodes[id]
		if not node then
			return nil
		end
		nodes[id] = nil
		if node.point > 0 then
			taken[node.point] = nil
		end
		return node
	end

	-- Free spawn points within `radius` studs of a position.
	function self.freeNear(_self: Field, position: Vector3, radius: number): { number }
		local out = {}
		for i, point in options.points do
			if not taken[i] and (point - position).Magnitude <= radius then
				table.insert(out, i)
			end
		end
		return out
	end

	function self.spawn(this: Field, count: number): { Node }
		local out = {}
		for _ = 1, count do
			local node = this:spawnOne()
			if not node then
				break
			end
			table.insert(out, node)
		end
		return out
	end

	function self.get(_self: Field, id: number): Node?
		return nodes[id]
	end

	-- Returns the node and true if this damage broke it (the node is then removed).
	function self.damage(_self: Field, id: number, amount: number): (Node?, boolean)
		local node = nodes[id]
		if not node then
			return nil, false
		end
		node.hp = math.max(0, node.hp - amount)
		if node.hp > 0 then
			return node, false
		end
		nodes[id] = nil
		if node.point > 0 then
			taken[node.point] = nil
		end
		return node, true
	end

	function self.list(_self: Field): { Node }
		local out = {}
		for _, node in nodes do
			table.insert(out, node)
		end
		return out
	end

	function self.count(_self: Field): number
		local n = 0
		for _ in nodes do
			n += 1
		end
		return n
	end

	return self :: any
end

return Field
