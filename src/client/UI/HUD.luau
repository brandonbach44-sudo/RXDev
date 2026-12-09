--!strict
-- The HUD, in the "Crystal Glass" theme (Theme), laid out at 1280 x 720 and scaled:
--   top left       Cash (big, gold) with Prisms (cyan) and Dust (lilac) chips under it
--   top centre     the last-gem banner, tinted by the gem's rarity
--   left           nav buttons: Book, Vault, Pets, Skills, Journal, each in its own tint
--   bottom centre  the bag bar (orange); it opens the backpack
--   bottom right   Sell (green) and Menu (clear), with Ping (ExplorationHUD) beside them
-- Other HUD pieces join the slots: level and XP (ProgressHUD, top right), the roll bar
-- (RollHUD), cave meters (ExplorationHUD), the event banner (EventHUD) and the Auto toggles.
-- Effects: SELL_COINS (coins fly into the counter, which counts up and pulses), BAG_FULL (the
-- bag shakes and pulses violet, one thunk), counters count up, the gem banner pops in
-- (0.8 -> 1.05 -> 1) and fades after 3 s, DUST_GAIN and PRISM_GAIN.
--
-- API: HUD.start(actions), HUD.navButton(name) -> button, HUD.sell()
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local SoundController = require(Controllers.SoundController)
local MiningController = require(Controllers.MiningController)
local Controls = require(Controllers.Controls)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local HUD = {}

local player = Players.LocalPlayer
local COIN_FLIGHT_SECONDS = 0.6 -- the counter starts counting as the first coins land
local BANNER_SECONDS = 3

local cashPanel: Frame
local cashLabel: TextLabel
local prismChip: Frame
local prismLabel: TextLabel
local dustChip: Frame
local dustLabel: TextLabel
local bag: TextButton
local bagFill: Frame
local bagCount: TextLabel
local bannerHolder: Frame
local banner: CanvasGroup
local bannerName: TextLabel
local bannerInfo: TextLabel
local navButtons: { [string]: TextButton } = {}
local sellButton: TextButton
local holdCountUntil = 0
local shownDust = -1
local shownPrisms = -1
local bannerToken = 0

---------------------------------------------------------------- builders

-- An inner frame that lays out a panel's content in a row, so the panel itself carries no
-- layout (its shine line and shimmer are children too).
local function row(parent: GuiObject, height: number, padLeft: number, padRight: number, gap: number): Frame
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromOffset(0, height)
	content.AutomaticSize = Enum.AutomaticSize.X
	content.ZIndex = parent.ZIndex + 1
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, padLeft)
	pad.PaddingRight = UDim.new(0, padRight)
	pad.Parent = content
	Widgets.list(content, gap, true).VerticalAlignment = Enum.VerticalAlignment.Center
	content.Parent = parent
	return content
end

-- A compact key-hint chip for the bottom-right row (44 px: the smallest touch target).
function HUD.hintChip(name: string, text: string, tint: string, action: string, order: number): (TextButton, TextLabel)
	local button = Widgets.button("", (Theme.tints :: any)[tint].light, {
		Name = name,
		Size = UDim2.fromOffset(0, Theme.minTouch),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
		Tint = tint,
	}, Theme.slot("bottomRight"))
	local content = row(button, Theme.minTouch, 8, 12, 8)
	Controls.hint(content, action, 24).LayoutOrder = 1
	-- The action's icon, when it has one (Theme.icons).
	if ((Theme.icons :: any)[name:lower()] or "") ~= "" then
		Theme.icon(content, name:lower(), 35, (Theme.tints :: any)[tint].light).LayoutOrder = 2
	end
	local label = Widgets.label(text, 16, {
		Size = UDim2.fromOffset(0, Theme.minTouch),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 3,
	}, content)
	return button, label
end

local function chip(name: string, tint: string, unit: string, order: number): (Frame, TextLabel)
	local frame = Widgets.panel({
		Name = name,
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
		Tint = tint,
	}, nil)
	Theme.panel(frame, tint, "chip")
	local content = row(frame, 32, 4, 10, 5)
	Theme.icon(content, name:lower(), 26, (Theme.tints :: any)[tint].light).LayoutOrder = 1
	local amount = Widgets.label("0", 18, {
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
	}, content)
	Theme.text(amount, 18, "display")
	Widgets.label(unit, 11, {
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		TextColor3 = Theme.lightText((Theme.tints :: any)[tint]),
		LayoutOrder = 3,
	}, content)
	return frame, amount
end

