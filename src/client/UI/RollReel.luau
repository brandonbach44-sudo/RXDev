--!strict
-- The roll reel overlay (docs/gdd/03-game-feel.md, Companions and GEODE_CRACK):
--   * ROLL_REEL: a strip of every companion the roll can give, each with its odds, spins and
--     lands on the result the server already rolled. Stone and Iron spin under a second; bigger
--     rolls spin longer. Tap to skip.
--   * HATCH / SHINY / DUPE_MERGE / RAINBOW_FUSE: the reveal card, sized by the Celebration level
--     of the result's odds; shiny adds a gold flash; a duplicate shows the level ticking up.
--   * GEODE_CRACK: one short spin per roll, each result popping in its tier colour.
-- Results queue, so auto-hatching several rolls plays them one after another.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local CompanionOdds = require(ReplicatedStorage.Shared.Odds.Companions)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

local RollReel = {}

local CARD_W, CARD_H, GAP = 110, 130, 8
-- Seconds of spin per roll kind (Stone and Iron under a second).
local SPIN = { Stone = 0.7, Iron = 0.9, Gold = 1.4, Diamond = 2, Mythic = 2.6, Celestial = 3.2 }
local REVEAL_SOUND = { [0] = "GEM_POP", [1] = "REVEAL_1", [2] = "REVEAL_2" }

local gui: ScreenGui
local strip: Frame
local window: Frame
local title: TextLabel
local card: Frame
local queue: { () -> () } = {}
local busy = false
local skipping = false

local function oneIn(chance: number): string
	if chance <= 0 then
		return "special"
	end
	return `1 in {Format.commas(math.max(1, math.floor(1 / chance + 0.5)))}`
end

