--!strict
-- HUD for exploration (milestone 8):
--   * Ping button (and the F key) with its cooldown: Prospector's Ping.
--   * Cave meters, shown only where they apply: heat and cold (with the slow), luck mushroom
--     stacks and time left, the dragon's wake meter, tide, haunted lanterns, gravity, and perfect
--     heartbeats in a row with a beat pulse.
--   * Banners: Mimic caught, Golden Mimic announcements, meteors falling, the dragon stirring,
--     a minecart ride; and a countdown while a Journal challenge runs.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local ExplorationController = require(script.Parent.Parent.Controllers.ExplorationController)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local State = require(script.Parent.Parent.Controllers.State)
local Widgets = require(script.Parent.Widgets)

local X = Config.Exploration
local player = Players.LocalPlayer

local ExplorationHUD = {}

local gui: ScreenGui
local pingButton: TextButton
local meters: Frame
local rows: { [string]: TextLabel } = {}
local banner: Frame
local bannerText: TextLabel
local challengeLabel: TextLabel
local pingReadyAt = 0
local challengeEnds: number? = nil

local function cooldown(): number
	return X.ping.cooldown - (State.stats.pingCooldown or 0)
end

local function showBanner(text: string, color: Color3?, seconds: number?)
	bannerText.Text = text
	bannerText.TextColor3 = color or Widgets.TEXT
	banner.Visible = true
	banner.Position = UDim2.new(0.5, 0, 0, 104)
	TweenService:Create(banner, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 120) })
		:Play()
	local shown = bannerText.Text
	task.delay(seconds or 3, function()
		if bannerText.Text == shown then
			banner.Visible = false
		end
	end)
end
ExplorationHUD.banner = showBanner

local function bar(value: number): string
	local filled = math.floor(math.clamp(value, 0, 1) * 10 + 0.5)
	return string.rep("■", filled) .. string.rep("□", 10 - filled)
end

local function setRow(name: string, text: string?, color: Color3?)
	local row = rows[name]
	if not row then
		row = Widgets.label("", 15, {
			Size = UDim2.new(1, 0, 0, 20),
			TextStrokeTransparency = 0.3,
			LayoutOrder = #meters:GetChildren(),
		}, meters)
		rows[name] = row
	end
	row.Visible = text ~= nil
	row.Text = text or ""
	row.TextColor3 = color or Widgets.TEXT
end

local function refresh()
	local m = ExplorationController.mechanics
	setRow(
		"heat",
		if (m.heat or 0) > 0.01 then `Heat {bar(m.heat)}  -{math.floor((m.slow or 0) * 100 + 0.5)}%` else nil,
		Color3.fromRGB(255, 140, 70)
	)
	setRow(
		"cold",
		if (m.cold or 0) > 0.01 then `Cold {bar(m.cold)}  -{math.floor((m.slow or 0) * 100 + 0.5)}%` else nil,
		Color3.fromRGB(150, 210, 255)
	)
	setRow(
		"mushrooms",
		if (m.stacks or 0) > 0
			then `Mushrooms x{m.stacks}  +{math.floor(m.stacks * X.mushroom.luck * 100 + 0.5)}% luck`
			else nil,
		Color3.fromRGB(150, 255, 190)
	)
	setRow("wake", if m.wake ~= nil then `Dragon {bar(m.wake)}` else nil, Color3.fromRGB(255, 205, 60))
	setRow(
		"tide",
		if m.highTide ~= nil then (if m.highTide then "High tide: veins flooded" else "Low tide: veins open") else nil,
		Color3.fromRGB(120, 200, 255)
	)
	setRow("haunted", if m.haunted then "Haunted lanterns!" else nil, Color3.fromRGB(120, 255, 150))
	setRow("gravity", if m.upsideDown then "Gravity flipped" else nil, Color3.fromRGB(200, 140, 255))
	setRow("heart", if m.perfect ~= nil then `Heartbeats in time: {m.perfect}` else nil, Color3.fromRGB(255, 90, 110))
	meters.Visible = false
	for _, row in rows do
		if row.Visible then
			meters.Visible = true
		end
	end
end

