--!strict
-- Every remote in the game is declared here, with its argument checks and rate limit.
-- The server checks types and rate-limits every client call before a handler runs, and
-- handlers still re-check anything that costs money or changes state.
--
-- Server: Net.start(), Net.on(name, fn), Net.handle(name, fn), Net.fire(name, player, ...),
--         Net.fireAll(name, ...)
-- Client: Net.send(name, ...), Net.invoke(name, ...), Net.listen(name, fn)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- An argument check: a type name ("string", "number", "integer", "boolean", "table"),
-- the same with "?" to allow nil, or a function that returns true for good values.
export type Check = string | (any) -> boolean

type Definition = {
	kind: "event" | "function",
	toServer: boolean,
	args: { Check }?, -- client -> server only
	perSecond: number?, -- client -> server only: steady rate allowed
	burst: number?, -- client -> server only: calls allowed at once
}

local Config = require(script.Parent.Config)

local GEAR_SLOTS = { helmet = true, backpack = true, gloves = true, boots = true }
local MAX_KEY_LENGTH = 120

-- A list of gem keys, short enough to be a real request.
local function isKeyList(value: any): boolean
	if type(value) ~= "table" or #value > Config.Economy.vault.maxKeysPerRequest then
		return false
	end
	local n = 0
	for i, key in value do
		n += 1
		if type(i) ~= "number" or type(key) ~= "string" or #key > MAX_KEY_LENGTH then
			return false
		end
	end
	return n == #value
end
local function isDiscoveryId(value: any): boolean
	return type(value) == "string" and Config.Journal.byId[value] ~= nil
end
local function isGearSlot(value: any): boolean
	return type(value) == "string" and GEAR_SLOTS[value] == true
end
local function isRollKind(value: any): boolean
	return type(value) == "string" and Config.Companions.rollEvery[value] ~= nil
end
local function isCompanionId(value: any): boolean
	return type(value) == "string" and Config.Companions.byId[value] ~= nil
end
-- A list of companion ids no longer than the most slots anyone can have.
local function isCompanionList(value: any): boolean
	if type(value) ~= "table" or #value > Config.Companions.slotsAtAscension5 then
		return false
	end
	local n = 0
	for i, id in value do
		n += 1
		if type(i) ~= "number" or not isCompanionId(id) then
			return false
		end
	end
	return n == #value
end
local function isPerkId(value: any): boolean
	return type(value) == "string" and Config.Perks.byId[value] ~= nil
end
local function isTokenUpgrade(value: any): boolean
	if type(value) ~= "string" then
		return false
	end
	for _, item in Config.Rebirth.tokenShop do
		if item.id == value then
			return true
		end
	end
	return false
end
local function isAutoMinerMode(value: any): boolean
	return value == nil or (type(value) == "string" and Config.Economy.autoMiner.modeNames[value] ~= nil)
end

