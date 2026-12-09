--!strict
-- World events and mutations on screen (docs/gdd/06-variants-and-mutations.md):
--   * the event chip at top centre (icon, name, time left) in the event's tint; when an event
--     starts, a 2-second title card (name and bonus) pops in, holds, then shrinks into the chip
--     with the event's sting (EVENT_START)
--   * Gem Rush: a gold border round the screen and "GEM RUSH x2" with its countdown (GEM_RUSH)
--   * the "Here" panel: the four luck stats, the event's bonus and Spotlight gem, then every
--     mutation possible where you stand (event-node ones marked). Hidden until asked for: it
--     shows while Q (or the right stick press) is held, or from the menu (EventHUD.toggleHere)
--   * the event board in Gem Plaza (a part named EventBoard): current and next event and every
--     cave's Spotlight gem
-- Everything is worked out from the shared UTC clock, so it matches the server and every other
-- server. Built in code; placeholder looks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Variants = require(ReplicatedStorage.Shared.Odds.Variants)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local Where = require(Controllers.Where)
local SoundController = require(Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)
local Theme = require(script.Parent.Theme)

local EventHUD = {}

local GOLD = Color3.fromRGB(255, 205, 60)
local EVENT_COLORS: { [string]: Color3 } = {
	MeteorShower = Color3.fromRGB(255, 150, 60),
	MinersFrenzy = Color3.fromRGB(120, 200, 255),
	CrystalBloom = Color3.fromRGB(255, 160, 225),
	BloodMoon = Color3.fromRGB(230, 60, 70),
}
local NODE_NAMES: { [string]: string } = { meteor = "meteor nodes", bloom = "bloom nodes", blood = "blood nodes" }

local gui: Frame
local banner: Frame
local bannerDot: Frame
local bannerTitle: TextLabel
local bannerText: TextLabel
local hereToggled = false
local hereHeld = false
local rushLabel: TextLabel
local rushBorder: Frame
local panel: Frame
local statsLabel: TextLabel
local listLabel: TextLabel
local shownIndex = -1
local shownRush = false
local lastPanel = ""

local function gemName(gemId: string?): string
	local gem = gemId and Config.Gems.byId[gemId]
	return if gem then gem.name else "—"
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- The four luck stats with the event's and Gem Rush's multipliers.
local function luckLine(now: WorldClock.Now, rush: boolean): string
	local event = now.event
	local stats = State.stats
	local gem = (stats.gemLuck or 1) * (event.gemLuck or 1) * (if rush then Config.Events.gemRush.gemLuck else 1)
	local size = (stats.sizeLuck or 1) * (event.sizeLuck or 1)
	local quality = (stats.qualityLuck or 1) * (event.qualityLuck or 1)
	local chance = Variants.mutationChance(stats.mutationChance or 0, event.mutationChance or 1)
	return `Luck x{Format.short(gem)} · Size x{Format.short(size)} · Quality x{Format.short(quality)}\nMutation 1 in {math.floor(
		1 / chance + 0.5
	)}`
end

-- Mutations possible where you stand; event-node ones are added with a note.
local function mutationLines(now: WorldClock.Now, cave: number?, layer: number?): string
	if not cave then
		return "Go into a cave to see\nits mutations."
	end
	local loadout = State.loadout
	local context: Variants.MutationContext = {
		cave = cave,
		layer = layer or 1,
		event = now.event.id,
		enchants = loadout.enchants,
		charms = loadout.charms,
		perks = loadout.perks,
		ascensions = loadout.ascensions,
	}
	local here = {}
	local ids = Variants.possibleMutations(context)
	for _, id in ids do
		here[id] = true
	end
	local lines = {}
	for _, id in ids do
		local mutation = Config.Mutations.byId[id]
		local found = if State.mutationsFound[id] then "" else " ·new"
		table.insert(lines, `{id} x{mutation.multiplier}{found}`)
	end
	local node = now.event.node
	if node then
		context.node = node
		for _, id in (Variants.possibleMutations(context)) do
			if not here[id] then
				table.insert(lines, `{id} x{Config.Mutations.byId[id].multiplier} (from {NODE_NAMES[node]})`)
			end
		end
	end
	return table.concat(lines, "\n")
