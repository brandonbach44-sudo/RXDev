--!strict
-- Personal rocks. Each player has their own rocks on every layer they can mine; the server
-- keeps them as data and sends each player only their own list, which their client draws.
-- Nobody else's rocks exist on your screen, and the server only accepts hits on your own.
--
-- A hit is accepted when: the rock is yours, your character is within hitRangeStuds of it,
-- a swing's worth of time has passed since your last hit, and your backpack is not full.
-- Broken rocks respawn on another free spawn point after 5 to 10 seconds: never within 6 studs
-- of any player's character, and at least 20 studs from the player who broke it when the layer
-- has such a spot free; if no spot is clear it tries again a second later.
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
-- Shockwave (a break may hit nearby rocks for half damage), Geologist (more geode and special
-- nodes), Double Strike (a second roll on one break), Pocket Change (bonus cash on each kept
-- find), Rock Reader (more glimmers), Treasure Nose (more chests, clams and gold piles) and
-- Ping Master (shorter, wider Ping).
--
-- Places worth choosing (milestone 8, docs/gdd/04-mining-gameplay.md; numbers in
-- Config.Exploration):
--   Veins: each layer has a glowing crack along 5 to 8 wall points; rocks on it roll with
--     x1.25 Gem Luck. It moves every 20 minutes (in the Sunken Grotto it is closed at high tide).
--   Glimmers: a few times an hour one of your rocks near you glimmers for 10 seconds (x3).
--   Hidden pockets: Layer<L>.Pockets.Pocket<i> holds a cracked "Wall" part and its own
--     NodeSpawns. Breaking the wall (HitPocket) opens 10 rocks at x1.5 that do not respawn;
--     the wall closes again an hour after it opened.
--   Mimics: 1 rock in 500 runs when hit and escapes after 15 seconds; caught, it gives an Epic or
--     better (Golden Mimic on layers 4-5: Legendary or better) and Mimic Shards. Workers leave
--     running Mimics alone.
--   Special nodes: one kind per cave (Config.Exploration.specials).
--   Ping (PingAbility): sparkle rocks, veins and pockets near you, for 10 seconds.
-- Cave mechanics (MechanicService) plug in through setHitHook, setVeinOpen and dropRocks.
--
-- API: NodeService.hit(player, nodeId), NodeService.nodesOf(player), NodeService.refresh(player),
--      NodeService.lastHitAt(player), NodeService.workerHit(player, nodeId, crit),
--      NodeService.nearest(player, position, radius), NodeService.setSwingScale(player, scale),
--      NodeService.onBreak(fn), NodeService.hitPocket(player, cave, layer, index),
--      NodeService.ping(player), NodeService.setHitHook(fn), NodeService.setVeinOpen(fn),
--      NodeService.dropRocks(player, cave, layer, count, seconds), NodeService.glimmer(player)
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

local Exploration = Config.Exploration

-- Lets a hit through slightly early, so network jitter never eats a fair swing.
local SWING_TOLERANCE = 0.75
local GLIMMER_RADIUS = 40 -- a glimmer picks one of your rocks this close to you
local ACTIVE_SECONDS = 20 -- glimmers only come while you mine
local POCKET_REACH = 4 -- extra studs past the wall's surface a hit may come from

type Pocket = { index: number, wall: BasePart, points: { Vector3 }, normals: { Vector3 } }
type Layer = {
	cave: number,
	layer: number,
	points: { Vector3 },
	normals: { Vector3 },
	pockets: { Pocket },
}
type Entry = {
	field: Field.Field,
	layer: Layer,
	pocket: number?, -- a hidden pocket's index, for pocket fields
	vein: { [number]: boolean }, -- spawn points on the vein (layer fields)
	veinUntil: number,
}
type PocketState = { open: boolean, hp: number, maxHp: number, openedAt: number }
type MimicState = { untilAt: number, hits: number, nextHop: number }
type PlayerState = {
	fields: { [string]: Entry },
	owner: { [number]: string }, -- nodeId -> field key
	nextId: number,
	kinds: { [number]: string }, -- nodeId -> event node kind ("meteor", "bloom", "blood")
	lastHit: number, -- os.clock, for the swing rate check
	lastHitAt: number, -- os.time, for "active" checks
	swingScale: number, -- 1 for hand mining; slower while the Auto-Miner runs
	holdStart: number, -- os.clock when the current run of back-to-back hits began (Hold Steady)
	pockets: { [string]: PocketState }, -- "cave:layer:index"
	mimics: { [number]: MimicState }, -- running Mimics
	glimmers: { [number]: number }, -- nodeId -> os.clock it fades
	expires: { [number]: number }, -- dropped rocks: nodeId -> os.clock they vanish
	lastPing: number,
}

