--!strict
-- Draws this player's personal rocks. They live only on this device, in workspace.MyRocks;
-- the server holds the real state and tells us when rocks spawn, take damage and break.
--
-- Effects: HIT_ROCK (chips, shake), ROCK_HEALTH (bar), ROCK_CRACK (75/50/25%), ROCK_BREAK
-- (chunks and dust), ROCK_RESPAWN (rises from the floor), SPARKLE_ROCK (twinkles).
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local SoundController = require(script.Parent.SoundController)

export type Rock = {
	id: number,
	part: BasePart,
	position: Vector3, -- floor point the server uses for range checks
	hp: number,
	maxHp: number,
	sparkle: boolean,
	crackStage: number,
	lastHit: number,
}

local RockController = {
	rocks = {} :: { [number]: Rock },
	broken = Signal.new() :: Signal.Signal<number, Vector3>,
}

local ROCK_COLOR = Color3.fromRGB(122, 112, 100)
local SPARKLE_COLOR = Color3.fromRGB(150, 160, 185)
local BAR_HIDE_SECONDS = 2

local folder: Folder
local rng = Random.new()

local function healthBar(part: BasePart): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Health"
	gui.Size = UDim2.fromOffset(70, 8)
	gui.StudsOffsetWorldSpace = Vector3.new(0, part.Size.Y / 2 + 1.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 60
	gui.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	back.BorderSizePixel = 0
	back.Parent = gui
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(110, 220, 110)
	fill.BorderSizePixel = 0
	fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	gui.Parent = part
	return gui
end

local function sparkles(part: BasePart)
	local attachment = Instance.new("Attachment")
	attachment.Parent = part
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(200, 230, 255))
	emitter.Size = NumberSequence.new(0.4, 0)
	emitter.Rate = 6
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Speed = NumberRange.new(1, 2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 1
	emitter.Parent = attachment
end

local function makePart(id: number, position: Vector3, sparkle: boolean): BasePart
	local size = rng:NextNumber(3.6, 5)
	local part = Instance.new("Part")
	part.Name = `Rock{id}`
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * size -- balls are always round; sunk 10% into the floor below
	part.Material = Enum.Material.Slate
	part.Color = if sparkle then SPARKLE_COLOR else ROCK_COLOR
	part.Anchored = true
	part.CanCollide = true
	part.CastShadow = true
	part.CFrame = CFrame.new(position + Vector3.new(0, size * 0.4, 0))
		* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	part:SetAttribute("NodeId", id)
	healthBar(part)
	if sparkle then
		sparkles(part)
	end
	return part
end

local function spawnRock(data: any, animate: boolean)
	if RockController.rocks[data.id] then
		return
	end
	local part = makePart(data.id, data.position, data.sparkle)
	local rock: Rock = {
		id = data.id,
		part = part,
		position = data.position,
		hp = data.hp,
		maxHp = data.maxHp,
		sparkle = data.sparkle,
		crackStage = 0,
		lastHit = 0,
	}
	RockController.rocks[data.id] = rock
	if animate then
		-- ROCK_RESPAWN: rise out of the floor with a dust ring.
		local target = part.CFrame
		part.CFrame = target - Vector3.new(0, part.Size.Y, 0)
		part.Parent = folder
		TweenService
			:Create(part, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = target })
			:Play()
		SoundController.play("ROCK_RESPAWN", { at = part })
	else
		part.Parent = folder
	end
end

local function chips(position: Vector3, color: Color3, count: number, speed: number, size: number)
	for _ = 1, count do
		local chip = Instance.new("Part")
		chip.Size = Vector3.one * rng:NextNumber(size * 0.6, size)
		chip.Color = color
		chip.Material = Enum.Material.Slate
		chip.CanCollide = false
		chip.CanQuery = false
		chip.CanTouch = false
		chip.CFrame = CFrame.new(position) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		chip.AssemblyLinearVelocity = Vector3.new(
			rng:NextNumber(-1, 1),
			rng:NextNumber(0.8, 1.5),
			rng:NextNumber(-1, 1)
		) * speed
		chip.Parent = workspace
		TweenService:Create(chip, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1,
			Size = chip.Size * 0.3,
		}):Play()
		Debris:AddItem(chip, 0.6)
	end
end

local function dust(position: Vector3, amount: number)
	local holder = Instance.new("Part")
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Size = Vector3.one
	holder.Position = position
	holder.Parent = workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(190, 180, 165))
	emitter.Transparency = NumberSequence.new(0.4, 1)
	emitter.Size = NumberSequence.new(1.5, 4)
	emitter.Lifetime = NumberRange.new(0.5, 0.9)
	emitter.Speed = NumberRange.new(4, 8)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Enabled = false
	emitter.Parent = holder
	emitter:Emit(amount)
	Debris:AddItem(holder, 1.2)
end

local function setBar(rock: Rock)
	local gui = rock.part:FindFirstChild("Health") :: BillboardGui?
	if not gui then
		return
	end
	gui.Enabled = true
	local fill = gui:FindFirstChild("Fill", true) :: Frame
	TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.max(rock.hp / rock.maxHp, 0), 1) })
		:Play()
	local stamp = os.clock()
	rock.lastHit = stamp
	task.delay(BAR_HIDE_SECONDS, function()
		if rock.lastHit == stamp and gui.Parent then
			gui.Enabled = false
		end
	end)
