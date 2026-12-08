--!strict
-- The skill tree map (docs/gdd/15-skill-tree.md): 5 branch columns of 5 tiers. Tap a node to
-- see it on the info card, then Buy a rank. Respec refunds every point (the first is free).
-- From Rebirth 5, 3 loadouts: Save anywhere, Load at the skill statue (a part tagged
-- "SkillStatue", which also opens this screen). Opens from the HUD's Skills button or K.
-- Feel (docs/gdd/03-game-feel.md, Perk tree): TREE_OPEN, NODE_HOVER, NODE_BUY, NODE_KEY,
-- NODE_CAPSTONE, NODE_LOCKED and RESPEC. Placeholder look.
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

local SkillTreeScreen = {}

local Perks = Config.Perks
local STATUE_TAG = "SkillStatue"
local NODE = 50 -- node size, above the 44 px touch minimum
local GAP = 6
local COLUMN = 5 * NODE + 6 * GAP
local TIER_ROW = NODE + 22
local KEY_COLOR = Color3.fromRGB(185, 90, 255)
local LOCKED_COLOR = Color3.fromRGB(28, 25, 40)
local REASONS = {
	points = "Not enough perk points",
	max = "Already at max rank",
	locked = "Spend more points in this branch first",
	cash = "Not enough cash",
	far = "Walk to the skill statue to swap loadouts",
	rebirths = "Loadouts open at Rebirth 5",
	empty = "Nothing saved there",
	unknown = "That didn't work",
}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local pointsLabel: TextLabel
local respecButton: TextButton
local loadoutRow: Frame
local infoName: TextLabel
local infoText: TextLabel
local infoButton: TextButton
local toast: TextLabel
local nodes: { [string]: TextButton } = {}
local columns: { [string]: Frame } = {}
local tierLabels: { [string]: TextLabel } = {}
local selected: string? = nil
local confirmRespec = false

local function owned(): { [string]: number }
	return if State.perks then State.perks.perks else {}
end

local function showToast(text: string, color: Color3?)
	toast.Text = text
	toast.TextColor3 = color or Widgets.MUTED
end

local function initials(name: string): string
	local out = ""
	for word in string.gmatch(name, "[%w']+") do
		out ..= string.sub(word, 1, 1)
	end
	return string.upper(string.sub(out, 1, 3))
end

local function drawInfo()
	local perk = selected and Perks.byId[selected]
	if not perk then
		infoName.Text = "Tap a perk"
		infoText.Text = "Spend points in a branch to open its deeper tiers: 5, 15, 30 and 50 points."
		infoButton.Visible = false
		return
	end
	local rank = owned()[perk.id] or 0
	local open = Perks.tierOpen(owned(), perk.branch, perk.tier)
	infoName.Text = `{perk.name}{if perk.key then " <font color='#B95AFF'>KEY</font>" else ""}  ·  {rank}/{perk.ranks}`
	local need = Perks.tierPoints[perk.tier] - Perks.spentAbove(owned(), perk.branch, perk.tier)
	infoText.Text = `{perk.text} (per rank).  {perk.cost} point{if perk.cost == 1 then "" else "s"} a rank.`
		.. (
			if open
				then ""
				else `  Tier {perk.tier} opens after {need} more point{if need == 1 then "" else "s"} in {perk.branch}.`
		)
	infoButton.Visible = true
	if rank >= perk.ranks then
		infoButton.Text = "Maxed"
		infoButton.BackgroundColor3 = Widgets.PANEL_LIGHT
	else
		infoButton.Text = `Buy ({perk.cost})`
		infoButton.BackgroundColor3 = if open and State.perkPoints >= perk.cost
			then Widgets.GOLD
			else Widgets.PANEL_LIGHT
	end
end