local DEFINITIONS: { [string]: Definition } = {
	-- Client -> server
	GetProfile = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },
	GetNodes = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },
	GetBag = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 }, -- -> (bag, used, capacity)
	-- "I hit this rock." Swings are 0.5 s at base speed; 10 a second covers the fastest build.
	HitNode = { kind = "event", toServer = true, args = { "integer" }, perSecond = 10, burst = 10 },
	-- Progression. Each answers (ok, reason?); the server re-checks price, ownership and range.
	BuyCave = { kind = "function", toServer = true, args = { "integer" }, perSecond = 2, burst = 4 },
	BuyLayer = { kind = "function", toServer = true, args = { "integer", "integer" }, perSecond = 2, burst = 4 },
	BuyPickaxe = { kind = "function", toServer = true, args = { "string" }, perSecond = 2, burst = 4 },
	EquipPickaxe = { kind = "function", toServer = true, args = { "string" }, perSecond = 2, burst = 4 },
	UpgradePickaxe = { kind = "function", toServer = true, args = {}, perSecond = 4, burst = 6 },
	BuyGear = { kind = "function", toServer = true, args = { isGearSlot :: Check, "string" }, perSecond = 2, burst = 4 },
	BuyAutoSwing = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 2 },
	-- Collection and Vault
	GetVault = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 }, -- -> (storage, used, capacity, vault)
	SendToVault = { kind = "function", toServer = true, args = { isKeyList :: Check }, perSecond = 3, burst = 6 },
	TakeFromVault = { kind = "function", toServer = true, args = { "string", "integer" }, perSecond = 4, burst = 8 },
	Lock = { kind = "function", toServer = true, args = { "string", "boolean" }, perSecond = 4, burst = 8 },
	Display = { kind = "function", toServer = true, args = { "integer", "string?" }, perSecond = 4, burst = 8 },
	SetPedestalMode = { kind = "function", toServer = true, args = { "string" }, perSecond = 2, burst = 4 },
	SetSignature = { kind = "function", toServer = true, args = { "string?" }, perSecond = 2, burst = 4 },
	SetKeepBest = { kind = "function", toServer = true, args = { "boolean" }, perSecond = 2, burst = 4 },
	VisitVault = { kind = "function", toServer = true, args = { "integer" }, perSecond = 1, burst = 3 },
	-- Companions and rolls. Each answers (ok, reason?, result?).
	GetCompanions = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },
	HatchRoll = { kind = "function", toServer = true, args = { isRollKind :: Check }, perSecond = 4, burst = 8 },
	SetAutoHatch = {
		kind = "function",
		toServer = true,
		args = { isRollKind :: Check, "boolean" },
		perSecond = 4,
		burst = 8,
	},
	EquipCompanions = {
		kind = "function",
		toServer = true,
		args = { isCompanionList :: Check },
		perSecond = 2,
		burst = 4,
	},
	FeedCompanion = {
		kind = "function",
		toServer = true,
		args = { isCompanionId :: Check, "string", "integer" },
		perSecond = 4,
		burst = 8,
	},
	FuseCompanion = { kind = "function", toServer = true, args = { isCompanionId :: Check }, perSecond = 1, burst = 2 },
	StartExpedition = {
		kind = "function",
		toServer = true,
		args = { isCompanionId :: Check, "integer", "string" },
		perSecond = 2,
		burst = 4,
	},
	ClaimExpedition = { kind = "function", toServer = true, args = { "integer" }, perSecond = 2, burst = 4 },
	-- Geodes, Auto-Miner and drones
	CrackGeode = { kind = "function", toServer = true, args = { "integer", "integer" }, perSecond = 2, burst = 4 },
	BuyAutoMiner = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 2 },
	SetAutoMiner = { kind = "function", toServer = true, args = { isAutoMinerMode :: Check }, perSecond = 2, burst = 4 },
	GetDrones = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },
	BuyDrone = {
		kind = "function",
		toServer = true,
		args = { "integer", "integer", "string" },
		perSecond = 2,
		burst = 4,
	},
	FuelDrone = { kind = "function", toServer = true, args = { "integer", "integer" }, perSecond = 2, burst = 4 },
	CollectDrone = { kind = "function", toServer = true, args = { "integer", "integer" }, perSecond = 2, burst = 4 },
	GetOfflineSummary = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 2 },
	GoHome = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },
	LeaveVault = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },
	-- Perks and rebirth (milestone 7). Each answers (ok, reason?).
	GetPerks = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },
	BuyPerk = { kind = "function", toServer = true, args = { isPerkId :: Check }, perSecond = 6, burst = 10 },
	Respec = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 2 },
	SaveLoadout = { kind = "function", toServer = true, args = { "integer" }, perSecond = 2, burst = 4 },
	LoadLoadout = { kind = "function", toServer = true, args = { "integer" }, perSecond = 1, burst = 2 },
	GetRebirth = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },
	Rebirth = { kind = "function", toServer = true, args = {}, perSecond = 0.5, burst = 1 },
	Ascend = { kind = "function", toServer = true, args = {}, perSecond = 0.5, burst = 1 },
	BuyTokenUpgrade = {
		kind = "function",
		toServer = true,
		args = { isTokenUpgrade :: Check },
		perSecond = 2,
		burst = 4,
	},
	SellRemote = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 2 }, -- Remote Sell perk
	Waystone = { kind = "function", toServer = true, args = { "integer", "integer" }, perSecond = 0.5, burst = 2 },
	-- Exploration (milestone 8)
	PingAbility = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 2 }, -- -> marks or (nil, reason)
	HitPocket = {
		kind = "event",
		toServer = true,
		args = { "integer", "integer", "integer" },
		perSecond = 10,
		burst = 10,
	},
	GetJournal = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },
	Shrine = { kind = "function", toServer = true, args = { isDiscoveryId :: Check }, perSecond = 0.5, burst = 2 },
	GetMechanics = { kind = "function", toServer = true, args = {}, perSecond = 1, burst = 3 },

	-- Server -> client
	CurrencyChanged = { kind = "event", toServer = false },
	StatsChanged = { kind = "event", toServer = false },
	NodesSpawned = { kind = "event", toServer = false }, -- ({ node })
	NodeDamaged = { kind = "event", toServer = false }, -- (nodeId, hp, maxHp, crit?)
	NodeBroken = { kind = "event", toServer = false }, -- (nodeId)
	GemFound = { kind = "event", toServer = false }, -- (find)
	InventoryChanged = { kind = "event", toServer = false }, -- ({ [gemKey] = count }, used, capacity)
	BagFull = { kind = "event", toServer = false }, -- ()
	Sold = { kind = "event", toServer = false }, -- (cash, gemCount, doubled?) doubled: Midas Touch
	-- (progress) after a purchase: { caves, pickaxes, gear, unlocks, level, xp, perkPoints }
	ProgressChanged = { kind = "event", toServer = false },
	Purchased = { kind = "event", toServer = false }, -- (kind, id, detail) for BUY_ and UPGRADE_ effects
	XPChanged = { kind = "event", toServer = false }, -- (level, xp, perkPoints, gained)
	LevelUp = { kind = "event", toServer = false }, -- (level, pointsGained)
	ReturnedToCamp = { kind = "event", toServer = false }, -- (caveId, reason)
	BookChanged = { kind = "event", toServer = false }, -- (gemId, entry, { firstFind, newRecord, prisms, star, sets, masteryPoints })
	StorageChanged = { kind = "event", toServer = false }, -- ({ [gemKey] = count }, used, capacity)
	VaultChanged = { kind = "event", toServer = false }, -- (vault view: pedestals, mode, signature, locked, keepBest)
	VaultEntered = { kind = "event", toServer = false }, -- (ownerUserId, ownerName) or (nil) on leaving
	EventChanged = { kind = "event", toServer = false }, -- (eventIndex, gemRushUntil)
	NodeKinds = { kind = "event", toServer = false }, -- ({ [nodeId] = "meteor" | "bloom" | "blood" | false })
	SecretFound = { kind = "event", toServer = false }, -- (secretId, { count, firstTime })
	-- Other players mining near you (their rocks stay hidden; their swings and finds show).
	OtherHit = { kind = "event", toServer = false }, -- (player, nodePosition, sparkle, swingSeconds, normal)
	OtherFound = { kind = "event", toServer = false }, -- (player, nodePosition, { key, level, normal })
	-- Companions, automation and geodes (milestone 6)
	CompanionsChanged = { kind = "event", toServer = false }, -- (snapshot)
	RollProgress = { kind = "event", toServer = false }, -- (progress, banked)
	RollEarned = { kind = "event", toServer = false }, -- (kind, count)
	Hatched = { kind = "event", toServer = false }, -- (kind, result)
	WorkerHit = { kind = "event", toServer = false }, -- (nodeId, crit)
	GeodeFound = { kind = "event", toServer = false }, -- ({ nodeId, position, normal, cave })
	GeodesChanged = { kind = "event", toServer = false }, -- ({ [cave] = count })
	GeodesCracked = { kind = "event", toServer = false }, -- (geodeName, results) from Auto-Crack
	DronesChanged = { kind = "event", toServer = false }, -- (drones view)
	OfflineEarnings = { kind = "event", toServer = false }, -- (summary) for the welcome-back screen
	ExpeditionHome = { kind = "event", toServer = false }, -- (companionId)
	-- Perks and rebirth (milestone 7)
	PerksChanged = { kind = "event", toServer = false }, -- (snapshot)
	PerkBought = { kind = "event", toServer = false }, -- (perkId, rank) for NODE_BUY / NODE_KEY / NODE_CAPSTONE
	PerksRespecced = { kind = "event", toServer = false }, -- (pointsBack) for RESPEC
	RebirthChanged = { kind = "event", toServer = false }, -- (preview)
	Reborn = { kind = "event", toServer = false }, -- ({ ascending, rebirths, ascensions, luckBefore, luckAfter, tokens })
	-- Exploration (milestone 8)
	NodeMoved = { kind = "event", toServer = false }, -- (nodeId, position, normal) a Mimic hopping
	NodesRemoved = { kind = "event", toServer = false }, -- ({ nodeId }) gone without breaking
	MimicAwake = { kind = "event", toServer = false }, -- (nodeId, seconds, golden)
	MimicEscaped = { kind = "event", toServer = false }, -- (nodeId)
	MimicCaught = { kind = "event", toServer = false }, -- (nodeId, golden, shards)
	Glimmer = { kind = "event", toServer = false }, -- (nodeId, seconds) or (nodeId, 0) when it fades
	NodeThawed = { kind = "event", toServer = false }, -- (nodeId, thawLeft)
	Veins = { kind = "event", toServer = false }, -- ({ [layerKey] = { positions } or false })
	Pockets = { kind = "event", toServer = false }, -- ({ [pocketKey] = { open, hp, maxHp } })
	MechanicState = { kind = "event", toServer = false }, -- ({ heat, cold, stacks, stackUntil, wake, ... })
	MechanicEvent = { kind = "event", toServer = false }, -- (name, detail) roar, meteors, minecart, ...
	JournalFound = { kind = "event", toServer = false }, -- (discoveryId, { prisms, rolls, reward, fullCave })
	ChallengeState = { kind = "event", toServer = false }, -- (discoveryId, endsAt) or (discoveryId, nil, seconds?); seconds -1: failed
	Announcement = { kind = "event", toServer = false }, -- (text, color)
}

