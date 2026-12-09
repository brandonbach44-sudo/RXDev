--!strict
-- HUD pieces for the skill tree and its KEY perks:
--   * The Skills nav button (K) glows and shows a count while unspent points wait (POINT_GAIN).
--   * Odds (Odds Lens, in the menu): your exact live odds where you stand, every tier, size and
--     quality, and the mutation chance, with the event, Gem Rush, layer and Lucky Streak counted.
--   * Pity (Gem Whisperer): breaks since each pity tier, against its limit (top right).
--   * Warp (Waystone, in the menu): Gem Plaza or any opened cave's camp; with Fast Travel, any
--     opened layer.
--   * Sell anywhere (Remote Sell, in the menu; G does it too).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Luck = require(ReplicatedStorage.Shared.Odds.Luck)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local Variants = require(ReplicatedStorage.Shared.Odds.Variants)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.Controllers.State)
local Where = require(script.Parent.Parent.Controllers.Where)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)
local Theme = require(script.Parent.Theme)
local HUD = require(script.Parent.HUD)
local MenuScreen = require(script.Parent.MenuScreen)

local PerkHUD = {}

local skillsButton: TextButton
local pointsBadge: TextLabel
local oddsScreen: Frame
local warpScreen: Frame
local oddsPanel: Frame
local oddsText: TextLabel
local pityLabel: TextLabel
local warpPanel: Frame
local warpList: ScrollingFrame
local glowTween: Tween? = nil

local function hasKey(key: string): boolean
	local keys = State.stats.keys
	return keys ~= nil and keys[key] == true
end

local function pct(p: number): string
	if p <= 0 then
		return "—"
	end
	if p >= 0.01 then
		return string.format("%.1f%%", p * 100)
	end
	return `1 in {Format.short(math.floor(1 / p + 0.5))}`
end

-- The cave and layer to show: where you stand, else your deepest opened cave.
local function place(): (number, number)
	local cave, layer = Where.now()
	if cave then
		return cave, layer or 1
	end
	local deepest = 1
	for id in Config.Caves.list do
		if State.ownsCave(id) then
			deepest = id
		end
	end
	return deepest, 1
end

local function drawOdds()
	if not oddsPanel.Visible then
		return
	end
	local stats = State.stats
	local cave, layer = place()
	local now = WorldClock.at(os.time())
	local event = now.event
	local rush = State.rushUntil > os.time()
	local streak = if (stats.luckyStreak or 0) > 0 then Config.Perks.streakMultiplier(State.streak) else 1
	local luck = (stats.gemLuck or 1)
		* streak
		* Luck.contextMultiplier({
			layer = layer,
			depthBonus = stats.depthLuck,
			eventMultiplier = (event.gemLuck or 1) * (if rush then Config.Events.gemRush.gemLuck else 1),
		})
	local lines = { `<b>{Config.Caves.list[cave].name}</b>, layer {layer} · Gem Luck x{Format.short(luck)}` }
	local tiers = Luck.tierProbabilities(cave, luck)
	local parts = {}
	for i = #Config.Tiers.ladder, 1, -1 do
		local id = Config.Tiers.ladder[i]
		if tiers[id] then
			table.insert(parts, `{id} {pct(tiers[id])}`)
		end
	end
	table.insert(parts, `Common {pct(tiers.Common)}`)
	if tiers.Fool and tiers.Fool > 0 then
		table.insert(parts, `Fool's {pct(tiers.Fool)}`)
	end
	table.insert(lines, table.concat(parts, " · "))
	local sizes = Variants.sizeChances((stats.sizeLuck or 1) * (event.sizeLuck or 1), stats.giantChance)
	local sizeParts = {}
	for i, size in Config.Sizes.list do
		table.insert(sizeParts, `{size.id} {pct(sizes[i])}`)
	end
	table.insert(lines, "<b>Size</b> " .. table.concat(sizeParts, " · "))
	local qualities = Variants.qualityChances((stats.qualityLuck or 1) * (event.qualityLuck or 1), {
		cave = cave,
		glitchTheory = State.loadout.perks.GlitchTheory ~= nil,
		glitchChip = State.loadout.charms.GlitchChip,
		glitchedBonus = stats.glitchedBonus,
		lowQualityCut = stats.lowQualityCut,
		prismLuck = stats.prismLuck,
	})
	local qualityParts = {}
	for i, quality in Config.Qualities.list do
		table.insert(qualityParts, `{quality.id} {pct(qualities[i])}`)
	end
	table.insert(lines, "<b>Quality</b> " .. table.concat(qualityParts, " · "))
	local chance = Variants.mutationChance(stats.mutationChance or 0, event.mutationChance or 1)
	table.insert(lines, `<b>Mutation</b> {pct(chance)} a break`)
	table.insert(lines, "<font color='#A098B9'>Sparkle rocks x2 luck; event nodes add their own mutations.</font>")
	oddsText.Text = table.concat(lines, "\n")
end

local function drawPity()
	local pity = State.pity
	pityLabel.Visible = hasKey("GemWhisperer") and pity ~= nil
	if not pityLabel.Visible then
		return
	end
	local reduction = State.stats.pityReduction or 0
	local parts = {}
	for _, tier in Config.Tiers.list do
		if tier.pityLimit then
			table.insert(parts, `{tier.id} {(pity :: any)[tier.id] or 0}/{Roll.pityLimit(tier, reduction)}`)
		end
	end
	pityLabel.Text = "Pity: " .. table.concat(parts, " · ")
