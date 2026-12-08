--!strict
-- The roll bar and companion buttons (docs/gdd/03-game-feel.md, Companions):
--   * ROLL_BAR: under the XP bar, fills with every break toward the next Stone Roll and names the
--     next bigger roll; it glows when 90% full
--   * ROLL_EARNED: a roll icon in its kind's colour pops from the bar, pitched by roll tier
--   * the Companions button (key C) opens the Hatchery, with a badge for banked rolls; a geode
--     chip shows closed geodes waiting for a Geode Station
--   * hatch results play on the roll reel; an expedition coming home shows a toast
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local SoundController = require(Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)
local RollReel = require(script.Parent.RollReel)

local RollHUD = {}

local KIND_COLORS: { [string]: Color3 } = {
	Stone = Color3.fromRGB(160, 150, 140),
	Iron = Color3.fromRGB(190, 200, 210),
	Gold = Color3.fromRGB(255, 205, 60),
	Diamond = Color3.fromRGB(130, 230, 255),
	Mythic = Color3.fromRGB(255, 80, 110),
	Celestial = Color3.fromRGB(255, 240, 180),
}

local gui: ScreenGui
local bar: Frame
local fill: Frame
local barText: TextLabel
local button: TextButton
local badge: TextLabel
local geodeChip: TextLabel
local toast: TextLabel

local function showToast(text: string)
	toast.Text = text
	toast.Visible = true
	local stamp = os.clock()
	toast:SetAttribute("At", stamp)
	task.delay(3, function()
		if toast:GetAttribute("At") == stamp then
			toast.Visible = false
		end
	end)
end

local function showBar()
	local Companions = Config.Companions
	local progress = State.rollProgress
	local first = Companions.rollEvery.Stone
	local share = (progress % first) / first
	TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(share, 1) }):Play()
	-- The next roll bigger than Stone, and how far away it is.
	local nextKind, nextLeft = "Iron", math.huge
	for _, kind in Companions.rollKinds do
		if kind ~= "Stone" then
			local every = Companions.rollEvery[kind]
			local left = every - progress % every
			if left < nextLeft then
				nextKind, nextLeft = kind, left
			end
		end
	end
	barText.Text = `Stone Roll {math.floor(share * 100)}% · {nextKind} in {Format.short(math.ceil(nextLeft))}`
	local stroke = bar:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if share >= 0.9 then Widgets.GOLD else Widgets.STROKE
	end
	local banked = 0
	for _, count in State.rollBanked do
		banked += count
	end
	badge.Visible = banked > 0
	badge.Text = tostring(banked)
end

local function showGeodes()
	local total = 0
	for _, count in State.geodes do
		total += count
	end
	geodeChip.Visible = total > 0
	geodeChip.Text = `Geodes {total}`
end

-- ROLL_EARNED: the roll icon pops out of the bar and flies to the Companions button.
local function rollEarned(kind: string)
	local index = table.find(Config.Companions.rollKinds, kind) or 1
	SoundController.play("ROLL_EARNED", { pitch = 0.9 + index * 0.08 })
	local icon = Widgets.label(string.sub(kind, 1, 1), 18, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(30, 30),
		BackgroundTransparency = 0,
		BackgroundColor3 = KIND_COLORS[kind] or Widgets.GOLD,
		TextColor3 = Color3.fromRGB(20, 18, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 10,
	}, gui)
	Widgets.round(icon, 15)
	local from = bar.AbsolutePosition + bar.AbsoluteSize / 2
	local to = button.AbsolutePosition + button.AbsoluteSize / 2
	icon.Position = UDim2.fromOffset(from.X, from.Y)
	local up = TweenService:Create(icon, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(from.X, from.Y - 40),
		Size = UDim2.fromOffset(40, 40),
	})
	up:Play()
	up.Completed:Once(function()
		local fly = TweenService:Create(icon, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(to.X, to.Y),
			Size = UDim2.fromOffset(16, 16),
		})
		fly:Play()
		fly.Completed:Once(function()
			icon:Destroy()
			Widgets.pulse(button, 1.2)
		end)
	end)
end

function RollHUD.start(openHatchery: () -> ())
	gui = Widgets.new("ScreenGui", {
		Name = "Rolls",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, Players.LocalPlayer:WaitForChild("PlayerGui"))
	-- Top right, under the XP bar.
	bar = Widgets.panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -126, 0, 52),
		Size = UDim2.fromOffset(200, 18),
		BackgroundColor3 = Color3.fromRGB(20, 18, 24),
		ClipsDescendants = true,
	}, gui)
	fill = Widgets.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(200, 150, 255),
		BorderSizePixel = 0,
	}, bar)
	Widgets.round(fill)
	barText = Widgets.label("", 12, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		ZIndex = 2,
	}, bar)

	-- Right side, under Auto and Invite: Companions, then the geode chip.
	button = Widgets.button("Companions", Color3.fromRGB(200, 150, 255), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0.42, 3 * Widgets.MIN_TAP / 2 + 20),
		Size = UDim2.fromOffset(110, Widgets.MIN_TAP),
	}, gui)
	button.TextSize = 15
	badge = Widgets.label("0", 14, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(24, 24),
		BackgroundTransparency = 0,
		BackgroundColor3 = Widgets.BAD,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 3,
	}, button)
	Widgets.round(badge, 12)
	geodeChip = Widgets.label("", 14, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0.42, 5 * Widgets.MIN_TAP / 2 + 28),
		Size = UDim2.fromOffset(110, 26),
		BackgroundTransparency = 0,
		BackgroundColor3 = Widgets.PANEL,
		TextColor3 = Color3.fromRGB(200, 170, 255),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, gui)
	Widgets.round(geodeChip, 8)
	toast = Widgets.label("", 18, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 110),
		Size = UDim2.fromOffset(420, 30),
		BackgroundTransparency = 0.2,
		BackgroundColor3 = Widgets.PANEL,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, gui)
	Widgets.round(toast, 8)

	button.Activated:Connect(openHatchery)
	showBar()
	showGeodes()
	State.changed:Connect(function(what)
		if what == "rolls" then
			showBar()
		elseif what == "geodes" then
			showGeodes()
		end
	end)
	Net.listen("RollEarned", rollEarned)
	Net.listen("Hatched", RollReel.hatch)
	Net.listen("ExpeditionHome", function(id: string)
		local companion = Config.Companions.byId[id]
		SoundController.play("EXPEDITION")
		showToast(`{if companion then companion.name else id} is home from an expedition!`)
	end)
	Net.listen("GeodeFound", function()
		SoundController.play("GEM_POP", { pitch = 0.8 })
		showToast("A closed geode! Crack it at a Geode Station.")
		Widgets.pulse(geodeChip, 1.3)
	end)
end

return RollHUD
