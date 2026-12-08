--!strict
-- The backpack list: every gem you carry with its tier badge, name, count and value, best first,
-- plus Send to Vault (a "Vault" button on each row and "Send all to Vault" in the title bar;
-- locked gems stay in the bag). Works from anywhere. Opened by the HUD's bag bar.
-- Built in code in the Menus layer, in the bag's orange tint (Theme).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local BackpackScreen = {}

local screen: Frame
local panel: Frame
local list: ScrollingFrame
local totalLabel: TextLabel
local emptyLabel: TextLabel

local function row(info: GemInfo.Info, count: number, order: number)
	local shown = info.disguise or info.tier
	local item = Widgets.new("Frame", {
		Name = info.key,
		Size = UDim2.new(1, -6, 0, 50),
		BackgroundColor3 = Widgets.PANEL,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = order,
	}, list)
	Widgets.round(item, Theme.radius.chip)
	local stripe = Widgets.new("Frame", {
		Name = "Stripe",
		Size = UDim2.new(0, 6, 1, 0),
		BackgroundColor3 = shown.color,
		BorderSizePixel = 0,
	}, item)
	Widgets.round(stripe, 3)
	local badge = Widgets.label(shown.badge, 16, {
		Name = "Badge",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromOffset(30, 30),
		BackgroundTransparency = 0,
		BackgroundColor3 = shown.color,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, item)
	Widgets.round(badge, 8)
	Widgets.label(`{info.name}  <font color="#{shown.color:ToHex()}">{shown.name}</font>`, 17, {
		Name = "GemName",
		Position = UDim2.fromOffset(54, 0),
		Size = UDim2.new(1, -290, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, item)
	Widgets.label(`x{count}`, 17, {
		Name = "Count",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -216, 0, 0),
		Size = UDim2.new(0, 60, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	}, item)
	Widgets.label(`${Format.short(info.value * count)}`, 18, {
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 0),
		Size = UDim2.new(0, 110, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.lightText(Theme.tints.gold),
	}, item)
	local toVault = Widgets.button("Vault", Theme.tints.cyan.light, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -132, 0.5, 0),
		Size = UDim2.fromOffset(76, 36),
		TextSize = 15,
		Tint = "cyan",
	}, item)
	local key = info.key
	toVault.Activated:Connect(function()
		local moved = Net.invoke("SendToVault", { key })
		if moved and moved > 0 then
			SoundController.play("VAULT_PLACE", { volume = 0.6 })
		else
			Widgets.shake(toVault)
			SoundController.play("CANT_AFFORD")
		end
	end)
end

local function refresh()
	if not screen.Visible then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local rows = {}
	local total = 0
	for key, count in State.bag do
		local info = GemInfo.describe(key)
		if info then
			table.insert(rows, { info = info, count = count })
			total += info.value * count
		end
	end
	table.sort(rows, function(a, b)
		if a.info.value ~= b.info.value then
			return a.info.value > b.info.value
		end
		return a.info.name < b.info.name
	end)
	for i, r in rows do
		row(r.info, r.count, i)
	end
	emptyLabel.Visible = #rows == 0
	totalLabel.Text = `{State.used}/{State.capacity} slots · worth ${Format.short(total)}`
end

function BackpackScreen.close()
	screen.Visible = false
end

function BackpackScreen.toggle()
	screen.Visible = not screen.Visible
	refresh()
end

function BackpackScreen.start()
	screen = Theme.screen("Backpack", "Menus")
	panel = Widgets.panel({
		Name = "Backpack",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 0.7),
		Tint = "orange",
	}, screen)
	Widgets.new("UISizeConstraint", { MaxSize = Vector2.new(760, 520) }, panel)
	Theme.titleBar(panel, "orange")
	Widgets.label("Backpack", 26, {
		Name = "Title",
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -260, 0, 52),
	}, panel)
	local close = Widgets.button("X", Color3.fromRGB(255, 110, 100), {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(40, 36),
		Tint = "red",
	}, panel)
	close.Activated:Connect(BackpackScreen.close)
	local sendAll = Widgets.button("Send all to Vault", Theme.tints.cyan.light, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -60, 0, 8),
		Size = UDim2.fromOffset(170, 36),
		TextSize = 15,
		Tint = "cyan",
	}, panel)
	totalLabel = Widgets.label("", 16, {
		Name = "Total",
		Position = UDim2.fromOffset(20, 58),
		Size = UDim2.new(1, -40, 0, 22),
		TextColor3 = Widgets.MUTED,
	}, panel)
	list = Widgets.new("ScrollingFrame", {
		Name = "List",
		Position = UDim2.fromOffset(14, 86),
		Size = UDim2.new(1, -28, 1, -100),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Selectable = true,
	}, panel)
	Widgets.list(list, 6)
	emptyLabel = Widgets.label("Your bag is empty. Go mine some rocks!", 18, {
		Name = "Empty",
		Position = UDim2.fromOffset(20, 100),
		Size = UDim2.new(1, -40, 0, 30),
		TextColor3 = Widgets.MUTED,
		Visible = false,
	}, panel)
	sendAll.Activated:Connect(function()
		local keys = {}
		local locked = (State.vault and State.vault.locked) or {}
		for key in State.bag do
			if not locked[key] and #keys < Config.Economy.vault.maxKeysPerRequest then
				table.insert(keys, key)
			end
		end
		local moved = if #keys > 0 then Net.invoke("SendToVault", keys) else 0
		if moved and moved > 0 then
			SoundController.play("VAULT_PLACE")
		else
			Widgets.shake(sendAll)
			SoundController.play("CANT_AFFORD")
		end
	end)
	Theme.menu(screen, { panel = panel, close = BackpackScreen.close })
	State.changed:Connect(function(what)
		if what == "bag" then
			refresh()
		end
	end)
end

return BackpackScreen