local function drawNodes()
	local ranks = owned()
	for _, perk in Perks.list do
		local node = nodes[perk.id]
		local rank = ranks[perk.id] or 0
		local open = Perks.tierOpen(ranks, perk.branch, perk.tier)
		local color = Perks.branchInfo[perk.branch].color
		node.BackgroundColor3 = if rank > 0 then color elseif open then Widgets.PANEL_LIGHT else LOCKED_COLOR
		node.TextColor3 = if rank > 0 then Color3.fromRGB(20, 18, 28) elseif open then Widgets.TEXT else Widgets.MUTED
		node.Text = `{initials(perk.name)}\n<font size="11">{rank}/{perk.ranks}</font>`
		local stroke = node:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if perk.key then KEY_COLOR elseif node.Name == selected then Widgets.TEXT else Widgets.STROKE
			stroke.Thickness = if perk.key or perk.id == selected then 3 else 2
		end
	end
	for key, label in tierLabels do
		local branch, tierText = string.match(key, "^(%a+)(%d)$")
		local tier = tonumber(tierText) :: number
		local open = Perks.tierOpen(ranks, branch :: string, tier)
		label.TextColor3 = if open then Widgets.MUTED else Widgets.BAD
		label.Text = if tier == 1 then "Tier 1" else `Tier {tier} · {Perks.tierPoints[tier]} pts`
	end
end

local function drawHeader()
	local snap = State.perks
	pointsLabel.Text = `Points: <font color="#FFCD3C">{State.perkPoints}</font>`
		.. (if snap then `  ·  spent {snap.spent}` else "")
	if snap then
		local cost = snap.respecCost or 0
		respecButton.Text = if confirmRespec
			then "Tap to confirm"
			else (if cost > 0 then `Respec ${Format.short(cost)}` else "Respec (free)")
	end
	local open = snap ~= nil and snap.loadoutsOpen
	loadoutRow.Visible = open == true
end

local function refresh()
	if not gui.Enabled then
		return
	end
	drawHeader()
	drawNodes()
	drawInfo()
end

-- NODE_CAPSTONE: the whole branch lights from the root to the top.
local function lightBranch(branch: string)
	for i, perk in Perks.byBranch[branch] do
		local node = nodes[perk.id]
		task.delay(i * 0.04, function()
			local old = node.BackgroundColor3
			node.BackgroundColor3 = Color3.new(1, 1, 1)
			TweenService:Create(node, TweenInfo.new(0.5), { BackgroundColor3 = old }):Play()
		end)
	end
end

local function onBought(id: string, rank: number)
	local perk = Perks.byId[id]
	local node = nodes[id]
	if not (perk and node) then
		return
	end
	-- NODE_BUY: the node fills with light and pulses; the chime rises with the rank.
	node.BackgroundColor3 = Color3.new(1, 1, 1)
	Widgets.pulse(node, 1.3)
	SoundController.play("NODE_BUY", { pitch = 0.9 + 0.08 * rank })
	if perk.tier == 5 then
		lightBranch(perk.branch)
		SoundController.play("NODE_CAPSTONE")
	elseif perk.key then
		-- NODE_KEY: purple glow and a small shockwave across the tree.
		Widgets.pulse(panel, 1.03)
		SoundController.play("NODE_KEY")
	end
	task.delay(0.15, refresh)
end

local function onRespecced()
	-- RESPEC: light drains from every node back into the points counter.
	SoundController.play("RESPEC")
	for _, node in nodes do
		TweenService:Create(node, TweenInfo.new(0.4), { BackgroundColor3 = LOCKED_COLOR }):Play()
	end
	task.delay(0.45, function()
		Widgets.pulse(pointsLabel, 1.3)
		refresh()
	end)
end

local function selectPerk(id: string)
	local perk = Perks.byId[id]
	selected = id
	-- NODE_HOVER: the node grows 10% and the card fills in.
	Widgets.pulse(nodes[id], 1.1)
	SoundController.play("NODE_HOVER")
	if not Perks.tierOpen(owned(), perk.branch, perk.tier) then
		Widgets.shake(nodes[id])
		SoundController.play("NODE_LOCKED")
	end
	refresh()
end

