--!strict
-- The Explorer's Journal (J, or the Journal button): one page per cave with its 25
-- discoveries as blank entries until found. Zones are the map: each found zone lists its layer
-- and, with Waystone and Fast Travel, a Go button to its teleport shrine. Notes show their page,
-- challenges their best time. A fully discovered cave shows its +1% Gem Luck.
-- Discoveries pop up as they happen: a title card for a new zone (ZONE_ENTER), a chime and the
-- entry for everything else (JOURNAL, HIDDEN_FOUND).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)
local ExplorationHUD = require(script.Parent.ExplorationHUD)

local Journal = Config.Journal
local player = Players.LocalPlayer

local JournalScreen = {}

local KIND_ORDER = { "zone", "hidden", "note", "duck", "egg", "challenge" }

local gui: ScreenGui
local panel: Frame
local tabs: ScrollingFrame
local title: TextLabel
local list: ScrollingFrame
local footer: TextLabel
local card: TextLabel
local cave = 1
local found: { [string]: boolean } = {}
local best: { [string]: number } = {}
local shards = 0

-- Waystone and Fast Travel are KEY perks, so the stats' keys list them.
local function hasPerk(id: string): boolean
	local keys = State.stats.keys
	return keys ~= nil and keys[id] == true
end

local function countFound(c: number): number
	local n = 0
	for _, d in (Journal.byCave[c] or {}) :: { any } do
		if found[d.id] then
			n += 1
		end
	end
	return n
end