local function navButton(name: string, text: string, tint: string, action: string, order: number): TextButton
	local size = Theme.navSize
	local button = Widgets.button("", (Theme.tints :: any)[tint].light, {
		Name = name,
		Size = UDim2.fromOffset(size, size),
		LayoutOrder = order,
		Tint = tint,
	}, Theme.slot("left"))
	Theme.panel(button, tint, "chip")
	-- 34 px icon (y 4-38) with an 11 px label under it (y 41-53) in the 56 px button.
	local icon = Theme.icon(button, name, 34, Theme.lightText((Theme.tints :: any)[tint]))
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 4)
	Widgets.label(string.upper(text), 11, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.new(1, 0, 0, 12),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, button)
	-- The key badge in the corner.
	local hint = Controls.hint(button, action, 18)
	hint.AnchorPoint = Vector2.new(0.5, 0.5)
	hint.Position = UDim2.new(1, -2, 0, 2)
	hint.ZIndex = 9
	for _, d in hint:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 9
		end
	end
	navButtons[name] = button
	return button
end

local function build()
	-- Top left: Cash (sized to its text), then Prisms and Dust.
	local topLeft = Theme.slot("topLeft")
	cashPanel = Widgets.panel({
		Name = "Cash",
		Size = UDim2.fromOffset(0, 48),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 1,
		Tint = "gold",
	}, topLeft)
	local cashRow = row(cashPanel, 48, 6, 18, 6)
	Theme.icon(cashRow, "cash", 38, Theme.tints.gold.light).LayoutOrder = 1
	cashLabel = Widgets.label("$0", 28, {
		Name = "Amount",
		Size = UDim2.fromOffset(0, 48),
		AutomaticSize = Enum.AutomaticSize.X,
		TextColor3 = Theme.lightText(Theme.tints.gold),
		LayoutOrder = 2,
	}, cashRow)
	Theme.text(cashLabel, 28, "display", Theme.lightText(Theme.tints.gold))
	Theme.glow(cashLabel, "gold")
	Theme.addShimmer(cashPanel)
	local chips = Instance.new("Frame")
	chips.Name = "Chips"
	chips.BackgroundTransparency = 1
	chips.AutomaticSize = Enum.AutomaticSize.XY
	chips.LayoutOrder = 2
	Widgets.list(chips, Theme.gap - 4, true)
	chips.Parent = topLeft
	prismChip, prismLabel = chip("Prisms", "cyan", "PRISMS", 1)
	prismChip.Parent = chips
	dustChip, dustLabel = chip("Dust", "lilac", "DUST", 2)
	dustChip.Parent = chips

	-- Top centre: the last-gem banner (a fixed holder, so what sits under it never jumps).
	bannerHolder = Instance.new("Frame")
	bannerHolder.Name = "GemBannerHolder"
	bannerHolder.BackgroundTransparency = 1
	bannerHolder.Size = UDim2.fromOffset(420, 48)
	bannerHolder.LayoutOrder = 1
	bannerHolder.Parent = Theme.slot("topCenter")
	banner = Instance.new("CanvasGroup")
	banner.Name = "GemBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.fromScale(0.5, 0)
	banner.Size = UDim2.fromOffset(0, 48)
	banner.AutomaticSize = Enum.AutomaticSize.X
	banner.GroupTransparency = 1
	banner.Visible = false
	banner.Parent = bannerHolder
	Theme.glassGroup(banner, "violet", "panel")
	local content = row(banner, 48, 18, 18, 10)
	content.ZIndex = 2
	bannerName = Widgets.label("", 24, {
		Size = UDim2.fromOffset(0, 48),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 1,
		ZIndex = 2,
	}, content)
	Theme.text(bannerName, 24, "display")
	bannerInfo = Widgets.label("", 14, {
		Size = UDim2.fromOffset(0, 48),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = 2,
	}, content)

	-- Left: nav.
	navButton("book", "Book", "gold", "book", 1)
	navButton("vault", "Vault", "cyan", "vault", 2)
	navButton("pets", "Pets", "pink", "pets", 3)
	navButton("skills", "Skills", "violet", "skills", 4)
	navButton("journal", "Journal", "teal", "journal", 5)

	-- Bottom centre: the bag bar (at most 360 px).
	bag = Widgets.button("", Theme.tints.orange.light, {
		Name = "Bag",
		Size = UDim2.fromOffset(360, Theme.minTouch),
		Tint = "orange",
	}, Theme.slot("bottomCenter"))
	Theme.panel(bag, "orange", "panel")
	local bagIcon = Theme.icon(bag, "bag", 35, Theme.tints.orange.light)
	bagIcon.AnchorPoint = Vector2.new(0, 0.5)
	bagIcon.Position = UDim2.new(0, 8, 0.5, 0)
	Widgets.label("BAG", 12, {
		Position = UDim2.fromOffset(46, 0),
		Size = UDim2.new(0, 34, 1, 0),
		TextColor3 = Theme.lightText(Theme.tints.orange),
	}, bag)
	local track = Widgets.panel({
		Name = "Bar",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 82, 0.5, 0),
		Size = UDim2.new(1, -178, 0, 12),
		BackgroundColor3 = Color3.new(0, 0, 0),
		ClipsDescendants = true,
	}, bag)
	bagFill = Instance.new("Frame")
	bagFill.Name = "Fill"
	bagFill.BorderSizePixel = 0
	bagFill.BackgroundColor3 = Color3.new(1, 1, 1)
	bagFill.Size = UDim2.fromScale(0, 1)
	bagFill.Parent = track
	local fillGradient = Instance.new("UIGradient")
	fillGradient.Color = ColorSequence.new(Theme.barFill[1], Theme.barFill[2])
	fillGradient.Parent = bagFill
	Widgets.round(bagFill, Theme.radius.chip)
	bagCount = Widgets.label("0 / 0", 20, {
		Name = "Count",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0, 80, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	}, bag)
	Theme.text(bagCount, 20, "display")
	-- Closed geodes waiting: a small badge on the bag (RollHUD fills it).
	HUD.bagBadge = Widgets.label("", 12, {
		Name = "GeodeBadge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 2),
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.tints.lilac.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 9,
	}, bag)
	Widgets.round(HUD.bagBadge, 11)
	local badgePad = Instance.new("UIPadding")
	badgePad.PaddingLeft = UDim.new(0, 7)
	badgePad.PaddingRight = UDim.new(0, 7)
	badgePad.Parent = HUD.bagBadge

	-- Bottom right: Sell and Menu (Ping joins from ExplorationHUD).
	sellButton = HUD.hintChip("Sell", "Sell", "green", "sell", 2)
	HUD.menuButton = HUD.hintChip("Menu", "Menu", "clear", "menu", 3)
