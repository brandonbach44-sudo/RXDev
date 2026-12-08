--!strict
-- The progress strip: level badge and XP bar, Gem Dust and Prisms (always shown), the
-- Auto-Swing toggle (once bought), the Auto-Miner toggle with its mode button (once bought)
-- and the Invite Friends button; under the bag, the Book, Vault
-- and Home buttons (Leave while inside a Vault). Built in code in its own ScreenGui so the
-- Studio-built HUD (cash and bag) stays untouched.
-- Effects: DUST_GAIN and PRISM_GAIN (the counter pulses), AUTO_TOGGLE (button lights),
-- BOOK_PAGE (the book button flips a page on a new book page).
-- PC keys: B opens the Book, V the Vault, H goes Home (or leaves a Vault).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local SoundController = require(Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

local ProgressHUD = {} :: { [string]: any }

local player = Players.LocalPlayer
local PHONE_MAX_HEIGHT = 500

local gui: ScreenGui
local strip: Frame
local levelBadge: TextLabel
local xpFill: Frame
local xpText: TextLabel
local dustLabel: TextLabel
local dustFrame: Frame
local prismLabel: TextLabel
local prismFrame: Frame
local bookButton: TextButton
local homeButton: TextButton
local shownPrisms = -1
local autoButton: TextButton
local inviteButton: TextButton
local shownDust = -1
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
	TweenService:Create(xpFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(share, 1) }):Play()
	xpText.Text = if State.level >= Config.Levels.cap
		then "MAX"
		else `{Format.short(State.xp)} / {Format.short(need)} XP`
end

local function showDust()
	if shownDust >= 0 and State.dust > shownDust then
		Widgets.pulse(dustFrame, 1.15)
		SoundController.play("DUST_GAIN", { volume = 0.6 })
	end
	shownDust = State.dust
	dustLabel.Text = Format.short(State.dust)
end

local function showPrisms()
	if shownPrisms >= 0 and State.prisms > shownPrisms then
		Widgets.pulse(prismFrame, 1.15)
		SoundController.play("PRISM_GAIN", { volume = 0.7 })
	end
	shownPrisms = State.prisms
	prismLabel.Text = Format.short(State.prisms)
end

-- BOOK_PAGE: the book button flips like a turning page.
local function flipBook()
	SoundController.play("BOOK_PAGE")
	local scale = bookButton:FindFirstChildOfClass("UIScale") or Widgets.new("UIScale", {}, bookButton)
	TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 0.2 }):Play()
	task.delay(0.12, function()
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end)
end

local function showWhere()
	homeButton.Text = if State.inVaultOf then "Leave" else "Home"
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

local function invite()
	local ok, canInvite = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	if ok and canInvite then
		pcall(SocialService.PromptGameInvite, SocialService, player)
	end
end