local function buySelected()
	local id = selected
	if not id then
		return
	end
	local ok, reason = Net.invoke("BuyPerk", id)
	if not ok then
		Widgets.shake(infoButton)
		SoundController.play(if reason == "locked" then "NODE_LOCKED" else "CANT_AFFORD")
		showToast(REASONS[reason or "unknown"] or REASONS.unknown, Widgets.BAD)
	else
		showToast("")
	end
end

local function respec()
	if not confirmRespec then
		confirmRespec = true
		drawHeader()
		task.delay(3, function()
			confirmRespec = false
			if gui.Enabled then
				drawHeader()
			end
		end)
		return
	end
	confirmRespec = false
	local ok, reason = Net.invoke("Respec")
	if not ok then
		Widgets.shake(respecButton)
		SoundController.play("CANT_AFFORD")
		showToast(if reason == "empty" then "No points spent yet" else REASONS[reason or "unknown"], Widgets.BAD)
	end
	drawHeader()
end

local function loadout(slot: number, save: boolean, button: TextButton)
	local ok, reason = Net.invoke(if save then "SaveLoadout" else "LoadLoadout", slot)
	if ok then
		SoundController.play("UI_CLICK")
		showToast(if save then `Saved loadout {slot}` else `Loaded loadout {slot}`, Widgets.GOOD)
	else
		Widgets.shake(button)
		SoundController.play("CANT_AFFORD")
		showToast(REASONS[reason or "unknown"] or REASONS.unknown, Widgets.BAD)
	end
end

function SkillTreeScreen.open()
	if not State.perks then
		local snapshot = Net.invoke("GetPerks")
		if snapshot then
			State.perks = snapshot
		end
	end
	gui.Enabled = true
	-- TREE_OPEN: the tree fades in from the centre outwards.
	local scale = panel:FindFirstChildOfClass("UIScale") or Widgets.new("UIScale", {}, panel)
	scale.Scale = 0.85
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	SoundController.play("TREE_OPEN")
	refresh()
end

function SkillTreeScreen.close()
	gui.Enabled = false
end

function SkillTreeScreen.toggle()
	if gui.Enabled then
		SkillTreeScreen.close()
	else
		SkillTreeScreen.open()
	end
end