local function redraw()
	if not panel.Visible then
		return
	end
	for _, child in tabs:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	for id, def in Config.Caves.list do
		local owned = State.ownsCave(id)
		local button = Widgets.button(
			if owned then `{id}. {def.name}\n{countFound(id)}/{Journal.perCave}` else `{id}. ???`,
			if id == cave then Widgets.GOLD elseif owned then Widgets.PANEL_LIGHT else Widgets.PANEL,
			{
				Size = UDim2.new(1, -8, 0, 46),
				TextSize = 13,
				TextWrapped = true,
				TextColor3 = if id == cave then Color3.fromRGB(20, 18, 28) else Widgets.TEXT,
				LayoutOrder = id,
				AutoButtonColor = owned,
			},
			tabs
		)
		button.Activated:Connect(function()
			if owned then
				cave = id
				SoundController.play("BOOK_PAGE")
				redraw()
			end
		end)
	end

	for _, child in list:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
	local done = countFound(cave)
	title.Text = `{Config.Caves.list[cave].name}: {done}/{Journal.perCave} discovered`
		.. (if done == Journal.perCave then '  <font color="#78e08f">+1% Gem Luck</font>' else "")
	local canWarp = hasPerk("Waystone") and hasPerk("FastTravel")
	local order = 0
	for _, kind in KIND_ORDER do
		order += 1
		Widgets.label(Journal.kindNames[kind], 18, {
			Size = UDim2.new(1, 0, 0, 24),
			TextColor3 = Widgets.GOLD,
			LayoutOrder = order,
		}, list)
		for _, d in (Journal.byCave[cave] or {}) :: { any } do
			if d.kind ~= kind then
				continue
			end
			order += 1
			local got = found[d.id] == true
			local row = Widgets.new("Frame", {
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = if got then Widgets.PANEL_LIGHT else Widgets.PANEL,
				BorderSizePixel = 0,
				LayoutOrder = order,
			}, list)
			Widgets.round(row, 6)
			Widgets.pad(row, 6)
			local name = if got then d.name else "???"
			if kind == "zone" then
				name = `Layer {d.layer} · {name}`
			elseif kind == "note" and got and d.text then
				name = `{d.name}: <i>"{d.text}"</i>`
			elseif kind == "challenge" and best[d.id] then
				name = `{d.name} · best {best[d.id]} s`
			elseif kind == "egg" and got and d.text then
				name = `{d.name}: {d.text}`
			end
			Widgets.label((if got then "● " else "○ ") .. name, 15, {
				Size = UDim2.new(1, if kind == "zone" and got and canWarp then -64 else 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextWrapped = true,
				TextColor3 = if got then Widgets.TEXT else Widgets.MUTED,
			}, row)
			if kind == "zone" and got and canWarp then
				local go = Widgets.button("Go", Color3.fromRGB(120, 230, 180), {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(1, 0.5),
					Size = UDim2.fromOffset(56, 30),
					TextSize = 15,
				}, row)
				go.Activated:Connect(function()
					local ok, reason = Net.invoke("Shrine", d.id)
					if ok then
						SoundController.play("TELEPORT")
						panel.Visible = false
					else
						SoundController.play("CANT_AFFORD")
						ExplorationHUD.banner(`Can't teleport ({reason or "?"})`, Widgets.BAD, 2)
					end
				end)
			end
		end
	end
	footer.Text =
		`Mimic Shards: {shards}/{Config.Exploration.mimic.companionShards}   ·   Caves fully discovered give +1% Gem Luck each`
end

local function load()
	local data = Net.invoke("GetJournal")
	if data then
		found = data.found or {}
		best = data.best or {}
		shards = data.mimicShards or 0
	end
end

function JournalScreen.toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		SoundController.play("BOOK_PAGE")
		load()
		redraw()
	end
end

-- ZONE_ENTER: a title card with the zone's name, like entering a new area.
local function titleCard(text: string, sub: string)
	card.Text = `{text}\n<font size="18">{sub}</font>`
	card.Visible = true
	card.TextTransparency = 1
	card.TextStrokeTransparency = 1
	TweenService:Create(card, TweenInfo.new(0.5), { TextTransparency = 0, TextStrokeTransparency = 0.3 }):Play()
	task.delay(2.5, function()
		if card.Text == `{text}\n<font size="18">{sub}</font>` then
			TweenService:Create(card, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function onFound(id: string, detail: { [string]: any })
	found[id] = true
	local d = Journal.byId[id]
	if not d then
		return
	end
	if d.kind == "zone" then
		SoundController.play("ZONE_ENTER")
		titleCard(d.name, `{Config.Caves.list[d.cave].name} · +{detail.prisms or 0} Prisms`)
	else
		SoundController.play(if d.kind == "hidden" then "HIDDEN_FOUND" else "JOURNAL")
		local text = `Journal: {d.name}`
		if detail.prisms then
			text ..= ` (+{detail.prisms} Prisms)`
		end
		if detail.finds and #detail.finds > 0 then
			text ..= ` · chest: {#detail.finds} gems`
		end
		if detail.charm then
			text ..= ` · charm: {detail.charm}`
		end
		ExplorationHUD.banner(text, Widgets.GOLD, 4)
		if detail.reward then
			task.delay(4, function()
				ExplorationHUD.banner(detail.reward, Widgets.GOLD, 4)
			end)
		end
	end
	if detail.fullCave then
		task.delay(if d.kind == "zone" then 3 else 8, function()
			ExplorationHUD.banner(`{Config.Caves.list[d.cave].name} fully discovered: +1% Gem Luck!`, Widgets.GOOD, 5)
		end)
	end
	redraw()
end

function JournalScreen.start()
	gui = Widgets.new("ScreenGui", {
		Name = "Journal",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
	}, player:WaitForChild("PlayerGui"))
	panel = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.8),
		Visible = false,
	}, gui)
	Widgets.new("UISizeConstraint", { MaxSize = Vector2.new(760, 560) }, panel)
	title = Widgets.label("", 20, {
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -70, 0, 28),
	}, panel)
	local close = Widgets.button("X", Widgets.BAD, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 6),
		Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 8),
	}, panel)
	close.Activated:Connect(JournalScreen.toggle)
	tabs = Widgets.new("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 44),
		Size = UDim2.new(0, 150, 1, -80),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, panel)
	Widgets.list(tabs, 4)
	list = Widgets.new("ScrollingFrame", {
		Position = UDim2.fromOffset(166, 44),
		Size = UDim2.new(1, -176, 1, -80),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, panel)
	Widgets.list(list, 4)
	footer = Widgets.label("", 14, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -8),
		Size = UDim2.new(1, -24, 0, 22),
		TextColor3 = Widgets.MUTED,
	}, panel)
	card = Widgets.label("", 40, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromOffset(600, 100),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(255, 240, 200),
		TextStrokeTransparency = 0.3,
		Visible = false,
	}, gui)

	-- Beside the Ping button (bottom right), so the top menu stays clear of the event banner.
	local button = Widgets.button("Journal", Color3.fromRGB(230, 200, 140), {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -92, 1, -170),
		Size = UDim2.fromOffset(84, Widgets.MIN_TAP + 6),
	}, gui)
	button.Activated:Connect(JournalScreen.toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.J then
			JournalScreen.toggle()
		end
	end)
	Net.listen("JournalFound", onFound)
	Net.listen("MimicCaught", function(_id: number, _golden: boolean, gained: number)
		shards += gained
	end)
	task.spawn(load)
end

return JournalScreen
