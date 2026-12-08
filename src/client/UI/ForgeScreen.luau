--!strict
-- The Forge: buy, forge and equip pickaxes, upgrade the equipped one, buy gear and
-- Auto-Swing and the Auto-Miner. Opens from the ProximityPrompt on any part tagged "Forge"; closes when you walk
-- away. Every button asks the server, which re-checks price, gems and range.
-- Tabs: Pickaxes (with forge gems and the upgrade card), Gear (helmet, backpack, gloves,
-- boots) and Tools (Auto-Swing, Auto-Miner). Placeholder layout, built in code.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Prices = require(ReplicatedStorage.Shared.Prices)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

local ForgeScreen = {}

local FORGE_TAG = "Forge"
local CLOSE_DISTANCE = Config.Economy.standRangeStuds + 8
local ROW_HEIGHT = 64

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local content: ScrollingFrame
local cashLabel: TextLabel
local toast: TextLabel
local tabButtons: { [string]: TextButton } = {}
local tab = "Pickaxes"
local openedAt: BasePart? = nil

local REASONS = {
	cash = "Not enough cash",
	gems = "Missing forge gems",
	far = "Walk back to the Forge",
	owned = "You already have that",
	max = "Already at max level",
	locked = "Not unlocked yet",
	unknown = "That didn't work",
}

local function showToast(text: string, color: Color3?)
	toast.Text = text
	toast.TextColor3 = color or Widgets.TEXT
	toast.Visible = true
	local stamp = os.clock()
	toast:SetAttribute("At", stamp)
	task.delay(2.2, function()
		if toast:GetAttribute("At") == stamp then
			toast.Visible = false
		end
	end)
end

-- How many of a gem the bag holds (any size or quality).
local function haveGem(gemId: string): number
	local total = 0
	for key, count in State.bag do
		local info = GemInfo.describe(key)
		if info and info.gemId == gemId then
			total += count
		end
	end
	return total
end

local function gemName(gemId: string): string
	local gem = Config.Gems.byId[gemId]
	return if gem then gem.name else gemId
end

-- Sends a purchase and reacts: CASH_SPEND on success, CANT_AFFORD shake on a refusal.
local function request(button: TextButton, name: string, ...: any)
	button.Active = false
	local ok, reason = Net.invoke(name, ...)
	button.Active = true
	if ok then
		SoundController.play("CASH_SPEND")
		return
	end
	Widgets.shake(button)
	SoundController.play("CANT_AFFORD")
	showToast(REASONS[reason or "unknown"] or REASONS.unknown, Widgets.BAD)
end

local function clear()
	for _, child in content:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function row(order: number, title: string, detail: string, height: number?): (Frame, TextLabel)
	local frame = Widgets.panel({
		Size = UDim2.new(1, -8, 0, height or ROW_HEIGHT),
		BackgroundColor3 = Widgets.PANEL_LIGHT,
		LayoutOrder = order,
	}, content)
	Widgets.label(title, 19, {
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -170, 0, 24),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, frame)
	local info = Widgets.label(detail, 14, {
		Position = UDim2.fromOffset(12, 30),
		Size = UDim2.new(1, -170, 1, -34),
		TextColor3 = Widgets.MUTED,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, frame)
	return frame, info
end

local function rowButton(frame: Frame, text: string, color: Color3): TextButton
	return Widgets.button(text, color, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(148, Widgets.MIN_TAP),
		TextScaled = false,
		TextSize = 16,
	}, frame)
end

local function header(order: number, text: string)
	Widgets.label(text, 18, {
		Size = UDim2.new(1, -8, 0, 26),
		TextColor3 = Widgets.GOLD,
		LayoutOrder = order,
	}, content)
end

---------------------------------------------------------------- tabs

local function pickaxeStats(pickaxe: any, level: number): string
	local power = pickaxe.power * (1 + Config.Pickaxes.upgrade.powerPerLevel * level)
	local hardness = pickaxe.hardness
		+ (if level >= Config.Pickaxes.upgrade.maxLevel then Config.Pickaxes.upgrade.hardnessBonusAtMax else 0)
	local luck = if pickaxe.luck > 0 then ` · Luck +{pickaxe.luck}` else ""
	return `Power {Format.short(power)} · Hardness {hardness}{luck}`
