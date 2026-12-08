--!strict
-- What exploration looks like in the world, on this device only (milestone 8):
--   * VEIN: a glowing crack linking each layer's vein points (hidden at high tide in Cave 6).
--   * Hidden pockets: a cracked wall per pocket (workspace...Layer<L>.Pockets.Pocket<i>.Wall).
--     Once we break ours it turns see-through and passable here (POCKET_OPEN), and closes
--     again when the server refills it.
--   * PING: an expanding sonar ring; sparkle rocks, veins and pockets outline through walls.
--   * Cave mechanics: low gravity in "GravityFlip" rooms, "TideWater" rising and falling,
--     "HauntedLantern" parts glowing green, "Heart" parts pulsing on the heartbeat, "BouncePad"
--     launching you up, and "LuckMushroom" parts hiding while they regrow for you.
-- ExplorationHUD shows the meters, banners and the Ping button.
--
-- API: ExplorationController.ping() -> marks?, reason?, ExplorationController.mechanics (last
--      MechanicState), ExplorationController.changed (Signal)
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local RockController = require(script.Parent.RockController)
local MiningController = require(script.Parent.MiningController)
local SoundController = require(script.Parent.SoundController)

local X = Config.Exploration
local player = Players.LocalPlayer

local ExplorationController = {
	mechanics = {} :: { [string]: any },
	changed = Signal.new() :: Signal.Signal<string>,
}

local VEIN_COLOR = Color3.fromRGB(120, 255, 200)
local LOW_TIDE_DROP = 6 -- studs the water falls at low tide
local BOUNCE_SPEED = 95
local DEFAULT_GRAVITY = workspace.Gravity

local veinFolder: Folder
local veins: { [string]: Model } = {}
local pockets: { [string]: { open: boolean, hp: number, maxHp: number } } = {}
local tideBase: { [BasePart]: number } = {}
local lanternColor: { [BasePart]: Color3 } = {}

local function highTide(): boolean
	return math.floor(os.time() / X.tideSeconds) % 2 == 1
end

---------------------------------------------------------------- veins