end

local function drawWarp()
	for _, child in warpList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local function add(order: number, text: string, cave: number, layer: number)
		local button = Widgets.button(text, Widgets.PANEL_LIGHT, {
			Size = UDim2.new(1, -8, 0, Widgets.MIN_TAP - 4),
			TextSize = 14,
			TextColor3 = Widgets.TEXT,
			LayoutOrder = order,
		}, warpList)
		button.Activated:Connect(function()
			local ok = Net.invoke("Waystone", cave, layer)
			if ok then
				SoundController.play("TELEPORT")
				warpScreen.Visible = false
			else
				Widgets.shake(button)
				SoundController.play("CANT_AFFORD")
			end
		end)
	end
	add(0, "Gem Plaza", 0, 1)
	for id, cave in Config.Caves.list do
		if State.ownsCave(id) then
			add(id * 10, cave.name, id, 1)
			if hasKey("FastTravel") then
				for layer = 2, State.layersOpen(id) do
					add(id * 10 + layer, `  {cave.name} · {Config.Caves.layers[layer].name}`, id, layer)
				end
			end
		end
	end
end

local function refresh()
	if not hasKey("OddsLens") then
		oddsScreen.Visible = false
	end
	if not hasKey("Waystone") then
		warpScreen.Visible = false
	end
	-- POINT_GAIN: the Skills button's ring glows until the tree is opened with points to spend.
	local waiting = State.perkPoints > 0
	local stroke = skillsButton:FindFirstChildOfClass("UIStroke")
	if waiting and not glowTween and stroke then
		stroke.Color = Theme.tints.gold.light
		local tween = TweenService:Create(
			stroke,
			TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Transparency = 0, Thickness = 4 }
		)
		tween:Play()
		glowTween = tween
	elseif not waiting and glowTween and stroke then
		glowTween:Cancel()
		glowTween = nil
		stroke.Color = Theme.tints.violet.stroke
		stroke.Transparency = Theme.stroke.transparency
		stroke.Thickness = Theme.stroke.thickness
	end
	pointsBadge.Visible = waiting
	pointsBadge.Text = tostring(State.perkPoints)
	drawPity()
	drawOdds()
end

local function sellAnywhere()
	if not Net.invoke("SellRemote") then
		SoundController.play("CANT_AFFORD")
	end
end

-- A small menu screen (Odds, Warp) in the Menus layer, in the clear tint.
local function smallScreen(name: string, title: string, size: Vector2, tint: string): (Frame, Frame)
	local screen = Theme.screen(name, "Menus")
	local panel = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		Tint = tint,
	}, screen)
	Theme.titleBar(panel, tint)
	Widgets.label(title, 24, { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -80, 0, 52) }, panel)
	local close = Widgets.button("X", Color3.fromRGB(255, 110, 100), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(40, 36),
		Tint = "red",
	}, panel)
	close.Activated:Connect(function()
		screen.Visible = false
	end)
	local body = Widgets.new("Frame", {
		Position = UDim2.fromOffset(16, 62),
		Size = UDim2.new(1, -32, 1, -76),
		BackgroundTransparency = 1,
	}, panel)
	Theme.menu(screen, { panel = panel })
	return screen, body
end

-- Main passes the Skill Tree's toggle (the Skills nav button and K open it).
function PerkHUD.start(_openTree: () -> ())
	skillsButton = HUD.navButton("skills") :: TextButton
	pointsBadge = Widgets.label("0", 15, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, 4, 0.5, 6), -- outside the button's edge, clear of its label
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.tints.gold.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 6,
	}, skillsButton)
	Widgets.round(pointsBadge, 11)

	pityLabel = Widgets.label("", 14, {
		Size = UDim2.fromOffset(300, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
		LayoutOrder = 6,
		Visible = false,
	}, Theme.slot("topRight"))

	local oddsBody
	oddsScreen, oddsBody = smallScreen("Odds", "Odds here", Vector2.new(520, 300), "cyan")
	oddsPanel = oddsBody :: Frame
	oddsText = Widgets.label("", 15, {
		Size = UDim2.fromScale(1, 1),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, oddsPanel)
	local warpBody
	warpScreen, warpBody = smallScreen("Warp", "Warp", Vector2.new(360, 420), "teal")
	warpPanel = warpBody :: Frame
	warpList = Widgets.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
	}, warpPanel)
	Widgets.list(warpList, 6)

	MenuScreen.add(
		"odds",
		"Odds",
		"cyan",
		nil,
		function()
			oddsScreen.Visible = true
			drawOdds()
		end,
		20,
		function()
			return hasKey("OddsLens")
		end
	)
	MenuScreen.add(
		"warp",
		"Warp",
		"teal",
		nil,
		function()
			drawWarp()
			warpScreen.Visible = true
		end,
		21,
		function()
			return hasKey("Waystone")
		end
	)
	MenuScreen.add("sell", "Sell anywhere", "green", "sell", sellAnywhere, 22, function()
		return hasKey("RemoteSell")
	end)

	State.changed:Connect(function(what)
		if what == "stats" or what == "perks" or what == "xp" or what == "pity" or what == "progress" then
			refresh()
		end
	end)
	-- The odds move with the event clock, Gem Rush and where you stand.
	task.spawn(function()
		while true do
			task.wait(1)
			if oddsScreen.Visible then
				drawOdds()
			end
		end
	end)
	refresh()
end

return PerkHUD