end

local function forgeLine(pickaxe: any): (string, boolean)
	local parts, ready = {}, true
	local ids = {}
	for gemId in pickaxe.forgeGems do
		table.insert(ids, gemId)
	end
	table.sort(ids)
	for _, gemId in ids do
		local need = pickaxe.forgeGems[gemId]
		local have = haveGem(gemId)
		local color = if have >= need then Widgets.GOOD else Widgets.BAD
		ready = ready and have >= need
		table.insert(parts, `<font color="#{color:ToHex()}">{gemName(gemId)} {math.min(have, need)}/{need}</font>`)
	end
	return table.concat(parts, "  "), ready
end

local function drawPickaxes(progress: { [string]: any })
	local pickaxes = progress.pickaxes
	local equipped = Config.Pickaxes.byId[pickaxes.equipped]
	local level = pickaxes.levels[equipped.id] or 0
	local maxLevel = Config.Pickaxes.upgrade.maxLevel

	-- Upgrade card for the equipped pickaxe: level, power now and after, cost.
	local cardTitle = if Config.Pickaxes.canUpgrade(equipped.id)
		then `{equipped.name}  ·  Level {level}/{maxLevel}`
		else equipped.name
	local card, info = row(1, cardTitle, "", 74)
	card.BackgroundColor3 = Color3.fromRGB(60, 48, 30)
	if not Config.Pickaxes.canUpgrade(equipped.id) then
		info.Text = `{pickaxeStats(equipped, 0)} · Buy a Stone Pickaxe to start upgrading`
		info.TextColor3 = Widgets.GOLD
	elseif level < maxLevel then
		local nowPower = equipped.power * (1 + Config.Pickaxes.upgrade.powerPerLevel * level)
		local nextPower = equipped.power * (1 + Config.Pickaxes.upgrade.powerPerLevel * (level + 1))
		local maxNote = if level + 1 == maxLevel then " · +1 Hardness at MAX" else ""
		info.Text = `Power {Format.short(nowPower)} → {Format.short(nextPower)} (+10%){maxNote}`
		local cost = Prices.upgrade(equipped.id, level + 1, State.stats.upgradeDiscount)
		local button = rowButton(card, `Upgrade ${Format.short(cost)}`, Widgets.GOLD)
		button.Activated:Connect(function()
			request(button, "UpgradePickaxe")
		end)
	else
		info.Text = `{pickaxeStats(equipped, level)} · MAX`
		rowButton(card, "MAX", Widgets.MUTED).Active = false
	end

	header(2, "Pickaxes")
	for i, pickaxe in Config.Pickaxes.list do
		local owned = pickaxes.owned[pickaxe.id] == true
		local detail = pickaxeStats(pickaxe, if owned then pickaxes.levels[pickaxe.id] or 0 else 0)
		local needsGems = next(pickaxe.forgeGems) ~= nil
		local gemsReady = true
		if needsGems and not owned then
			local line
			line, gemsReady = forgeLine(pickaxe)
			detail ..= `\nForge: {line}`
		end
		local frame = row(2 + i, pickaxe.name, detail, if needsGems and not owned then 78 else ROW_HEIGHT)
		local button
		if pickaxe.id == pickaxes.equipped then
			button = rowButton(frame, "Equipped", Widgets.MUTED)
			button.Active = false
		elseif owned then
			button = rowButton(frame, "Equip", Widgets.GOOD)
			button.Activated:Connect(function()
				request(button, "EquipPickaxe", pickaxe.id)
			end)
		else
			local verb = if needsGems then "Forge" else "Buy"
			local pickPrice = Prices.pickaxe(progress, pickaxe.id)
			local affordable = State.cash >= pickPrice and gemsReady
			button = rowButton(
				frame,
				`{verb} ${Format.short(pickPrice)}`,
				if affordable then Widgets.GOLD else Widgets.PANEL
			)
			if not affordable then
				button.TextColor3 = Widgets.MUTED
			end
			button.Activated:Connect(function()
				request(button, "BuyPickaxe", pickaxe.id)
			end)
		end
	end
