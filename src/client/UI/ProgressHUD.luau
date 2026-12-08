--!strict
-- The level card (top right: level ring, XP bar and count, in teal), the Auto-Swing toggle
-- (once bought) and the Auto-Miner toggle with its mode button (once bought), in the HUD's
-- right slot. Home (Leave inside a Vault) and Invite Friends live in the menu
-- (ProgressHUD.goHome, ProgressHUD.invite); H goes Home.
-- Effects: AUTO_TOGGLE (button lights), BOOK_PAGE (the Book nav button flips a page on a new
-- book page), the XP count counts up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local SoundController = require(Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)
local Theme = require(script.Parent.Theme)
local HUD = require(script.Parent.HUD)

local ProgressHUD = {} :: { [string]: any }

local player = Players.LocalPlayer

local levelBadge: TextLabel
local xpFill: Frame
local xpText: TextLabel
local autoButton: TextButton
local autoOn = false
local onAutoChanged: ((boolean) -> ())? = nil
local minerButton: TextButton
local modeButton: TextButton
local minerOn = false
local minerMode = "Nearest"
local onMinerChanged: ((string?) -> ())? = nil

local function showXP()
	local need = Config.Levels.xpToNext(State.level)
	local share = if State.level >= Config.Levels.cap then 1 else math.clamp(State.xp / need, 0, 1)
	levelBadge.Text = tostring(State.level)
	TweenService:Create(xpFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(share, 1) }):Play()
	if State.level >= Config.Levels.cap then
		xpText.Text = "MAX"
	else
		Theme.countTo(xpText, State.xp, function(v)
			return `{Format.commas(v)} / {Format.commas(need)} XP`
		end)
	end
end

-- BOOK_PAGE: the Book nav button flips like a turning page.
local function flipBook()
	SoundController.play("BOOK_PAGE")
	local bookButton = HUD.navButton("book")
	if not bookButton then
		return
	end
	local scale = bookButton:FindFirstChildOfClass("UIScale") or Widgets.new("UIScale", {}, bookButton)
	TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 0.2 }):Play()
	task.delay(0.12, function()
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end)
end

local function showAuto()
	local unlocked = State.progress ~= nil and State.progress.unlocks.autoSwing == true
	autoButton.Visible = unlocked
	autoButton.Text = if autoOn then "Auto ON" else "Auto OFF"
	autoButton.BackgroundColor3 = if autoOn then Widgets.GOOD else Widgets.PANEL_LIGHT
	autoButton.TextColor3 = if autoOn then Color3.fromRGB(20, 18, 28) else Widgets.TEXT
end

local function showMiner()
	local unlocked = State.progress ~= nil and State.progress.unlocks.autoMiner == true
	minerButton.Visible = unlocked
	modeButton.Visible = unlocked
	local name = Config.Economy.autoMiner.modeNames[minerMode] or minerMode
	minerButton.Text = if minerOn then `Miner ON\n{name}` else `Miner OFF\n{name}`
	minerButton.BackgroundColor3 = if minerOn then Widgets.GOOD else Widgets.PANEL_LIGHT
	minerButton.TextColor3 = if minerOn then Color3.fromRGB(20, 18, 28) else Widgets.TEXT
end

-- Modes the player can pick: the perk modes need their perk (milestone 7).
local function availableModes(): { string }
	local out = {}
	local perks = State.loadout.perks or {}
	for _, mode in Config.Economy.autoMiner.modes do
		local perk = Config.Economy.autoMiner.perkModes[mode]
		if not perk or (perks[perk] or 0) > 0 then
			table.insert(out, mode)
		end
	end
	return out
end

-- Asks the server to start or stop the Auto-Miner, then tells InputController.
local function setMiner(on: boolean)
	local ok = Net.invoke("SetAutoMiner", if on then minerMode else nil)
	if not ok then
		Widgets.shake(minerButton)
		SoundController.play("CANT_AFFORD")
		return
	end
	minerOn = on
	SoundController.play("AUTO_TOGGLE")
	Widgets.pulse(minerButton, 1.12)
	if on and autoOn then
		-- The Auto-Miner replaces Auto-Swing while it runs.
		autoOn = false
		showAuto()
		if onAutoChanged then
			onAutoChanged(false)
		end
	end
	showMiner()
	if onMinerChanged then
		onMinerChanged(if on then minerMode else nil)
	end
end

function ProgressHUD.onMinerChanged(fn: (string?) -> ())
	onMinerChanged = fn
end

-- Studio test hook (DevClient): what the Miner and Mode buttons do, with a chosen mode.
function ProgressHUD.pressMiner(mode: string?)
	if mode then
		minerMode = mode
	end
	setMiner(mode ~= nil)
	return minerOn
end

function ProgressHUD.autoSwing(): boolean
	return autoOn
end

