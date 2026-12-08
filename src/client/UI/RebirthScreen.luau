--!strict
-- The rebirth altar's screen (a part tagged "RebirthAltar" in Gem Plaza): the exact luck gain,
-- the cost, the tokens it pays, the Head Start pickaxe, what resets and what stays, and the
-- token shop (tokens show only here). The reset that completes an Ascension shows as the
-- Ascension. The button asks for a second tap before resetting.
-- Feel (docs/gdd/03-game-feel.md): REBIRTH (white fade, the player glows, a "Rebirth N" stamp,
-- the new luck multiplier counts up; embers every 5th) and ASCEND (the same, plus a halo).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

local RebirthScreen = {}

local ALTAR_TAG = "RebirthAltar"
local CLOSE_DISTANCE = Config.Economy.standRangeStuds + 8
local TIER_NAMES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Exotic", "Divine", "Celestial" }
local RESETS = "Cash, pickaxes (back to the Head Start pickaxe), pickaxe upgrades, gear, Auto-Swing and the "
	.. "Auto-Miner, unlocked backpack gems (keep-best gems go to your Vault first) and pity counters."
local KEEPS = "Caves and depth layers, drones, the collection book and Vault, the skill tree and level, "
	.. "companions, geodes, enchants, charms, Prisms, Gem Dust and Rebirth Tokens."
local REASONS = {
	far = "Walk back to the rebirth altar",
	cave = "Open Cave 5 first",
	cash = "Not enough cash yet",
	tokens = "Not enough Rebirth Tokens",
	max = "Already maxed",
	ascend = "Your next reset is an Ascension",
	rebirth = "Not ready to Ascend yet",
	unknown = "That didn't work",
}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local content: ScrollingFrame
local resetButton: TextButton
local note: TextLabel
local openedAt: BasePart? = nil
local confirming = false

local function line(order: number, text: string, size: number?, color: Color3?, height: number?): TextLabel
	return Widgets.label(text, size or 16, {
		Size = UDim2.new(1, -8, 0, height or 24),
		TextWrapped = true,
		TextColor3 = color or Widgets.TEXT,
		LayoutOrder = order,
	}, content)
end

-- Why the reset cannot happen now, with the cash the client sees (the server checks again).
function RebirthScreen.blocker(): string?
	local p = State.rebirth
	if not p then
		return "unknown"
	end
	if p.blocker == "cave" then
		return "cave"
	end
	return if State.cash < p.cost then "cash" else nil
end

local function buyToken(button: TextButton, id: string)
	local ok, reason = Net.invoke("BuyTokenUpgrade", id)
	if ok then
		SoundController.play("TOKEN_BUY")
		Widgets.pulse(button, 1.2)
	else
		Widgets.shake(button)
		SoundController.play("CANT_AFFORD")
		note.Text = REASONS[reason or "unknown"] or REASONS.unknown
		note.TextColor3 = Widgets.BAD
	end
end

