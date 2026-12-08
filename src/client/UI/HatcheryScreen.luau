--!strict
-- The Hatchery (docs/gdd/11-companions-and-rolls.md): three tabs.
--   * Rolls: banked rolls by kind with Open, the auto-hatch toggle (keep big rolls for later)
--     and each kind's odds panel (every companion with its own chance, plus the 1 in 50 shiny).
--   * Companions: equipped slots, then the companion index: every companion, found or not,
--     with level, shiny and Rainbow marks; Equip, Feed Commons and Rainbow fusion.
--   * Expeditions: trips out with their countdown and Claim, and a form to send a spare
--     companion to an owned cave for 1, 4 or 8 hours.
-- Opens from the HUD's Companions button (key C). Placeholder layout, built in code.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local CompanionOdds = require(ReplicatedStorage.Shared.Odds.Companions)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

local HatcheryScreen = {}

local Companions = Config.Companions

local REASONS = {
	none = "No roll of that kind banked",
	slots = "No free slot",
	workers = "Only 2 Workers at a time",
	away = "That companion is on an expedition",
	equipped = "Unequip it first",
	locked = "You don't own that cave",
	gems = "No Common gems in your bag",
	max = "Already max level",
	copies = "Needs max level and 4 spare copies",
	owned = "Already Rainbow",
	unknown = "That didn't work",
}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local content: ScrollingFrame
local toast: TextLabel
local tabButtons: { [string]: TextButton } = {}
local tab = "Rolls"
local oddsOpen: string? = nil
local form = { companion = nil :: string?, cave = 1, length = "1h" }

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

local function request(button: TextButton?, name: string, ...: any): (boolean, any)
	if button then
		button.Active = false
	end
	local ok, reason, result = Net.invoke(name, ...)
	if button and button.Parent then
		button.Active = true
	end
	if ok then
		SoundController.play("UI_CLICK")
		return true, result
	end
	if button and button.Parent then
		Widgets.shake(button)
	end
	SoundController.play("CANT_AFFORD")
	showToast(REASONS[reason or "unknown"] or REASONS.unknown, Widgets.BAD)
	return false, nil
end

local function clear()
	for _, child in content:GetChildren() do
		if child:IsA("GuiObject") or child:IsA("UIGridLayout") or child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function row(order: number, title: string, detail: string, height: number?): Frame
	local frame = Widgets.panel({
		Size = UDim2.new(1, -8, 0, height or 64),
		BackgroundColor3 = Widgets.PANEL_LIGHT,
		LayoutOrder = order,
	}, content)
	Widgets.label(title, 18, {
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -220, 0, 24),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, frame)
	Widgets.label(detail, 14, {
		Position = UDim2.fromOffset(12, 30),
		Size = UDim2.new(1, -220, 1, -34),
		TextColor3 = Widgets.MUTED,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, frame)
	return frame
end

local function rowButton(frame: Frame, text: string, color: Color3, slot: number): TextButton
	return Widgets.button(text, color, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10 - (slot - 1) * 104, 0.5, 0),
		Size = UDim2.fromOffset(98, Widgets.MIN_TAP),
		TextSize = 15,
	}, frame)
end

local function header(order: number, text: string)
	Widgets.label(text, 18, {
		Size = UDim2.new(1, -8, 0, 26),
		TextColor3 = Widgets.GOLD,
		LayoutOrder = order,
	}, content)
end

---------------------------------------------------------------- Rolls

