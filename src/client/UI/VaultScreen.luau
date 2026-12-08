--!strict
-- The Vault storage screen (docs/gdd/13-vault-and-style.md), usable from anywhere:
--   * pedestals: what each shows, with "Take off"
--   * Best-of mode: Manual, Best value or Rarest
--   * storage: every kept gem, sorted by value, tier, cave or newest and searchable by name,
--     with Display, To bag, Lock and Signature on each row
--   * Signature Gem (or "my rarest find") and the keep-best switch
-- Every button asks the server; the screen redraws from State when the answer arrives.
-- Placeholder layout, built in code.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

local VaultScreen = {}

local SORTS = { "Value", "Tier", "Cave", "Newest" }
local MODES =
	{ { id = "manual", label = "Manual" }, { id = "value", label = "Best value" }, { id = "rarest", label = "Rarest" } }

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local header: TextLabel
local pedestalRow: Frame
local modeRow: Frame
local optionsRow: Frame
local list: ScrollingFrame
local search: TextBox
local toast: TextLabel
local sortIndex = 1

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

local function ask(button: GuiObject, name: string, ...: any): any
	local result = Net.invoke(name, ...)
	if result == false or result == 0 or result == nil then
		Widgets.shake(button)
		SoundController.play("CANT_AFFORD")
	else
		SoundController.play("UI_CLICK")
	end
	return result
end

local function clear(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function firstFreeSlot(): number?
	local vault = State.vault
	if not vault then
		return nil
	end
	for slot = 1, vault.pedestalCount do
		if not vault.pedestals[tostring(slot)] then
			return slot
		end
	end
	return nil
end

local function drawPedestals()
	clear(pedestalRow)
	Widgets.list(pedestalRow, 6, true)
	local vault = State.vault
	if not vault then
		return
	end
	for slot = 1, vault.pedestalCount do
		local key = vault.pedestals[tostring(slot)]
		local info = key and GemInfo.describe(key)
		local cell = Widgets.panel({
			Size = UDim2.new(1 / vault.pedestalCount, -6, 1, 0),
			BackgroundColor3 = Widgets.PANEL_LIGHT,
			LayoutOrder = slot,
		}, pedestalRow)
		Widgets.label(if info then `{info.tier.badge} {info.gemName}` else `Pedestal {slot}`, 13, {
			Position = UDim2.fromOffset(6, 4),
			Size = UDim2.new(1, -12, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = if info then info.tier.color else Widgets.MUTED,
		}, cell)
		if info then
			local off = Widgets.button("Take off", Widgets.PANEL, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -4),
				Size = UDim2.new(1, -8, 0, 30),
				TextSize = 14,
				TextColor3 = Widgets.TEXT,
			}, cell)
			off.Activated:Connect(function()
				ask(off, "Display", slot, nil)
			end)
		end
	end
end

local function drawModes()
	clear(modeRow)
	Widgets.list(modeRow, 6, true)
	local vault = State.vault
	Widgets.label(
		"Pedestals:",
		14,
		{ Size = UDim2.fromOffset(78, 32), LayoutOrder = 0, TextColor3 = Widgets.MUTED },
		modeRow
	)
	for i, mode in MODES do
		local on = vault ~= nil and vault.mode == mode.id
		local button = Widgets.button(mode.label, if on then Widgets.GOLD else Widgets.PANEL_LIGHT, {
			Size = UDim2.fromOffset(104, 32),
			TextSize = 14,
			TextColor3 = if on then Color3.fromRGB(20, 18, 28) else Widgets.TEXT,
			LayoutOrder = i,
		}, modeRow)
		button.Activated:Connect(function()
			ask(button, "SetPedestalMode", mode.id)
		end)
	end
end

