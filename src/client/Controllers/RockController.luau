--!strict
-- Draws this player's personal nodes: rock bases studded with crystals, set into the cave's
-- walls and floor. They live only on this device, in workspace.MyRocks; the server holds the
-- real state and tells us when nodes spawn, take damage and break. Models per cave come from
-- Config.Looks through NodeModels, so every cave uses this code unchanged.
--
-- Effects (docs/gdd/03-game-feel.md): HIT_ROCK (chips, sparks, shake, pitch-varied crack),
-- ROCK_HEALTH (bar), ROCK_CRACK (crack lines at 75/50/25%), ROCK_BREAK (the node crumbles
-- out with dust and leaves a dark hollow), ROCK_RESPAWN (a node regrows out of a hollow),
-- SPARKLE_ROCK (twinkles), geode nodes (round and lumpy).
-- Milestone 8: each cave's special node (a glow in its colour; frozen nodes in an ice shell
-- that thaws hit by hit), GLIMMER (gold flash with a draining ring), MIMIC (legs pop out, it
-- hops, a timer runs; it dives into the wall when it escapes), spore-burst rocks (small),
-- falling meteors, and rocks that vanish without breaking.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local NodeModels = require(script.Parent.NodeModels)
local SoundController = require(script.Parent.SoundController)
local State = require(script.Parent.State)

type Look = typeof(Config.Looks.node(1))

export type Rock = {
	id: number,
	model: Model,
	body: BasePart,
	look: Look,
	position: Vector3, -- surface point the server uses for range checks
	normal: Vector3, -- out of the wall or floor
	frame: CFrame, -- the surface frame (the hollow goes here)
	pivot: CFrame, -- where the model sits, sunk into the surface
	scale: number,
	color: Color3, -- the body's own colour, before cracks darken it
	hp: number,
	maxHp: number,
	sparkle: boolean,
	geode: boolean, -- a geode node: round and lumpy, drops a closed geode
	crackStage: number,
	lastHit: number,
	special: string?, -- the cave's special node id
	thaw: number?, -- frozen node: hits left that only thaw it
	mimic: boolean?, -- a Mimic that woke up and runs
	golden: boolean?,
	glimmerUntil: number?, -- os.clock a glimmer fades
	cave: number,
}

local RockController = {
	rocks = {} :: { [number]: Rock },
	broken = Signal.new() :: Signal.Signal<number, Vector3>,
}

local BAR_HIDE_SECONDS = 2
local HOLLOW_MAX_SECONDS = 15 -- a hollow fades by then even if its regrow message is lost
local CRACK_COLOR = Color3.fromRGB(28, 22, 18)

local folder: Folder
local hollows: { [number]: Model } = {}
local onThawed, removeQuietly, onMoved, onMimicAwake, onMimicEscaped, onGlimmer
local rng = Random.new()

local function healthBar(rock: Rock)
	local size = rock.body.Size
	local radius = math.max(size.X, size.Y, size.Z) / 2
	local gui = Instance.new("BillboardGui")
	gui.Name = "Health"
	gui.Adornee = rock.body
	gui.Size = UDim2.fromOffset(78, 12)
	gui.StudsOffsetWorldSpace = Vector3.new(0, radius + 1.4, 0) + rock.normal * 0.6
	gui.AlwaysOnTop = true
	gui.MaxDistance = 60
	gui.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(20, 18, 24)
	back.BorderSizePixel = 0
	back.Parent = gui
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.6
	stroke.Thickness = 1.5
	stroke.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	fill.BorderSizePixel = 0
	fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(120, 235, 120), Color3.fromRGB(60, 190, 90))
	gradient.Rotation = 90
	gradient.Parent = fill
	gui.Parent = rock.body
end

