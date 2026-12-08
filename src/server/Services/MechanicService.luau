--!strict
-- Cave mechanics (docs/gdd/08-caves.md, What makes each cave different). Numbers:
-- Config.Exploration (tools/balance/exploration.py).
--
--   4 Magma Veins       heat fills while you are in the cave and slows walking and swings; a
--                       "CoolPool" part empties it; lava nodes add heat when hit. Ember Heart
--                       charm: no heat. Hazard Ward perk: 20% less slow a rank.
--   5 Frostbite Depths  cold, the same way, emptied at a "Campfire". Snowglobe charm: no cold.
--   6 Sunken Grotto     tides swap every 2 minutes (shared clock); veins are open at low tide.
--   7 Mineshaft         "Minecart" stations (attribute "To": the name of the station it rides to)
--                       and haunted lanterns for 1 minute every 10 (Ghostlight: twice as often).
--   8 Fungal Hollow     "LuckMushroom" parts: +10% Gem Luck for 60 s a stack, up to 5 (Mushroom
--                       Cap charm: one more); each regrows for you 45 s after you eat it.
--   9 Dragon's Hoard    a server-wide wake meter fills with every hit in the cave; when full the
--                       dragon roars (its Guardian fight is milestone 9). Dragon Scale: half.
--  10 Void Rift         "GravityFlip" boxes: the client lowers gravity inside; the server counts
--                       you upside down for the Paradox Gem.
--  11 Skyfall Crater    every 10 minutes (Star Compass: 7) meteors drop 5 extra rocks near you.
--  12 Heartstone Core   a heartbeat every 1.2 s (server clock); a hit on the beat deals double
--                       damage and counts toward perfect beats in a row.
-- All parts are found by CollectionService tag. The state each player needs for the HUD is
-- sent as MechanicState; one-off moments as MechanicEvent.
--
-- API: MechanicService.highTide(), MechanicService.haunted(player?), MechanicService.where(player),
--      MechanicService.forRoll(player, cave), MechanicService.use(player, tag, part) (what a
--      prompt does: "Minecart" rides, "LuckMushroom" eats)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local NodeService = require(script.Parent.NodeService)
local RollService = require(script.Parent.RollService)
local TravelService = require(script.Parent.TravelService)
local JournalService = require(script.Parent.JournalService)

local X = Config.Exploration
local HEAT_CAVE, COLD_CAVE, TIDE_CAVE, HAUNT_CAVE = 4, 5, 6, 7
local MUSHROOM_CAVE, WAKE_CAVE, GRAVITY_CAVE, METEOR_CAVE, HEART_CAVE = 8, 9, 10, 11, 12
local POOL_REACH = 3 -- studs around a cool pool or campfire that count
local SLOW_STEP = 0.05 -- the slow is rounded to this, so stats recompute rarely
local METER_STEP = 0.02 -- the meters the HUD shows are rounded to this

type PlayerState = {
	cave: number?,
	layer: number?,
	heat: number,
	cold: number,
	stacks: { number }, -- os.clock each mushroom stack ends
	eaten: { [Instance]: number }, -- mushroom -> os.clock it regrows for this player
	perfect: number, -- perfect heartbeat hits in a row
	upsideDown: boolean,
	meteorSlot: number,
	riding: boolean,
	sent: string, -- the last MechanicState sent, to skip repeats
}

local MechanicService = {}

local states: { [Player]: PlayerState } = {}
local wake = 0
local lastRoar = -math.huge

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function inside(part: BasePart, position: Vector3, margin: number): boolean
	local localPos = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2 + Vector3.one * margin
	return math.abs(localPos.X) <= half.X and math.abs(localPos.Y) <= half.Y and math.abs(localPos.Z) <= half.Z
end

local function nearTagged(tag: string, position: Vector3, margin: number): boolean
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") and inside(part, position, margin) then
			return true
		end
	end
	return false
end

local function charm(player: Player, stat: string): number
	local stats = StatService.get(player, "charmStats") :: any
	return if type(stats) == "table" then stats[stat] or 0 else 0
end

local function hasCharm(player: Player, id: string): boolean
	local profile = DataService.get(player)
	return profile ~= nil and table.find(profile.charms.equipped, id) ~= nil
end

-- High tide in the Sunken Grotto (the shared clock, so every server agrees).
function MechanicService.highTide(): boolean
	return math.floor(os.time() / X.tideSeconds) % 2 == 1
end

-- Haunted lanterns in the Mineshaft: the first minute of every 10 (5 with Ghostlight).
function MechanicService.haunted(player: Player?): boolean
	local period = X.haunted.everyMinutes * 60
	if player and hasCharm(player, "Ghostlight") then
		period /= math.max(1, charm(player, "hauntedEventRate"))
	end
	return os.time() % math.floor(period) < X.haunted.seconds
end

-- The cave and layer the player is in, or nil.
function MechanicService.where(player: Player): (number?, number?)
	local state = states[player]
	if state then
		return state.cave, state.layer
	end
	return nil, nil