local MAX_STRING_LENGTH = 200
local FOLDER_NAME = "Remotes"

local Net = {}
Net.definitions = DEFINITIONS

local function checkOne(check: Check, value: any): boolean
	if type(check) == "function" then
		return check(value) == true
	end
	local name = check :: string
	local optional = string.sub(name, -1) == "?"
	if optional then
		if value == nil then
			return true
		end
		name = string.sub(name, 1, -2)
	end
	if name == "string" then
		return type(value) == "string" and #value <= MAX_STRING_LENGTH
	elseif name == "number" then
		-- Reject NaN and infinities, which pass type() but break maths.
		return type(value) == "number" and value == value and math.abs(value) ~= math.huge
	elseif name == "integer" then
		return type(value) == "number" and value == value and math.abs(value) ~= math.huge and value % 1 == 0
	elseif name == "boolean" then
		return type(value) == "boolean"
	elseif name == "table" then
		return type(value) == "table"
	end
	error(`Net: unknown check "{check}"`)
end

-- True if the arguments match the remote's checks exactly (no missing or extra values).
function Net.validate(name: string, args: { any }, count: number): boolean
	local def = DEFINITIONS[name]
	if not def or not def.toServer then
		return false
	end
	local checks: { Check } = def.args or {}
	if count > #checks then
		return false
	end
	for i, check in checks do
		if not checkOne(check, args[i]) then
			return false
		end
	end
	return true