local function sparkles(body: BasePart)
	local attachment = Instance.new("Attachment")
	attachment.Parent = body
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(210, 235, 255))
	emitter.Size = NumberSequence.new(0.45, 0)
	emitter.Rate = 7
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Speed = NumberRange.new(1, 2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 1
	emitter.Parent = attachment
end

-- Event nodes (docs/gdd/03-game-feel.md, METEOR_NODE / BLOOM_NODE / BLOOD_NODE), placeholder
-- looks: a glow and particles in the event's colour; blood nodes pulse like a heartbeat.
local KIND_LOOKS = {
	meteor = { color = Color3.fromRGB(255, 150, 60), sound = "METEOR_NODE" },
	bloom = { color = Color3.fromRGB(255, 160, 225), sound = "BLOOM_NODE" },
	blood = { color = Color3.fromRGB(220, 30, 45), sound = "BLOOD_NODE" },
}
local KIND_MARK = "EventMark"

local function setKind(rock: Rock, kind: string?, announce: boolean)
	local old = rock.body:FindFirstChild(KIND_MARK)
	if old then
		old:Destroy()
	end
	local looks = kind and (KIND_LOOKS :: any)[kind]
	if not looks then
		return
	end
	local mark = Instance.new("Attachment")
	mark.Name = KIND_MARK
	mark.Parent = rock.body
	local light = Instance.new("PointLight")
	light.Color = looks.color
	light.Range = 14
	light.Brightness = 2.5
	light.Parent = mark
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(looks.color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Rate = 14
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = NumberRange.new(if kind == "meteor" then 6 else 1.5, if kind == "meteor" then 10 else 3)
	emitter.SpreadAngle = Vector2.new(if kind == "meteor" then 15 else 180, if kind == "meteor" then 15 else 180)
	emitter.Parent = mark
	if kind == "blood" then
		task.spawn(function()
			while mark.Parent do
				TweenService:Create(light, TweenInfo.new(0.25), { Brightness = 5 }):Play()
				task.wait(0.3)
				TweenService:Create(light, TweenInfo.new(0.5), { Brightness = 1.5 }):Play()
				task.wait(0.9)
			end
		end)
	end
	if announce then
		SoundController.play(looks.sound, { at = rock.body })
	end
end

-- A burst of small particles at a point (sparks, dust).
local function emitAt(position: Vector3, props: { [string]: any }, amount: number, lifetime: number)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = position
	spot.Parent = workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	local target = emitter :: any
	for key, value in props do
		target[key] = value
	end
	emitter.Parent = spot
	emitter:Emit(amount)
	Debris:AddItem(spot, lifetime)
	return spot
end

local function sparks(position: Vector3, color: Color3, out: Vector3)
	local spot = emitAt(position, {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = NumberSequence.new(0.35, 0),
		Lifetime = NumberRange.new(0.15, 0.3),
		Speed = NumberRange.new(10, 18),
		SpreadAngle = Vector2.new(60, 60),
	}, 9, 2)
	spot.WorldCFrame = CFrame.lookAt(position, position + out) * CFrame.Angles(-math.pi / 2, 0, 0)
	return spot
end

local function dust(position: Vector3, color: Color3, amount: number)
	emitAt(position, {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35)),
		Transparency = NumberSequence.new(0.35, 1),
		Size = NumberSequence.new(1.5, 4.5),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(4, 9),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
	}, amount, 1.5)
end

-- Rock chips thrown out along `out`, falling and fading.
local function chips(position: Vector3, color: Color3, out: Vector3, count: number, speed: number, size: number)
	for _ = 1, count do
		local chip = Instance.new("Part")
		chip.Size = Vector3.new(rng:NextNumber(0.6, 1), rng:NextNumber(0.5, 0.9), rng:NextNumber(0.6, 1)) * size
		chip.Color = color:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.2))
		chip.Material = Enum.Material.Rock
		chip.CanCollide = false
		chip.CanQuery = false
		chip.CanTouch = false
		chip.CFrame = CFrame.new(position) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		local scatter = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.2, 1), rng:NextNumber(-1, 1))
		chip.AssemblyLinearVelocity = (out * 1.2 + scatter).Unit * speed * rng:NextNumber(0.7, 1.1)
		chip.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), 0)
		chip.Parent = workspace
		TweenService:Create(chip, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1,
		}):Play()
		Debris:AddItem(chip, 0.7)
	end
end