local NodeService = {}

local layers: { [string]: Layer } = {}
local states: { [Player]: PlayerState } = {}
local breakListeners: { (Player, { [string]: any }) -> () } = {}
local rng = Random.new()

-- Cave mechanics: a damage multiplier for a hand hit (heartbeats; heat from lava), and whether
-- a cave's veins are open (tides).
local hitHook: (Player, number, number, Node) -> number = function(_p: Player, _c: number, _l: number, _n: Node)
	return 1
end
local veinOpen: (number) -> boolean = function(_cave: number)
	return true
end

local function layerKey(cave: number, layer: number): string
	return `{cave}:{layer}`
end

local function pocketKey(cave: number, layer: number, index: number): string
	return `{cave}:{layer}:{index}`
end

local function readSpawns(folder: Instance?): ({ Vector3 }, { Vector3 })
	local points, normals = {}, {}
	if folder then
		for _, marker in folder:GetChildren() do
			if marker:IsA("BasePart") then
				table.insert(points, marker.Position)
				table.insert(normals, marker.CFrame.UpVector)
			end
		end
	end
	return points, normals
end

-- Reads every layer's spawn points and hidden pockets from the world once, at start.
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
				local points, normals = readSpawns(spawns)
				local pockets = {}
				local pocketFolder = layerFolder:FindFirstChild("Pockets")
				for _, pocket in if pocketFolder then pocketFolder:GetChildren() else {} do
					local index = tonumber(string.match(pocket.Name, "^Pocket(%d+)$"))
					local wall = pocket:FindFirstChild("Wall")
					if index and wall and wall:IsA("BasePart") then
						local pp, pn = readSpawns(pocket:FindFirstChild("NodeSpawns"))
						table.insert(pockets, { index = index, wall = wall, points = pp, normals = pn })
					end
				end
				layers[layerKey(cave, layer)] = {
					cave = cave,
					layer = layer,
					points = points,
					normals = normals,
					pockets = pockets,
				}
			end
		end
	end
end