end

-- A quick spray of sparks where the pickaxe struck.
local function sparks(position: Vector3)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = position
	spot.Parent = workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 225, 150))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.3, 0)
	emitter.Lifetime = NumberRange.new(0.15, 0.3)
	emitter.Speed = NumberRange.new(10, 18)
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Enabled = false
	emitter.Parent = spot
	emitter:Emit(8)
	Debris:AddItem(spot, 2) -- long enough for a hit sound played here to finish
end

-- The point on a rock's surface facing `from`.
local function strikePoint(center: Vector3, radius: number, from: Vector3): Vector3
	local toward = (from - center) * Vector3.new(1, 0, 1)
	return center + (if toward.Magnitude > 0 then toward.Unit else Vector3.zero) * radius
end

-- HIT_ROCK seen on someone else's rock: their rock is not drawn here, so the chips, sparks
-- and crack sound play in the air where it sits. `position` is the rock's floor point.
function RockController.otherHitEffect(position: Vector3, sparkle: boolean, from: Vector3)
	local face = strikePoint(position + Vector3.new(0, 2, 0), 2, from)
	chips(face, if sparkle then SPARKLE_COLOR else ROCK_COLOR, 4, 14, 0.5)
	sparks(face)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = face
	spot.Parent = workspace.Terrain
	Debris:AddItem(spot, 2)
	SoundController.play("HIT_ROCK", { at = spot, volume = 0.7 })
end

-- HIT_ROCK: played the moment the pickaxe lands, before the server answers.
function RockController.hitEffect(id: number, from: Vector3)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	local part = rock.part
	local face = strikePoint(part.Position, part.Size.X * 0.45, from)
	chips(face, part.Color, 4, 14, 0.5)
	sparks(face)
	SoundController.play("HIT_ROCK", { at = part })
	local base = part.CFrame
	local shake =
		TweenService:Create(part, TweenInfo.new(0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 1, true), {
			CFrame = base * CFrame.new(rng:NextNumber(-0.25, 0.25), 0, rng:NextNumber(-0.25, 0.25)),
		})
	shake:Play()
	shake.Completed:Once(function()
		if part.Parent then
			part.CFrame = base
		end
	end)
end

local function onDamaged(id: number, hp: number, maxHp: number)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	rock.hp, rock.maxHp = hp, maxHp
	setBar(rock)
	-- ROCK_CRACK: one stage at 75%, 50% and 25%, darker and a little smaller each time.
	local stage = if hp <= maxHp * 0.25 then 3 elseif hp <= maxHp * 0.5 then 2 elseif hp <= maxHp * 0.75 then 1 else 0
	if stage > rock.crackStage then
		rock.crackStage = stage
		local base = if rock.sparkle then SPARKLE_COLOR else ROCK_COLOR
		rock.part.Color = base:Lerp(Color3.new(0.1, 0.09, 0.08), stage * 0.18)
		rock.part.Material = if stage >= 2 then Enum.Material.Cobblestone else Enum.Material.Slate
		SoundController.play("ROCK_CRACK", { at = rock.part, pitch = 1 + stage * 0.08 })
	end
end

local function onBroken(id: number)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	RockController.rocks[id] = nil
	local part = rock.part
	local position = part.Position
	-- ROCK_BREAK: chunks fly out and fade, dust puffs.
	chips(position, part.Color, 7, 22, 1.4)
	dust(position, 14)
	SoundController.play("ROCK_BREAK", { at = part })
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	for _, child in part:GetChildren() do
		if not child:IsA("Sound") then
			child:Destroy()
		end
	end
	Debris:AddItem(part, 2)
	RockController.broken:Fire(id, position)
end

-- The rock under a raycast hit, if it is one of ours.
function RockController.fromPart(part: Instance?): Rock?
	if part and part.Parent == folder then
		local id = part:GetAttribute("NodeId")
		return if type(id) == "number" then RockController.rocks[id] else nil
	end
	return nil
end

function RockController.nearest(position: Vector3, maxDistance: number): Rock?
	local best, bestDistance = nil, maxDistance
	for _, rock in RockController.rocks do
		local distance = (rock.position - position).Magnitude
		if distance < bestDistance then
			best, bestDistance = rock, distance
		end
	end
	return best
end

function RockController.folder(): Folder
	return folder
end

function RockController.start()
	folder = Instance.new("Folder")
	folder.Name = "MyRocks"
	folder.Parent = workspace

	Net.listen("NodesSpawned", function(list)
		-- Rocks sent at join appear in place; respawns rise out of the floor.
		local animate = next(RockController.rocks) ~= nil
		for _, data in list do
			spawnRock(data, animate)
		end
	end)
	Net.listen("NodeDamaged", onDamaged)
	Net.listen("NodeBroken", onBroken)

	-- In case the first NodesSpawned went out before we were listening.
	task.spawn(function()
		for _ = 1, 30 do
			local list = Net.invoke("GetNodes")
			if list and #list > 0 then
				for _, data in list do
					spawnRock(data, false)
				end
				return
			end
			task.wait(1)
		end
	end)
end

return RockController
