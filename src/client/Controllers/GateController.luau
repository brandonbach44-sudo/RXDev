--!strict
-- Cave and layer gates, drawn per player. The server keeps every gate solid; this device makes
-- its own copy of a gate passable and see-through once you own what is behind it, and shows
-- a sealed gate's name and price with a prompt to buy it (BUY_CAVE / BUY_LAYER: the door
-- rumbles open). The server still checks positions, so walking through a sealed gate some
-- other way only sends you back to the camp.
--
-- Gates: workspace.World.Caves.Cave<N>.Gate (into Cave N) and Cave<N>.Layer<L>.Gate (down
-- into layer L). With streaming on, gates come and go as you move, so each is set up as it
-- streams in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.State)
local SoundController = require(script.Parent.SoundController)

local GateController = {}

local OPEN_TRANSPARENCY = 0.9
local LABEL = "GateLabel"
local PROMPT = "GatePrompt"

type Gate = { part: BasePart, cave: number, layer: number, closedTransparency: number, opened: boolean? }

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
	return Config.Caves.layerPrice(gate.cave, gate.layer)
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
	made.StudsOffsetWorldSpace = Vector3.new(0, gate.part.Size.Y / 2 + 2.5, 0)
	made.AlwaysOnTop = false
	made.MaxDistance = 70
	made.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextSize = 22
	text.TextColor3 = Color3.fromRGB(255, 230, 150)
	text.TextStrokeTransparency = 0.2
	text.RichText = true
	text.Parent = made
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
	if animate then
		-- BUY_CAVE / BUY_LAYER: the door shudders, then fades as it rumbles open.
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
	local gate: Gate = { part = part, cave = cave, layer = layer, closedTransparency = part.Transparency }
	gates[part] = gate
	apply(gate, false)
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