end

---------------------------------------------------------------- counters

local function cashText(value: number): string
	return `${Format.short(value)}`
end

local function showCash()
	local wait = holdCountUntil - os.clock()
	if wait > 0 then
		task.delay(wait, showCash)
		return
	end
	Theme.countTo(cashLabel, State.cash, cashText)
end

local function showDust()
	if shownDust >= 0 and State.dust > shownDust then
		Widgets.pulse(dustChip, 1.12)
		SoundController.play("DUST_GAIN", { volume = 0.6 })
	end
	shownDust = State.dust
	Theme.countTo(dustLabel, State.dust, Format.short)
end

local function showPrisms()
	if shownPrisms >= 0 and State.prisms > shownPrisms then
		Widgets.pulse(prismChip, 1.12)
		SoundController.play("PRISM_GAIN", { volume = 0.7 })
	end
	shownPrisms = State.prisms
	Theme.countTo(prismLabel, State.prisms, Format.commas)
end

local function showBag()
	local share = if State.capacity > 0 then math.min(State.used / State.capacity, 1) else 0
	TweenService:Create(bagFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(share, 1) }):Play()
	bagCount.Text = `{State.used} / {State.capacity}`
end

-- BAG_FULL: the bag shakes and pulses violet, one thunk.
local function bagFull()
	showBag()
	Theme.shake(bag)
	Widgets.pulse(bag, 1.08)
	local stroke = bag:FindFirstChildOfClass("UIStroke")
	local gradient = bagFill:FindFirstChildOfClass("UIGradient")
	if stroke and gradient then
		stroke.Color = Theme.fullPulse
		stroke.Transparency = 0
		gradient.Color = ColorSequence.new(Theme.fullPulse, Theme.tints.violet.dark)
		task.delay(0.6, function()
			TweenService:Create(stroke, TweenInfo.new(0.5), {
				Color = Theme.tints.orange.stroke,
				Transparency = Theme.stroke.transparency,
			}):Play()
			if not State.isFull() then
				gradient.Color = ColorSequence.new(Theme.barFill[1], Theme.barFill[2])
			end
		end)
	end
	SoundController.play("BAG_FULL")
end

