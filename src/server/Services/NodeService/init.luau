--!strict
-- Personal rocks. Each player has their own rocks on every layer they can mine; the server
-- keeps them as data and sends each player only their own list, which their client draws.
-- Nobody else's rocks exist on your screen, and the server only accepts hits on your own.
--
-- A hit is accepted when: the rock is yours, your character is within hitRangeStuds of it,
-- a swing's worth of time has passed since your last hit, and your backpack is not full.
-- Broken rocks respawn on another free spawn point after 5 to 10 seconds.
--
-- Spawn points: workspace.World.Caves.Cave<N>.Layer<L>.RockSpawns (parts built in Studio).
--
-- Accepted hits and finds are relayed to other players within othersSeeStuds, so they see
-- you swing and see your gem reveals (never your rocks).
--
-- API: NodeService.hit(player, nodeId), NodeService.nodesOf(player)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local RollService = require(script.Parent.RollService)
local InventoryService = require(script.Parent.InventoryService)
local Field = require(script.Field)

type Node = Field.Node

-- Lets a hit through slightly early, so network jitter never eats a fair swing.
local SWING_TOLERANCE = 0.75

type Layer = { cave: number, layer: number, points: { Vector3 } }
type PlayerState = {
	fields: { [string]: { field: Field.Field, layer: Layer } },
	owner: { [number]: string }, -- nodeId -> field key
	nextId: number,
	lastHit: number,
}

local NodeService = {}

local layers: { [string]: Layer } = {}
local states: { [Player]: PlayerState } = {}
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
			local spawns = layerFolder:FindFirstChild("RockSpawns")
			if layer and spawns then
				local points = {}
				for _, marker in spawns:GetChildren() do
					if marker:IsA("BasePart") then
						-- Rocks sit on the floor: the marker is 1 stud tall and centred 0.5 up.
						table.insert(points, marker.Position - Vector3.new(0, marker.Size.Y / 2, 0))
					end
				end
				layers[layerKey(cave, layer)] = { cave = cave, layer = layer, points = points }
			end
		end
	end
end

-- What the client needs to draw a rock.
local function view(node: Node, layer: Layer)
	return {
		id = node.id,
		position = node.position,
		hp = node.hp,
		maxHp = node.maxHp,
		sparkle = node.sparkle,
		cave = layer.cave,
		layer = layer.layer,
	}
end

-- Creates the player's rocks on every layer they own that exists in the world.
local function spawnFor(player: Player)
	local profile = DataService.get(player)
	if not profile or states[player] then
		return
	end
	local state: PlayerState = { fields = {}, owner = {}, nextId = 0, lastHit = 0 }
	states[player] = state
	local spawned = {}
	for key, layer in layers do
		local cave = profile.caves[tostring(layer.cave)]
		if cave and cave.owned and layer.layer <= cave.layers then
			local field = Field.new({
				points = layer.points,
				rockHealth = Config.Caves.rockHealth(layer.cave, layer.layer),
				sparkleOneIn = Config.Economy.sparkleOneIn,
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
	Net.fire("NodesSpawned", player, spawned)
end

function NodeService.nodesOf(player: Player): { any }
	local state = states[player]
	local out = {}
	if state then
		for _, entry in state.fields do
			for _, node in entry.field:list() do
				table.insert(out, view(node, entry.layer))
			end
		end
	end
	return out
end

local function respawnLater(player: Player, key: string, avoidPoint: number)
	task.delay(rng:NextNumber(Config.Economy.rockRespawnSeconds.min, Config.Economy.rockRespawnSeconds.max), function()
		local state = states[player]
		local entry = state and state.fields[key]
		if not (state and entry) then
			return -- the player left
		end
		local node = entry.field:spawnOne(avoidPoint)
		if node then
			state.owner[node.id] = key
			Net.fire("NodesSpawned", player, { view(node, entry.layer) })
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
	local swing = StatService.get(player, "swingSeconds") or Config.Economy.swingSeconds
	if now - state.lastHit < swing * SWING_TOLERANCE then
		return "too fast"
	end

	if InventoryService.isFull(player) then
		Net.fire("BagFull", player)
		return "bag full"
	end

	state.lastHit = now
	local damaged, broke = entry.field:damage(nodeId, StatService.get(player, "power") or 1)
	local hitNode = damaged :: Node
	showOthers("OtherHit", player, hitNode.position, hitNode.sparkle, swing)
	if not broke then
		Net.fire("NodeDamaged", player, nodeId, hitNode.hp, hitNode.maxHp)
		return nil
	end

	state.owner[nodeId] = nil
	Net.fire("NodeBroken", player, nodeId)
	local find = RollService.rollBreak(player, {
		cave = entry.layer.cave,
		layer = entry.layer.layer,
		sparkle = hitNode.sparkle,
	})
	if find then
		InventoryService.add(player, find.key, 1)
		local message = table.clone(find) :: any
		message.nodeId = nodeId
		message.position = hitNode.position
		Net.fire("GemFound", player, message)
		showOthers("OtherFound", player, hitNode.position, { key = find.key, level = find.level })
	end
	respawnLater(player, key, hitNode.point)
	return nil
end

function NodeService.start()
	loadLayers()
	Net.on("HitNode", function(player, nodeId: number)
		NodeService.hit(player, nodeId)
	end)
	Net.handle("GetNodes", function(player)
		return NodeService.nodesOf(player)
	end)
	DataService.onLoaded(spawnFor)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return NodeService
