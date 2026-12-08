--!strict
-- Personal rocks. Each player has their own rocks on every layer they can mine; the server
-- keeps them as data and sends each player only their own list, which their client draws.
-- Nobody else's rocks exist on your screen, and the server only accepts hits on your own.
--
-- A hit is accepted when: the rock is yours, your character is within hitRangeStuds of it,
-- a swing's worth of time has passed since your last hit, and your backpack is not full.
-- Broken rocks respawn on another free spawn point after 5 to 10 seconds.
--
-- Spawn points: workspace.World.Caves.Cave<N>.Layer<L>.NodeSpawns, thin invisible parts built
-- in Studio flush with a wall or floor. A marker's position is the surface point and its
-- UpVector the outward surface normal, so nodes sit in walls and floors alike. Every cave
-- uses the same code; it only needs its own map, markers and node looks (Config.Looks).
--
-- Accepted hits and finds are relayed to other players within othersSeeStuds, so they see
-- you swing and see your gem reveals (never your rocks).
--
-- A shattered gem (too hard for the pickaxe) still breaks the rock and pays XP, but goes to
-- Dust instead of the backpack. Buying a cave or layer adds its rocks (NodeService.refresh).
--
-- Geode nodes (1 in 120; 1 in 75 in Cave 3) drop a closed geode instead of a gem. Worker
-- companions hit rocks through workerHit (CompanionService paces them); their finds roll at
-- half luck. Break listeners (NodeService.onBreak) count roll milestones.
--
-- Perks: Crit Strike (double damage), Hold Steady (swings speed up while you keep hitting),
-- Shockwave (a break may hit nearby rocks for half damage), Geologist (more geode nodes),
-- Double Strike (a second roll on one break) and Pocket Change (bonus cash on each kept find).
--
-- API: NodeService.hit(player, nodeId), NodeService.nodesOf(player), NodeService.refresh(player),
--      NodeService.lastHitAt(player), NodeService.workerHit(player, nodeId, crit),
--      NodeService.nearest(player, position, radius), NodeService.setSwingScale(player, scale),
--      NodeService.onBreak(fn)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local RollService = require(script.Parent.RollService)
local InventoryService = require(script.Parent.InventoryService)
local LevelService = require(script.Parent.LevelService)
local Field = require(script.Field)
local EventService = require(script.Parent.EventService)
local GeodeService = require(script.Parent.GeodeService)
local Finds = require(script.Parent.Finds)

type Node = Field.Node

-- Lets a hit through slightly early, so network jitter never eats a fair swing.
local SWING_TOLERANCE = 0.75

type Layer = { cave: number, layer: number, points: { Vector3 }, normals: { Vector3 } }
type PlayerState = {
	fields: { [string]: { field: Field.Field, layer: Layer } },
	owner: { [number]: string }, -- nodeId -> field key
	nextId: number,
	kinds: { [number]: string }, -- nodeId -> event node kind ("meteor", "bloom", "blood")
	lastHit: number, -- os.clock, for the swing rate check
	lastHitAt: number, -- os.time, for "active" checks
	swingScale: number, -- 1 for hand mining; slower while the Auto-Miner runs
	holdStart: number, -- os.clock when the current run of back-to-back hits began (Hold Steady)
}

local NodeService = {}

local layers: { [string]: Layer } = {}
local states: { [Player]: PlayerState } = {}
local breakListeners: { (Player, { [string]: any }) -> () } = {}
local rng = Random.new()

local function layerKey(cave: number, layer: number): string
	return `{cave}:{layer}`
end

-- Reads every layer's spawn points from the world once, at start.
local function loadLayers()
	local world = workspace:WaitForChild("World")
	local caves = world:WaitForChild("Caves")
	for _, caveFolder in caves:GetChildren() do
		local cave = tonumber(string.match(caveFolder.Name, "^Cave(%d+)$"))
		if not cave then
			continue
		end
		for _, layerFolder in caveFolder:GetChildren() do
			local layer = tonumber(string.match(layerFolder.Name, "^Layer(%d+)$"))
			local spawns = layerFolder:FindFirstChild("NodeSpawns")
			if layer and spawns then
				local points, normals = {}, {}
				for _, marker in spawns:GetChildren() do
					if marker:IsA("BasePart") then
						table.insert(points, marker.Position)
						table.insert(normals, marker.CFrame.UpVector)
					end
				end
				layers[layerKey(cave, layer)] = { cave = cave, layer = layer, points = points, normals = normals }
			end
		end
	end
end