-- SELL_COINS: coins burst from the screen centre and fly into the counter.
local function sellCoins(cash: number)
	local root = Theme.layer("Popups")
	local coins = math.clamp(math.floor(math.log10(cash + 1) * 6), 5, 30)
	local size = root.AbsoluteSize
	local scale = root:FindFirstChildOfClass("UIScale")
	local s = if scale then scale.Scale else 1
	local start = Vector2.new(size.X / 2, size.Y * 0.55) / s
	local finish = (cashPanel.AbsolutePosition - root.AbsolutePosition + Vector2.new(26, 24)) / s
	local rng = Random.new()
	for i = 1, coins do
		local coin = Instance.new("TextLabel")
		coin.Size = UDim2.fromOffset(24, 24)
		coin.AnchorPoint = Vector2.new(0.5, 0.5)
		coin.Position = UDim2.fromOffset(start.X, start.Y)
		coin.BackgroundColor3 = Theme.tints.gold.light
		coin.Text = "$"
		coin.FontFace = Theme.fonts.display
		coin.TextSize = 15
		coin.TextColor3 = Theme.tints.gold.dark
		coin.ZIndex = 10
		coin:SetAttribute("ThemedText", true)
		coin.Parent = root
		Instance.new("UICorner", coin).CornerRadius = UDim.new(1, 0)
		local spread = start + Vector2.new(rng:NextNumber(-140, 140), rng:NextNumber(-120, 40))
		task.delay(i * 0.025, function()
			local out = TweenService:Create(coin, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
				Position = UDim2.fromOffset(spread.X, spread.Y),
			})
			out:Play()
			out.Completed:Wait()
			local fly = TweenService:Create(coin, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(finish.X, finish.Y),
				Size = UDim2.fromOffset(12, 12),
			})
			fly:Play()
			fly.Completed:Wait()
			coin:Destroy()
			Widgets.pulse(cashPanel, if i == coins then 1.12 else 1.04)
		end)
	end
	SoundController.play("SELL_COINS")
	holdCountUntil = os.clock() + COIN_FLIGHT_SECONDS
end

---------------------------------------------------------------- gem banner

local function showGem(find: { [string]: any })
	local info = GemInfo.describe(find.key)
	if not info then
		return
	end
	local shown = info.disguise or info.tier
	local tint = Theme.rarity(shown.color)
	Theme.glassGroup(banner, tint, "panel")
	bannerName.Text = string.upper(info.gemName)
	Theme.text(bannerName, 34, "display", Color3.new(1, 1, 1))
	Theme.glow(bannerName, tint)
	local parts = { shown.name }
	if info.quality ~= Config.Qualities.default then
		table.insert(parts, info.quality)
	end
	if info.size ~= Config.Sizes.default then
		table.insert(parts, info.size)
	end
	if find.oneIn and find.oneIn > 1 then
		table.insert(parts, `1 in {Format.commas(find.oneIn)}`)
	end
	if find.shattered then
		table.insert(parts, "Shattered")
	end
	bannerInfo.Text = table.concat(parts, " · ")
	bannerInfo.TextColor3 = Theme.lightText(tint)
	bannerToken += 1
	local token = bannerToken
	banner.Visible = true
	banner.GroupTransparency = 0
	Theme.pop(banner)
	task.delay(BANNER_SECONDS, function()
		if bannerToken == token then
			local fade = TweenService:Create(banner, TweenInfo.new(0.4), { GroupTransparency = 1 })
			fade:Play()
			fade.Completed:Once(function()
				if bannerToken == token then
					banner.Visible = false
				end
			end)
		end
	end)
end

---------------------------------------------------------------- selling

-- G / L1: sells at the nearest sell cart in reach, or anywhere with Remote Sell.
function HUD.sell()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		for _, point in CollectionService:GetTagged("SellPoint") do
			local prompt = point:FindFirstChildWhichIsA("ProximityPrompt", true)
			if
				prompt
				and point:IsA("BasePart")
				and (point.Position - root.Position).Magnitude <= prompt.MaxActivationDistance + 2
			then
				prompt:InputHoldBegin()
				task.delay(0.05, function()
					prompt:InputHoldEnd()
				end)
				return
			end
		end
	end
	local keys = State.stats.keys
	if keys and keys.RemoteSell then
		if Net.invoke("SellRemote") then
			return
		end
	end
	Widgets.shake(sellButton)
	SoundController.play("CANT_AFFORD")
end

function HUD.navButton(name: string): TextButton?
	return navButtons[name]
end

-- actions: { bag, book, vault, pets, skills, journal, menu } -> functions.
function HUD.start(actions: { [string]: () -> () })
	build()
	showCash()
	showBag()
	showDust()
	showPrisms()
	for name, button in navButtons do
		local fn = actions[name]
		if fn then
			button.Activated:Connect(fn)
		end
	end
	bag.Activated:Connect(actions.bag)
	sellButton.Activated:Connect(HUD.sell)
	HUD.menuButton.Activated:Connect(actions.menu)
	State.changed:Connect(function(what)
		if what == "cash" then
			-- A sale sends Sold right after the new cash; let it set the coin-flight hold first.
			task.delay(0.05, showCash)
		elseif what == "bag" then
			showBag()
		elseif what == "dust" then
			showDust()
		elseif what == "prisms" then
			showPrisms()
		end
	end)
	MiningController.onBagFull = bagFull
	Net.listen("BagFull", bagFull)
	Net.listen("Sold", function(cash: number)
		if cash > 0 then
			sellCoins(cash)
		end
	end)
	Net.listen("GemFound", showGem)
end

return HUD
