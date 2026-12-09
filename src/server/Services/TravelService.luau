--!strict
-- The mine is one linear descent (docs/gdd/08-caves.md, World layout and travel). Every cave
-- has a miner's camp at its entrance; a ramp from its back slopes down to the next cave, with
-- that cave's sealed gate halfway down. Depth layers are stacked under their cave and have
-- their own gates. Gates are per player: open for owners (the client makes its copy of the
-- door passable), sealed with the price for everyone else. The server checks positions every
-- gateCheckSeconds and returns anyone past a gate they have not bought to the camp before it.
-- Each camp's lift rope takes the player up to the surface.
--
-- World layout (built in Studio; see docs/gdd/08-caves.md):
--   workspace.World.Caves.Cave<N>
--     Camp       Folder     the miner's camp: sell cart, lift rope, sign; its part named
--                           "Arrival" is where players arrive and are returned to
--                           (a Camp that is itself a BasePart also works)
--     Gate       BasePart   the door into Cave N, halfway down the ramp from Cave N - 1 (N >= 2)
--     Area       BaseParts  invisible boxes covering the cave's entrance layer (any number)
--     Layer<L>
--       Gate     BasePart   the door down into layer L (L >= 2)
--       Area     BaseParts  invisible boxes covering layer L
--   An Area with the attribute FastTravel = true is where Fast Travel puts you on its layer
--   (ARRIVE_HEIGHT over its bottom face); without one, the layer's first Area.
--   workspace.World.Surface  BasePart  the top of the mine; if missing, Gem Plaza's
--                                      SpawnLocation, then Cave 1's camp
--   Parts tagged "LiftRope" with a ProximityPrompt: one-way lift to the surface.
--
-- API: TravelService.gate(cave, layer), TravelService.near(player, part),
--      TravelService.toCamp(player, cave), TravelService.toSurface(player),
--      TravelService.allowedCamp(profile, cave, layer), TravelService.waystone(player, cave, layer),
--      TravelService.locate(position) -> (cave, layer) or nil, TravelService.teleport(player, position)
--
-- Waystone (perk): teleport to Gem Plaza (cave 0) or the camp of any opened cave. Fast Travel
-- (perk) adds any opened depth layer; Journal teleport shrines are JournalService's (Shrine).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)

local LIFT_TAG = "LiftRope"
local ARRIVE_HEIGHT = 4 -- studs above the camp part

type Area = { part: BasePart, cave: number, layer: number }

local TravelService = {}

local camps: { [number]: BasePart } = {}
local gates: { [string]: BasePart } = {} -- "cave:layer" -> door
local areas: { Area } = {}

local function gateKey(cave: number, layer: number): string
	return `{cave}:{layer}`
end

local function addAreas(folder: Instance, cave: number, layer: number)
	for _, child in folder:GetChildren() do
		if child.Name == "Area" and child:IsA("BasePart") then
			table.insert(areas, { part = child, cave = cave, layer = layer })
		end
	end
end

local function loadWorld()
	local caves = workspace:WaitForChild("World"):WaitForChild("Caves")
	for _, caveFolder in caves:GetChildren() do
		local cave = tonumber(string.match(caveFolder.Name, "^Cave(%d+)$"))
		if not cave then
			continue
		end
		local camp = caveFolder:FindFirstChild("Camp")
		local arrival = if camp and camp:IsA("BasePart")
			then camp
			elseif camp then camp:FindFirstChild("Arrival")
			else nil
		if arrival and arrival:IsA("BasePart") then
			camps[cave] = arrival
		elseif camp then
			warn(`[TravelService] {caveFolder.Name}.Camp has no Arrival part`)
		end
		local gate = caveFolder:FindFirstChild("Gate")
		if gate and gate:IsA("BasePart") then
			gates[gateKey(cave, 1)] = gate
		end
		addAreas(caveFolder, cave, 1)
		for _, layerFolder in caveFolder:GetChildren() do
			local layer = tonumber(string.match(layerFolder.Name, "^Layer(%d+)$"))
			if layer then
				local layerGate = layerFolder:FindFirstChild("Gate")
				if layer >= 2 and layerGate and layerGate:IsA("BasePart") then
					gates[gateKey(cave, layer)] = layerGate
				end
				addAreas(layerFolder, cave, layer)
			end
		end
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The door into a cave (layer 1) or down into a layer, if the world has one.
function TravelService.gate(cave: number, layer: number): BasePart?
	return gates[gateKey(cave, layer)]
end

-- True if the player stands within standRangeStuds of the part's surface.
function TravelService.near(player: Player, part: BasePart?): boolean
	local root = rootOf(player)
	if not (root and part) then
		return false
	end
	-- Distance to the part's box, not its centre, so wide gates work from either side.
	local localPos = part.CFrame:PointToObjectSpace(root.Position)
	local half = part.Size / 2
	local outside = Vector3.new(
		math.max(math.abs(localPos.X) - half.X, 0),
		math.max(math.abs(localPos.Y) - half.Y, 0),
		math.max(math.abs(localPos.Z) - half.Z, 0)
	)
	return outside.Magnitude <= Config.Economy.standRangeStuds