end

-- Token bucket: `burst` calls at once, refilling at `perSecond`. The clock is injectable for tests.
export type RateLimiter =
	{ allow: (self: RateLimiter, key: any) -> boolean, forget: (self: RateLimiter, key: any) -> () }

function Net.newRateLimiter(perSecond: number, burst: number, clock: (() -> number)?): RateLimiter
	local now = clock or os.clock
	local buckets: { [any]: { tokens: number, at: number } } = {}
	local limiter = {}
	function limiter.allow(_self: RateLimiter, key: any): boolean
		local t = now()
		local bucket = buckets[key]
		if not bucket then
			bucket = { tokens = burst, at = t }
			buckets[key] = bucket
		end
		bucket.tokens = math.min(burst, bucket.tokens + (t - bucket.at) * perSecond)
		bucket.at = t
		if bucket.tokens >= 1 then
			bucket.tokens -= 1
			return true
		end
		return false
	end
	function limiter.forget(_self: RateLimiter, key: any)
		buckets[key] = nil
	end
	return limiter :: any
end

---------------------------------------------------------------- remotes

local remotes: { [string]: Instance } = {}
local limiters: { [string]: RateLimiter } = {}

local function definition(name: string): Definition
	local def = DEFINITIONS[name]
	assert(def, `Net: no remote named "{name}"`)
	return def
