--!strict
-- HUD pieces for the skill tree and its KEY perks, added to the menu under the bag:
--   * Skills: opens the tree (K). Glows while unspent points wait (POINT_GAIN).
--   * Odds (Odds Lens): your exact live odds where you stand, every tier, size and quality, and
--     the mutation chance, with the event, Gem Rush, layer and Lucky Streak counted.
--   * Pity (Gem Whisperer): breaks since each pity tier, against its limit.
--   * Warp (Waystone): Gem Plaza or any opened cave's camp; with Fast Travel, any opened layer.
--   * Sell (Remote Sell): sell the bag from anywhere.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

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

local PerkHUD = {}

local skillsButton: TextButton
local oddsButton: TextButton
local warpButton: TextButton
local sellButton: TextButton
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
				warpPanel.Visible = false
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
	oddsButton.Visible = hasKey("OddsLens")
	warpButton.Visible = hasKey("Waystone")
	sellButton.Visible = hasKey("RemoteSell")
	if not oddsButton.Visible then
		oddsPanel.Visible = false
	end
	if not warpButton.Visible then
		warpPanel.Visible = false
	end
	-- POINT_GAIN: the Skills button glows until the tree is opened with points to spend.
	local waiting = State.perkPoints > 0
	if waiting and not glowTween then
		local tween = TweenService:Create(
			skillsButton,
			TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ BackgroundColor3 = Color3.fromRGB(255, 240, 160) }
		)
		tween:Play()
		glowTween = tween
	elseif not waiting and glowTween then
		glowTween:Cancel()
		glowTween = nil
		skillsButton.BackgroundColor3 = Color3.fromRGB(200, 150, 255)
	end
	skillsButton.Text = if waiting then `Skills ({State.perkPoints})` else "Skills"
	drawPity()
	drawOdds()
end

local function sellAnywhere()
	local ok = Net.invoke("SellRemote")
	if not ok then
		Widgets.shake(sellButton)
		SoundController.play("CANT_AFFORD")
	end
end

-- Main passes the Skill Tree's toggle.
function PerkHUD.start(menu: Frame, openTree: () -> ())
	menu.AutomaticSize = Enum.AutomaticSize.X
	skillsButton = Widgets.button("Skills", Color3.fromRGB(200, 150, 255), {
		Size = UDim2.fromOffset(86, Widgets.MIN_TAP),
		LayoutOrder = 4,
	}, menu)
	skillsButton.Activated:Connect(openTree)
	oddsButton = Widgets.button("Odds", Color3.fromRGB(150, 230, 255), {
		Size = UDim2.fromOffset(64, Widgets.MIN_TAP),
		LayoutOrder = 5,
		Visible = false,
	}, menu)
	warpButton = Widgets.button("Warp", Color3.fromRGB(120, 230, 180), {
		Size = UDim2.fromOffset(64, Widgets.MIN_TAP),
		LayoutOrder = 6,
		Visible = false,
	}, menu)
	sellButton = Widgets.button("Sell", Widgets.GOOD, {
		Size = UDim2.fromOffset(56, Widgets.MIN_TAP),
		LayoutOrder = 7,
		Visible = false,
	}, menu)
	sellButton.Activated:Connect(sellAnywhere)

	-- Panels hang under the menu.
	pityLabel = Widgets.label("", 13, {
		Position = UDim2.new(0, 0, 1, 4),
		Size = UDim2.fromOffset(420, 18),
		TextStrokeTransparency = 0.4,
		Visible = false,
	}, menu)
	oddsPanel = Widgets.panel({
		Position = UDim2.new(0, 0, 1, 26),
		Size = UDim2.fromOffset(440, 190),
		Visible = false,
	}, menu)
	Widgets.pad(oddsPanel, 8)
	oddsText = Widgets.label("", 13, {
		Size = UDim2.fromScale(1, 1),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, oddsPanel)
	oddsButton.Activated:Connect(function()
		oddsPanel.Visible = not oddsPanel.Visible
		warpPanel.Visible = false
		SoundController.play("UI_CLICK")
		drawOdds()
	end)
	warpPanel = Widgets.panel({
		Position = UDim2.new(0, 0, 1, 26),
		Size = UDim2.fromOffset(260, 240),
		Visible = false,
	}, menu)
	Widgets.pad(warpPanel, 8)
	warpList = Widgets.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
	}, warpPanel)
	Widgets.list(warpList, 4)
	warpButton.Activated:Connect(function()
		warpPanel.Visible = not warpPanel.Visible
		oddsPanel.Visible = false
		SoundController.play("UI_CLICK")
		drawWarp()
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.K and not processed then
			openTree()
		end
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
			if oddsPanel.Visible then
				drawOdds()
			end
		end
	end)
	refresh()
end

return PerkHUD