end

local function fillBoard(now: WorldClock.Now)
	local plaza = workspace:FindFirstChild("World") and (workspace :: any).World:FindFirstChild("GemPlaza")
	local board = plaza and plaza:FindFirstChild("EventBoard")
	if not (board and board:IsA("BasePart")) then
		return
	end
	local surface = board:FindFirstChild("Board") :: SurfaceGui?
	if not surface then
		local made = Instance.new("SurfaceGui")
		made.Name = "Board"
		made.Face = Enum.NormalId.Front
		made.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		made.PixelsPerStud = 30
		made.LightInfluence = 0
		made.Parent = board
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
		text.Font = Enum.Font.FredokaOne
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(245, 240, 255)
		text.RichText = true
		text.Parent = made
		surface = made
	end
	local lines = {
		`<font color="#{(EVENT_COLORS[now.event.id] or GOLD):ToHex()}">{now.event.name}</font>  {clock(
			now.endsAt - os.time()
		)}`,
		now.event.banner,
		`Next: {now.nextEvent.name}`,
		"Spotlight gems:",
	}
	for _, cave in Config.Caves.list do
		if cave.id <= 3 then
			table.insert(lines, `{cave.name}: {gemName(WorldClock.spotlight(cave.id, os.time()))}`)
		end
	end
	((surface :: SurfaceGui):FindFirstChild("Text") :: TextLabel).Text = table.concat(lines, "\n")
end

-- EVENT_START: a title card with the event's name and bonus pops in, holds 2 s, then shrinks
-- into the event chip at top centre.
function EventHUD.titleCard(now: WorldClock.Now, color: Color3)
	local tint = Theme.rarity(color)
	local card = Instance.new("CanvasGroup")
	card.Name = "EventCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.38) -- below the zone-name line (ZoneHUD)
	card.Size = UDim2.fromOffset(420, 92)
	card.Parent = Theme.layer("Popups")
	Theme.glassGroup(card, tint, "panel")
	local title = Widgets.label(now.event.name, 34, {
		Position = UDim2.fromOffset(0, 10),
		Size = UDim2.new(1, 0, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
	}, card)
	Theme.text(title, 34, "display", Color3.new(1, 1, 1))
	Theme.glow(title, tint)
	Widgets.label(now.event.banner, 16, {
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.lightText(tint),
		ZIndex = 2,
	}, card)
	Theme.pop(card)
	task.delay(2, function()
		local chipAt = Theme.toLayer("Popups", banner.AbsolutePosition + banner.AbsoluteSize / 2)
		local shrink = TweenService:Create(card, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(chipAt.X, chipAt.Y),
			Size = UDim2.fromOffset(120, 30),
			GroupTransparency = 1,
		})
		shrink:Play()
		shrink.Completed:Wait()
		card:Destroy()
		Theme.pop(banner)
	end)
end

local function showHere()
	panel.Visible = hereToggled or hereHeld
end

-- The Here panel: from the menu (toggles) or while Q / the right stick press is held.
function EventHUD.toggleHere()
	hereToggled = not hereToggled
	showHere()
end

function EventHUD.holdHere(held: boolean)
	hereHeld = held
	showHere()
end