local function draw()
	if not gui.Enabled then
		return
	end
	for _, child in content:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local p = State.rebirth
	if not p then
		line(1, "Loading...", 16, Widgets.MUTED)
		return
	end
	local blocker = RebirthScreen.blocker()
	local word = if p.ascending then "Ascension" else "Rebirth"
	local number = if p.ascending then p.ascensions + 1 else p.rebirths + 1
	line(1, `<b>{word} {number}</b>`, 24, if p.ascending then Color3.fromRGB(255, 240, 180) else Widgets.GOLD, 30)
	local gain = (p.luckAfter / p.luckNow - 1) * 100
	line(
		2,
		`Rebirth luck <b>x{string.format("%.2f", p.luckNow)}</b> → <font color="#5AC878"><b>x{string.format(
			"%.2f",
			p.luckAfter
		)}</b></font>  ({if gain >= 0 then "+" else ""}{string.format("%.0f", gain)}%)`,
		18
	)
	if p.ascending then
		line(
			3,
			"An Ascension resets your rebirth count, tokens and token shop, and gives +75% rebirth luck for good.",
			14,
			Widgets.MUTED,
			36
		)
		line(4, `+{p.perkPoints} perk points`, 16, Widgets.GOOD)
	else
		line(3, `Rebirths left until Ascension {p.ascensions + 1}: {p.resetsLeft - 1}`, 14, Widgets.MUTED)
		local best = TIER_NAMES[p.bestRank] or "none yet"
		line(4, `Tokens: +{p.tokensEarned}  (best gem this run: {best}, plus 1 per cave)`, 16, Widgets.GOOD)
	end
	local headStart = Config.Pickaxes.byId[p.headStart]
	line(5, `You restart with the {if headStart then headStart.name else p.headStart} pickaxe.`, 15)
	line(6, `<b>Resets:</b> {RESETS}`, 13, Widgets.MUTED, 52)
	line(7, `<b>Keeps:</b> {KEEPS}`, 13, Widgets.MUTED, 52)

	local costColor = if State.cash >= p.cost then "#5AC878" else "#E1463C"
	resetButton.Text = if confirming
		then "Tap again to confirm"
		else `{word} · <font color="{costColor}">${Format.short(p.cost)}</font>`
	resetButton.BackgroundColor3 = if blocker then Widgets.PANEL_LIGHT else Widgets.GOLD
	note.TextColor3 = if blocker then Widgets.BAD else Widgets.MUTED
	note.Text = if blocker == "cave"
		then "Rebirth opens once you own Cave 5."
		elseif blocker == "cash" then `You have ${Format.short(State.cash)}.`
		else "Ready."

	-- Token shop.
	line(8, `<b>Token shop</b>  ·  {State.tokens} token{if State.tokens == 1 then "" else "s"}`, 18, Widgets.GOLD, 30)
	for i, item in Config.Rebirth.tokenShop do
		local level = p.shop[item.id] or 0
		local frame = Widgets.panel({
			Size = UDim2.new(1, -8, 0, 54),
			BackgroundColor3 = Widgets.PANEL_LIGHT,
			LayoutOrder = 8 + i,
		}, content)
		Widgets.label(`{item.name}  <font color="#A098B9">{level}/{#item.costs}</font>`, 16, {
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.new(1, -130, 0, 22),
		}, frame)
		Widgets.label(item.text, 13, {
			Position = UDim2.fromOffset(10, 26),
			Size = UDim2.new(1, -130, 0, 22),
			TextColor3 = Widgets.MUTED,
		}, frame)
		local price = item.costs[level + 1]
		local button = Widgets.button(
			if price then `{price} tokens` else "Maxed",
			if price and State.tokens >= price then Widgets.GOLD else Widgets.PANEL,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.fromOffset(110, Widgets.MIN_TAP - 4),
				TextSize = 14,
			},
			frame
		)
		if price then
			button.Activated:Connect(function()
				buyToken(button, item.id)
			end)
		end
	end
end

local function reset()
	local p = State.rebirth
	if not p then
		return
	end
	if RebirthScreen.blocker() then
		Widgets.shake(resetButton)
		SoundController.play("CANT_AFFORD")
		return
	end
	if not confirming then
		confirming = true
		draw()
		task.delay(3, function()
			confirming = false
			draw()
		end)
		return
	end
	confirming = false
	local ok, reason = Net.invoke(if p.ascending then "Ascend" else "Rebirth")
	if not ok then
		Widgets.shake(resetButton)
		SoundController.play("CANT_AFFORD")
		note.Text = REASONS[reason or "unknown"] or REASONS.unknown
		note.TextColor3 = Widgets.BAD
		return
	end
	RebirthScreen.close()
end

---------------------------------------------------------------- REBIRTH / ASCEND effect

local function glow(character: Model, color: Color3, seconds: number)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.FillTransparency = 0.3
	highlight.Parent = character
	TweenService:Create(highlight, TweenInfo.new(seconds), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
	task.delay(seconds, function()
		highlight:Destroy()
	end)
end

local function attach(root: BasePart, seconds: number, make: (Attachment) -> ())
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	make(attachment)
	task.delay(seconds, function()
		attachment:Destroy()
	end)
end

-- Every 5th rebirth: a ring of embers.
local function embers(root: BasePart)
	attach(root, 3, function(at)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 150, 60))
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new(0.3, 0)
		emitter.Speed = NumberRange.new(6, 10)
		emitter.SpreadAngle = Vector2.new(180, 10)
		emitter.Lifetime = NumberRange.new(1, 1.5)
		emitter.Rate = 0
		emitter.Parent = at
		emitter:Emit(80)
	end)
end

-- Ascension: a halo forms above the player, brighter each Ascension.
local function halo(character: Model, ascensions: number)
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, 2.6, 2.6)
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 240, 180)
	ring.Transparency = math.max(0, 0.5 - 0.05 * ascensions)
	ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.Massless = false, false, false, true
	ring.CFrame = head.CFrame * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = ring, head
	weld.Parent = ring
	ring.Parent = character
	task.delay(6, function()
		TweenService:Create(ring, TweenInfo.new(1), { Transparency = 1 }):Play()
		task.wait(1)
		ring:Destroy()
	end)