-- A geode node is round and lumpy: three stone balls over the rock base, with a faint purple
-- glint, so it reads as different without saying what is inside (docs/gdd/04, Geode node).
local function geodeLook(rock: Rock, seeded: Random)
	local size = rock.body.Size.Magnitude * 0.45
	local up = rock.normal
	for i = 1, 3 do
		local offset =
			Vector3.new(seeded:NextNumber(-0.3, 0.3), seeded:NextNumber(-0.3, 0.3), seeded:NextNumber(-0.3, 0.3))
		local ball = Instance.new("Part")
		ball.Name = `Geode{i}`
		ball.Shape = Enum.PartType.Ball
		ball.Size = Vector3.one * size * (if i == 1 then 1 else 0.7)
		ball.Color = Color3.fromRGB(120, 112, 128)
		ball.Material = Enum.Material.Slate
		ball.Anchored = true
		ball.CanCollide = false
		ball.CFrame = CFrame.new(rock.position + up * size * 0.35 + offset * size)
		ball.Parent = rock.model
	end
	local glint = Instance.new("PointLight")
	glint.Color = Color3.fromRGB(190, 140, 255)
	glint.Brightness = 0.6
	glint.Range = 6
	glint.Parent = rock.body
end

-- A special node's placeholder look: a glow and drifting motes in its colour; a frozen node
-- also sits in an ice shell until it thaws.
local SPECIAL_MARK = "SpecialMark"
local ICE_SHELL = "IceShell"
local function specialLook(rock: Rock)
	local special = rock.special and Config.Exploration.specialById[rock.special]
	if not special then
		return
	end
	local mark = Instance.new("Attachment")
	mark.Name = SPECIAL_MARK
	mark.Parent = rock.body
	local light = Instance.new("PointLight")
	light.Color = special.color
	light.Range = 10
	light.Brightness = 1.6
	light.Parent = mark
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(special.color)
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new(0.35, 0)
	emitter.Rate = 6
	emitter.Lifetime = NumberRange.new(0.8, 1.5)
	emitter.Speed = NumberRange.new(0.5, 1.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = mark
	rock.body.Color = rock.body.Color:Lerp(special.color, 0.45)
	rock.color = rock.body.Color
	if rock.thaw and rock.thaw > 0 then
		local shell = Instance.new("Part")
		shell.Name = ICE_SHELL
		shell.Shape = Enum.PartType.Ball
		shell.Size = Vector3.one * rock.body.Size.Magnitude * 0.9
		shell.CFrame = CFrame.new(rock.position + rock.normal * shell.Size.X * 0.2)
		shell.Material = Enum.Material.Ice
		shell.Color = Color3.fromRGB(190, 230, 255)
		shell.Transparency = 0.35
		shell.Anchored = true
		shell.CanCollide = false
		shell.CanQuery = true
		shell.Parent = rock.model
	end
end

local function spawnRock(data: any, animate: boolean)
	if RockController.rocks[data.id] then
		return
	end
	local look = Config.Looks.node(data.cave)
	local seeded = Random.new(data.id * 7919 + data.cave)
	local normal: Vector3 = if typeof(data.normal) == "Vector3" then data.normal else Vector3.yAxis
	local frame = NodeModels.surfaceFrame(data.position, normal, seeded:NextNumber(0, math.pi * 2))
	local built = NodeModels.build(look, seeded, frame)
	local model, body = built.model, built.body
	model.Name = `Node{data.id}`
	model:SetAttribute("NodeId", data.id)
	local rock: Rock = {
		id = data.id,
		model = model,
		body = body,
		look = look,
		position = data.position,
		normal = normal,
		frame = frame,
		pivot = built.pivot,
		scale = built.scale,
		color = body.Color,
		hp = data.hp,
		maxHp = data.maxHp,
		sparkle = data.sparkle,
		geode = data.geode == true,
		crackStage = 0,
		lastHit = 0,
		special = data.special,
		thaw = data.thaw,
		cave = data.cave,
	}
	-- Small spore rocks; Heartstone nodes are drawn bigger.
	local drawScale = (if data.small then 0.5 else 1) * (Config.Exploration.nodeScale[data.cave] or 1)
	if drawScale ~= 1 then
		model:ScaleTo(built.scale * drawScale)
		rock.scale = built.scale * drawScale
		rock.pivot = model:GetPivot()
	end
	healthBar(rock)
	specialLook(rock)
	if rock.geode then
		geodeLook(rock, seeded)
	end
	if data.sparkle then
		sparkles(body)
	end
	setKind(rock, data.kind, false)
	RockController.rocks[data.id] = rock

	-- The hollow this node regrows for fades away.
	local old = data.replaces and hollows[data.replaces]
	if old then
		hollows[data.replaces] = nil
		for _, p in old:GetChildren() do
			TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		end
		Debris:AddItem(old, 0.7)
	end

	if data.dropped then
		-- METEOR_DROP: it streaks down from above and lands with an impact ring.
		local target = rock.pivot
		model:PivotTo(target + Vector3.new(0, 40, 0))
		model.Parent = folder
		local value = Instance.new("CFrameValue")
		value.Value = target + Vector3.new(0, 40, 0)
		value.Changed:Connect(function(cf)
			if model.Parent then
				model:PivotTo(cf)
			end
		end)
		local fall = TweenService:Create(
			value,
			TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Value = target }
		)
		fall:Play()
		fall.Completed:Once(function()
			value:Destroy()
			dust(data.position + normal * 0.5, Color3.fromRGB(255, 170, 90), 14)
			SoundController.play("METEOR_DROP", { at = body })
		end)
	elseif animate then
		-- ROCK_RESPAWN: the node regrows out of the surface with a puff of dust.
		local small = rock.scale * 0.05
		model:ScaleTo(small)
		model.Parent = folder
		local scale = Instance.new("NumberValue")
		scale.Value = small
		scale.Changed:Connect(function(value)
			if model.Parent then
				model:ScaleTo(math.max(value, small))
			end
		end)
		local grow = TweenService:Create(
			scale,
			TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Value = rock.scale }
		)
		grow:Play()
		grow.Completed:Once(function()
			scale:Destroy()
		end)
		dust(data.position + normal * 0.5, look.rock, 6)
		SoundController.play("ROCK_RESPAWN", { at = body })
	else
		model.Parent = folder
	end