end

local function liveStacks(state: PlayerState): number
	local now = os.clock()
	local live = {}
	for _, ends in state.stacks do
		if ends > now then
			table.insert(live, ends)
		end
	end
	state.stacks = live
	return #live
end

local function setStacks(player: Player, state: PlayerState)
	StatService.setBoost(player, "mushrooms", liveStacks(state) * X.mushroom.luck)
end

-- What the break pipeline needs for mutation and secret rules.
function MechanicService.forRoll(player: Player, cave: number): RollService.Mechanics
	local state = states[player]
	return {
		highTide = cave == TIDE_CAVE and MechanicService.highTide(),
		hauntedLanterns = cave == HAUNT_CAVE and MechanicService.haunted(player),
		mushroomStacks = if state and cave == MUSHROOM_CAVE then liveStacks(state) else 0,
		wakeMeter = if cave == WAKE_CAVE then wake else 0,
		perfectHeartbeats = if state and cave == HEART_CAVE then state.perfect else 0,
		heat = if state and cave == HEAT_CAVE then state.heat else 0,
		upsideDown = state ~= nil and state.upsideDown,
		place = JournalService.placeOf(player),
	}
end

-- A hand hit: heat from lava nodes, wake in the Hoard, and the heartbeat's double damage.
local function onHit(player: Player, cave: number, _layer: number, node: any): number
	local state = states[player]
	if not state then
		return 1
	end
	if node.special == "lava" and charm(player, "heatImmunity") <= 0 then
		local special = X.specialById.lava
		state.heat = math.min(1, state.heat + (special.heat or 0))
	end
	if cave == WAKE_CAVE then
		local rate = if hasCharm(player, "DragonScale") then charm(player, "wakeMeterRate") else 1
		wake = math.min(1, wake + X.wake.perHit * (if rate > 0 then rate else 1))
	end
	if cave == HEART_CAVE then
		local beat = X.heartbeat.beatSeconds
		local phase = workspace:GetServerTimeNow() % beat
		-- On the beat: just before it (the click leads) or a little after (the network lags).
		if phase <= X.heartbeat.late or phase >= beat - X.heartbeat.window then
			state.perfect += 1
			return X.heartbeat.damage
		end
		state.perfect = 0
	end
	return 1
end

local function rideMinecart(player: Player, station: BasePart)
	local state = states[player]
	local to = station:GetAttribute("To")
	local target = if type(to) == "string" and station.Parent then station.Parent:FindFirstChild(to) else nil
	if not (state and target and target:IsA("BasePart")) or state.riding then
		return
	end
	local root = rootOf(player)
	if not (root and inside(station, root.Position, X.rangeStuds)) then
		return
	end
	state.riding = true
	Net.fire(
		"MechanicEvent",
		player,
		"minecart",
		{ seconds = X.minecartSeconds, from = station.Position, to = target.Position }
	)
	task.delay(X.minecartSeconds, function()
		state.riding = false
		if player.Parent then
			TravelService.teleport(player, target.Position + Vector3.new(0, target.Size.Y / 2, 0))
		end
	end)
end

local function eatMushroom(player: Player, mushroom: BasePart)
	local state = states[player]
	local root = rootOf(player)
	if not (state and root and inside(mushroom, root.Position, X.rangeStuds)) then
		return
	end
	local now = os.clock()
	if (state.eaten[mushroom] or 0) > now then
		return
	end
	state.eaten[mushroom] = now + X.mushroom.regrowSeconds
	local max = X.mushroom.maxStacks + math.floor(charm(player, "mushroomStacks"))
	liveStacks(state)
	if #state.stacks >= max then
		table.sort(state.stacks)
		table.remove(state.stacks, 1)
	end
	table.insert(state.stacks, now + X.mushroom.seconds)
	setStacks(player, state)
	Net.fire("MechanicEvent", player, "mushroom", { part = mushroom, regrow = X.mushroom.regrowSeconds })
end

local function hookPrompt(tag: string, fn: (Player, BasePart) -> ())
	local function hook(part: Instance)
		local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
		if part:IsA("BasePart") and prompt then
			prompt.Triggered:Connect(function(player)
				fn(player, part)
			end)
		end
	end
	for _, part in CollectionService:GetTagged(tag) do
		hook(part)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(hook)
end

local function round(value: number, step: number): number
	return math.floor(value / step + 0.5) * step
end