local function buildColumn(branch: string, index: number, body: ScrollingFrame)
	local info = Perks.branchInfo[branch]
	local column = Widgets.new("Frame", {
		Position = UDim2.fromOffset((index - 1) * (COLUMN + 10), 0),
		Size = UDim2.fromOffset(COLUMN, 44 + 5 * TIER_ROW),
		BackgroundTransparency = 1,
	}, body)
	columns[branch] = column
	Widgets.label(`{info.name}`, 18, {
		Size = UDim2.new(1, 0, 0, 22),
		TextColor3 = info.color,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, column)
	Widgets.label(info.about, 12, {
		Position = UDim2.fromOffset(0, 22),
		Size = UDim2.new(1, 0, 0, 18),
		TextColor3 = Widgets.MUTED,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, column)
	for tier = 1, 5 do
		local y = 44 + (tier - 1) * TIER_ROW
		tierLabels[`{branch}{tier}`] = Widgets.label("", 11, {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 16),
			TextColor3 = Widgets.MUTED,
		}, column)
	end
	for _, perk in Perks.byBranch[branch] do
		local y = 44 + (perk.tier - 1) * TIER_ROW + 18
		local node = Widgets.button("", LOCKED_COLOR, {
			Name = perk.id,
			Position = UDim2.fromOffset(GAP + (perk.order - 1) * (NODE + GAP), y),
			Size = UDim2.fromOffset(if perk.tier == 5 then COLUMN - 2 * GAP else NODE, NODE),
			TextSize = 15,
			TextWrapped = true,
		}, column)
		node.Activated:Connect(function()
			selectPerk(perk.id)
		end)
		nodes[perk.id] = node
	end
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "SkillTree",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 6,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	panel = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.96, 0.92),
	}, gui)
	Widgets.new("UISizeConstraint", { MaxSize = Vector2.new(980, 620) }, panel)
	Widgets.pad(panel, 10)
	Widgets.label("Skill Tree", 22, { Size = UDim2.fromOffset(140, 30), TextColor3 = Widgets.GOLD }, panel)
	pointsLabel =
		Widgets.label("", 16, { Position = UDim2.fromOffset(140, 0), Size = UDim2.new(1, -400, 0, 30) }, panel)
	respecButton = Widgets.button("Respec", Widgets.PANEL_LIGHT, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -56, 0, 0),
		Size = UDim2.fromOffset(150, Widgets.MIN_TAP - 8),
		TextSize = 14,
		TextColor3 = Widgets.TEXT,
	}, panel)
	respecButton.Activated:Connect(respec)
	local close = Widgets.button("X", Widgets.BAD, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 8),
	}, panel)
	close.Activated:Connect(SkillTreeScreen.close)

	loadoutRow = Widgets.new("Frame", {
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundTransparency = 1,
		Visible = false,
	}, panel)
	Widgets.list(loadoutRow, 6, true)
	Widgets.label("Loadouts:", 14, { Size = UDim2.fromOffset(76, 36), LayoutOrder = 0 }, loadoutRow)
	for slot = 1, Perks.loadouts.count do
		local load = Widgets.button(`Load {slot}`, Color3.fromRGB(120, 200, 255), {
			Size = UDim2.fromOffset(74, 36),
			TextSize = 14,
			LayoutOrder = slot * 2 - 1,
		}, loadoutRow)
		load.Activated:Connect(function()
			loadout(slot, false, load)
		end)
		local save = Widgets.button(`Save {slot}`, Widgets.PANEL_LIGHT, {
			Size = UDim2.fromOffset(74, 36),
			TextSize = 14,
			TextColor3 = Widgets.TEXT,
			LayoutOrder = slot * 2,
		}, loadoutRow)
		save.Activated:Connect(function()
			loadout(slot, true, save)
		end)
	end

	local body = Widgets.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 80),
		Size = UDim2.new(1, 0, 1, -80 - 110),
		CanvasSize = UDim2.fromOffset(#Perks.branches * (COLUMN + 10), 44 + 5 * TIER_ROW),
		ScrollingDirection = Enum.ScrollingDirection.XY,
		ScrollBarThickness = 6,
	}, panel)
	for i, branch in Perks.branches do
		buildColumn(branch, i, body)
	end

	local card = Widgets.panel({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 104),
		BackgroundColor3 = Widgets.PANEL_LIGHT,
	}, panel)
	Widgets.pad(card, 8)
	infoName = Widgets.label("", 18, { Size = UDim2.new(1, -140, 0, 24) }, card)
	infoText = Widgets.label("", 14, {
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, -140, 0, 44),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Widgets.MUTED,
	}, card)
	toast = Widgets.label("", 13, {
		Position = UDim2.fromOffset(0, 70),
		Size = UDim2.new(1, -140, 0, 18),
		TextColor3 = Widgets.MUTED,
	}, card)
	infoButton = Widgets.button("Buy", Widgets.GOLD, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(128, Widgets.MIN_TAP + 4),
		Visible = false,
	}, card)
	infoButton.Activated:Connect(buySelected)
end

local function hookStatue(statue: Instance)
	if not statue:IsA("BasePart") then
		return
	end
	local function hookPrompt(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(SkillTreeScreen.open)
		end
	end
	for _, child in statue:GetChildren() do
		hookPrompt(child)
	end
	statue.ChildAdded:Connect(hookPrompt)
end

function SkillTreeScreen.start()
	build()
	for _, statue in CollectionService:GetTagged(STATUE_TAG) do
		hookStatue(statue)
	end
	CollectionService:GetInstanceAddedSignal(STATUE_TAG):Connect(hookStatue)
	Net.listen("PerkBought", onBought)
	Net.listen("PerksRespecced", onRespecced)
	State.changed:Connect(function(what)
		if what == "perks" or what == "xp" or what == "cash" then
			refresh()
		end
	end)
end

return SkillTreeScreen