end

local function setBar(rock: Rock)
	local gui = rock.body:FindFirstChild("Health") :: BillboardGui?
	if not gui then
		return
	end
	gui.Enabled = true
	local fill = gui:FindFirstChild("Fill", true) :: Frame
	TweenService:Create(fill, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
		Size = UDim2.fromScale(math.max(rock.hp / rock.maxHp, 0), 1),
	}):Play()
	local stamp = os.clock()
	rock.lastHit = stamp
	task.delay(BAR_HIDE_SECONDS, function()
		if rock.lastHit == stamp and gui.Parent then
			gui.Enabled = false
		end
	end)
end

-- ROCK_CRACK: dark crack lines across the node's face; each stage adds more and longer ones.
local function addCracks(rock: Rock, stage: number)
	local body = rock.body
	local radius = body.Size.X / 2
	for _ = 1, stage do
		local dir = (rock.normal * 1.2 + Vector3.new(
			rng:NextNumber(-1, 1),
			rng:NextNumber(-1, 1),
			rng:NextNumber(-1, 1)
		)).Unit
		local at = body.Position + dir * radius * 0.97
		local length = radius * (0.45 + stage * 0.15)
		local angle = rng:NextNumber(0, math.pi)
		-- Two segments with a kink read as a crack rather than a stick.
		for segment = 0, 1 do
			local crack = Instance.new("Part")
			crack.Name = "Crack"
			crack.Anchored = true
			crack.CanCollide = false
			crack.CanQuery = false
			crack.CanTouch = false
			crack.CastShadow = false
			crack.Material = Enum.Material.SmoothPlastic
			crack.Color = CRACK_COLOR
			crack.Size = Vector3.new(length / 2, 0.13, 0.3)
			local kink = if segment == 0
				then 0
				else rng:NextNumber(0.4, 0.8) * (if rng:NextNumber() < 0.5 then -1 else 1)
			crack.CFrame = CFrame.lookAt(at, at + dir)
				* CFrame.Angles(0, 0, angle + kink)
				* CFrame.new((segment - 0.5) * length / 2, 0, 0)
			crack.Parent = rock.model
		end
	end
	body.Color = rock.color:Lerp(Color3.new(0, 0, 0), stage * 0.1)
end

-- Throws chips and sparks off a node's face toward `from`; `sparkColor` from the pickaxe.
local function strike(
	center: Vector3,
	radius: number,
	normal: Vector3,
	from: Vector3,
	rockColor: Color3,
	sparkColor: Color3
)
	local toward = from - center
	local out = (normal + (if toward.Magnitude > 0 then toward.Unit else normal)).Unit
	local face = center + out * radius * 0.9
	chips(face, rockColor, out, 4, 14, 0.45)
	sparks(face, sparkColor, out)
	return face