end

local function moveTo(player: Player, part: BasePart)
	local character = player.Character
	if character then
		character:PivotTo(CFrame.new(part.Position + Vector3.new(0, part.Size.Y / 2 + ARRIVE_HEIGHT, 0)))
	end
end

function TravelService.toCamp(player: Player, cave: number)
	local camp = camps[cave] or camps[1]
	if camp then
		moveTo(player, camp)
	end
end

function TravelService.toSurface(player: Player)
	local world = workspace:FindFirstChild("World")
	local plaza = world and world:FindFirstChild("GemPlaza")
	local surface = (world and world:FindFirstChild("Surface")) or (plaza and plaza:FindFirstChild("SpawnLocation"))
	if surface and surface:IsA("BasePart") then
		moveTo(player, surface)
	else
		TravelService.toCamp(player, 1)
	end
end

-- Teleports with the Waystone. Answers (ok, reason?): "perk", "locked" or "unknown".
function TravelService.waystone(player: Player, cave: number, layer: number): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	if (profile.perks.Waystone or 0) < 1 then
		return false, "perk"
	end
	if cave == 0 then
		TravelService.toSurface(player)
		return true
	end
	local entry = profile.caves[tostring(cave)]
	if not (Config.Caves.list[cave] and entry and entry.owned) then
		return false, "locked"
	end
	if layer <= 1 then
		TravelService.toCamp(player, cave)
		return true
	end
	if (profile.perks.FastTravel or 0) < 1 then
		return false, "perk"
	end
	if layer > entry.layers then
		return false, "locked"
	end
	-- The layer's Area marked FastTravel (a small box on open floor), else its first Area.
	local target: BasePart? = nil
	for _, area in areas do
		if area.cave == cave and area.layer == layer then
			if area.part:GetAttribute("FastTravel") then
				target = area.part
				break
			end
			target = target or area.part
		end
	end
	if not target then
		return false, "unknown"
	end
	local character = player.Character
	if character then
		local floor = target.Position - Vector3.new(0, target.Size.Y / 2 - ARRIVE_HEIGHT, 0)
		character:PivotTo(CFrame.new(floor))
	end
	return true
end

-- Pure: nil if the profile may be on this cave layer, otherwise the cave whose camp the
-- player goes back to: the cave's own camp for an unbought layer, or the deepest owned cave
-- above it for an unbought cave.
function TravelService.allowedCamp(profile: Types.Profile, cave: number, layer: number): number?
	local owned = profile.caves[tostring(cave)]
	if owned and owned.owned then
		return if layer <= owned.layers then nil else cave
	end
	for above = cave - 1, 1, -1 do
		local entry = profile.caves[tostring(above)]
		if entry and entry.owned then
			return above
		end
	end
	return 1
end

local function contains(part: BasePart, position: Vector3): boolean
	local localPos = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(localPos.X) <= half.X and math.abs(localPos.Y) <= half.Y and math.abs(localPos.Z) <= half.Z
end

-- The cave and layer whose Area boxes hold `position`, or nil outside the mine.
function TravelService.locate(position: Vector3): (number?, number?)
	for _, area in areas do
		if contains(area.part, position) then
			return area.cave, area.layer
		end
	end
	return nil, nil
end

-- Moves a player's character to stand at `position` (a floor point).
function TravelService.teleport(player: Player, position: Vector3)
	local character = player.Character
	if character then
		character:PivotTo(CFrame.new(position + Vector3.new(0, ARRIVE_HEIGHT, 0)))
	end
end

local function checkPlayer(player: Player)
	local profile = DataService.get(player)
	local root = rootOf(player)
	if not (profile and root) then
		return
	end
	for _, area in areas do
		if contains(area.part, root.Position) then
			local camp = TravelService.allowedCamp(profile, area.cave, area.layer)
			if camp then
				TravelService.toCamp(player, camp)
				Net.fire("ReturnedToCamp", player, camp, if camp == area.cave then "layer" else "cave")
			end
			return
		end
	end
end

local function hookLift(rope: Instance)
	if not rope:IsA("BasePart") then
		return
	end
	local prompt = rope:FindFirstChildWhichIsA("ProximityPrompt")
	if not prompt then
		warn(`[TravelService] lift rope {rope:GetFullName()} has no ProximityPrompt`)
		return
	end
	prompt.Triggered:Connect(function(player)
		if TravelService.near(player, rope) then
			TravelService.toSurface(player)
		end
	end)
end

function TravelService.start()
	Net.handle("Waystone", TravelService.waystone)
	loadWorld()
	for _, rope in CollectionService:GetTagged(LIFT_TAG) do
		hookLift(rope)
	end
	CollectionService:GetInstanceAddedSignal(LIFT_TAG):Connect(hookLift)

	task.spawn(function()
		while true do
			task.wait(Config.Economy.gateCheckSeconds)
			for _, player in Players:GetPlayers() do
				checkPlayer(player)
			end
		end
	end)
end

return TravelService