end

local GEAR_SLOTS: { { slot: string, title: string, list: { any } } } = {
	{ slot = "helmet", title = "Helmets", list = Config.Gear.helmets :: { any } },
	{ slot = "backpack", title = "Backpacks", list = Config.Gear.backpacks :: { any } },
	{ slot = "gloves", title = "Gloves", list = Config.Gear.gloves :: { any } },
	{ slot = "boots", title = "Boots", list = Config.Gear.boots :: { any } },
}

local function gearDetail(slot: string, item: any): string
	if slot == "helmet" then
		return `Light {item.light}` .. (if item.luck > 0 then ` · Luck +{item.luck}` else "")
	elseif slot == "backpack" then
		return `Holds {Format.commas(item.capacity)} gems`
	elseif slot == "gloves" then
		local crit = if item.crit > 0 then ` · +{item.crit * 100}% crit` else ""
		local resist = if item.resist then ` · {item.resist} resistance` else ""
		return `Swing speed +{math.floor(item.swingSpeed * 100 + 0.5)}%{crit}{resist}`
	end
	local resist = if item.resist then ` · {item.resist} resistance` else ""
	return `Walk speed +{math.floor(item.walkSpeed * 100 + 0.5)}%{resist}`
end

local function drawGear(progress: { [string]: any })
	local order = 0
	for _, kind in GEAR_SLOTS do
		order += 1
		header(order, kind.title)
		local currentId = progress.gear[kind.slot]
		local currentPrice = 0
		for _, item in kind.list do
			if item.id == currentId then
				currentPrice = item.price
			end
		end
		for _, item in kind.list do
			order += 1
			local frame = row(order, item.name, gearDetail(kind.slot, item))
			local button
			if item.id == currentId then
				button = rowButton(frame, "Equipped", Widgets.MUTED)
				button.Active = false
			elseif item.price <= currentPrice then
				button = rowButton(frame, "Outgrown", Widgets.PANEL)
				button.TextColor3 = Widgets.MUTED
				button.Active = false
			else
				local itemPrice = Prices.gear(item.price, State.stats.upgradeDiscount)
				local affordable = State.cash >= itemPrice
				button = rowButton(
					frame,
					`Buy ${Format.short(itemPrice)}`,
					if affordable then Widgets.GOLD else Widgets.PANEL
				)
				if not affordable then
					button.TextColor3 = Widgets.MUTED
				end
				button.Activated:Connect(function()
					request(button, "BuyGear", kind.slot, item.id)
				end)
			end
		end
	end
end

local function drawTools(progress: { [string]: any })
	header(1, "Automation")
	local frame =
		row(2, "Auto-Swing", "Keeps swinging at the rock you stand by, without holding. Toggle it on the HUD.", 74)
	if progress.unlocks.autoSwing then
		rowButton(frame, "Owned", Widgets.MUTED).Active = false
	else
		local price = Config.Economy.autoSwing.price
		local affordable = State.cash >= price
		local button =
			rowButton(frame, `Buy ${Format.short(price)}`, if affordable then Widgets.GOLD else Widgets.PANEL)
		if not affordable then
			button.TextColor3 = Widgets.MUTED
		end
		button.Activated:Connect(function()
			request(button, "BuyAutoSwing")
		end)
	end

	local miner = Config.Economy.autoMiner
	local minerRow = row(
		3,
		"Auto-Miner",
		`Walks to rocks and mines them for you at {math.floor(miner.swingSpeed * 100)}% speed, by the mode you pick. Needs Cave {miner.cave}. Toggle it on the HUD.`,
		90
	)
	if progress.unlocks.autoMiner then
		rowButton(minerRow, "Owned", Widgets.MUTED).Active = false
	elseif not State.ownsCave(miner.cave) then
		rowButton(minerRow, `Needs Cave {miner.cave}`, Widgets.PANEL).TextColor3 = Widgets.MUTED
	else
		local affordable = State.cash >= miner.price
		local button =
			rowButton(minerRow, `Buy ${Format.short(miner.price)}`, if affordable then Widgets.GOLD else Widgets.PANEL)
		if not affordable then
			button.TextColor3 = Widgets.MUTED
		end
		button.Activated:Connect(function()
			request(button, "BuyAutoMiner")
		end)
	end