local function fitToScreen()
	local phone = workspace.CurrentCamera.ViewportSize.Y <= PHONE_MAX_HEIGHT
	local base = if phone then 0.75 else 1
	for _, frame in { strip, ProgressHUD.menu } do
		local scale = frame:FindFirstChildOfClass("UIScale") or Widgets.new("UIScale", {}, frame)
		scale:SetAttribute("Base", base)
		scale.Scale = base
	end
	-- On phones the bag panel shrinks too, so the menu moves up under it.
	ProgressHUD.menu.Position = UDim2.fromOffset(12, if phone then 54 else 76)
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "Progress",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))

	-- Top right, clear of the HUD's bag (top left) and cash (top centre): level, XP bar, Dust.
	strip = Widgets.new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(360, 72),
		BackgroundTransparency = 1,
	}, gui)
	levelBadge = Widgets.label("1", 20, {
		Size = UDim2.fromOffset(40, 40),
		BackgroundTransparency = 0,
		BackgroundColor3 = Widgets.GOLD,
		TextColor3 = Color3.fromRGB(20, 18, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, strip)
	Widgets.round(levelBadge, 20)
	Widgets.outline(levelBadge)

	local bar = Widgets.panel({
		Position = UDim2.fromOffset(46, 8),
		Size = UDim2.fromOffset(200, 24),
		BackgroundColor3 = Color3.fromRGB(20, 18, 24),
		ClipsDescendants = true,
	}, strip)
	xpFill = Widgets.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(120, 200, 255),
		BorderSizePixel = 0,
	}, bar)
	Widgets.round(xpFill)
	xpText = Widgets.label("", 14, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		ZIndex = 2,
	}, bar)

	dustFrame = Widgets.panel({
		Position = UDim2.fromOffset(254, 6),
		Size = UDim2.fromOffset(106, 28),
	}, strip)
	local dustIcon = Widgets.new("Frame", {
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Widgets.DUST,
		Rotation = 45,
		BorderSizePixel = 0,
	}, dustFrame)
	Widgets.round(dustIcon, 3)
	dustLabel = Widgets.label("0", 16, {
		Position = UDim2.fromOffset(28, 0),
		Size = UDim2.new(1, -32, 1, 0),
		TextColor3 = Widgets.DUST,
	}, dustFrame)

	prismFrame = Widgets.panel({ -- under Dust, so the strip stays clear of the cash counter
		Position = UDim2.fromOffset(254, 40),
		Size = UDim2.fromOffset(106, 28),
	}, strip)
	local prismIcon = Widgets.new("Frame", {
		Position = UDim2.fromOffset(7, 5),
		Size = UDim2.fromOffset(14, 18),
		BackgroundColor3 = Color3.fromRGB(150, 230, 255),
		BorderSizePixel = 0,
	}, prismFrame)
	Widgets.round(prismIcon, 3)
	prismLabel = Widgets.label("0", 16, {
		Position = UDim2.fromOffset(28, 0),
		Size = UDim2.new(1, -32, 1, 0),
		TextColor3 = Color3.fromRGB(150, 230, 255),
	}, prismFrame)

	-- Under the bag (top left): Book, Vault and Home.
	local menu = Widgets.new("Frame", {
		Position = UDim2.fromOffset(12, 76),
		Size = UDim2.fromOffset(3 * 78 + 12, Widgets.MIN_TAP),
		BackgroundTransparency = 1,
	}, gui)
	Widgets.list(menu, 6, true)
	bookButton =
		Widgets.button("Book", Widgets.GOLD, { Size = UDim2.fromOffset(78, Widgets.MIN_TAP), LayoutOrder = 1 }, menu)
	ProgressHUD.vaultButton = Widgets.button("Vault", Color3.fromRGB(120, 200, 255), {
		Size = UDim2.fromOffset(78, Widgets.MIN_TAP),
		LayoutOrder = 2,
	}, menu)
	homeButton = Widgets.button("Home", Widgets.PANEL_LIGHT, {
		Size = UDim2.fromOffset(78, Widgets.MIN_TAP),
		TextColor3 = Widgets.TEXT,
		LayoutOrder = 3,
	}, menu)
	ProgressHUD.menu = menu

	-- Right side, above the mobile jump button: Auto-Swing and Invite.
	local column = Widgets.new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.42, 0),
		Size = UDim2.fromOffset(110, 3 * Widgets.MIN_TAP + 16),
		BackgroundTransparency = 1,
	}, gui)
	Widgets.list(column, 8)
	autoButton = Widgets.button("Auto OFF", Widgets.PANEL_LIGHT, {
		Size = UDim2.new(1, 0, 0, Widgets.MIN_TAP),
		LayoutOrder = 1,
		Visible = false,
	}, column)
	minerButton = Widgets.button("Miner OFF", Widgets.PANEL_LIGHT, {
		Size = UDim2.new(1, 0, 0, Widgets.MIN_TAP),
		LayoutOrder = 2,
		TextSize = 14,
		Visible = false,
	}, column)
	-- The mode button sits just left of the Auto-Miner toggle.
	modeButton = Widgets.button("Mode", Widgets.PANEL_LIGHT, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(-6, 0),
		Size = UDim2.fromOffset(Widgets.MIN_TAP + 12, Widgets.MIN_TAP),
		TextSize = 14,
		TextColor3 = Widgets.TEXT,
		Visible = false,
	}, minerButton)
	inviteButton = Widgets.button("Invite", Color3.fromRGB(120, 200, 255), {
		Size = UDim2.new(1, 0, 0, Widgets.MIN_TAP),
		LayoutOrder = 3,
	}, column)
end

local function goHome()
	SoundController.play("UI_CLICK")
	task.spawn(Net.invoke, if State.inVaultOf then "LeaveVault" else "GoHome")
end

-- Main wires the Book and Vault screens to their buttons and keys.
function ProgressHUD.onMenu(openBook: () -> (), openVault: () -> ())
	bookButton.Activated:Connect(openBook)
	ProgressHUD.vaultButton.Activated:Connect(openVault)
	local keys = { [Enum.KeyCode.B] = openBook, [Enum.KeyCode.V] = openVault, [Enum.KeyCode.H] = goHome }
	UserInputService.InputBegan:Connect(function(input, processed)
		local action = keys[input.KeyCode]
		if action and not processed then
			action()
		end
	end)
end

function ProgressHUD.start()
	build()
	showXP()
	showDust()
	showPrisms()
	showAuto()
	showWhere()
	homeButton.Activated:Connect(goHome)
	Net.listen("BookChanged", function(_, _, flags)
		if flags and flags.firstFind then
			flipBook()
		end
	end)
	State.changed:Connect(function(what)
		if what == "xp" then
			showXP()
		elseif what == "dust" then
			showDust()
		elseif what == "progress" then
			showAuto()
			showMiner()
		elseif what == "prisms" then
			showPrisms()
		elseif what == "where" then
			showWhere()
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
	inviteButton.Activated:Connect(function()
		SoundController.play("UI_CLICK")
		task.spawn(invite)
	end)
	fitToScreen()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitToScreen)
end

return ProgressHUD