local function update()
	local now = WorldClock.at(os.time())
	local rush = os.time() < State.rushUntil
	local cave, layer = Where.now()
	local color = EVENT_COLORS[now.event.id] or GOLD

	if now.index ~= shownIndex then
		local first = shownIndex == -1
		shownIndex = now.index
		bannerDot.BackgroundColor3 = color
		Theme.panel(banner, Theme.rarity(color), "chip")
		bannerTitle.TextColor3 = Theme.lightText(Theme.rarity(color))
		if not first then -- EVENT_START: a title card, then it shrinks into the chip
			SoundController.play("EVENT_START")
			EventHUD.titleCard(now, color)
		end
	end
	bannerTitle.Text = `{now.event.name}  {clock(now.endsAt - os.time())}`
	local spotlight = if cave then `\nSpotlight: {gemName(WorldClock.spotlight(cave, os.time()))}` else ""
	bannerText.Text = `{now.event.banner}{spotlight}`

	if rush ~= shownRush then
		shownRush = rush
		rushBorder.Visible = rush
		rushLabel.Visible = rush
		if rush then -- GEM_RUSH: a gold border and the banner
			SoundController.play("GEM_RUSH")
			Widgets.pulse(rushLabel, 1.3)
		end
	end
	if rush then
		rushLabel.Text = `GEM RUSH x{Config.Events.gemRush.gemLuck} · {clock(State.rushUntil - os.time())}`
	end

	local text = luckLine(now, rush) .. bannerText.Text .. "\n\n" .. mutationLines(now, cave, layer)
	if text ~= lastPanel then
		lastPanel = text
		statsLabel.Text = luckLine(now, rush) .. "\n" .. bannerText.Text
		listLabel.Text = mutationLines(now, cave, layer)
	end
	fillBoard(now)
end

local function build()
	gui = Theme.layer("Popups")

	-- Top centre, under the gem banner's place.
	-- Top centre, under the gem banner's place: a small chip (dot, name, time left).
	banner = Widgets.panel({
		Name = "EventChip",
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		Tint = "violet",
	}, Theme.slot("topCenter"))
	Theme.panel(banner, "violet", "chip")
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromOffset(0, 30)
	content.AutomaticSize = Enum.AutomaticSize.X
	content.Parent = banner
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = content
	Widgets.list(content, 7, true).VerticalAlignment = Enum.VerticalAlignment.Center
	bannerDot = Widgets.new("Frame", {
		Name = "Icon",
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = GOLD,
		BorderSizePixel = 0,
		LayoutOrder = 1,
	}, content)
	Widgets.round(bannerDot, 6)
	bannerTitle = Widgets.label("", 14, {
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
	}, content)
	-- The event's bonus and the Spotlight gem now live in the title card and the Here panel.
	bannerText = Widgets.label("", 12, { Visible = false }, banner)
	rushLabel = Widgets.label("", 22, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 236),
		Size = UDim2.fromOffset(360, 34),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = GOLD,
		TextStrokeTransparency = 0.2,
		Visible = false,
	}, gui)
	rushBorder = Widgets.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 0,
	}, gui)
	Widgets.new("UIStroke", { Color = GOLD, Thickness = 6, Transparency = 0.2 }, rushBorder)

	-- Mutation panel: top right, under the level card and the cave meters.
	panel = Widgets.panel({
		Name = "Here",
		Size = UDim2.fromOffset(230, 60),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 5,
		Tint = "clear",
		Visible = false,
	}, Theme.slot("topRight"))
	Widgets.pad(panel, 8)
	Widgets.list(panel, 4)
	Widgets.label("Here", 15, { Size = UDim2.new(1, 0, 0, 18), TextColor3 = GOLD, LayoutOrder = 1 }, panel)
	statsLabel = Widgets.label("", 13, {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextColor3 = Widgets.MUTED,
		LayoutOrder = 2,
	}, panel)
	listLabel = Widgets.label("", 13, {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 3,
	}, panel)
end

function EventHUD.start()
	build()
	State.changed:Connect(function(what)
		if what == "event" or what == "stats" or what == "book" then
			lastPanel = ""
			update()
		end
	end)
	task.spawn(function()
		while true do
			update()
			task.wait(1)
		end
	end)
end

return EventHUD