local function pressPing()
	if os.clock() < pingReadyAt then
		return
	end
	pingReadyAt = os.clock() + cooldown()
	local marks, reason = ExplorationController.ping()
	if not marks then
		if reason ~= "cooldown" then
			pingReadyAt = 0
		end
		SoundController.play("CANT_AFFORD")
		return
	end
	local found = #marks.sparkles + #marks.veins + #marks.pockets
	if #marks.pockets > 0 then
		showBanner(`Ping: a hidden pocket nearby!`, Color3.fromRGB(255, 200, 120))
	elseif found == 0 then
		showBanner("Ping: nothing special nearby", Widgets.MUTED, 2)
	end
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "Exploration",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))

	pingButton = Widgets.button("Ping", Color3.fromRGB(120, 220, 255), {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -170),
		Size = UDim2.fromOffset(72, Widgets.MIN_TAP + 6),
	}, gui)
	pingButton.Activated:Connect(pressPing)

	meters = Widgets.panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 180),
		Size = UDim2.fromOffset(240, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0.25,
		Visible = false,
	}, gui)
	Widgets.pad(meters, 6)
	Widgets.list(meters, 2)

	banner = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 120),
		Size = UDim2.fromOffset(380, 40),
		Visible = false,
	}, gui)
	bannerText = Widgets.label("", 18, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextScaled = true,
	}, banner)
	Widgets.pad(banner, 6)

	challengeLabel = Widgets.label("", 26, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 166),
		Size = UDim2.fromOffset(300, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.2,
		TextColor3 = Widgets.GOLD,
		Visible = false,
	}, gui)
end

function ExplorationHUD.start()
	build()
	ExplorationController.changed:Connect(function(what)
		if what == "state" then
			refresh()
		elseif what == "meteors" then
			showBanner("Meteors are falling! Fresh rocks nearby", Color3.fromRGB(255, 170, 90))
		elseif what == "roar" then
			showBanner("The dragon stirs... mine quietly!", Color3.fromRGB(255, 90, 60), 4)
		elseif what == "minecart" then
			showBanner("All aboard!", Color3.fromRGB(220, 180, 120), 2)
		elseif what == "beat" then
			local row = rows.heart
			if row and row.Visible then
				row.TextTransparency = 0
				TweenService:Create(row, TweenInfo.new(0.5), { TextTransparency = 0.4 }):Play()
			end
		end
	end)
	Net.listen("MimicCaught", function(_id: number, golden: boolean, shards: number)
		SoundController.play("MIMIC_CAUGHT")
		showBanner(
			`Caught! {if golden then "Golden Mimic" else "Mimic"} (+{shards} Mimic Shard{if shards > 1 then "s" else ""})`,
			if golden then Widgets.GOLD else Color3.fromRGB(255, 140, 210)
		)
	end)
	Net.listen("Announcement", function(text: string, color: Color3?)
		showBanner(text, color, 5)
	end)
	Net.listen("ChallengeState", function(id: string, endsAt: number?, seconds: number?)
		local discovery = Config.Journal.byId[id]
		challengeEnds = endsAt
		if endsAt then
			SoundController.play("CHALLENGE")
			showBanner(`Challenge: {discovery and discovery.name or ""}! Reach the flag`, Widgets.GOLD)
		elseif seconds then
			SoundController.play("CHALLENGE", { pitch = 1.2 })
			showBanner(`Challenge done in {seconds} s!`, Widgets.GOOD, 4)
		else
			showBanner("Out of time! Try again", Widgets.BAD)
		end
	end)
	task.spawn(function()
		while true do
			local left = pingReadyAt - os.clock()
			pingButton.Text = if left > 0 then `{math.ceil(left)}s` else "Ping"
			pingButton.AutoButtonColor = left <= 0
			pingButton.BackgroundColor3 = if left > 0 then Widgets.PANEL_LIGHT else Color3.fromRGB(120, 220, 255)
			if challengeEnds then
				local remaining = challengeEnds - workspace:GetServerTimeNow()
				challengeLabel.Visible = remaining > 0
				challengeLabel.Text = string.format("%.1f s", math.max(0, remaining))
			else
				challengeLabel.Visible = false
			end
			task.wait(0.1)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.F then
			pressPing()
		end
	end)
end

return ExplorationHUD