end

local function mySparkColor(): Color3
	return Config.Looks.pickaxe(State.pickaxe or Config.Pickaxes.starting).hitSparks
end

-- HIT_ROCK: played the moment the pickaxe lands, before the server answers.
function RockController.hitEffect(id: number, from: Vector3)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	local body = rock.body
	strike(body.Position, body.Size.X / 2, rock.normal, from, body.Color, mySparkColor())
	SoundController.play("HIT_ROCK", { at = body, pitch = rng:NextNumber(0.9, 1.1) + rock.crackStage * 0.05 })
	-- A short shake.
	local model = rock.model
	local offset = (Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * 0.2)
	model:PivotTo(rock.pivot + offset)
	task.delay(0.05, function()
		if model.Parent then
			model:PivotTo(rock.pivot - offset * 0.5)
			task.delay(0.04, function()
				if model.Parent then
					model:PivotTo(rock.pivot)
				end
			end)
		end
	end)
end

-- HIT_ROCK seen on someone else's node: it is not drawn here, so the chips, sparks and crack
-- sound play in the air where it sits.
function RockController.otherHitEffect(position: Vector3, sparkle: boolean, from: Vector3, normal: Vector3?)
	local n = normal or Vector3.yAxis
	local look = Config.Looks.node(1)
	local color = if sparkle then look.sparkle else look.rock
	local face = strike(position + n * 1.2, 1.4, n, from, color, Config.Looks.pickaxe("").hitSparks)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = face
	spot.Parent = workspace.Terrain
	Debris:AddItem(spot, 2)
	SoundController.play("HIT_ROCK", { at = spot, volume = 0.7, pitch = rng:NextNumber(0.9, 1.1) })
end

