--!strict
-- Cave and layer gates, drawn per player. The server keeps every gate solid; this device makes
-- its own copy of a gate passable and see-through once you own what is behind it, and shows
-- a sealed gate's name and price with a prompt to buy it (BUY_CAVE / BUY_LAYER: the door
-- rumbles open). The server still checks positions, so walking through a sealed gate some
-- other way only sends you back to the camp.
--
-- Gates: workspace.World.Caves.Cave<N>.Gate (into Cave N, halfway down the ramp from Cave N - 1)
-- and Cave<N>.Layer<L>.Gate (down into layer L). A gate is an invisible collider; the blocker
-- you see is its child parts named "Piece" (themed by Config.Caves gateTheme), low enough to
-- look over into the cave below. Buying it breaks the blocker apart: the pieces light up,
-- shudder and burst away in dust, and a cave gate's camera peeks down the ramp for 2 s
-- (BUY_CAVE; the name card and sound are in UnlockEffects). The gate's "LabelHeight" attribute
-- places the price above the blocker. With streaming on, gates come and go as you move, so
-- each is set up as it streams in.
--
-- A piece can instead have an open pose, so it moves aside and stays (Cave 2's Root Gate: the
-- roots pull back, the door swings). Attributes on the piece:
--   HingeAt (Vector3) + HingeTurn (degrees): swings about a vertical axis through HingeAt
--   OpenCFrame (CFrame): slides and turns to this
--   OpenDelay (seconds, default 0), OpenTransparency (default: unchanged)
--   Chime (a pitch): the piece rings a crystal note (CHIME) as it starts to move
-- Pieces that stream in after their gate are picked up and set to the gate's state.
-- A gate's "PeekSeconds" attribute makes its peek camera follow the way ahead for that long
-- instead of the 2 s look down the ramp (Cave 3's Chime Gate: the bridge grows).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Prices = require(ReplicatedStorage.Shared.Prices)
local State = require(script.Parent.State)
local SoundController = require(script.Parent.SoundController)
local Theme = require(script.Parent.Parent.UI.Theme)

local GateController = {}

local OPEN_TRANSPARENCY = 0.9
local PEEK_SECONDS = 2
local PEEK_RANGE = 90 -- studs: the camera peeks only when you are near the gate you bought
local LABEL = "GateLabel"
local PROMPT = "GatePrompt"

type Piece = {
	part: BasePart,
	cframe: CFrame,
	transparency: number,
	color: Color3,
	material: Enum.Material,
	pose: ((alpha: number) -> CFrame)?, -- where it stands when open, part way (alpha 0..1)
	openTransparency: number?,
	delay: number,
	chime: number?,
}
type Gate = {
	part: BasePart,
	cave: number,
	layer: number,
	closedTransparency: number,
	pieces: { Piece },
	opened: boolean?,
}

local gates: { [BasePart]: Gate } = {}

local function owned(gate: Gate): boolean
	if gate.layer == 1 then
		return State.ownsCave(gate.cave)
	end
	return State.layersOpen(gate.cave) >= gate.layer
end

local function price(gate: Gate): number
	if gate.layer == 1 then
		return Config.Caves.list[gate.cave].price
	end
	return Prices.layer(gate.cave, gate.layer, State.stats.layerDiscount)
end

local function title(gate: Gate): string
	local cave = Config.Caves.list[gate.cave]
	if gate.layer == 1 then
		return `Cave {gate.cave} · {cave.name}`
	end
	return `{cave.name} · Layer {gate.layer} {Config.Caves.layers[gate.layer].name}`
end

-- Why the gate cannot be bought yet, or nil.
local function blocker(gate: Gate): string?
	if gate.layer == 1 then
		if not State.ownsCave(gate.cave - 1) then
			return `Open Cave {gate.cave - 1} first`
		end
		local rebirths = Config.Caves.list[gate.cave].requiresRebirths
		if rebirths > 0 and ((State.progress and State.progress.rebirths) or 0) < rebirths then
			return `Needs Rebirth {rebirths}`
		end
	elseif State.layersOpen(gate.cave) < gate.layer - 1 then
		return `Open layer {gate.layer - 1} first`
	end
	return nil
end

local function label(gate: Gate): BillboardGui
	local gui = gate.part:FindFirstChild(LABEL) :: BillboardGui?
	if gui then
		return gui
	end
	local made = Instance.new("BillboardGui")
	made.Name = LABEL
	made.Size = UDim2.fromOffset(260, 70)
	local height = gate.part:GetAttribute("LabelHeight")
	made.StudsOffsetWorldSpace =
		Vector3.new(0, if type(height) == "number" then height else gate.part.Size.Y / 2 + 2.5, 0)
	made.AlwaysOnTop = false
	made.MaxDistance = 70
	made.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.RichText = true
	text.Parent = made
	Theme.text(text, 24, "display", Theme.lightText(Theme.tints.gold))
	made.Parent = gate.part
	return made
end

local function prompt(gate: Gate): ProximityPrompt
	local found = gate.part:FindFirstChild(PROMPT) :: ProximityPrompt?
	if found then
		return found
	end
	local made = Instance.new("ProximityPrompt")
	made.Name = PROMPT
	made.HoldDuration = 0.4
	made.MaxActivationDistance = Config.Economy.standRangeStuds - 2
	made.RequiresLineOfSight = false
	made.Parent = gate.part
	made.Triggered:Connect(function()
		local ok, reason
		if gate.layer == 1 then
			ok, reason = Net.invoke("BuyCave", gate.cave)
		else
			ok, reason = Net.invoke("BuyLayer", gate.cave, gate.layer)
		end
		if not ok then
			SoundController.play("CANT_AFFORD")
			local text = (label(gate) :: any).Text :: TextLabel
			local message = if reason == "cash" then "Not enough cash" else blocker(gate) or "Can't open yet"
			text.Text = `<font color="#ff6a5a">{message}</font>`
			task.delay(1.5, function()
				GateController.refresh()
			end)
		end
	end)
	return made
end

local function dust(at: CFrame, size: Vector3, color: Color3)
	local cloud = Instance.new("Part")
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.CanTouch = false
	cloud.Transparency = 1
	cloud.Size = size
	cloud.CFrame = at
	cloud.Parent = workspace
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(color)
	smoke.Size = NumberSequence.new(3, 7)
	smoke.Transparency = NumberSequence.new(0.4, 1)
	smoke.Lifetime = NumberRange.new(1, 1.8)
	smoke.Speed = NumberRange.new(3, 8)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Enabled = false
	smoke.Parent = cloud
	smoke:Emit(40)
	local glitter = Instance.new("ParticleEmitter")
	glitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	glitter.Color = ColorSequence.new(Color3.fromRGB(255, 215, 110))
	glitter.LightEmission = 1
	glitter.Size = NumberSequence.new(0.8, 0)
	glitter.Lifetime = NumberRange.new(0.6, 1.2)
	glitter.Speed = NumberRange.new(12, 24)
	glitter.SpreadAngle = Vector2.new(180, 180)
	glitter.Enabled = false
	glitter.Parent = cloud
	glitter:Emit(50)
	Debris:AddItem(cloud, 2.5)
end

-- BUY_CAVE: the camera looks down the ramp past the broken blocker, then hands back.
local function peek(gate: Gate)
	local camera = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (camera and root) or (root.Position - gate.part.Position).Magnitude > PEEK_RANGE then
		return
	end
	local look = gate.part.CFrame.LookVector
	local base = gate.part.Position - Vector3.new(0, gate.part.Size.Y / 2, 0)
	local from = base - look * 5 + Vector3.new(0, gate.part.Size.Y * 0.75, 0)
	local follow = gate.part:GetAttribute("PeekSeconds")
	local seconds = if type(follow) == "number" then follow else PEEK_SECONDS
	local target = if type(follow) == "number"
		then CFrame.lookAt(from, base + look * 6 - Vector3.new(0, 4, 0))
		else CFrame.lookAt(from, base + look * 40 - Vector3.new(0, 12, 0))
	local before = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(camera, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { CFrame = target }):Play()
	if type(follow) == "number" then
		-- Follow the way ahead as it opens (the growing bridge), then hand back.
		task.delay(0.6, function()
			local ahead = CFrame.lookAt(from + look * 8, base + look * 40 - Vector3.new(0, 3, 0))
			TweenService:Create(camera, TweenInfo.new(follow, Enum.EasingStyle.Sine), { CFrame = ahead }):Play()
		end)
	end
	task.delay(seconds + 0.6, function()
		camera.CameraType = if before == Enum.CameraType.Scriptable then Enum.CameraType.Custom else before
	end)
end

-- A posed piece moves to its open pose over `seconds` (eased), and fades if it has to.
local function moveToPose(piece: Piece, seconds: number)
	local pose = piece.pose :: (number) -> CFrame
	local alpha = Instance.new("NumberValue")
	alpha.Changed:Connect(function(a)
		piece.part.CFrame = pose(a)
	end)
	local tween =
		TweenService:Create(alpha, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), {
			Value = 1,
		})
	tween.Completed:Connect(function()
		alpha:Destroy()
	end)
	tween:Play()
	if piece.openTransparency then
		TweenService:Create(piece.part, TweenInfo.new(seconds), { Transparency = piece.openTransparency }):Play()
	end