-- What the client needs to draw a node. `replaces` is the broken node this one regrows for.
local function view(node: Node, layer: Layer, replaces: number?, kind: string?)
	return {
		id = node.id,
		position = node.position,
		normal = layer.normals[node.point],
		replaces = replaces,
		hp = node.hp,
		maxHp = node.maxHp,
		sparkle = node.sparkle,
		geode = node.geode,
		kind = kind,
		cave = layer.cave,
		layer = layer.layer,
	}
end

-- The current world event's node kind, or nil when the event has no special nodes.
local function eventKind(): string?
	return EventService.now().event.node
end

-- Makes up to eventNodesPerLayer of the player's rocks on each layer the current event's node
-- kind. Returns { [nodeId] = kind } for the rocks it changed.
local function topUpKinds(state: PlayerState): { [number]: string }
	local kind = eventKind()
	local changed = {}
	if not kind then
		return changed
	end
	for _, entry in state.fields do
		local plain, count = {}, 0
		for _, node in entry.field:list() do
			if state.kinds[node.id] == kind then
				count += 1
			elseif not state.kinds[node.id] then
				table.insert(plain, node)
			end
		end
		while count < Config.Events.eventNodesPerLayer and #plain > 0 do
			local node = table.remove(plain, rng:NextInteger(1, #plain)) :: Node
			state.kinds[node.id] = kind
			changed[node.id] = kind
			count += 1
		end
	end
	return changed
end

-- Creates the player's rocks on every layer they own that exists in the world and has no
-- rocks yet, and sends the new ones. Safe to call again after a purchase.
function NodeService.refresh(player: Player)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local state = states[player]
	if not state then
		state = {
			fields = {},
			owner = {},
			nextId = 0,
			kinds = {},
			lastHit = 0,
			lastHitAt = 0,
			swingScale = 1,
			holdStart = 0,
		}
		states[player] = state
	end
	local spawned = {}
	for key, layer in layers do
		local cave = profile.caves[tostring(layer.cave)]
		if cave and cave.owned and layer.layer <= cave.layers and not state.fields[key] then
			local field = Field.new({
				points = layer.points,
				rockHealth = Config.Caves.rockHealth(layer.cave, layer.layer),
				sparkleOneIn = Config.Economy.sparkleOneIn,
				geodeOneIn = Config.Economy.geodes.nodeOneInByCave[layer.cave] or Config.Economy.geodes.nodeOneIn,
				geodeBoost = function()
					return StatService.get(player, "specialNodes") or 0
				end,
				rng = rng,
				nextId = function()
					state.nextId += 1
					return state.nextId
				end,
			})
			state.fields[key] = { field = field, layer = layer }
			for _, node in field:spawn(math.min(Config.Economy.rocksPerPlayer, #layer.points)) do
				state.owner[node.id] = key
				table.insert(spawned, view(node, layer))
			end
		end
	end
	local kinds = topUpKinds(state)
	for _, item in spawned do
		item.kind = kinds[item.id]
	end
	if #spawned > 0 then
		Net.fire("NodesSpawned", player, spawned)
	end
end

-- When the player last landed an accepted hit (os.time), or 0. Friends-in-server luck
-- counts friends who mined recently.
function NodeService.lastHitAt(player: Player): number
	local state = states[player]
	return if state then state.lastHitAt else 0
end

function NodeService.nodesOf(player: Player): { any }
	local state = states[player]
	local out = {}
	if state then
		for _, entry in state.fields do
			for _, node in entry.field:list() do
				table.insert(out, view(node, entry.layer, nil, state.kinds[node.id]))
			end
		end
	end
	return out
end

local function respawnLater(player: Player, key: string, avoidPoint: number, brokenId: number)
	task.delay(rng:NextNumber(Config.Economy.rockRespawnSeconds.min, Config.Economy.rockRespawnSeconds.max), function()
		local state = states[player]
		local entry = state and state.fields[key]
		if not (state and entry) then
			return -- the player left
		end
		local node = entry.field:spawnOne(avoidPoint)
		if node then
			state.owner[node.id] = key
			local kinds = topUpKinds(state)
			Net.fire("NodesSpawned", player, { view(node, entry.layer, brokenId, kinds[node.id]) })
			kinds[node.id] = nil
			if next(kinds) then
				Net.fire("NodeKinds", player, kinds)
			end
		end
	end)
end

-- Tells the other players near `position` about something `player` did there.
local function showOthers(name: string, player: Player, position: Vector3, ...: any)
	local range = Config.Economy.othersSeeStuds
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and (root.Position - position).Magnitude <= range then
				Net.fire(name, other, player, position, ...)
			end
		end
	end
end

-- Damage a player's swing deals here: power, plus Lava Salamander's bonus in the hot caves.
local function swingDamage(player: Player, cave: number): number
	local power = StatService.get(player, "power") or 1
	if Config.Companions.hotCaves[cave] then
		power *= 1 + (StatService.get(player, "hotCaveDamage") or 0)
	end
	return power
end

-- Breaks `node` (already removed from its field): rolls the find (or drops a geode), pays it,
-- tells the owner and nearby players, tells break listeners and schedules the regrowth.
local function breakNode(player: Player, state: PlayerState, key: string, node: Node, source: string)
	local entry = state.fields[key]
	local cave, layer = entry.layer.cave, entry.layer.layer
	local nodeId = node.id
	local normal = entry.layer.normals[node.point]
	state.owner[nodeId] = nil
	local kind = state.kinds[nodeId]
	state.kinds[nodeId] = nil
	Net.fire("NodeBroken", player, nodeId)

	local finds: { RollService.Find } = {}
	if node.geode then
		GeodeService.add(player, cave, 1)
		Net.fire("GeodeFound", player, { nodeId = nodeId, position = node.position, normal = normal, cave = cave })
	else
		local context: RollService.Context = {
			cave = cave,
			layer = layer,
			sparkle = node.sparkle,
			node = if kind == eventKind() then kind else nil,
			source = source,
		}
		local first = RollService.rollBreak(player, context)
		if first then
			table.insert(finds, first)
			-- Double Strike: a second roll on the same break.
			if rng:NextNumber() < (StatService.get(player, "doubleStrike") or 0) then
				local twin = table.clone(context)
				twin.twinOf = first.gemId
				local second = RollService.rollBreak(player, twin)
				if second then
					table.insert(finds, second)
				end
			end
		end
	end
	for i, find in finds do
		Finds.collect(player, find, cave, layer)
		LevelService.onBreak(player, find.key, cave)
		-- Pocket Change: a share of the gem's value as cash on the spot.
		local pocket = StatService.get(player, "pocketChange") or 0
		if pocket > 0 and not find.shattered then
			local bonus = math.floor(find.value * pocket)
			if bonus > 0 then
				DataService.update(player, function(data)
					data.currency.cash += bonus
					data.stats.cashEarned += bonus
				end)
			end
		end
		local message = table.clone(find) :: any
		message.nodeId = nodeId
		message.position = node.position
		message.normal = normal
		message.source = source
		message.twin = i > 1
		Net.fire("GemFound", player, message)
		showOthers(
			"OtherFound",
			player,
			node.position,
			{ key = find.key, level = find.level, normal = normal, shattered = find.shattered }
		)
	end
	for _, listener in breakListeners do
		task.spawn(listener, player, { cave = cave, layer = layer, source = source, geode = node.geode })
	end
	respawnLater(player, key, node.point, nodeId)
	if source == "hand" then
		NodeService.shockwave(player, state, node.position)
	end
end

-- Shockwave: after a hand break, a chance to hit every other rock within the radius for half
-- of a swing's damage. Rocks it breaks roll as hand breaks but never chain another shockwave.
function NodeService.shockwave(player: Player, state: PlayerState, position: Vector3)
	local chance = StatService.get(player, "shockwave") or 0
	if chance <= 0 or rng:NextNumber() >= chance then
		return
	end
	local Perks = Config.Perks
	for key, entry in state.fields do
		for _, node in entry.field:list() do
			if (node.position - position).Magnitude <= Perks.shockwave.radiusStuds then
				local damage = swingDamage(player, entry.layer.cave) * Perks.shockwave.damage
				local damaged, broke = entry.field:damage(node.id, damage)
				local hit = damaged :: Node
				if broke then
					breakNode(player, state, key, hit, "shockwave")
				else
					Net.fire("NodeDamaged", player, node.id, hit.hp, hit.maxHp)
				end
			end
		end
	end
end

-- Returns why a hit was refused, or nil if it counts. Exposed for tests.
function NodeService.hit(player: Player, nodeId: number): string?
	local state = states[player]
	if not state then
		return "no rocks"
	end
	local key = state.owner[nodeId]
	local entry = key and state.fields[key]
	local node = entry and entry.field:get(nodeId)
	if not (key and entry and node) then
		return "not your rock" -- someone else's id, an old id, or made up
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - node.position).Magnitude > Config.Economy.hitRangeStuds then
		return "too far"
	end

	local now = os.clock()
	local swing = (StatService.get(player, "swingSeconds") or Config.Economy.swingSeconds) * state.swingScale
	-- Hold Steady: back-to-back hits ramp the swing up to its bonus over 3 seconds.
	if now - state.lastHit > swing * Config.Perks.holdSteadyGapSwings then
		state.holdStart = now
	end
	swing /= 1 + Config.Perks.holdRamp(StatService.get(player, "holdSteady") or 0, now - state.holdStart)
	if now - state.lastHit < swing * SWING_TOLERANCE then
		return "too fast"
	end

	if InventoryService.isFull(player) then
		Net.fire("BagFull", player)
		return "bag full"
	end

	state.lastHit = now
	state.lastHitAt = os.time()
	-- Crit Strike: a crit deals double damage.
	local crit = rng:NextNumber() < (StatService.get(player, "critChance") or 0)
	local damage = swingDamage(player, entry.layer.cave) * (if crit then Config.Perks.critMultiplier else 1)
	local damaged, broke = entry.field:damage(nodeId, damage)
	local hitNode = damaged :: Node
	local normal = entry.layer.normals[hitNode.point]
	showOthers("OtherHit", player, hitNode.position, hitNode.sparkle, swing, normal)
	if not broke then
		Net.fire("NodeDamaged", player, nodeId, hitNode.hp, hitNode.maxHp, crit)
		return nil
	end
	breakNode(player, state, key :: string, hitNode, "hand")
	return nil
end

-- A Worker companion hits `nodeId` with one of your swings (doubled on a crit). No range or swing check (the caller paces
-- workers and picks rocks near the owner). Returns true if the rock broke, nil if refused.
function NodeService.workerHit(player: Player, nodeId: number, crit: boolean): boolean?
	local state = states[player]
	local key = state and state.owner[nodeId]
	local entry = key and state.fields[key]
	if not (state and key and entry and entry.field:get(nodeId)) or InventoryService.isFull(player) then
		return nil
	end
	local damage = swingDamage(player, entry.layer.cave) * (if crit then Config.Companions.workerCrit.multiplier else 1)
	local damaged, broke = entry.field:damage(nodeId, damage)
	local node = damaged :: Node
	Net.fire("WorkerHit", player, nodeId, crit)
	if not broke then
		Net.fire("NodeDamaged", player, nodeId, node.hp, node.maxHp)
		return false
	end
	breakNode(player, state, key, node, "worker")
	return true
end

-- The player's rock nearest `position` within `radius` studs: its id, position and hit points
-- needed, or nil. Workers use it.
function NodeService.nearest(player: Player, position: Vector3, radius: number): (number?, Vector3?)
	local state = states[player]
	if not state then
		return nil, nil
	end
	local best, bestPosition, bestDistance = nil, nil, radius
	for _, entry in state.fields do
		for _, node in entry.field:list() do
			local distance = (node.position - position).Magnitude
			if distance <= bestDistance then
				best, bestPosition, bestDistance = node.id, node.position, distance
			end
		end
	end
	return best, bestPosition
end

-- Slows the swing check while the Auto-Miner runs (1 / 0.7 at 70% speed); 1 for hand mining.
function NodeService.setSwingScale(player: Player, scale: number)
	local state = states[player]
	if state then
		state.swingScale = scale
	end
end

-- Runs fn(player, { cave, layer, source, geode }) after every break (CompanionService counts
-- roll milestones with it).
function NodeService.onBreak(fn: (Player, { [string]: any }) -> ())
	table.insert(breakListeners, fn)
end

function NodeService.start()
	loadLayers()
	Net.on("HitNode", function(player, nodeId: number)
		NodeService.hit(player, nodeId)
	end)
	Net.handle("GetNodes", function(player)
		return NodeService.nodesOf(player)
	end)
	DataService.onLoaded(NodeService.refresh)
	-- A new world event: the old event's nodes turn plain, the new event's nodes appear.
	local lastIndex = EventService.now().index
	EventService.onChanged(function(now)
		if now.index == lastIndex then
			return -- only Gem Rush changed
		end
		lastIndex = now.index
		for player, state in states do
			local changes: { [number]: any } = {}
			for id in state.kinds do
				changes[id] = false
			end
			state.kinds = {}
			for id, kind in topUpKinds(state) do
				changes[id] = kind
			end
			if next(changes) then
				Net.fire("NodeKinds", player, changes)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return NodeService