local function cardFor(parent: Instance, name: string, color: Color3, detail: string, order: number): Frame
	local frame = Widgets.panel({
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		BackgroundColor3 = Widgets.PANEL_LIGHT,
		LayoutOrder = order,
	}, parent)
	local swatch = Widgets.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(48, 48),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, frame)
	Widgets.round(swatch, 24)
	Widgets.label(name, 14, {
		Position = UDim2.fromOffset(4, 64),
		Size = UDim2.new(1, -8, 0, 34),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, frame)
	Widgets.label(detail, 12, {
		Position = UDim2.fromOffset(4, 100),
		Size = UDim2.new(1, -8, 0, 20),
		TextColor3 = Widgets.MUTED,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, frame)
	return frame
end

local function clearStrip()
	for _, child in strip:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- Spins the strip so card `landing` (1-based) stops under the centre line.
local function spin(count: number, landing: number, seconds: number)
	strip.Size = UDim2.fromOffset(count * (CARD_W + GAP), CARD_H)
	local center = window.AbsoluteSize.X / 2
	local finalX = center - ((landing - 1) * (CARD_W + GAP) + CARD_W / 2)
	strip.Position = UDim2.fromOffset(center, 0)
	if skipping or seconds <= 0 then
		strip.Position = UDim2.fromOffset(finalX, 0)
		return
	end
	local tween = TweenService:Create(
		strip,
		TweenInfo.new(seconds, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(finalX, 0) }
	)
	tween:Play()
	-- Reel ticks that slow with the reel.
	local ticks = math.clamp(math.floor(seconds * 8), 3, 24)
	for i = 1, ticks do
		task.delay(seconds * (1 - (1 - i / ticks) ^ 0.5), function()
			if not skipping then
				SoundController.play("ROLL_REEL", { pitch = 1 + i / ticks * 0.3 })
			end
		end)
	end
	local started = os.clock()
	while os.clock() - started < seconds and not skipping do
		task.wait()
	end
	tween:Cancel()
	strip.Position = UDim2.fromOffset(finalX, 0)
end

local function showCard(name: string, color: Color3, lines: { string }, level: number, gold: boolean)
	for _, child in card:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	card.Visible = true
	card.BackgroundColor3 = if gold then Color3.fromRGB(90, 70, 20) else Widgets.PANEL
	Widgets.label(name, 26, {
		Size = UDim2.new(1, 0, 0, 32),
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, card)
	Widgets.label(table.concat(lines, "\n"), 16, {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 1, -36),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, card)
	Widgets.pulse(card, 1 + 0.08 * (level + 1))
	SoundController.play(REVEAL_SOUND[level] or "REVEAL_3")
	if gold then
		SoundController.play("SHINY")
	end
	if level >= 3 then
		-- A flash in the result's colour for Amazing and up.
		local flash = Widgets.new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.4,
			ZIndex = 20,
		}, gui)
		TweenService:Create(flash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
		task.delay(0.9, function()
			flash:Destroy()
		end)
	end
end

local function waitReveal(level: number)
	local seconds = ({ [0] = 0.6, [1] = 0.9, [2] = 1.3, [3] = 2, [4] = 2.6, [5] = 3.2, [6] = 4 })[level] or 1
	local started = os.clock()
	while os.clock() - started < seconds and not skipping do
		task.wait()
	end
end

local function run()
	if busy then
		return
	end
	busy = true
	while #queue > 0 do
		skipping = false
		gui.Enabled = true
		card.Visible = false
		local job = table.remove(queue, 1) :: () -> ()
		job()
	end
	gui.Enabled = false
	busy = false
end

-- Plays a companion roll landing on `result` (from the Hatched event).
function RollReel.hatch(kind: string, result: { [string]: any })
	table.insert(queue, function()
		local companion = Config.Companions.byId[result.id]
		if not companion then
			return
		end
		local rarityColor = Config.Companions.rarityColors[companion.rarity]
		if kind == "Rainbow" or kind == "Earl" then
			title.Text = if kind == "Rainbow" then "RAINBOW FUSION" else "A NEW FRIEND"
			clearStrip()
			SoundController.play(if kind == "Rainbow" then "RAINBOW_FUSE" else "HATCH")
			showCard(companion.name, rarityColor, {
				if kind == "Rainbow" then "Rainbow form: +50% bonus" else "Earl joins your companions!",
				companion.text,
			}, result.celebration or 4, kind == "Earl")
			waitReveal(result.celebration or 4)
			return
		end
		title.Text = `{kind} Roll`
		clearStrip()
		Widgets.list(strip, GAP, true)
		local lines = CompanionOdds.lines(kind)
		-- Repeat the strip so the reel has room to spin, landing in the last copy.
		local copies = if (SPIN[kind] or 1) > 1.5 then 4 else 2
		local order, landing = 0, 1
		for copy = 1, copies do
			for _, line in lines do
				order += 1
				local c = Config.Companions.byId[line.id]
				cardFor(strip, c.name, Config.Companions.rarityColors[line.rarity], oneIn(line.chance), order)
				if copy == copies and line.id == result.id then
					landing = order
				end
			end
		end
		spin(order, landing, SPIN[kind] or 1)
		SoundController.play("HATCH")
		local status = if result.isNew
			then "NEW!"
			elseif result.spare then "Max level: a spare copy for Rainbow fusion"
			else `Duplicate merged: Lv {result.level}`
		if not result.isNew then
			SoundController.play("DUPE_MERGE")
		end
		showCard(companion.name .. (if result.shiny then " ★ SHINY" else ""), rarityColor, {
			`{companion.rarity} {companion.kind} · {oneIn(result.chance)}`,
			companion.text,
			status,
		}, result.celebration or 0, result.shiny == true)
		waitReveal(result.celebration or 0)
	end)
	task.spawn(run)
end

-- Plays a geode crack: one short spin per roll, each result in its tier colour.
function RollReel.geode(geodeName: string, results: { { [string]: any } })
	table.insert(queue, function()
		title.Text = geodeName
		SoundController.play("GEODE_CRACK")
		for i, result in results do
			if skipping then
				break
			end
			clearStrip()
			Widgets.list(strip, GAP, true)
			local info = GemInfo.describe(result.key)
			local tiers = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
			local order = 0
			for _ = 1, 2 do
				for _, tierId in tiers do
					order += 1
					local tier = Config.Tiers.byId[tierId]
					cardFor(strip, tier.name, tier.color, "", order)
				end
			end
			order += 1
			local color = if info then info.tier.color else Widgets.TEXT
			cardFor(strip, if info then info.name else result.key, color, Format.short(result.value), order)
			spin(order, order, 0.5)
			showCard(if info then info.name else result.key, color, {
				`Roll {i} of {#results} · {Format.short(result.value)} cash`,
				if result.oneIn and result.oneIn > 0 then `1 in {Format.commas(result.oneIn)}` else "",
			}, result.level or 0, false)
			waitReveal(math.min(result.level or 0, 2))
		end
	end)
	task.spawn(run)
end

function RollReel.busy(): boolean
	return busy
end

function RollReel.start()
	gui = Widgets.new("ScreenGui", {
		Name = "RollReel",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 20,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, Players.LocalPlayer:WaitForChild("PlayerGui"))
	local shade = Widgets.new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Text = "",
		AutoButtonColor = false,
	}, gui)
	shade.Activated:Connect(function()
		skipping = true -- tap to skip
	end)
	title = Widgets.label("", 30, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.12),
		Size = UDim2.fromOffset(500, 40),
		TextColor3 = Widgets.GOLD,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.3,
	}, gui)
	window = Widgets.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.22),
		Size = UDim2.new(0.9, 0, 0, CARD_H),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	}, gui)
	strip = Widgets.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(0, CARD_H) }, window)
	-- The centre line the reel lands on.
	Widgets.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -6),
		Size = UDim2.new(0, 4, 1, 12),
		BackgroundColor3 = Widgets.GOLD,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, window)
	card = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.22, CARD_H + 24),
		Size = UDim2.fromOffset(380, 150),
		Visible = false,
	}, gui)
	Widgets.pad(card, 10)
	Widgets.label("Tap to skip", 14, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(200, 20),
		TextColor3 = Widgets.MUTED,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, gui)
end

return RollReel
