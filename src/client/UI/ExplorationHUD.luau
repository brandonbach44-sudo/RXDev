--!strict
-- HUD for exploration (milestone 8):
--   * Ping button (F, or Y on a gamepad) with its cooldown: Prospector's Ping, bottom right.
--   * Cave meters, shown only where they apply: heat and cold (with the slow), luck mushroom
--     stacks and time left, the dragon's wake meter, tide, haunted lanterns, gravity, and perfect
--     heartbeats in a row with a beat pulse.
--   * Banners: Mimic caught, Golden Mimic announcements, meteors falling, the dragon stirring,
--     a minecart ride; and a countdown while a Journal challenge runs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local ExplorationController = require(script.Parent.Parent.Controllers.ExplorationController)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local State = require(script.Parent.Parent.Controllers.State)
local Widgets = require(script.Parent.Widgets)
local Theme = require(script.Parent.Theme)
local Controls = require(script.Parent.Parent.Controllers.Controls)

local X = Config.Exploration

local ExplorationHUD = {}

local gui: Frame
local pingButton: TextButton
local pingText: TextLabel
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
	Theme.pop(banner)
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
	gui = Theme.layer("Popups")

	-- Bottom right, first in the row with Sell and Menu.
	pingButton = Widgets.button("", Theme.tints.cyan.light, {
		Name = "Ping",
		Size = UDim2.fromOffset(0, 56),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 1,
		Tint = "cyan",
	}, Theme.slot("bottomRight"))
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = pingButton
	Widgets.list(pingButton, 10, true).VerticalAlignment = Enum.VerticalAlignment.Center
	Controls.hint(pingButton, "ping", 30).LayoutOrder = 1
	pingText = Widgets.label("Ping", 20, {
		Size = UDim2.fromOffset(0, 56),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
	}, pingButton)

	-- Top right, under the level card and roll bar: the cave meters.
	meters = Widgets.panel({
		Name = "Meters",
		Size = UDim2.fromOffset(300, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 4,
		Visible = false,
		Tint = "clear",
	}, Theme.slot("topRight"))
	Widgets.pad(meters, 8)
	Widgets.list(meters, 2)

	banner = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 196),
		Size = UDim2.fromOffset(460, 44),
		Visible = false,
		Tint = "clear",
	}, gui)
	bannerText = Widgets.label("", 19, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextScaled = true,
	}, banner)
	Widgets.pad(banner, 8)

	challengeLabel = Widgets.label("", 30, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 248),
		Size = UDim2.fromOffset(300, 36),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.tints.gold.light,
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
			pingText.Text = if left > 0 then `Ping {math.ceil(left)}s` else "Ping"
			pingButton.BackgroundTransparency = if left > 0 then 0.45 else Theme.panelTransparency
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
	Controls.on("ping", pressPing)
end

return ExplorationHUD