-- What the client needs to draw a node. `replaces` is the broken node this one regrows for.
local function view(node: Node, layer: Layer, replaces: number?, kind: string?)
	return {
		id = node.id,
		position = node.position,
		normal = node.normal,
		replaces = replaces,
		hp = node.hp,
		maxHp = node.maxHp,
		sparkle = node.sparkle,
		geode = node.geode,
		special = node.special,
		thaw = node.thaw,
		small = node.temp == true and node.point == 0,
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
		if entry.pocket then
			continue
		end
		local plain, count = {}, 0
		for _, node in entry.field:list() do
			if state.kinds[node.id] == kind then
				count += 1
			elseif not state.kinds[node.id] and not node.special and not node.temp then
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

-- Picks a vein: a random wall point and the nearest wall points within the vein radius.
local function pickVein(layer: Layer): { [number]: boolean }
	local walls = {}
	for i, normal in layer.normals do
		if math.abs(normal.Y) < 0.5 then
			table.insert(walls, i)
		end
	end
	local out = {}
	if #walls == 0 then
		return out
	end
	local centre = layer.points[walls[rng:NextInteger(1, #walls)]]
	table.sort(walls, function(a, b)
		return (layer.points[a] - centre).Magnitude < (layer.points[b] - centre).Magnitude
	end)
	-- The nearest wall points: always its minimum length, then more while they are within the
	-- radius.
	local size = rng:NextInteger(Exploration.vein.points[1], Exploration.vein.points[2])
	for i = 1, math.min(size, #walls) do
		local point = walls[i]
		local distance = (layer.points[point] - centre).Magnitude
		if i <= Exploration.vein.points[1] or distance <= Exploration.vein.radiusStuds then
			out[point] = true
		end
	end
	return out
end

local function veinPositions(entry: Entry): { Vector3 }
	local out = {}
	for point in entry.vein do
		table.insert(out, entry.layer.points[point])
	end
	return out
end

-- Marks a new rock as the cave's special node or a Mimic (never both, never on a geode).
local function decorator(player: Player, cave: number, layer: number, pocket: boolean): (Node) -> ()
	return function(node: Node)
		if node.geode then
			return
		end
		local special = Exploration.specialByCave[cave]
		-- Geodes are Cave 3's special node (GeodeService); every other cave rolls its own here.
		if special and not pocket then
			local boost = StatService.get(player, "specialNodes") or 0
			if special.treasure then
				boost += StatService.get(player, "treasureChance") or 0
			end
			if rng:NextNumber() < (1 + boost) / special.oneIn then
				node.special = special.id
				node.sparkle = false
				node.thaw = special.thawHits
				if special.health then
					node.hp *= special.health
					node.maxHp *= special.health
				end
				return
			end
		end
		if rng:NextInteger(1, Config.Economy.mimicOneIn) == 1 then
			node.mimic = true
			node.golden = layer >= Exploration.mimic.goldenFromLayer
				and rng:NextInteger(1, Exploration.mimic.goldenOneIn) == 1
		end
	end
end

local function newField(
	player: Player,
	state: PlayerState,
	layer: Layer,
	points: { Vector3 },
	normals: { Vector3 },
	pocket: boolean
)
	return Field.new({
		points = points,
		normals = normals,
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
		decorate = decorator(player, layer.cave, layer.layer, pocket),
	})
end

local function pocketView(state: PlayerState): { [string]: any }
	local out = {}
	for key, pocket in state.pockets do
		out[key] = { open = pocket.open, hp = pocket.hp, maxHp = pocket.maxHp }
	end
	return out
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
			pockets = {},
			mimics = {},
			glimmers = {},
			expires = {},
			lastPing = -math.huge,
		}
		states[player] = state
	end
	local spawned = {}
	local veins = {}
	for key, layer in layers do
		local cave = profile.caves[tostring(layer.cave)]
		if cave and cave.owned and layer.layer <= cave.layers and not state.fields[key] then
			local field = newField(player, state, layer, layer.points, layer.normals, false)
			local entry: Entry = {
				field = field,
				layer = layer,
				vein = pickVein(layer),
				veinUntil = os.time() + Exploration.vein.moveMinutes * 60,
			}
			state.fields[key] = entry
			veins[key] = veinPositions(entry)
			local count = Exploration.rocksPerLayer[layer.cave] or Config.Economy.rocksPerPlayer
			for _, node in field:spawn(math.min(count, #layer.points)) do
				state.owner[node.id] = key
				table.insert(spawned, view(node, layer))
			end
			for _, pocket in layer.pockets do
				local pKey = pocketKey(layer.cave, layer.layer, pocket.index)
				local hp = Config.Caves.rockHealth(layer.cave, layer.layer) * Exploration.pocket.wallHits
				state.pockets[pKey] = { open = false, hp = hp, maxHp = hp, openedAt = 0 }
				state.fields[pKey] = {
					field = newField(player, state, layer, pocket.points, pocket.normals, true),
					layer = layer,
					pocket = pocket.index,
					vein = {},
					veinUntil = math.huge,
				}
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
	if next(veins) then
		Net.fire("Veins", player, veins)
	end
	Net.fire("Pockets", player, pocketView(state))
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

-- Where every player's character stands: no rock grows on or next to anyone.
local function characters(): { Vector3 }
	local out = {}
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			table.insert(out, root.Position)
		end
	end
	return out
end

-- The respawn rules for a rock the player broke: clear of every character, far from the
-- player when the layer has room (Config.Economy.respawn).
local function respawnRules(player: Player): Field.SpawnRules
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local rules = Config.Economy.respawn
	return {
		blocked = characters(),
		clearStuds = rules.clearStuds,
		from = if root then root.Position else nil,
		preferStuds = rules.preferStuds,
	}
end

local function respawnLater(player: Player, key: string, avoidPoint: number, brokenId: number)
	task.delay(rng:NextNumber(Config.Economy.rockRespawnSeconds.min, Config.Economy.rockRespawnSeconds.max), function()
		local node
		while true do
			local state = states[player]
			local entry = state and state.fields[key]
			if not (state and entry) then
				return -- the player left
			end
			node = entry.field:spawnOne(avoidPoint, respawnRules(player))
			if node then
				break
			end
			-- Every free point is next to someone: wait and try again.
			task.wait(Config.Economy.respawn.retrySeconds)
		end
		local state = states[player]
		local entry = state and state.fields[key]
		if node and state and entry then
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

-- The spots a rock sits on right now: vein, glimmer, pocket.
local function spotsOf(state: PlayerState, entry: Entry, node: Node): { string }
	local spots = {}
	if entry.pocket then
		table.insert(spots, "pocket")
	elseif node.point > 0 and entry.vein[node.point] and veinOpen(entry.layer.cave) then
		table.insert(spots, "vein")
	end
	local glimmer = state.glimmers[node.id]
	if glimmer and glimmer >= os.clock() then
		table.insert(spots, "glimmer")
	end
	return spots
end

-- A spore node bursts into small rocks around where it stood.
local function burst(player: Player, state: PlayerState, key: string, node: Node, count: number, share: number)
	local entry = state.fields[key]
	local normal = node.normal
	local side = normal:Cross(if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
	local up = normal:Cross(side).Unit
	local made = {}
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local offset = (side * math.cos(angle) + up * math.sin(angle)) * rng:NextNumber(1.8, 3)
		local small = entry.field:addTemp(node.position + offset, normal, math.max(1, node.maxHp * share))
		state.owner[small.id] = key
		table.insert(made, view(small, entry.layer))
	end
	Net.fire("NodesSpawned", player, made)
end

-- Breaks `node` (already removed from its field): rolls the find (or drops a geode), pays it,
-- tells the owner and nearby players, tells break listeners and schedules the regrowth.
local function breakNode(player: Player, state: PlayerState, key: string, node: Node, source: string)
	local entry = state.fields[key]
	local cave, layer = entry.layer.cave, entry.layer.layer
	local nodeId = node.id
	local normal = node.normal
	state.owner[nodeId] = nil
	local kind = state.kinds[nodeId]
	state.kinds[nodeId] = nil
	local spots = spotsOf(state, entry, node)
	state.glimmers[nodeId] = nil
	state.expires[nodeId] = nil
	local wasMimic = state.mimics[nodeId] ~= nil or node.mimic == true
	state.mimics[nodeId] = nil
	Net.fire("NodeBroken", player, nodeId)

	local special = if node.special then Exploration.specialById[node.special] else nil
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
			spots = spots,
		}
		if special then
			context.special = special.id
			context.minTier = special.minTier
			context.tierSteps = special.tierSteps
			context.stepChance = special.stepChance
			context.pearl = special.pearl
			context.pearlChance = special.pearlChance
			context.rerollCommon = special.rerollCommon
		end
		if wasMimic then
			context.minTier = if node.golden then Exploration.mimic.goldenMinTier else Exploration.mimic.minTier
		end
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
			-- Chests and heart nodes: extra rolls on the same break.
			for _ = 2, if special and special.rolls then special.rolls else 1 do
				local extra = table.clone(context)
				extra.source = "chest"
				local find = RollService.rollBreak(player, extra)
				if find then
					table.insert(finds, find)
				end
			end
		end
	end
	local xpMultiplier = if special and special.xp then special.xp else 1
	-- Lava nodes (x2 value) and gold piles (a cash bonus): paid as cash on the spot.
	local cashShare = if special and special.value
		then special.value - 1
		elseif special and special.cash then special.cash
		else 0
	for i, find in finds do
		Finds.collect(player, find, cave, layer)
		LevelService.onBreak(player, find.key, cave, xpMultiplier)
		-- Pocket Change: a share of the gem's value as cash on the spot.
		local share = (StatService.get(player, "pocketChange") or 0) + (if i == 1 then cashShare else 0)
		if share > 0 and not find.shattered then
			local bonus = math.floor(find.value * share)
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
		message.special = node.special
		message.spots = spots
		message.mimic = wasMimic
		Net.fire("GemFound", player, message)
		showOthers(
			"OtherFound",
			player,
			node.position,
			{ key = find.key, level = find.level, normal = normal, shattered = find.shattered }
		)
	end
	if wasMimic then
		local shards = if node.golden then Exploration.mimic.goldenShards else Exploration.mimic.shards
		DataService.update(player, function(data)
			data.exploration.mimicShards += shards
		end)
		Net.fire("MimicCaught", player, nodeId, node.golden == true, shards)
		if node.golden then
			Net.fireAll("Announcement", `{player.DisplayName} caught a Golden Mimic!`, Color3.fromRGB(255, 210, 60))
		end
	end
	if special and special.burst then
		burst(player, state, key, node, special.burst, special.burstHealth or 0.25)
	end
	for _, listener in breakListeners do
		task.spawn(
			listener,
			player,
			{ cave = cave, layer = layer, source = source, geode = node.geode, special = node.special }
		)
	end
	if not node.temp and not entry.pocket then
		respawnLater(player, key, node.point, nodeId)
	end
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
			if
				(node.position - position).Magnitude <= Perks.shockwave.radiusStuds
				and not (node.thaw and node.thaw > 0)
			then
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

-- A Mimic wakes up on its first hit and starts running.
local function wakeMimic(player: Player, state: PlayerState, node: Node)
	if not node.mimic or state.mimics[node.id] then
		return
	end
	local now = os.clock()
	state.mimics[node.id] = {
		untilAt = now + Exploration.mimic.seconds,
		hits = 0,
		nextHop = now + Exploration.mimic.hopSeconds,
	}
	Net.fire("MimicAwake", player, node.id, Exploration.mimic.seconds, node.golden == true)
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
	if entry.pocket and not state.pockets[key].open then
		return "pocket closed"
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
	showOthers("OtherHit", player, node.position, node.sparkle, swing, node.normal)
	-- Frozen node: the first hits only thaw it.
	if node.thaw and node.thaw > 0 then
		node.thaw -= 1
		Net.fire("NodeThawed", player, nodeId, node.thaw)
		hitHook(player, entry.layer.cave, entry.layer.layer, node)
		return nil
	end
	wakeMimic(player, state, node)
	local mimic = state.mimics[nodeId]
	if mimic then
		mimic.hits += 1
	end
	-- Crit Strike: a crit deals double damage. Cave mechanics may add more (heartbeats).
	local crit = rng:NextNumber() < (StatService.get(player, "critChance") or 0)
	local damage = swingDamage(player, entry.layer.cave)
		* (if crit then Config.Perks.critMultiplier else 1)
		* hitHook(player, entry.layer.cave, entry.layer.layer, node)
	local damaged, broke = entry.field:damage(nodeId, damage)
	local hitNode = damaged :: Node
	if not broke then
		Net.fire("NodeDamaged", player, nodeId, hitNode.hp, hitNode.maxHp, crit)
		return nil
	end
	breakNode(player, state, key :: string, hitNode, "hand")
	return nil
end

-- A Worker companion hits `nodeId` with one of your swings (doubled on a crit). No range or swing check (the caller paces
-- workers and picks rocks near the owner). Returns true if the rock broke, nil if refused.
-- Workers leave running Mimics and closed pockets alone.
function NodeService.workerHit(player: Player, nodeId: number, crit: boolean): boolean?
	local state = states[player]
	local key = state and state.owner[nodeId]
	local entry = key and state.fields[key]
	local target = entry and entry.field:get(nodeId)
	if not (state and key and entry and target) or InventoryService.isFull(player) then
		return nil
	end
	if state.mimics[nodeId] or (entry.pocket and not state.pockets[key].open) then
		return nil
	end
	if target.thaw and target.thaw > 0 then
		target.thaw -= 1
		Net.fire("NodeThawed", player, nodeId, target.thaw)
		return false
	end
	wakeMimic(player, state, target)
	if state.mimics[nodeId] then
		return false -- it woke up and runs; the worker leaves it to you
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
-- needed, or nil. Workers use it; running Mimics and closed pockets are skipped.
function NodeService.nearest(player: Player, position: Vector3, radius: number): (number?, Vector3?)
	local state = states[player]
	if not state then
		return nil, nil
	end
	local best, bestPosition, bestDistance = nil, nil, radius
	for key, entry in state.fields do
		if entry.pocket and not state.pockets[key].open then
			continue
		end
		for _, node in entry.field:list() do
			local distance = (node.position - position).Magnitude
			if distance <= bestDistance and not state.mimics[node.id] then
				best, bestPosition, bestDistance = node.id, node.position, distance
			end
		end
	end
	return best, bestPosition
end

-- Hits a hidden pocket's cracked wall. Returns why it was refused, or nil.
function NodeService.hitPocket(player: Player, cave: number, layer: number, index: number): string?
	local state = states[player]
	local key = pocketKey(cave, layer, index)
	local pocket = state and state.pockets[key]
	local entry = state and state.fields[key]
	if not (state and pocket and entry) then
		return "no pocket"
	end
	if pocket.open then
		return "open"
	end
	local wall: BasePart?
	for _, p in entry.layer.pockets do
		if p.index == index then
			wall = p.wall
		end
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (root and wall) then
		return "too far"
	end
	local localPos = wall.CFrame:PointToObjectSpace(root.Position)
	local half = wall.Size / 2
	local outside = Vector3.new(
		math.max(math.abs(localPos.X) - half.X, 0),
		math.max(math.abs(localPos.Y) - half.Y, 0),
		math.max(math.abs(localPos.Z) - half.Z, 0)
	)
	if outside.Magnitude > Config.Economy.hitRangeStuds + POCKET_REACH then
		return "too far"
	end
	local now = os.clock()
	local swing = (StatService.get(player, "swingSeconds") or Config.Economy.swingSeconds) * state.swingScale
	if now - state.lastHit < swing * SWING_TOLERANCE then
		return "too fast"
	end
	state.lastHit = now
	state.lastHitAt = os.time()
	pocket.hp = math.max(0, pocket.hp - swingDamage(player, cave))
	if pocket.hp <= 0 then
		pocket.open = true
		pocket.openedAt = os.time()
		local spawned = {}
		for _, node in entry.field:spawn(Exploration.pocket.nodes) do
			state.owner[node.id] = key
			table.insert(spawned, view(node, entry.layer))
		end
		Net.fire("NodesSpawned", player, spawned)
	end
	Net.fire(
		"Pockets",
		player,
		{ [key] = { open = pocket.open, hp = pocket.hp, maxHp = pocket.maxHp, opened = pocket.open } }
	)
	return nil
end

-- Prospector's Ping: sparkle rocks, veins and hidden pockets within range, through walls.
-- Returns the marks, or nil and why.
function NodeService.ping(player: Player): ({ [string]: any }?, string?)
	local state = states[player]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (state and root) then
		return nil, "not ready"
	end
	local cooldown = Exploration.ping.cooldown - (StatService.get(player, "pingCooldown") or 0)
	local now = os.clock()
	if now - state.lastPing < cooldown - 0.25 then
		return nil, "cooldown"
	end
	state.lastPing = now
	local range = Exploration.ping.rangeStuds + (StatService.get(player, "pingRange") or 0)
	local here = root.Position
	local marks = {
		sparkles = {},
		veins = {},
		pockets = {},
		range = range,
		seconds = Exploration.ping.seconds,
		cooldown = cooldown,
	}
	for key, entry in state.fields do
		if entry.pocket then
			local pocket = state.pockets[key]
			for _, p in entry.layer.pockets do
				if p.index == entry.pocket and not pocket.open and (p.wall.Position - here).Magnitude <= range then
					table.insert(marks.pockets, key)
				end
			end
			continue
		end
		for _, node in entry.field:list() do
			if node.sparkle and (node.position - here).Magnitude <= range then
				table.insert(marks.sparkles, node.id)
			end
		end
		if veinOpen(entry.layer.cave) then
			for point in entry.vein do
				local position = entry.layer.points[point]
				if (position - here).Magnitude <= range then
					table.insert(marks.veins, position)
				end
			end
		end
	end
	return marks
end

-- Drops `count` extra rocks on free points of a layer the player owns (meteor showers); they
-- vanish after `seconds` if nobody breaks them, and never respawn.
function NodeService.dropRocks(player: Player, cave: number, layer: number, count: number, seconds: number)
	local state = states[player]
	local key = layerKey(cave, layer)
	local entry = state and state.fields[key]
	if not (state and entry) then
		return
	end
	local made = {}
	for _ = 1, count do
		local node = entry.field:spawnOne(nil, {
			blocked = characters(),
			clearStuds = Config.Economy.respawn.clearStuds,
		})
		if not node then
			break
		end
		node.temp = true
		node.mimic = nil
		state.owner[node.id] = key
		state.expires[node.id] = os.clock() + seconds
		local item: any = view(node, entry.layer)
		item.dropped = true
		table.insert(made, item)
	end
	if #made > 0 then
		Net.fire("NodesSpawned", player, made)
	end
end

-- Makes one of the player's rocks near them glimmer for a few seconds. Returns its id or nil.
function NodeService.glimmer(player: Player): number?
	local state = states[player]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (state and root) then
		return nil
	end
	local options = {}
	for key, entry in state.fields do
		if entry.pocket and not state.pockets[key].open then
			continue
		end
		for _, node in entry.field:list() do
			if
				not node.geode
				and not node.special
				and not state.glimmers[node.id]
				and (node.position - root.Position).Magnitude <= GLIMMER_RADIUS
			then
				table.insert(options, node.id)
			end
		end
	end
	if #options == 0 then
		return nil
	end
	local id = options[rng:NextInteger(1, #options)]
	state.glimmers[id] = os.clock() + Exploration.glimmer.seconds
	Net.fire("Glimmer", player, id, Exploration.glimmer.seconds)
	return id
end

-- Studio checks (DevService): the player's veins, pockets, running Mimics, special nodes and
-- glimmers, with the rocks behind them.
function NodeService.debug(player: Player): { [string]: any }
	local state = states[player]
	if not state then
		return {}
	end
	local out = { veins = {}, pockets = {}, mimics = {}, specials = {}, glimmers = {}, rocks = {} }
	for key, entry in state.fields do
		local count = 0
		for _ in entry.vein do
			count += 1
		end
		if not entry.pocket then
			out.veins[key] = count
		end
		for _, node in entry.field:list() do
			if node.special then
				out.specials[node.special] = (out.specials[node.special] or 0) + 1
			end
			if node.mimic then
				table.insert(out.mimics, { id = node.id, key = key, running = state.mimics[node.id] ~= nil })
			end
			table.insert(out.rocks, {
				id = node.id,
				key = key,
				position = node.position,
				special = node.special,
				vein = node.point > 0 and entry.vein[node.point] == true,
				thaw = node.thaw,
				temp = node.temp,
			})
		end
	end
	for key, pocket in state.pockets do
		out.pockets[key] = { open = pocket.open, hp = pocket.hp, maxHp = pocket.maxHp }
	end
	for id, fades in state.glimmers do
		out.glimmers[tostring(id)] = fades - os.clock()
	end
	return out
end

-- Studio checks: makes a rock a Mimic (golden or not), so a test can catch one.
function NodeService.makeMimic(player: Player, nodeId: number, golden: boolean): boolean
	local state = states[player]
	local key = state and state.owner[nodeId]
	local node = key and state.fields[key].field:get(nodeId)
	if not node then
		return false
	end
	node.mimic, node.golden, node.special, node.thaw = true, golden, nil, nil
	return true
end

-- Studio checks: makes a rock its cave's special node (or the given one).
function NodeService.makeSpecial(player: Player, nodeId: number, id: string, hp: number?): boolean
	local state = states[player]
	local key = state and state.owner[nodeId]
	local node = key and state.fields[key].field:get(nodeId)
	local special = Exploration.specialById[id]
	if not (node and special) then
		return false
	end
	node.special, node.mimic, node.thaw = id, nil, special.thawHits
	if special.health then
		node.hp *= special.health
		node.maxHp *= special.health
	end
	if hp then
		node.hp, node.maxHp = hp, hp
	end
	return true
end

-- Slows the swing check while the Auto-Miner runs (1 / 0.7 at 70% speed); 1 for hand mining.
function NodeService.setSwingScale(player: Player, scale: number)
	local state = states[player]
	if state then
		state.swingScale = scale
	end
end

-- Runs fn(player, { cave, layer, source, geode, special }) after every break (CompanionService
-- counts roll milestones with it).
function NodeService.onBreak(fn: (Player, { [string]: any }) -> ())
	table.insert(breakListeners, fn)
end

-- MechanicService: fn(player, cave, layer, node) runs on every hand hit and returns a damage
-- multiplier (heartbeats); it also adds heat and wake.
function NodeService.setHitHook(fn: (Player, number, number, Node) -> number)
	hitHook = fn
end

-- MechanicService: whether a cave's veins are open right now (tides).
function NodeService.setVeinOpen(fn: (number) -> boolean)
	veinOpen = fn
end

-- Runs Mimics, fades glimmers and dropped rocks, moves veins and refills pockets.
local function tick(player: Player, state: PlayerState)
	local now = os.clock()
	for id, mimic in state.mimics do
		local key = state.owner[id]
		local entry = key and state.fields[key]
		local node = entry and entry.field:get(id)
		if not (key and entry and node) then
			state.mimics[id] = nil
			continue
		end
		if now >= mimic.untilAt then
			-- It escapes into the wall.
			entry.field:remove(id)
			state.mimics[id] = nil
			state.owner[id] = nil
			Net.fire("MimicEscaped", player, id)
			if not entry.pocket then
				respawnLater(player, key, node.point, id)
			end
		elseif now >= mimic.nextHop then
			local free = entry.field:freeNear(node.position, Exploration.mimic.hopStuds)
			if #free > 0 and entry.field:move(id, free[rng:NextInteger(1, #free)]) then
				Net.fire("NodeMoved", player, id, node.position, node.normal)
			end
			mimic.nextHop = now + Exploration.mimic.hopSeconds + mimic.hits * Exploration.mimic.hopSlow
		end
	end
	for id, fades in state.glimmers do
		if fades < now then
			state.glimmers[id] = nil
			if state.owner[id] then
				Net.fire("Glimmer", player, id, 0)
			end
		end
	end
	local gone = {}
	for id, at in state.expires do
		if at < now then
			state.expires[id] = nil
			local key = state.owner[id]
			local entry = key and state.fields[key]
			if entry then
				entry.field:remove(id)
				state.owner[id] = nil
				state.kinds[id] = nil
				table.insert(gone, id)
			end
		end
	end
	if #gone > 0 then
		Net.fire("NodesRemoved", player, gone)
	end
	-- Veins move; pockets close an hour after they opened and their rocks go.
	local clock = os.time()
	local veins = {}
	for key, entry in state.fields do
		if not entry.pocket and clock >= entry.veinUntil then
			entry.vein = pickVein(entry.layer)
			entry.veinUntil = clock + Exploration.vein.moveMinutes * 60
			veins[key] = veinPositions(entry)
		end
	end
	if next(veins) then
		Net.fire("Veins", player, veins)
	end
	for key, pocket in state.pockets do
		if pocket.open and clock - pocket.openedAt >= Exploration.pocket.refillMinutes * 60 then
			local entry = state.fields[key]
			local removed = {}
			for _, node in entry.field:list() do
				entry.field:remove(node.id)
				state.owner[node.id] = nil
				state.mimics[node.id] = nil
				table.insert(removed, node.id)
			end
			pocket.open, pocket.hp, pocket.openedAt = false, pocket.maxHp, 0
			if #removed > 0 then
				Net.fire("NodesRemoved", player, removed)
			end
			Net.fire("Pockets", player, { [key] = { open = false, hp = pocket.hp, maxHp = pocket.maxHp } })
		end
	end
end

-- Glimmers: while the player mines, each second has a chance to light one of their rocks.
local function glimmerChance(player: Player): number
	local perMinute = 1 / Exploration.glimmer.meanMinutes
	return perMinute / 60 * (1 + (StatService.get(player, "glimmerChance") or 0))
end

function NodeService.start()
	loadLayers()
	Net.on("HitNode", function(player, nodeId: number)
		NodeService.hit(player, nodeId)
	end)
	Net.on("HitPocket", function(player, cave: number, layer: number, index: number)
		NodeService.hitPocket(player, cave, layer, index)
	end)
	Net.handle("PingAbility", function(player)
		return NodeService.ping(player)
	end)
	Net.handle("GetNodes", function(player)
		local state = states[player]
		if state then
			-- Veins and pockets ride along, so a client that asks late still draws them.
			local veins = {}
			for key, entry in state.fields do
				if not entry.pocket then
					veins[key] = veinPositions(entry)
				end
			end
			Net.fire("Veins", player, veins)
			Net.fire("Pockets", player, pocketView(state))
		end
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
	task.spawn(function()
		local glimmerClock = 0
		while true do
			local dt = task.wait(0.25)
			glimmerClock += dt
			local rollGlimmers = glimmerClock >= 1
			if rollGlimmers then
				glimmerClock -= 1
			end
			for player, state in states do
				tick(player, state)
				if rollGlimmers and os.time() - state.lastHitAt <= ACTIVE_SECONDS then
					if rng:NextNumber() < glimmerChance(player) then
						NodeService.glimmer(player)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return NodeService