-- Crit Strike: a "CRIT!" pops off the rock and rises.
local function critPop(rock: any)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(90, 30)
	gui.StudsOffsetWorldSpace = rock.normal * 2 + Vector3.new(0, 1, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = rock.body
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.Text = "CRIT!"
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 120, 60)
	text.TextStrokeTransparency = 0.2
	text.Parent = gui
	gui.Parent = rock.body
	TweenService
		:Create(gui, TweenInfo.new(0.6), { StudsOffsetWorldSpace = gui.StudsOffsetWorldSpace + Vector3.new(0, 2, 0) })
		:Play()
	TweenService:Create(text, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(0.65, function()
		gui:Destroy()
	end)
end

local function onDamaged(id: number, hp: number, maxHp: number, crit: boolean?)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	rock.hp, rock.maxHp = hp, maxHp
	setBar(rock)
	if crit then
		critPop(rock)
		SoundController.play("HIT_ROCK", { at = rock.body, pitch = 0.75, volume = 1.3 })
	end
	local stage = if hp <= maxHp * 0.25 then 3 elseif hp <= maxHp * 0.5 then 2 elseif hp <= maxHp * 0.75 then 1 else 0
	if stage > rock.crackStage then
		addCracks(rock, stage - rock.crackStage)
		rock.crackStage = stage
		SoundController.play("ROCK_CRACK", { at = rock.body, pitch = 1 + stage * 0.08 })
	end
end

local function onBroken(id: number)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	RockController.rocks[id] = nil
	local body = rock.body
	local center = body.Position
	local size = body.Size.X
	-- ROCK_BREAK: the node crumbles out of the surface in chunks, with a dust puff.
	chips(center, rock.color, rock.normal, 9, 20, 1.1)
	dust(center, rock.color, 16)
	local sound = Instance.new("Attachment")
	sound.WorldPosition = center
	sound.Parent = workspace.Terrain
	Debris:AddItem(sound, 3)
	SoundController.play("ROCK_BREAK", { at = sound, pitch = rng:NextNumber(0.92, 1.08) })
	rock.model:Destroy()

	-- The dark hollow stays until this node's replacement regrows (somewhere in the layer).
	local hollow = NodeModels.hollow(rock.look, rock.frame, size)
	hollow.Parent = folder
	hollows[id] = hollow
	task.delay(HOLLOW_MAX_SECONDS, function()
		if hollows[id] == hollow then
			hollows[id] = nil
			hollow:Destroy()
		end
	end)
	RockController.broken:Fire(id, center)
end

-- Frozen node: each hit melts the shell a little; at 0 it is gone.
function onThawed(id: number, left: number)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	rock.thaw = left
	local shell = rock.model:FindFirstChild(ICE_SHELL) :: BasePart?
	SoundController.play("THAW", { at = rock.body, pitch = 1 + (3 - left) * 0.08 })
	dust(rock.position + rock.normal, Color3.fromRGB(200, 235, 255), 6)
	if shell then
		if left <= 0 then
			TweenService:Create(shell, TweenInfo.new(0.4), { Transparency = 1, Size = shell.Size * 1.2 }):Play()
			Debris:AddItem(shell, 0.45)
		else
			shell.Transparency = 0.35 + (1 - left / 3) * 0.4
		end
	end
end

-- A rock that goes without breaking (a fallen meteor fading, a pocket closing).
function removeQuietly(id: number)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	RockController.rocks[id] = nil
	local model = rock.model
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			TweenService:Create(p, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		end
	end
	Debris:AddItem(model, 0.55)
	RockController.broken:Fire(id, rock.position)
end

-- A Mimic hops to a new spot.
function onMoved(id: number, position: Vector3, normal: Vector3)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	local offset = rock.frame:ToObjectSpace(rock.pivot)
	local frame = NodeModels.surfaceFrame(position, normal, rng:NextNumber(0, math.pi * 2))
	local from = rock.pivot
	rock.position, rock.normal, rock.frame = position, normal, frame
	rock.pivot = frame * offset
	local model = rock.model
	local value = Instance.new("CFrameValue")
	value.Value = from
	value.Changed:Connect(function(cf)
		if model.Parent then
			model:PivotTo(cf)
		end
	end)
	local hop = TweenService:Create(value, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Value = rock.pivot })
	hop:Play()
	hop.Completed:Once(function()
		value:Destroy()
	end)
	SoundController.play("MIMIC_SQUEAK", { at = rock.body, pitch = rng:NextNumber(1.1, 1.4) })
	dust(position + normal * 0.5, rock.look.rock, 5)
end

-- A floating countdown over a rock (Mimics and glimmers).
local function timerTag(rock: Rock, name: string, seconds: number, color: Color3, label: string)
	local old = rock.body:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = UDim2.fromOffset(110, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 80
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.fromScale(0, 1)
	bar.Size = UDim2.new(1, 0, 0, 6)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Parent = gui
	local text = Instance.new("TextLabel")
	text.Size = UDim2.new(1, 0, 1, -8)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = color
	text.TextStrokeTransparency = 0.2
	text.Text = label
	text.Parent = gui
	gui.Parent = rock.body
	TweenService:Create(bar, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(0, 6) }):Play()
	Debris:AddItem(gui, seconds + 0.1)
	return gui
end

-- MIMIC: legs pop out, it squeaks, and a 15-second timer runs.
function onMimicAwake(id: number, seconds: number, golden: boolean)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	rock.mimic, rock.golden = true, golden
	local color = if golden then Color3.fromRGB(255, 210, 60) else Color3.fromRGB(255, 120, 200)
	for i = 1, 4 do
		local angle = (i / 4) * math.pi * 2
		local side = rock.normal:Cross(Vector3.yAxis)
		side = if side.Magnitude < 0.1 then Vector3.xAxis else side.Unit
		local up = side:Cross(rock.normal).Unit
		local leg = Instance.new("Part")
		leg.Name = "MimicLeg"
		leg.Size = Vector3.new(0.3, 1.2, 0.3)
		leg.Color = color
		leg.Material = Enum.Material.SmoothPlastic
		leg.Anchored = true
		leg.CanCollide = false
		leg.CanQuery = false
		leg.CFrame =
			CFrame.new(rock.body.Position + (side * math.cos(angle) + up * math.sin(angle)) * rock.body.Size.X * 0.45)
		leg.Parent = rock.model
	end
	if golden then
		rock.body.Color = Color3.fromRGB(255, 205, 70)
		rock.body.Material = Enum.Material.Neon
	end
	timerTag(rock, "MimicTimer", seconds, color, if golden then "GOLDEN MIMIC!" else "MIMIC!")
	SoundController.play("MIMIC_SQUEAK", { at = rock.body })
end

function onMimicEscaped(id: number)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	RockController.rocks[id] = nil
	local model = rock.model
	local scale = Instance.new("NumberValue")
	scale.Value = rock.scale
	scale.Changed:Connect(function(v)
		if model.Parent then
			model:ScaleTo(math.max(v, 0.01))
		end
	end)
	TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Value = 0.01 })
		:Play()
	dust(rock.position + rock.normal * 0.5, rock.look.rock, 10)
	SoundController.play("MIMIC_ESCAPE", { at = rock.body })
	Debris:AddItem(model, 0.45)
	Debris:AddItem(scale, 0.45)
	RockController.broken:Fire(id, rock.position)