end

-- The blocker lights up, shudders, then bursts apart and fades; posed pieces (a door, roots)
-- shiver and then move aside to stay open.
local function breakOpen(gate: Gate)
	local centre = gate.part.Position
	local glow = Color3.fromRGB(255, 210, 90)
	for _, piece in gate.pieces do
		if not piece.pose then
			TweenService:Create(piece.part, TweenInfo.new(0.25), { Color = glow }):Play()
		end
	end
	for i, dx in { 0.35, -0.3, 0.25, -0.15, 0.1, 0 } do
		task.delay(0.25 + i * 0.05, function()
			for _, piece in gate.pieces do
				piece.part.CFrame = piece.cframe * CFrame.new(dx, 0, 0)
			end
		end)
	end
	task.delay(0.6, function()
		local rng = Random.new()
		local burst = false
		for _, piece in gate.pieces do
			if piece.pose then
				task.delay(piece.delay, function()
					moveToPose(piece, 1.1)
					if piece.chime then
						SoundController.play("CHIME", { at = piece.part, pitch = piece.chime })
					end
				end)
				continue
			end
			burst = true
			local out = piece.part.Position - centre
			out = Vector3.new(out.X, 0, out.Z)
			out = if out.Magnitude > 0.1 then out.Unit else gate.part.CFrame.LookVector
			local offset = out * rng:NextNumber(5, 11)
				+ gate.part.CFrame.LookVector * rng:NextNumber(2, 8)
				+ Vector3.new(0, rng:NextNumber(-4, 3), 0)
			local spin = CFrame.Angles(rng:NextNumber(-2, 2), rng:NextNumber(-2, 2), rng:NextNumber(-2, 2))
			TweenService:Create(piece.part, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = (piece.cframe + offset) * spin,
				Transparency = 1,
			}):Play()
		end
		dust(
			gate.part.CFrame,
			gate.part.Size,
			if burst and gate.pieces[1] then gate.pieces[1].color else Color3.fromRGB(150, 130, 100)
		)
		if gate.layer == 1 then
			peek(gate)
		end
	end)