-- InputController listens so it can start or stop swinging.
function ProgressHUD.onAutoChanged(fn: (boolean) -> ())
	onAutoChanged = fn
end

function ProgressHUD.invite()
	SoundController.play("UI_CLICK")
	task.spawn(function()
		local ok, canInvite = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and canInvite then
			pcall(SocialService.PromptGameInvite, SocialService, player)
		end
	end)
end

-- Home, or Leave while inside a Vault.
function ProgressHUD.goHome()
	SoundController.play("UI_CLICK")
	task.spawn(Net.invoke, if State.inVaultOf then "LeaveVault" else "GoHome")
end

function ProgressHUD.homeText(): string
	return if State.inVaultOf then "Leave Vault" else "Home"
end

local function build()
	-- Top right: the level card (teal): level ring, LEVEL, XP count and bar.
	local card = Widgets.panel({
		Name = "Level",
		Size = UDim2.fromOffset(300, 84),
		LayoutOrder = 1,
		Tint = "teal",
	}, Theme.slot("topRight"))
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0, 0.5)
	ring.Position = UDim2.new(0, 14, 0.5, 0)
	ring.Size = UDim2.fromOffset(60, 60)
	ring.BackgroundColor3 = Theme.tints.teal.dark
	ring.BackgroundTransparency = 0.2
	ring.Parent = card
	Widgets.round(ring, 30)
	Widgets.new("UIStroke", { Color = Theme.tints.teal.light, Thickness = 5 }, ring)
	Theme.icon(ring, "level", 60).ZIndex = 1
	levelBadge = Widgets.label("1", 26, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, ring)
	Theme.text(levelBadge, 26, "display")
	Widgets.label("LEVEL", 14, {
		Position = UDim2.fromOffset(88, 12),
		Size = UDim2.new(1, -100, 0, 18),
		TextColor3 = Theme.lightText(Theme.tints.teal),
	}, card)
	xpText = Widgets.label("", 19, {
		Position = UDim2.fromOffset(88, 30),
		Size = UDim2.new(1, -100, 0, 24),
	}, card)
	local bar = Widgets.panel({
		Position = UDim2.fromOffset(88, 60),
		Size = UDim2.new(1, -104, 0, 10),
		BackgroundColor3 = Color3.new(0, 0, 0),
		ClipsDescendants = true,
	}, card)
	xpFill = Widgets.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.tints.teal.light,
		BorderSizePixel = 0,
	}, bar)
	Widgets.round(xpFill, 5)

	-- Right, above the Sell and Menu buttons: Auto-Swing and the Auto-Miner with its mode.
	local right = Theme.slot("right")
	autoButton = Widgets.button("Auto OFF", Widgets.PANEL_LIGHT, {
		Size = UDim2.fromOffset(150, Widgets.MIN_TAP),
		LayoutOrder = 1,
		Visible = false,
	}, right)
	minerButton = Widgets.button("Miner OFF", Widgets.PANEL_LIGHT, {
		Size = UDim2.fromOffset(150, Widgets.MIN_TAP + 6),
		LayoutOrder = 2,
		TextSize = 15,
		Visible = false,
	}, right)
	-- The mode button sits just left of the Auto-Miner toggle.
	modeButton = Widgets.button("Mode", Widgets.PANEL_LIGHT, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(-8, 0),
		Size = UDim2.fromOffset(64, Widgets.MIN_TAP + 6),
		TextSize = 15,
		Visible = false,
	}, minerButton)
end

function ProgressHUD.start()
	build()
	showXP()
	showAuto()
	Net.listen("BookChanged", function(_, _, flags)
		if flags and flags.firstFind then
			flipBook()
		end
	end)
	State.changed:Connect(function(what)
		if what == "xp" then
			showXP()
		elseif what == "progress" then
			showAuto()
			showMiner()
		end
	end)
	local remembered = player:GetAttribute("AutoMinerMode")
	if type(remembered) == "string" and Config.Economy.autoMiner.modeNames[remembered] then
		minerMode = remembered
	end
	showMiner()
	minerButton.Activated:Connect(function()
		setMiner(not minerOn)
	end)
	modeButton.Activated:Connect(function()
		local modes = availableModes()
		local at = table.find(modes, minerMode)
		minerMode = modes[if at then at % #modes + 1 else 1]
		SoundController.play("UI_CLICK")
		if minerOn then
			setMiner(true) -- switch mode while running
		else
			showMiner()
		end
	end)
	autoButton.Activated:Connect(function()
		if minerOn then
			setMiner(false)
		end
		autoOn = not autoOn
		SoundController.play("AUTO_TOGGLE")
		Widgets.pulse(autoButton, 1.12)
		showAuto()
		if onAutoChanged then
			onAutoChanged(autoOn)
		end
	end)
end

return ProgressHUD