local function tickPlayer(player: Player, state: PlayerState, dt: number)
	local root = rootOf(player)
	if not root then
		return
	end
	local position = root.Position
	local cave, layer = TravelService.locate(position)
	state.cave, state.layer = cave, layer

	-- Heat and cold.
	if cave == HEAT_CAVE and charm(player, "heatImmunity") <= 0 then
		if nearTagged("CoolPool", position, POOL_REACH) then
			state.heat = math.max(0, state.heat - dt / X.heat.coolSeconds)
		else
			state.heat = math.min(1, state.heat + dt / X.heat.fillSeconds)
		end
	else
		state.heat = math.max(0, state.heat - dt / X.heat.coolSeconds)
	end
	if cave == COLD_CAVE and charm(player, "coldImmunity") <= 0 then
		if nearTagged("Campfire", position, POOL_REACH) then
			state.cold = math.max(0, state.cold - dt / X.cold.warmSeconds)
		else
			state.cold = math.min(1, state.cold + dt / X.cold.fillSeconds)
		end
	else
		state.cold = math.max(0, state.cold - dt / X.cold.warmSeconds)
	end
	local ward = math.min(1, StatService.get(player, "hazardWard") or 0)
	local slow = math.max(state.heat * X.heat.slow, state.cold * X.cold.slow) * (1 - ward)
	StatService.setHazard(player, round(slow, SLOW_STEP))

	-- Gravity rooms.
	state.upsideDown = cave == GRAVITY_CAVE and nearTagged("GravityFlip", position, 0)

	-- Mushroom stacks run out.
	local before = #state.stacks
	if liveStacks(state) ~= before then
		setStacks(player, state)
	end

	-- Meteors fall in the Skyfall Crater.
	local minutes = if hasCharm(player, "StarCompass") then charm(player, "meteorMinutes") else 0
	local period = (if minutes > 0 then minutes else X.meteorDrop.everyMinutes) * 60
	local slot = math.floor(os.time() / period)
	if slot ~= state.meteorSlot then
		state.meteorSlot = slot
		if cave == METEOR_CAVE and layer then
			NodeService.dropRocks(player, METEOR_CAVE, layer, X.meteorDrop.nodes, X.meteorDrop.staySeconds)
			Net.fire("MechanicEvent", player, "meteors", { count = X.meteorDrop.nodes })
		end
	end

	-- The HUD's view, sent when it changes.
	local view = {
		cave = cave,
		heat = round(state.heat, METER_STEP),
		cold = round(state.cold, METER_STEP),
		slow = round(slow, SLOW_STEP),
		stacks = #state.stacks,
		stackEnds = if #state.stacks > 0 then math.max(table.unpack(state.stacks)) - os.clock() else 0,
		wake = if cave == WAKE_CAVE then round(wake, METER_STEP) else nil,
		highTide = if cave == TIDE_CAVE then MechanicService.highTide() else nil,
		haunted = if cave == HAUNT_CAVE then MechanicService.haunted(player) else nil,
		upsideDown = state.upsideDown,
		perfect = if cave == HEART_CAVE then state.perfect else nil,
	}
	local key =
		`{view.cave}|{view.heat}|{view.cold}|{view.stacks}|{view.wake}|{view.highTide}|{view.haunted}|{view.upsideDown}|{view.perfect}`
	if key ~= state.sent then
		state.sent = key
		Net.fire("MechanicState", player, view)
	end
end

local function newState(): PlayerState
	return {
		heat = 0,
		cold = 0,
		stacks = {},
		eaten = {},
		perfect = 0,
		upsideDown = false,
		meteorSlot = math.floor(os.time() / (X.meteorDrop.everyMinutes * 60)),
		riding = false,
		sent = "",
	}
end

local uses: { [string]: (Player, BasePart) -> () } = {
	Minecart = rideMinecart,
	LuckMushroom = eatMushroom,
}

-- What a tagged part's prompt does for a player (range is still checked).
function MechanicService.use(player: Player, tag: string, part: BasePart)
	local fn = uses[tag]
	if fn then
		fn(player, part)
	end
end

function MechanicService.start()
	RollService.setMechanics(MechanicService.forRoll)
	NodeService.setHitHook(onHit)
	NodeService.setVeinOpen(function(cave)
		return cave ~= TIDE_CAVE or not MechanicService.highTide()
	end)
	hookPrompt("Minecart", rideMinecart)
	hookPrompt("LuckMushroom", eatMushroom)
	Net.handle("GetMechanics", function(player)
		local state = states[player]
		return {
			wake = wake,
			stacks = if state then liveStacks(state) else 0,
			beatSeconds = X.heartbeat.beatSeconds,
		}
	end)
	for _, player in Players:GetPlayers() do
		states[player] = newState()
	end
	Players.PlayerAdded:Connect(function(player)
		states[player] = newState()
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	task.spawn(function()
		while true do
			local dt = task.wait(X.tickSeconds)
			-- The dragon's wake meter calms down over time; when full, it roars.
			wake = math.max(0, wake - X.wake.decayPerSecond * dt)
			if wake >= 1 and os.clock() - lastRoar >= X.wake.roarCooldown then
				lastRoar = os.clock()
				wake = 0
				for player, state in states do
					if state.cave == WAKE_CAVE then
						Net.fire("MechanicEvent", player, "roar", {})
					end
				end
			end
			for player, state in states do
				tickPlayer(player, state, dt)
			end
		end
	end)
end

return MechanicService