end

local function setOpen(gate: Gate, animate: boolean)
	local part = gate.part
	part.CanCollide = false
	local labelGui = part:FindFirstChild(LABEL)
	if labelGui then
		labelGui:Destroy()
	end
	local promptObject = part:FindFirstChild(PROMPT)
	if promptObject then
		promptObject:Destroy()
	end
	if #gate.pieces > 0 then
		if animate then
			breakOpen(gate)
		else
			for _, piece in gate.pieces do
				if piece.pose then
					piece.part.CFrame = piece.pose(1)
					piece.part.Transparency = piece.openTransparency or piece.transparency
				else
					piece.part.Transparency = 1
				end
			end
		end
	elseif animate then
		-- A plain door (no blocker pieces): it shudders, then fades as it rumbles open.
		local start = part.CFrame
		for i, dx in { 0.3, -0.25, 0.2, -0.1, 0 } do
			task.delay(i * 0.06, function()
				part.CFrame = start * CFrame.new(dx, 0, 0)
			end)
		end
		TweenService:Create(part, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { Transparency = OPEN_TRANSPARENCY })
			:Play()
	else
		part.Transparency = OPEN_TRANSPARENCY
	end
	gate.opened = true
end

local function setSealed(gate: Gate)
	gate.part.CanCollide = true
	gate.part.Transparency = gate.closedTransparency
	gate.opened = false
	-- After a rebirth the blocker is whole again.
	for _, piece in gate.pieces do
		piece.part.CFrame = piece.cframe
		piece.part.Transparency = piece.transparency
		piece.part.Color = piece.color
		piece.part.Material = piece.material
	end
	local text = (label(gate) :: any).Text :: TextLabel
	local why = blocker(gate)
	local cost = `${Format.commas(price(gate))}`
	text.Text = if why then `{title(gate)}\n<font color="#b8b0d0">{why}</font>` else `{title(gate)}\n{cost}`
	local p = prompt(gate)
	p.ActionText = if why then "Locked" else `Open for {cost}`
	p.ObjectText = title(gate)
	p.Enabled = why == nil