local function drawRolls(snapshot: { [string]: any })
	local order = 0
	header(0, `Roll bar: {math.floor(State.rollProgress)} breaks`)
	for _, kind in Companions.rollKinds do
		order += 10
		local every = Companions.rollEvery[kind]
		local banked = State.rollBanked[kind] or 0
		local left = every - (State.rollProgress % every)
		local keep = snapshot.rolls.keep[kind] == true
		local frame = row(
			order,
			`{kind} Roll · {banked} banked`,
			`Every {Format.commas(every)} breaks · next in {Format.commas(math.ceil(left))}`
		)
		local open = rowButton(frame, "Open", if banked > 0 then Widgets.GOLD else Widgets.PANEL, 1)
		open.Activated:Connect(function()
			request(open, "HatchRoll", kind)
		end)
		local auto = rowButton(frame, if keep then "Keep" else "Auto", if keep then Widgets.PANEL else Widgets.GOOD, 2)
		auto.TextColor3 = if keep then Widgets.TEXT else Color3.fromRGB(20, 18, 28)
		auto.Activated:Connect(function()
			request(auto, "SetAutoHatch", kind, not keep)
		end)
		local odds = rowButton(frame, "Odds", Widgets.PANEL_LIGHT, 3)
		odds.TextColor3 = Widgets.TEXT
		odds.Activated:Connect(function()
			oddsOpen = if oddsOpen == kind then nil else kind
			HatcheryScreen.refresh()
		end)
		if oddsOpen == kind then
			local lines = CompanionOdds.lines(kind)
			local text = {}
			for _, line in lines do
				local companion = Companions.byId[line.id]
				table.insert(text, `{companion.name} ({line.rarity}): {Format.odds(line.chance)}`)
			end
			table.insert(text, `Shiny: 1 in {Companions.shinyOneIn} on any result`)
			if kind == "Diamond" then
				table.insert(text, `Every {Companions.diamondPity}th Diamond Roll without a Legendary gets one`)
			end
			row(order + 1, `{kind} Roll odds`, table.concat(text, "\n"), 34 + #text * 17)
		end
	end
end

---------------------------------------------------------------- Companions

local function equippedSet(snapshot: { [string]: any }): { [string]: boolean }
	local set = {}
	for _, id in snapshot.equipped do
		set[id] = true
	end
	return set
end

local function awaySet(snapshot: { [string]: any }): { [string]: boolean }
	local set = {}
	for _, trip in snapshot.expeditions do
		set[trip.companion] = true
	end
	return set
end

local function feedCommons(button: TextButton, id: string)
	local fed = 0
	for key, count in State.bag do
		local info = GemInfo.describe(key)
		if info and info.tier.id == "Common" and count > 0 then
			local ok = request(nil, "FeedCompanion", id, key, math.min(count, Companions.maxFeedPerRequest))
			if ok then
				fed += count
			end
		end
	end
	if fed == 0 then
		Widgets.shake(button)
		showToast(REASONS.gems, Widgets.BAD)
	else
		SoundController.play("COMP_LEVEL")
		showToast(`Fed {fed} Common gems`)
	end
end

local function drawCompanions(snapshot: { [string]: any })
	local equipped = equippedSet(snapshot)
	local away = awaySet(snapshot)
	local found, total = 0, #Companions.list
	for _ in snapshot.companions do
		found += 1
	end
	header(0, `Equipped {#snapshot.equipped}/{snapshot.slots} · Index {found}/{total}`)
	local bonuses = CompanionOdds.bonuses(snapshot.companions, snapshot.equipped)
	local parts = {}
	for stat, amount in bonuses.stats do
		table.insert(parts, `{stat} +{Format.short(amount)}`)
	end
	for _, worker in bonuses.workers do
		table.insert(parts, `{Companions.byId[worker.id].name} mines at {math.floor(worker.share * 100)}%`)
	end
	table.sort(parts)
	row(1, "Bonuses now", if #parts > 0 then table.concat(parts, " · ") else "Equip companions to get bonuses", 70)

	for i, companion in Companions.list do
		local owned = snapshot.companions[companion.id]
		local index = snapshot.index[companion.id] or {}
		if not owned then
			row(
				10 + i,
				`??? · {companion.rarity}`,
				if companion.rollable then "Not found yet" else "Joins when you find every other companion"
			)
			continue
		end
		local marks = (if index.shiny then " ★" else "") .. (if index.rainbow then " ✦" else "")
		local mult = CompanionOdds.multiplier(owned, equipped)
		local detail = `{companion.rarity} {companion.kind} · Lv {owned.level}/{Companions.maxLevel}`
			.. (if owned.level < Companions.maxLevel
				then ` ({Format.short(owned.xp)}/{Format.short(Companions.xpToNext(owned.level))} XP)`
				else "")
			.. (if owned.spares > 0 then ` · {owned.spares} spare` else "")
			.. `\n{companion.text} · x{string.format("%.2f", mult)}`
		local frame = row(10 + i, companion.name .. marks, detail, 74)
		local status = if away[companion.id] then "Away" elseif equipped[companion.id] then "Unequip" else "Equip"
		local equip = rowButton(frame, status, if equipped[companion.id] then Widgets.GOOD else Widgets.GOLD, 1)
		equip.Activated:Connect(function()
			if away[companion.id] then
				showToast(REASONS.away, Widgets.BAD)
				return
			end
			local list = table.clone(snapshot.equipped)
			local at = table.find(list, companion.id)
			if at then
				table.remove(list, at)
			else
				table.insert(list, companion.id)
			end
			request(equip, "EquipCompanions", list)
		end)
		if owned.level < Companions.maxLevel then
			local feed = rowButton(frame, "Feed", Widgets.PANEL_LIGHT, 2)
			feed.TextColor3 = Widgets.TEXT
			feed.Activated:Connect(function()
				feedCommons(feed, companion.id)
			end)
		elseif not owned.rainbow and companion.id ~= "Earl" then
			local ready = owned.spares >= Companions.rainbowCopies - 1
			local fuse = rowButton(frame, "Rainbow", if ready then Widgets.DUST else Widgets.PANEL, 2)
			fuse.Activated:Connect(function()
				request(fuse, "FuseCompanion", companion.id)
			end)
		end
	end
end

---------------------------------------------------------------- Expeditions

local function ownedCaves(): { number }
	local out = {}
	for _, cave in Config.Caves.list do
		if State.ownsCave(cave.id) then
			table.insert(out, cave.id)
		end
	end
	return out
end

local function spareCompanions(snapshot: { [string]: any }): { string }
	local equipped, away = equippedSet(snapshot), awaySet(snapshot)
	local out = {}
	for _, companion in Companions.list do
		if snapshot.companions[companion.id] and not equipped[companion.id] and not away[companion.id] then
			table.insert(out, companion.id)
		end
	end
	return out
end

local function cycle(list: { any }, current: any): any
	local at = table.find(list, current)
	return list[if at then at % #list + 1 else 1]
end

local function drawExpeditions(snapshot: { [string]: any })
	local now = os.time()
	header(0, `Expeditions {#snapshot.expeditions}/{snapshot.expeditionSlots}`)
	for i, trip in snapshot.expeditions do
		local companion = Companions.byId[trip.companion]
		local length = Config.Expeditions.byId[trip.length]
		local left = trip.endsAt - now
		local frame = row(
			i,
			`{companion.name} · Cave {trip.cave}`,
			if left > 0 then `{length.name} trip · back in {Format.duration(left)}` else "Home! Collect the bag."
		)
		if left <= 0 then
			local claim = rowButton(frame, "Claim", Widgets.GOLD, 1)
			claim.Activated:Connect(function()
				local ok, rewards = request(claim, "ClaimExpedition", i)
				if ok and rewards then
					SoundController.play("EXPEDITION")
					showToast(
						`{rewards.gemCount} gems, {rewards.dust} Dust`
							.. (if rewards.geodes > 0 then `, {rewards.geodes} geodes` else "")
							.. (if rewards.roll then `, a {rewards.roll} Roll` else "")
							.. (if rewards.find then `, a {rewards.find}!` else ""),
						Widgets.GOLD
					)
				end
			end)
		end
	end
	if #snapshot.expeditions >= snapshot.expeditionSlots then
		return
	end
	local spares = spareCompanions(snapshot)
	local caves = ownedCaves()
	if #spares == 0 then
		row(50, "Send a companion", "Every companion you own is equipped or away. Unequip one to send it.")
		return
	end
	if not form.companion or not table.find(spares, form.companion) then
		form.companion = spares[1]
	end
	if not table.find(caves, form.cave) then
		form.cave = caves[#caves]
	end
	local companion = Companions.byId[form.companion :: string]
	local owned = snapshot.companions[companion.id]
	local length = Config.Expeditions.byId[form.length]
	local rolls = math.floor(
		length.rolls
				* Config.Expeditions.rarityMultiplier[companion.rarity]
				* CompanionOdds.levelMultiplier(owned.level)
			+ 0.5
	)
	local frame = row(
		50,
		"Send a companion",
		`{companion.name} to Cave {form.cave} for {length.name}: about {rolls} gems, {length.dust} Dust`
			.. (if length.geodes > 0 then `, {length.geodes} geodes` else "")
			.. (if length.rollKind then `, {math.floor(length.rollChance * 100)}% a {length.rollKind} Roll` else ""),
		90
	)
	local send = rowButton(frame, "Send", Widgets.GOLD, 1)
	send.Activated:Connect(function()
		if request(send, "StartExpedition", form.companion, form.cave, form.length) then
			SoundController.play("EXPEDITION")
		end
	end)
	local who = rowButton(frame, "Who", Widgets.PANEL_LIGHT, 2)
	who.TextColor3 = Widgets.TEXT
	who.Activated:Connect(function()
		form.companion = cycle(spares, form.companion)
		HatcheryScreen.refresh()
	end)
	local where = rowButton(frame, `Cave {form.cave}`, Widgets.PANEL_LIGHT, 3)
	where.TextColor3 = Widgets.TEXT
	where.Activated:Connect(function()
		form.cave = cycle(caves, form.cave)
		HatcheryScreen.refresh()
	end)
	local ids = {}
	for _, l in Config.Expeditions.lengths do
		table.insert(ids, l.id)
	end
	local long = Widgets.button(length.name, Widgets.PANEL_LIGHT, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -4),
		Size = UDim2.fromOffset(98, 28),
		TextSize = 14,
		TextColor3 = Widgets.TEXT,
	}, frame)
	long.Activated:Connect(function()
		form.length = cycle(ids, form.length)
		HatcheryScreen.refresh()
	end)
end

---------------------------------------------------------------- frame

function HatcheryScreen.refresh()
	if not gui.Enabled then
		return
	end
	for name, button in tabButtons do
		button.BackgroundColor3 = if name == tab then Widgets.GOLD else Widgets.PANEL_LIGHT
		button.TextColor3 = if name == tab then Color3.fromRGB(20, 18, 28) else Widgets.TEXT
	end
	clear()
	Widgets.list(content, 6)
	local snapshot = State.companions
	if not snapshot then
		return
	end
	if tab == "Rolls" then
		drawRolls(snapshot)
	elseif tab == "Companions" then
		drawCompanions(snapshot)
	else
		drawExpeditions(snapshot)
	end
end

function HatcheryScreen.toggle()
	gui.Enabled = not gui.Enabled
	SoundController.play("UI_CLICK")
	if gui.Enabled then
		HatcheryScreen.refresh()
		Widgets.pulse(panel, 1.05)
	end
end

function HatcheryScreen.open(which: string?)
	tab = which or tab
	if not gui.Enabled then
		HatcheryScreen.toggle()
	else
		HatcheryScreen.refresh()
	end
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "Hatchery",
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
	Widgets.new("UISizeConstraint", { MaxSize = Vector2.new(680, 540) }, panel)
	Widgets.pad(panel, 12)
	Widgets.label("Hatchery", 28, { Size = UDim2.new(1, -60, 0, 34), TextColor3 = Widgets.GOLD }, panel)
	local close = Widgets.button("X", Widgets.BAD, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 8),
	}, panel)
	close.Activated:Connect(HatcheryScreen.toggle)
	local tabs = Widgets.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 0, Widgets.MIN_TAP - 4),
	}, panel)
	Widgets.list(tabs, 8, true)
	for i, name in { "Rolls", "Companions", "Expeditions" } do
		local button =
			Widgets.button(name, Widgets.PANEL_LIGHT, { Size = UDim2.new(1 / 3, -6, 1, 0), LayoutOrder = i }, tabs)
		button.Activated:Connect(function()
			tab = name
			SoundController.play("UI_CLICK")
			HatcheryScreen.refresh()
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

function HatcheryScreen.start()
	build()
	State.changed:Connect(function(what)
		if what == "companions" or what == "rolls" or (what == "bag" and tab == "Companions") then
			HatcheryScreen.refresh()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.C then
			HatcheryScreen.toggle()
		end
	end)
	-- Expedition countdowns tick while the tab is open.
	task.spawn(function()
		while true do
			task.wait(1)
			if gui.Enabled and tab == "Expeditions" then
				HatcheryScreen.refresh()
			end
		end
	end)
end

return HatcheryScreen