end

local function getRemote(name: string): Instance
	local remote = remotes[name]
	if remote then
		return remote
	end
	definition(name)
	local found = ReplicatedStorage:WaitForChild(FOLDER_NAME):WaitForChild(name)
	remotes[name] = found
	return found
end

-- Server only: create every remote. Call once, before any player can join.
function Net.start()
	assert(RunService:IsServer(), "Net.start is server only")
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for name, def in DEFINITIONS do
		local remote = Instance.new(if def.kind == "event" then "RemoteEvent" else "RemoteFunction")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
		if def.toServer then
			limiters[name] = Net.newRateLimiter(def.perSecond or 5, def.burst or 5)
		end
	end
	folder.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter:forget(player)
		end
	end)
end

-- Runs the checks a client call must pass. Returns false to drop the call.
local function accept(name: string, player: Player, ...: any): boolean
	if not limiters[name]:allow(player) then
		return false
	end
	if not Net.validate(name, { ... }, select("#", ...)) then
		warn(`[Net] rejected {name} from {player.Name}: bad arguments`)
		return false
	end
	return true
end

-- Server: handle a client -> server event.
function Net.on(name: string, handler: (Player, ...any) -> ())
	local def = definition(name)
	assert(def.toServer and def.kind == "event", `Net.on: {name} is not a client -> server event`)
	local remote = getRemote(name) :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		if accept(name, player, ...) then
			handler(player, ...)
		end
	end)
end

-- Server: answer a client -> server request. A rejected call returns nil to the client.
function Net.handle(name: string, handler: (Player, ...any) -> ...any)
	local def = definition(name)
	assert(def.toServer and def.kind == "function", `Net.handle: {name} is not a client -> server function`)
	local remote = getRemote(name) :: RemoteFunction
	remote.OnServerInvoke = function(player: Player, ...: any): ...any
		if accept(name, player, ...) then
			return handler(player, ...)
		end
		return nil
	end
end

-- Server: send a server -> client event to one player.
function Net.fire(name: string, player: Player, ...: any)
	local def = definition(name)
	assert(not def.toServer and def.kind == "event", `Net.fire: {name} is not a server -> client event`)
	local remote = getRemote(name) :: RemoteEvent
	remote:FireClient(player, ...)
end

-- Server: send a server -> client event to everyone.
function Net.fireAll(name: string, ...: any)
	local def = definition(name)
	assert(not def.toServer and def.kind == "event", `Net.fireAll: {name} is not a server -> client event`)
	local remote = getRemote(name) :: RemoteEvent
	remote:FireAllClients(...)
end

-- Client: send a client -> server event.
function Net.send(name: string, ...: any)
	local def = definition(name)
	assert(def.toServer and def.kind == "event", `Net.send: {name} is not a client -> server event`)
	local remote = getRemote(name) :: RemoteEvent
	remote:FireServer(...)
end

-- Client: ask the server and wait for the answer.
function Net.invoke(name: string, ...: any): ...any
	local def = definition(name)
	assert(def.toServer and def.kind == "function", `Net.invoke: {name} is not a client -> server function`)
	return (getRemote(name) :: RemoteFunction):InvokeServer(...)
end

-- Client: listen for a server -> client event.
function Net.listen(name: string, handler: (...any) -> ()): RBXScriptConnection
	local def = definition(name)
	assert(not def.toServer and def.kind == "event", `Net.listen: {name} is not a server -> client event`)
	return (getRemote(name) :: RemoteEvent).OnClientEvent:Connect(handler)
end

return Net