end

local function apply(gate: Gate, animate: boolean)
	if not State.progress then
		return
	end
	if owned(gate) then
		if not gate.opened then
			setOpen(gate, animate)
		end
	else
		setSealed(gate)
	end
end

function GateController.refresh()
	for part, gate in gates do
		if part.Parent then
			apply(gate, false)
		else
			gates[part] = nil
		end
	end
end

-- One blocker piece, read from its part and attributes.
local function readPiece(child: BasePart): Piece
	local closed = child.CFrame
	local hinge, turn = child:GetAttribute("HingeAt"), child:GetAttribute("HingeTurn")
	local slide = child:GetAttribute("OpenCFrame")
	local pose: ((number) -> CFrame)? = nil
	if typeof(hinge) == "Vector3" and type(turn) == "number" then
		pose = function(a: number): CFrame
			return CFrame.new(hinge) * CFrame.Angles(0, math.rad(turn * a), 0) * CFrame.new(-hinge) * closed
		end
	elseif typeof(slide) == "CFrame" then
		pose = function(a: number): CFrame
			return closed:Lerp(slide, a)
		end
	end
	local fade = child:GetAttribute("OpenTransparency")
	local delay = child:GetAttribute("OpenDelay")
	local chime = child:GetAttribute("Chime")
	return {
		part = child,
		cframe = closed,
		transparency = child.Transparency,
		color = child.Color,
		material = child.Material,
		pose = pose,
		openTransparency = if type(fade) == "number" then fade else nil,
		delay = if type(delay) == "number" then delay else 0,
		chime = if type(chime) == "number" then chime else nil,
	}
end

local function track(part: Instance)
	if not (part:IsA("BasePart") and part.Name == "Gate") then
		return
	end
	local parent = part.Parent
	local caveFolder, layer = parent, 1
	local layerNumber = parent and tonumber(string.match(parent.Name, "^Layer(%d+)$"))
	if layerNumber then
		caveFolder, layer = parent and parent.Parent, layerNumber
	end
	local cave = caveFolder and tonumber(string.match(caveFolder.Name, "^Cave(%d+)$"))
	if not cave or not Config.Caves.list[cave] or (layer == 1 and cave < 2) then
		return
	end
	local pieces: { Piece } = {}
	for _, child in part:GetChildren() do
		if child:IsA("BasePart") and child.Name == "Piece" then
			table.insert(pieces, readPiece(child))
		end
	end
	local gate: Gate =
		{ part = part, cave = cave, layer = layer, closedTransparency = part.Transparency, pieces = pieces }
	gates[part] = gate
	apply(gate, false)
	-- With streaming on, pieces can arrive after their gate: add each and put it where the
	-- gate's state says (open: at its open pose, or gone).
	part.ChildAdded:Connect(function(child)
		if not (child:IsA("BasePart") and child.Name == "Piece") or gates[part] ~= gate then
			return
		end
		local piece = readPiece(child)
		table.insert(gate.pieces, piece)
		if gate.opened then
			if piece.pose then
				child.CFrame = piece.pose(1)
				child.Transparency = piece.openTransparency or piece.transparency
			else
				child.Transparency = 1
			end
		end
	end)
	part.ChildRemoved:Connect(function(child)
		for i = #gate.pieces, 1, -1 do
			if gate.pieces[i].part == child then
				table.remove(gate.pieces, i)
			end
		end
	end)
end

function GateController.start()
	task.spawn(function()
		local caves = workspace:WaitForChild("World"):WaitForChild("Caves")
		for _, descendant in caves:GetDescendants() do
			track(descendant)
		end
		caves.DescendantAdded:Connect(track)
		caves.DescendantRemoving:Connect(function(descendant)
			if descendant:IsA("BasePart") then
				gates[descendant] = nil
			end
		end)
	end)
	State.changed:Connect(function(what)
		if what == "progress" then
			GateController.refresh()
		end
	end)
	Net.listen("Purchased", function(kind: string, cave: number, layer: number?)
		if kind ~= "cave" and kind ~= "layer" then
			return
		end
		for _, gate in gates do
			if gate.cave == cave and gate.layer == (if kind == "cave" then 1 else layer) then
				setOpen(gate, true)
			end
		end
	end)
end

return GateController