local function drawOptions()
	clear(optionsRow)
	Widgets.list(optionsRow, 6, true)
	local vault = State.vault
	local keepOn = vault == nil or vault.keepBest
	local keep = Widgets.button(
		if keepOn then "Keep-best ON" else "Keep-best OFF",
		if keepOn then Widgets.GOOD else Widgets.PANEL_LIGHT,
		{
			Size = UDim2.fromOffset(126, 32),
			TextSize = 14,
			LayoutOrder = 1,
		},
		optionsRow
	)
	keep.Activated:Connect(function()
		ask(keep, "SetKeepBest", not keepOn)
	end)
	local signature = vault and vault.signature and GemInfo.describe(vault.signature)
	local sigText = if signature then `Signature: {signature.gemName}` else "Signature: none yet"
	Widgets.label(sigText .. (if vault and not vault.chosenSignature then " (rarest)" else ""), 14, {
		Size = UDim2.fromOffset(230, 32),
		LayoutOrder = 2,
		TextColor3 = if signature then signature.tier.color else Widgets.MUTED,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, optionsRow)
	if vault and vault.chosenSignature then
		local auto = Widgets.button("Use rarest", Widgets.PANEL_LIGHT, {
			Size = UDim2.fromOffset(100, 32),
			TextSize = 14,
			TextColor3 = Widgets.TEXT,
			LayoutOrder = 3,
		}, optionsRow)
		auto.Activated:Connect(function()
			ask(auto, "SetSignature", nil)
		end)
	end
end

local function sortedKeys(): { string }
	local query = string.lower(search.Text)
	local keys = {}
	for key in State.storage do
		local info = GemInfo.describe(key)
		if info and (query == "" or string.find(string.lower(info.name), query, 1, true)) then
			table.insert(keys, key)
		end
	end
	local sort = SORTS[sortIndex]
	table.sort(keys, function(a, b)
		local ia, ib = GemInfo.describe(a) :: GemInfo.Info, GemInfo.describe(b) :: GemInfo.Info
		local va, vb
		if sort == "Tier" then
			va, vb = ia.tier.rank, ib.tier.rank
		elseif sort == "Cave" then
			local ga, gb = Config.Gems.byId[ia.gemId], Config.Gems.byId[ib.gemId]
			va, vb = if ga then -ga.cave else 0, if gb then -gb.cave else 0
		elseif sort == "Newest" then
			va, vb = (State.finds[a] or {}).at or 0, (State.finds[b] or {}).at or 0
		else
			va, vb = ia.value, ib.value
		end
		if va ~= vb then
			return va > vb
		end
		return ia.name < ib.name
	end)
	return keys
end

local function smallButton(parent: Instance, text: string, color: Color3, order: number): TextButton
	return Widgets.button(text, color, {
		Size = UDim2.fromOffset(74, 34),
		TextSize = 13,
		LayoutOrder = order,
	}, parent)
end

local function drawList()
	clear(list)
	Widgets.list(list, 5)
	local locked = (State.vault and State.vault.locked) or {}
	for i, key in sortedKeys() do
		local info = GemInfo.describe(key) :: GemInfo.Info
		local count = State.storage[key]
		local row = Widgets.panel({
			Size = UDim2.new(1, -8, 0, 46),
			BackgroundColor3 = Widgets.PANEL_LIGHT,
			LayoutOrder = i,
		}, list)
		local badge = Widgets.label(info.tier.badge, 15, {
			Position = UDim2.fromOffset(6, 9),
			Size = UDim2.fromOffset(26, 26),
			BackgroundTransparency = 0,
			BackgroundColor3 = info.tier.color,
			TextColor3 = Color3.fromRGB(20, 18, 28),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, row)
		Widgets.round(badge, 6)
		Widgets.label(
			`{if locked[key] then "🔒 " else ""}{info.name}  <font color="#{info.tier.color:ToHex()}">x{count}</font>`,
			15,
			{
				Position = UDim2.fromOffset(38, 4),
				Size = UDim2.new(1, -360, 0, 20),
				TextTruncate = Enum.TextTruncate.AtEnd,
			},
			row
		)
		Widgets.label(`{Format.short(info.value)} each`, 13, {
			Position = UDim2.fromOffset(38, 24),
			Size = UDim2.new(1, -360, 0, 18),
			TextColor3 = Widgets.MUTED,
		}, row)
		local buttons = Widgets.new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.fromOffset(314, 34),
			BackgroundTransparency = 1,
		}, row)
		Widgets.list(buttons, 4, true)
		local display = smallButton(buttons, "Display", Widgets.GOLD, 1)
		display.Activated:Connect(function()
			local slot = firstFreeSlot()
			if not slot then
				Widgets.shake(display)
				showToast("Every pedestal is full: take one off first", Widgets.BAD)
				return
			end
			ask(display, "Display", slot, key)
		end)
		local toBag = smallButton(buttons, "To bag", Widgets.PANEL, 2)
		toBag.TextColor3 = Widgets.TEXT
		toBag.Activated:Connect(function()
			if ask(toBag, "TakeFromVault", key, 1) == 0 then
				showToast("Your backpack is full", Widgets.BAD)
			end
		end)
		local lock = smallButton(buttons, if locked[key] then "Unlock" else "Lock", Widgets.PANEL, 3)
		lock.TextColor3 = Widgets.TEXT
		lock.Activated:Connect(function()
			ask(lock, "Lock", key, not locked[key])
		end)
		local sig = smallButton(buttons, "Signature", Color3.fromRGB(120, 200, 255), 4)
		sig.Activated:Connect(function()
			if ask(sig, "SetSignature", key) then
				showToast(`{info.gemName} is your Signature Gem`, Widgets.GOOD)
			end
		end)
	end
	if next(State.storage) == nil then
		Widgets.label("Your Vault is empty. Send gems here from your backpack.", 16, {
			Size = UDim2.new(1, -8, 0, 30),
			TextColor3 = Widgets.MUTED,
		}, list)
	end