-- Orders points into a chain, nearest neighbour first, so the crack runs along the wall.
local function chain(points: { Vector3 }): { Vector3 }
	if #points == 0 then
		return {}
	end
	local left = table.clone(points)
	local out = { table.remove(left, 1) :: Vector3 }
	while #left > 0 do
		local last = out[#out]
		local best, bestD = 1, math.huge
		for i, p in left do
			local d = (p - last).Magnitude
			if d < bestD then
				best, bestD = i, d
			end
		end
		table.insert(out, table.remove(left, best) :: Vector3)
	end
	return out
end

local function drawVein(key: string, points: { Vector3 })
	local old = veins[key]
	if old then
		old:Destroy()
		veins[key] = nil
	end
	if #points == 0 then
		return
	end
	local model = Instance.new("Model")
	model.Name = `Vein{key}`
	local ordered = chain(points)
	for i, p in ordered do
		local glow = Instance.new("Part")
		glow.Name = "VeinPoint"
		glow.Shape = Enum.PartType.Ball
		glow.Size = Vector3.one * 0.8
		glow.CFrame = CFrame.new(p)
		glow.Material = Enum.Material.Neon
		glow.Color = VEIN_COLOR
		glow.Anchored, glow.CanCollide, glow.CanQuery, glow.CanTouch = true, false, false, false
		glow.Parent = model
		local nextPoint = ordered[i + 1]
		if nextPoint and (nextPoint - p).Magnitude < 20 then
			local crack = Instance.new("Part")
			crack.Name = "VeinCrack"
			crack.Size = Vector3.new(0.25, 0.25, (nextPoint - p).Magnitude)
			crack.CFrame = CFrame.lookAt((p + nextPoint) / 2, nextPoint)
			crack.Material = Enum.Material.Neon
			crack.Color = VEIN_COLOR
			crack.Anchored, crack.CanCollide, crack.CanQuery, crack.CanTouch = true, false, false, false
			crack.Parent = model
		end
	end
	local light = Instance.new("PointLight")
	light.Color = VEIN_COLOR
	light.Range = 12
	light.Brightness = 1
	light.Parent = model:FindFirstChildWhichIsA("BasePart")
	model:SetAttribute("Cave", tonumber(string.match(key, "^(%d+)")))
	model.Parent = veinFolder
	veins[key] = model
end

local function showVeins()
	local closed = highTide()
	for _, model in veins do
		model.Parent = if model:GetAttribute("Cave") == 6 and closed then nil else veinFolder
	end
end

---------------------------------------------------------------- hidden pockets

local function pocketWall(key: string): BasePart?
	local cave, layer, index = string.match(key, "^(%d+):(%d+):(%d+)$")
	local caves = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Caves")
	local caveFolder = caves and caves:FindFirstChild(`Cave{cave}`)
	local layerFolder = caveFolder and caveFolder:FindFirstChild(`Layer{layer}`)
	local folder = layerFolder and layerFolder:FindFirstChild("Pockets")
	local pocket = folder and folder:FindFirstChild(`Pocket{index}`)
	local wall = pocket and pocket:FindFirstChild("Wall")
	return if wall and wall:IsA("BasePart") then wall else nil
end

local function applyPocket(key: string)
	local state = pockets[key]
	local wall = pocketWall(key)
	if not (state and wall) then
		return
	end
	wall.CanCollide = not state.open
	wall.CanQuery = not state.open
	wall.Transparency = if state.open then 1 else 0
	for _, child in wall:GetDescendants() do
		if child:IsA("BasePart") then
			child.Transparency = if state.open then 1 else 0
		elseif child:IsA("Decal") then
			child.Transparency = if state.open then 1 else 0.2
		elseif child:IsA("BillboardGui") then
			child.Enabled = not state.open and state.hp < state.maxHp
			local bar = child:FindFirstChild("Fill", true) :: Frame?
			if bar then
				bar.Size = UDim2.fromScale(state.hp / math.max(1, state.maxHp), 1)
			end
		end
	end
end

local function onPockets(changes: { [string]: any })
	for key, change in changes do
		local was = pockets[key]
		pockets[key] = { open = change.open, hp = change.hp, maxHp = change.maxHp }
		local wall = pocketWall(key)
		if change.open and was and not was.open and wall then
			-- POCKET_OPEN: the wall collapses, light floods the room.
			SoundController.play("POCKET_OPEN", { at = wall })
			local flash = Instance.new("PointLight")
			flash.Color = Color3.fromRGB(255, 240, 200)
			flash.Range = 30
			flash.Brightness = 6
			flash.Parent = wall
			TweenService:Create(flash, TweenInfo.new(1.5), { Brightness = 0 }):Play()
			Debris:AddItem(flash, 1.6)
		end
		applyPocket(key)
	end
end

-- Chips off a pocket wall and a crack sound (MiningController calls this on each swing).
local function pocketHit(wall: BasePart, from: Vector3)
	local toward = (from - wall.Position) * Vector3.new(1, 0, 1)
	local face = wall.Position + (if toward.Magnitude > 0 then toward.Unit else Vector3.zero) * (wall.Size.Z / 2)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = face
	spot.Parent = workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(wall.Color)
	emitter.Size = NumberSequence.new(0.5, 0)
	emitter.Speed = NumberRange.new(8, 14)
	emitter.Lifetime = NumberRange.new(0.3, 0.6)
	emitter.SpreadAngle = Vector2.new(50, 50)
	emitter.Rate = 0
	emitter.Parent = spot
	emitter:Emit(8)
	Debris:AddItem(spot, 1)
	SoundController.play("HIT_ROCK", { at = spot, pitch = 0.8 })
end

---------------------------------------------------------------- ping

local function outline(target: Instance, color: Color3, seconds: number)
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.6
	highlight.FillColor = color
	highlight.OutlineColor = color
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Adornee = target
	highlight.Parent = target
	Debris:AddItem(highlight, seconds)
end

-- Prospector's Ping: asks the server, then shows the ring and outlines what it found.
function ExplorationController.ping(): ({ [string]: any }?, string?)
	local marks, reason = Net.invoke("PingAbility")
	if not marks then
		return nil, reason
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local ring = Instance.new("Part")
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.3, 2, 2)
		ring.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(120, 220, 255)
		ring.Transparency = 0.3
		ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch = true, false, false, false
		ring.Parent = workspace
		local d = marks.range * 2
		TweenService
			:Create(ring, TweenInfo.new(1, Enum.EasingStyle.Quad), { Size = Vector3.new(0.3, d, d), Transparency = 1 })
			:Play()
		Debris:AddItem(ring, 1.1)
		SoundController.play("PING", { at = root })
	end
	for _, id in marks.sparkles do
		local rock = RockController.rocks[id]
		if rock then
			outline(rock.model, Color3.fromRGB(235, 225, 255), marks.seconds)
		end
	end
	for _, model in veins do
		local found = false
		for _, p in model:GetChildren() do
			for _, position in marks.veins do
				if p:IsA("BasePart") and (p.Position - position).Magnitude < 0.5 then
					found = true
				end
			end
		end
		if found then
			outline(model, VEIN_COLOR, marks.seconds)
		end
	end
	for _, key in marks.pockets do
		local wall = pocketWall(key)
		if wall then
			outline(wall, Color3.fromRGB(255, 200, 120), marks.seconds)
		end
	end
	return marks
