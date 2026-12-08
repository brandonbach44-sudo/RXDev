--!strict
-- The roll bar and companion buttons (docs/gdd/03-game-feel.md, Companions):
--   * ROLL_BAR: under the XP bar, fills with every break toward the next Stone Roll and names the
--     next bigger roll; it glows when 90% full
--   * ROLL_EARNED: a roll icon in its kind's colour pops from the bar, pitched by roll tier
--   * the Pets nav button (P) opens the Hatchery, with a badge for banked rolls; a geode chip
--     shows closed geodes waiting for a Geode Station
--   * hatch results play on the roll reel; an expedition coming home shows a toast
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
local Theme = require(script.Parent.Theme)
local HUD = require(script.Parent.HUD)

local RollHUD = {}

local KIND_COLORS: { [string]: Color3 } = {
	Stone = Color3.fromRGB(160, 150, 140),
	Iron = Color3.fromRGB(190, 200, 210),
	Gold = Color3.fromRGB(255, 205, 60),
	Diamond = Color3.fromRGB(130, 230, 255),
	Mythic = Color3.fromRGB(255, 80, 110),
	Celestial = Color3.fromRGB(255, 240, 180),
}

local gui: Frame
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
		stroke.Color = if share >= 0.9 then Theme.tints.gold.light else Theme.tints.pink.stroke
		stroke.Transparency = if share >= 0.9 then 0 else Theme.stroke.transparency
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
	local from = Theme.toLayer("Popups", bar.AbsolutePosition + bar.AbsoluteSize / 2)
	local to = Theme.toLayer("Popups", button.AbsolutePosition + button.AbsoluteSize / 2)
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

function RollHUD.start(_openHatchery: () -> ())
	gui = Theme.layer("Popups")
	-- Top right, under the level card: the roll bar (pink, for Pets).
	bar = Widgets.panel({
		Name = "RollBar",
		Size = UDim2.fromOffset(300, 26),
		LayoutOrder = 2,
		Tint = "pink",
		ClipsDescendants = true,
	}, Theme.slot("topRight"))
	Theme.panel(bar, "pink", "chip")
	fill = Widgets.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.tints.pink.light,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
	}, bar)
	Widgets.round(fill, Theme.radius.chip)
	barText = Widgets.label("", 14, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
	}, bar)

	-- The Pets nav button carries the banked-roll badge.
	button = HUD.navButton("pets") :: TextButton
	badge = Widgets.label("0", 15, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 1, -6),
		Size = UDim2.fromOffset(26, 26),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.tints.pink.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 6,
	}, button)
	Widgets.round(badge, 13)
	geodeChip = Widgets.label("", 15, {
		Size = UDim2.fromOffset(150, 32),
		BackgroundTransparency = 0,
		BackgroundColor3 = Widgets.PANEL,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 3,
		Visible = false,
	}, Theme.slot("right"))
	Theme.panel(geodeChip, "lilac", "chip")
	toast = Widgets.label("", 18, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 196),
		Size = UDim2.fromOffset(460, 36),
		BackgroundTransparency = 0,
		BackgroundColor3 = Widgets.PANEL,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, gui)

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