end

local function refresh()
	if not gui.Enabled then
		return
	end
	header.Text = `Storage {Format.commas(State.storageUsed)}/{Format.commas(State.storageSize)}`
	drawPedestals()
	drawModes()
	drawOptions()
	drawList()
end

function VaultScreen.toggle()
	gui.Enabled = not gui.Enabled
	SoundController.play("UI_CLICK")
	if gui.Enabled then
		refresh()
		Widgets.pulse(panel, 1.04)
	end
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "Vault",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 6,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	panel = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.96, 0.88),
	}, gui)
	Widgets.new("UISizeConstraint", { MaxSize = Vector2.new(760, 560) }, panel)
	Widgets.pad(panel, 12)
	Widgets.label("Vault", 26, { Size = UDim2.fromOffset(100, 32), TextColor3 = Widgets.GOLD }, panel)
	header = Widgets.label("", 16, {
		Position = UDim2.fromOffset(100, 6),
		Size = UDim2.new(1, -160, 0, 24),
		TextColor3 = Widgets.MUTED,
	}, panel)
	local close = Widgets.button("X", Widgets.BAD, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 8),
	}, panel)
	close.Activated:Connect(VaultScreen.toggle)

	pedestalRow = Widgets.new("Frame", {
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 0, 64),
		BackgroundTransparency = 1,
	}, panel)
	modeRow = Widgets.new("Frame", {
		Position = UDim2.fromOffset(0, 110),
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
	}, panel)
	optionsRow = Widgets.new("Frame", {
		Position = UDim2.fromOffset(0, 148),
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
	}, panel)

	local tools = Widgets.new("Frame", {
		Position = UDim2.fromOffset(0, 188),
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
	}, panel)
	Widgets.list(tools, 6, true)
	search = Widgets.new("TextBox", {
		Size = UDim2.fromOffset(200, 32),
		BackgroundColor3 = Widgets.PANEL_LIGHT,
		PlaceholderText = "Search gems",
		Text = "",
		Font = Widgets.FONT,
		TextSize = 15,
		TextColor3 = Widgets.TEXT,
		ClearTextOnFocus = false,
		LayoutOrder = 1,
	}, tools)
	Widgets.round(search, 8)
	search:GetPropertyChangedSignal("Text"):Connect(function()
		if gui.Enabled then
			drawList()
		end
	end)
	local sort = Widgets.button(`Sort: {SORTS[sortIndex]}`, Widgets.PANEL_LIGHT, {
		Size = UDim2.fromOffset(130, 32),
		TextSize = 14,
		TextColor3 = Widgets.TEXT,
		LayoutOrder = 2,
	}, tools)
	sort.Activated:Connect(function()
		sortIndex = sortIndex % #SORTS + 1
		sort.Text = `Sort: {SORTS[sortIndex]}`
		SoundController.play("UI_CLICK")
		drawList()
	end)

	list = Widgets.new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 226),
		Size = UDim2.new(1, 0, 1, -226 - 24),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
	}, panel)
	toast = Widgets.label("", 15, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(1, 0, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, panel)
end

function VaultScreen.start()
	build()
	State.changed:Connect(function(what)
		if what == "storage" or what == "vault" then
			refresh()
		end
	end)
end

return VaultScreen