end

-- GLIMMER: the rock flashes gold with a ring timer; seconds = 0 means it faded.
function onGlimmer(id: number, seconds: number)
	local rock = RockController.rocks[id]
	if not rock then
		return
	end
	local old = rock.body:FindFirstChild("GlimmerLight")
	if old then
		old:Destroy()
	end
	if seconds <= 0 then
		rock.glimmerUntil = nil
		local tag = rock.body:FindFirstChild("GlimmerTimer")
		if tag then
			tag:Destroy()
		end
		return
	end
	rock.glimmerUntil = os.clock() + seconds
	local light = Instance.new("PointLight")
	light.Name = "GlimmerLight"
	light.Color = Color3.fromRGB(255, 215, 90)
	light.Range = 16
	light.Brightness = 4
	light.Parent = rock.body
	timerTag(rock, "GlimmerTimer", seconds, Color3.fromRGB(255, 215, 90), "GLIMMER x3")
	SoundController.play("GLIMMER", { at = rock.body })
	task.spawn(function()
		while light.Parent and rock.glimmerUntil and os.clock() < rock.glimmerUntil do
			TweenService:Create(light, TweenInfo.new(0.25), { Brightness = 6 }):Play()
			task.wait(0.3)
			TweenService:Create(light, TweenInfo.new(0.25), { Brightness = 2 }):Play()
			task.wait(0.3)
		end
	end)
end

-- The node under a raycast hit, if it is one of ours.
function RockController.fromPart(part: Instance?): Rock?
	local current = part
	while current and current.Parent ~= folder do
		current = current.Parent
	end
	if current then
		local id = current:GetAttribute("NodeId")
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

-- Where to stand to mine a node: in front of a wall node, or beside a floor node on the
-- side you are coming from.
function RockController.standPoint(rock: Rock, from: Vector3): Vector3
	local flat = rock.normal * Vector3.new(1, 0, 1)
	if flat.Magnitude > 0.5 then
		return rock.position + flat.Unit * 3.5
	end
	local away = (from - rock.position) * Vector3.new(1, 0, 1)
	return rock.position + (if away.Magnitude > 0 then away.Unit * 4.5 else Vector3.zero)
end

function RockController.folder(): Folder
	return folder
end

function RockController.start()
	folder = Instance.new("Folder")
	folder.Name = "MyRocks"
	folder.Parent = workspace

	Net.listen("NodesSpawned", function(list)
		-- Nodes sent at join appear in place; respawns regrow out of the surface.
		local animate = next(RockController.rocks) ~= nil
		for _, data in list do
			spawnRock(data, animate)
		end
	end)
	Net.listen("NodeDamaged", onDamaged)
	Net.listen("NodeKinds", function(changes: { [number]: any })
		for id, kind in changes do
			local rock = RockController.rocks[id]
			if rock then
				setKind(rock, if kind then kind else nil, kind ~= false)
			end
		end
	end)
	Net.listen("NodeBroken", onBroken)
	Net.listen("NodeThawed", onThawed)
	Net.listen("NodeMoved", onMoved)
	Net.listen("MimicAwake", onMimicAwake)
	Net.listen("MimicEscaped", onMimicEscaped)
	Net.listen("Glimmer", onGlimmer)
	Net.listen("NodesRemoved", function(ids: { number })
		for _, id in ids do
			removeQuietly(id)
		end
	end)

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