end

local function refresh()
	if not gui.Enabled then
		return
	end
	cashLabel.Text = `${Format.commas(State.cash)}`
	for name, button in tabButtons do
		button.BackgroundColor3 = if name == tab then Widgets.GOLD else Widgets.PANEL_LIGHT
		button.TextColor3 = if name == tab then Color3.fromRGB(20, 18, 28) else Widgets.TEXT
	end
	local progress = State.progress
	clear()
	Widgets.list(content, 6)
	if not progress then
		return
	end
	if tab == "Pickaxes" then
		drawPickaxes(progress)
	elseif tab == "Gear" then
		drawGear(progress)
	else
		drawTools(progress)
	end
end

---------------------------------------------------------------- open and close

function ForgeScreen.open(at: BasePart?)
	openedAt = at
	gui.Enabled = true
	SoundController.play("UI_CLICK")
	refresh()
	Widgets.pulse(panel, 1.05)
end

function ForgeScreen.close()
	gui.Enabled = false
	openedAt = nil
end

function ForgeScreen.isOpen(): boolean
	return gui.Enabled
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "Forge",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	panel = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.92, 0.86),
	}, gui)
	Widgets.new("UISizeConstraint", { MaxSize = Vector2.new(640, 520) }, panel)
	Widgets.pad(panel, 12)

	Widgets.label("Forge", 28, { Size = UDim2.new(1, -60, 0, 34), TextColor3 = Widgets.GOLD }, panel)
	cashLabel = Widgets.label("$0", 20, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -56, 0, 4),
		Size = UDim2.fromOffset(200, 28),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Widgets.GOLD,
	}, panel)
	local close = Widgets.button("X", Widgets.BAD, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 8),
	}, panel)
	close.Activated:Connect(ForgeScreen.close)

	local tabs = Widgets.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 0, Widgets.MIN_TAP - 4),
	}, panel)
	Widgets.list(tabs, 8, true)
	for i, name in { "Pickaxes", "Gear", "Tools" } do
		local button = Widgets.button(name, Widgets.PANEL_LIGHT, {
			Size = UDim2.new(1 / 3, -6, 1, 0),
			LayoutOrder = i,
		}, tabs)
		button.Activated:Connect(function()
			tab = name
			SoundController.play("UI_CLICK")
			refresh()
		end)
		tabButtons[name] = button
	end

	content = Widgets.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 42 + Widgets.MIN_TAP + 4),
		Size = UDim2.new(1, 0, 1, -(42 + Widgets.MIN_TAP + 4) - 28),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, panel)

	toast = Widgets.label("", 16, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, panel)
end

local function hookForge(forge: Instance)
	if not forge:IsA("BasePart") then
		return
	end
	local function hookPrompt(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function()
				ForgeScreen.open(forge)
			end)
		end
	end
	for _, child in forge:GetChildren() do
		hookPrompt(child)
	end
	forge.ChildAdded:Connect(hookPrompt)
end

function ForgeScreen.start()
	build()
	for _, forge in CollectionService:GetTagged(FORGE_TAG) do
		hookForge(forge)
	end
	CollectionService:GetInstanceAddedSignal(FORGE_TAG):Connect(hookForge)
	State.changed:Connect(function(what)
		if what == "progress" or what == "cash" or what == "bag" then
			refresh()
		end
	end)
	-- Walking away closes it.
	task.spawn(function()
		while true do
			task.wait(0.5)
			local at = openedAt
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if gui.Enabled and at and root and (root.Position - at.Position).Magnitude > CLOSE_DISTANCE then
				ForgeScreen.close()
			end
		end
	end)
end

return ForgeScreen