end

local function onReborn(info: { [string]: any })
	local screen = Widgets.new("ScreenGui", {
		Name = "RebirthFlash",
		ResetOnSpawn = false,
		DisplayOrder = 20,
		IgnoreGuiInset = true,
	}, player:WaitForChild("PlayerGui"))
	local white = Widgets.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, screen)
	SoundController.play(if info.ascending then "ASCEND" else "REBIRTH")
	TweenService:Create(white, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	task.wait(0.5)
	if character then
		glow(character, if info.ascending then Color3.fromRGB(255, 240, 180) else Widgets.GOLD, 3)
		if info.ascending then
			halo(character, info.ascensions)
		end
	end
	if root and (info.ascending or info.rebirths % 5 == 0) then
		embers(root)
	end
	TweenService:Create(white, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	local stamp =
		Widgets.label(if info.ascending then `Ascension {info.ascensions}` else `Rebirth {info.totalRebirths}`, 64, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.4),
			Size = UDim2.fromScale(0.9, 0.15),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Widgets.GOLD,
			TextStrokeTransparency = 0,
		}, screen)
	local scale = Widgets.new("UIScale", { Scale = 2.5 }, stamp)
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	local count = Widgets.label("", 34, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.9, 0.08),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0,
	}, screen)
	local steps = 30
	for i = 0, steps do
		local value = info.luckBefore + (info.luckAfter - info.luckBefore) * i / steps
		count.Text = `Rebirth luck x{string.format("%.2f", value)}`
			.. (if info.tokens > 0 then `   ·   +{info.tokens} tokens` else "")
		task.wait(0.04)
	end
	task.wait(1.5)
	screen:Destroy()
end

---------------------------------------------------------------- open, close and start

function RebirthScreen.open(altar: BasePart?)
	openedAt = altar
	gui.Enabled = true
	confirming = false
	SoundController.play("UI_CLICK")
	task.spawn(function()
		local preview = Net.invoke("GetRebirth")
		if preview then
			State.rebirth = preview
		end
		draw()
	end)
	draw()
	Widgets.pulse(panel, 1.05)
end

function RebirthScreen.close()
	gui.Enabled = false
	openedAt = nil
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "Rebirth",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 6,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	panel = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.92, 0.86),
	}, gui)
	Widgets.new("UISizeConstraint", { MaxSize = Vector2.new(560, 560) }, panel)
	Widgets.pad(panel, 12)
	Widgets.label("Rebirth Altar", 24, { Size = UDim2.new(1, -60, 0, 32), TextColor3 = Widgets.GOLD }, panel)
	local close = Widgets.button("X", Widgets.BAD, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 8),
	}, panel)
	close.Activated:Connect(RebirthScreen.close)
	content = Widgets.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(1, 0, 1, -38 - 84),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
	}, panel)
	Widgets.list(content, 6)
	note = Widgets.label("", 14, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -56),
		Size = UDim2.new(1, 0, 0, 22),
		TextColor3 = Widgets.MUTED,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, panel)
	resetButton = Widgets.button("Rebirth", Widgets.GOLD, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(0.8, 0, 0, Widgets.MIN_TAP + 4),
		TextSize = 20,
	}, panel)
	resetButton.Activated:Connect(reset)
end

local function hookAltar(altar: Instance)
	if not altar:IsA("BasePart") then
		return
	end
	local function hookPrompt(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function()
				RebirthScreen.open(altar)
			end)
		end
	end
	for _, child in altar:GetChildren() do
		hookPrompt(child)
	end
	altar.ChildAdded:Connect(hookPrompt)
end

function RebirthScreen.start()
	build()
	for _, altar in CollectionService:GetTagged(ALTAR_TAG) do
		hookAltar(altar)
	end
	CollectionService:GetInstanceAddedSignal(ALTAR_TAG):Connect(hookAltar)
	Net.listen("Reborn", function(info)
		task.spawn(onReborn, info)
	end)
	State.changed:Connect(function(what)
		if what == "rebirth" or what == "cash" then
			draw()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local at = openedAt
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if gui.Enabled and at and root and (root.Position - at.Position).Magnitude > CLOSE_DISTANCE then
				RebirthScreen.close()
			end
		end
	end)
end

return RebirthScreen