end

---------------------------------------------------------------- mechanics in the world

local function setGravity(upsideDown: boolean)
	workspace.Gravity = if upsideDown then DEFAULT_GRAVITY * X.gravity.gravity else DEFAULT_GRAVITY
end

local function tickWorld()
	local high = highTide()
	for _, part in CollectionService:GetTagged("TideWater") do
		if part:IsA("BasePart") then
			local base = tideBase[part]
			if not base then
				base = part.Position.Y
				tideBase[part] = base
			end
			local goal = if high then base else base - LOW_TIDE_DROP
			if math.abs(part.Position.Y - goal) > 0.05 then
				TweenService:Create(part, TweenInfo.new(8, Enum.EasingStyle.Sine), {
					CFrame = part.CFrame + Vector3.new(0, goal - part.Position.Y, 0),
				}):Play()
			end
		end
	end
	local haunted = os.time() % (X.haunted.everyMinutes * 60) < X.haunted.seconds
	for _, part in CollectionService:GetTagged("HauntedLantern") do
		if part:IsA("BasePart") then
			lanternColor[part] = lanternColor[part] or part.Color
			part.Color = if haunted then Color3.fromRGB(110, 255, 140) else lanternColor[part]
			local light = part:FindFirstChildWhichIsA("PointLight")
			if light then
				light.Color = part.Color
			end
		end
	end
	showVeins()
	for key in pockets do
		applyPocket(key) -- walls stream in and out
	end
end

local lastBeat = -1
local function heartbeat()
	local beat = X.heartbeat.beatSeconds
	local index = math.floor(workspace:GetServerTimeNow() / beat)
	if index == lastBeat then
		return
	end
	lastBeat = index
	if ExplorationController.mechanics.cave ~= 12 then
		return
	end
	for _, part in CollectionService:GetTagged("Heart") do
		if part:IsA("BasePart") then
			local size = part.Size
			part.Size = size * 1.08
			TweenService:Create(part, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = size }):Play()
		end
	end
	SoundController.play("HEARTBEAT", { volume = 0.6 })
	ExplorationController.changed:Fire("beat")
end

local function hookBouncePad(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local last = 0
	part.Touched:Connect(function(hit)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and hit:IsDescendantOf(character :: Model) and os.clock() - last > 0.6 then
			last = os.clock()
			root.AssemblyLinearVelocity =
				Vector3.new(root.AssemblyLinearVelocity.X, BOUNCE_SPEED, root.AssemblyLinearVelocity.Z)
			SoundController.play("MUSHROOM_EAT", { at = part, pitch = 0.7 })
		end
	end)
end

local function onMechanicEvent(name: string, detail: { [string]: any })
	if name == "mushroom" then
		local part = detail.part
		if typeof(part) == "Instance" and part:IsA("BasePart") then
			SoundController.play("MUSHROOM_EAT", { at = part })
			local was = part.Transparency
			part.Transparency = 0.85
			local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt then
				prompt.Enabled = false
			end
			task.delay(detail.regrow or 45, function()
				part.Transparency = was
				if prompt then
					prompt.Enabled = true
				end
			end)
		end
	elseif name == "minecart" then
		SoundController.play("MINECART")
	elseif name == "roar" then
		SoundController.play("DRAGON_ROAR")
		local camera = workspace.CurrentCamera
		task.spawn(function()
			for _ = 1, 12 do
				camera.CFrame *= CFrame.new(math.random() - 0.5, math.random() - 0.5, 0)
				task.wait(0.03)
			end
		end)
	end
	ExplorationController.changed:Fire(name)
end

function ExplorationController.start()
	veinFolder = Instance.new("Folder")
	veinFolder.Name = "MyVeins"
	veinFolder.Parent = workspace
	MiningController.pocketHit = pocketHit

	Net.listen("Veins", function(map: { [string]: any })
		for key, points in map do
			drawVein(key, if points then points else {})
		end
		showVeins()
	end)
	Net.listen("Pockets", onPockets)
	Net.listen("MechanicState", function(view)
		local wasUpside = ExplorationController.mechanics.upsideDown
		ExplorationController.mechanics = view
		if view.upsideDown ~= wasUpside then
			setGravity(view.upsideDown == true)
		end
		ExplorationController.changed:Fire("state")
	end)
	Net.listen("MechanicEvent", onMechanicEvent)
	for _, pad in CollectionService:GetTagged("BouncePad") do
		hookBouncePad(pad)
	end
	CollectionService:GetInstanceAddedSignal("BouncePad"):Connect(hookBouncePad)
	task.spawn(function()
		while true do
			tickWorld()
			task.wait(1)
		end
	end)
	RunService.Heartbeat:Connect(heartbeat)
end

return ExplorationController
