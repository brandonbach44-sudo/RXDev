--!strict
-- The progress strip: level badge and XP bar, Gem Dust (always shown), the Auto-Swing toggle
-- (once bought) and the Invite Friends button. Built in code in its own ScreenGui so the
-- Studio-built HUD (cash and bag) stays untouched.
-- Effects: DUST_GAIN (purple swirl into the counter), AUTO_TOGGLE (button lights, gear spins).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local SoundController = require(Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

local ProgressHUD = {}

local player = Players.LocalPlayer
local PHONE_MAX_HEIGHT = 500

local gui: ScreenGui
local strip: Frame
local levelBadge: TextLabel
local xpFill: Frame
local xpText: TextLabel
local dustLabel: TextLabel
local dustFrame: Frame
local autoButton: TextButton
local inviteButton: TextButton
local shownDust = -1
local autoOn = false
local onAutoChanged: ((boolean) -> ())? = nil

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

local function showAuto()
	local unlocked = State.progress ~= nil and State.progress.unlocks.autoSwing == true
	autoButton.Visible = unlocked
	autoButton.Text = if autoOn then "Auto ON" else "Auto OFF"
	autoButton.BackgroundColor3 = if autoOn then Widgets.GOOD else Widgets.PANEL_LIGHT
	autoButton.TextColor3 = if autoOn then Color3.fromRGB(20, 18, 28) else Widgets.TEXT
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
	local scale = strip:FindFirstChildOfClass("UIScale") or Widgets.new("UIScale", {}, strip)
	-- Scale from the top-right corner so the strip stays in its corner.
	local base = if phone then 0.75 else 1
	scale:SetAttribute("Base", base)
	scale.Scale = base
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
		Size = UDim2.fromOffset(360, 40),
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

	-- Right side, above the mobile jump button: Auto-Swing and Invite.
	local column = Widgets.new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.42, 0),
		Size = UDim2.fromOffset(110, 2 * Widgets.MIN_TAP + 8),
		BackgroundTransparency = 1,
	}, gui)
	Widgets.list(column, 8)
	autoButton = Widgets.button("Auto OFF", Widgets.PANEL_LIGHT, {
		Size = UDim2.new(1, 0, 0, Widgets.MIN_TAP),
		LayoutOrder = 1,
		Visible = false,
	}, column)
	inviteButton = Widgets.button("Invite", Color3.fromRGB(120, 200, 255), {
		Size = UDim2.new(1, 0, 0, Widgets.MIN_TAP),
		LayoutOrder = 2,
	}, column)
end

function ProgressHUD.start()
	build()
	showXP()
	showDust()
	showAuto()
	State.changed:Connect(function(what)
		if what == "xp" then
			showXP()
		elseif what == "dust" then
			showDust()
		elseif what == "progress" then
			showAuto()
		end
	end)
	autoButton.Activated:Connect(function()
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
