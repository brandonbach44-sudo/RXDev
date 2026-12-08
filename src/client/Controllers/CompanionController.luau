--!strict
-- Companions in the world (placeholder shapes with names until models exist):
--   * every player's equipped companions follow them, read from the player attribute
--     "Companions" ("Mole,FrostFox*": * shiny, ! Rainbow), bobbing at their side (COMP_IDLE)
--   * your Workers hop to the rock they hit and swing at it (COMP_WORK, WorkerHit)
--   * your Finders mark sparkle rocks: Cave Bat within 10 studs, Star Owl on the whole layer
--     (glimmers and hidden pockets arrive with milestone 8)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local CompanionOdds = require(ReplicatedStorage.Shared.Odds.Companions)
local State = require(script.Parent.State)
local RockController = require(script.Parent.RockController)
local SoundController = require(script.Parent.SoundController)

local CompanionController = {}

local LAYER_STUDS = 120 -- "the whole layer" for the Star Owl
local FOLLOW_RADIUS = 4
local WORK_SECONDS = 0.6 -- how long a worker stays at its rock after a hit

type Follower = { id: string, part: BasePart, workingAt: Vector3?, workUntil: number }

local folder: Folder
local followers: { [Player]: { Follower } } = {}
local marks: { [number]: BillboardGui } = {}
local localPlayer = Players.LocalPlayer

local function build(owner: Player, entry: string): Follower?
	local id = string.gsub(entry, "[%*!]", "")
	local companion = Config.Companions.byId[id]
	if not companion then
		return nil
	end
	local shiny = string.find(entry, "*", 1, true) ~= nil
	local rainbow = string.find(entry, "!", 1, true) ~= nil
	local part = Instance.new("Part")
	part.Name = `{owner.Name}_{id}`
	part.Shape = if companion.isWorker then Enum.PartType.Block else Enum.PartType.Ball
	part.Size = if companion.rarity == "Mythic" or companion.rarity == "Unique"
		then Vector3.one * 2
		else Vector3.one * 1.4
	part.Color = if shiny then Config.Companions.rarityColors.Legendary else companion.color
	part.Material = if shiny or rainbow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
	if rainbow then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 150, 255)
		light.Range = 8
		light.Parent = part
	end
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(120, 20)
	tag.StudsOffset = Vector3.new(0, 1.6, 0)
	tag.MaxDistance = 40
	tag.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Config.Companions.rarityColors[companion.rarity]
	label.TextStrokeTransparency = 0.3
	label.Text = companion.name .. (if rainbow then " ✦" elseif shiny then " ★" else "")
	label.Parent = tag
	tag.Parent = part
	part.Parent = folder
	local follower: Follower = { id = id, part = part :: BasePart, workingAt = nil, workUntil = 0 }
	return follower
end

local function refresh(owner: Player)
	local old: { Follower } = followers[owner] or {}
	for _, follower in old do
		follower.part:Destroy()
	end
	local list = {}
	local value = owner:GetAttribute("Companions")
	if type(value) == "string" and value ~= "" then
		for entry in string.gmatch(value, "[^,]+") do
			local follower = build(owner, entry)
			if follower then
				table.insert(list, follower)
			end
		end
	end
	followers[owner] = list
end

local function watch(owner: Player)
	refresh(owner)
	owner:GetAttributeChangedSignal("Companions"):Connect(function()
		refresh(owner)
	end)
end

-- Moves every follower: beside its owner, or at the rock a worker is mining.
local function step()
	local t = os.clock()
	for owner, list in followers do
		local character = owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			continue
		end
		for i, follower in list do
			local target: Vector3
			if follower.workingAt and t < follower.workUntil then
				-- COMP_WORK: a small hop at the rock.
				local hop = math.abs(math.sin((follower.workUntil - t) * 10)) * 0.8
				target = follower.workingAt + Vector3.new(0, 1.5 + hop, 0)
			else
				follower.workingAt = nil
				local angle = (i / math.max(#list, 1)) * math.pi * 2 + t * 0.4
				local bob = math.sin(t * 2 + i) * 0.3
				target = root.Position
					+ Vector3.new(math.cos(angle) * FOLLOW_RADIUS, 1 + bob, math.sin(angle) * FOLLOW_RADIUS)
			end
			local current = follower.part.Position
			local nextPosition = current:Lerp(target, 0.15)
			follower.part.CFrame =
				CFrame.lookAt(nextPosition, root.Position * Vector3.new(1, 0, 1) + Vector3.new(0, nextPosition.Y, 0))
		end
	end
end

-- A worker hit: the nearest of your Workers jumps to the rock.
local function onWorkerHit(nodeId: number, crit: boolean)
	local rock = RockController.rocks[nodeId]
	local list = followers[localPlayer]
	if not (rock and list) then
		return
	end
	local best: Follower? = nil
	for _, follower in list do
		local companion = Config.Companions.byId[follower.id]
		if companion and companion.isWorker and (not best or follower.workUntil < best.workUntil) then
			best = follower
		end
	end
	if best then
		best.workingAt = rock.position + rock.normal * 1.5
		best.workUntil = os.clock() + WORK_SECONDS
		SoundController.play("COMP_WORK", { at = best.part, pitch = if crit then 0.85 else 1.1 })
		if crit then
			TweenService
				:Create(best.part, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, true), {
					Size = best.part.Size * 1.3,
				})
				:Play()
		end
	end
end

-- Finder marks on sparkle rocks.
local function finderRadius(): number
	local snapshot = State.companions
	if not snapshot then
		return 0
	end
	local finder = CompanionOdds.bonuses(snapshot.companions, snapshot.equipped).finder
	if finder.sparkleLayer then
		return LAYER_STUDS
	end
	return finder.sparkleStuds or 0
end

local function mark(rock: RockController.Rock): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "FinderMark"
	gui.Size = UDim2.fromOffset(26, 26)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = "✦"
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 240, 140)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = rock.body
	return gui
end

local function updateMarks()
	local radius = finderRadius()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for id, gui in marks do
		local rock = RockController.rocks[id]
		if not rock or not root or radius <= 0 or (rock.position - root.Position).Magnitude > radius then
			gui:Destroy()
			marks[id] = nil
		end
	end
	if not root or radius <= 0 then
		return
	end
	for id, rock in RockController.rocks do
		if rock.sparkle and not marks[id] and (rock.position - root.Position).Magnitude <= radius then
			marks[id] = mark(rock)
		end
	end
end

function CompanionController.start()
	folder = Instance.new("Folder")
	folder.Name = "Companions"
	folder.Parent = workspace
	for _, owner in Players:GetPlayers() do
		watch(owner)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(owner)
		local list: { Follower } = followers[owner] or {}
		for _, follower in list do
			follower.part:Destroy()
		end
		followers[owner] = nil
	end)
	Net.listen("WorkerHit", onWorkerHit)
	RunService.RenderStepped:Connect(step)
	task.spawn(function()
		while true do
			task.wait(0.5)
			updateMarks()
		end
	end)
end

return CompanionController
