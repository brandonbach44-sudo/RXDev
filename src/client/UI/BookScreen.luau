--!strict
-- The collection book (docs/gdd/05-gems.md): a page for every gem, by cave. Gems not found yet
-- are silhouettes with their cave and odds; gems that only shattered are grey "Seen" pages;
-- Prized gems have a gold border. Each page shows copies found and its mastery star. Tapping a
-- page opens its fact card: tier, cave, odds at your luck, value, hardness, best copy, first
-- find, mastery progress and the gem's fact. The header shows how many pages and sets are done.
-- Placeholder layout, built in code. Fact texts are placeholders until written.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

local BookScreen = {}

local SILHOUETTE = Color3.fromRGB(40, 36, 52)
local SEEN = Color3.fromRGB(120, 118, 128)
local PRIZED = Color3.fromRGB(255, 200, 60)
local CARD = Vector2.new(96, 112)

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local grid: ScrollingFrame
local summary: TextLabel
local factCard: Frame
local caveTabs: { [number]: TextButton } = {}
local cave = 1

local function gemsOf(caveId: number): { any }
	local out = {}
	for _, gem in Config.Gems.list do
		if gem.cave == caveId then
			table.insert(out, gem)
		end
	end
	table.sort(out, function(a, b)
		local ra, rb = Config.Tiers.byId[a.tier].rank, Config.Tiers.byId[b.tier].rank
		if ra ~= rb then
			return ra < rb
		end
		return a.name < b.name
	end)
	return out
end

local function oddsText(gem: any): string
	local chance = Roll.gemChance(gem.cave, State.stats.gemLuck or 1, gem.id)
	return if chance > 0 then `1 in {Format.commas(math.floor(1 / chance + 0.5))}` else "—"
end

local function starText(found: number): string
	local count, star = Config.Collection.starsFor(found)
	return if star then `{string.rep("★", count)} {star.id}` else ""
end

local function caveSetDone(caveId: number): boolean
	return State.sets[`cave:{caveId}`] ~= nil
end

---------------------------------------------------------------- fact card

local function showFact(gem: any)
	for _, child in factCard:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local entry = State.book[gem.id]
	local found = entry and entry.found or 0
	local tier = Config.Tiers.byId[gem.tier]
	local caveName = Config.Caves.list[gem.cave].name
	Widgets.list(factCard, 4)
	local known = found > 0 or (entry and entry.seen)
	local title = if known then gem.name else "???"
	Widgets.label(
		`{tier.badge} {title}`,
		24,
		{ Size = UDim2.new(1, 0, 0, 30), TextColor3 = tier.color, LayoutOrder = 1 },
		factCard
	)
	local lines = {
		`{tier.name} · {caveName}{if gem.prized then ' · <font color="#ffc83c">PRIZED</font>' else ""}`,
		`Odds at your luck: {oddsText(gem)}`,
		`Value {Format.short(gem.value)} · Hardness {Roll.hardness(gem.id, gem.cave)}`,
	}
	if found > 0 then
		table.insert(
			lines,
			`Found {Format.commas(found)} · first on {os.date("%d %B %Y", entry.firstFoundAt or os.time())}`
		)
		local best = entry.bestKey and GemInfo.describe(entry.bestKey)
		if best then
			table.insert(lines, `Best copy: {best.name} ({Format.short(best.value)})`)
		end
		local count, star = Config.Collection.starsFor(found)
		local nextStar = Config.Collection.stars[count + 1]
		local masteryLine = if star
			then `Mastery: {star.id} (+{math.floor(star.value * 100)}% value)`
			else "Mastery: no star yet"
		if nextStar then
			masteryLine ..= ` · {Format.commas(nextStar.found - found)} more for {nextStar.id}`
		end
		table.insert(lines, masteryLine)
	elseif entry and entry.seen then
		table.insert(lines, `<font color="#b0b0b8">Seen: it shattered. A harder pickaxe keeps it.</font>`)
	else
		table.insert(lines, "Not found yet.")
	end
	table.insert(lines, `<i>{gem.look}. Fact card coming soon.</i>`)
	for i, line in lines do
		Widgets.label(line, 16, {
			Size = UDim2.new(1, 0, 0, 22),
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			TextColor3 = Widgets.TEXT,
			LayoutOrder = 1 + i,
		}, factCard)
	end
	local close = Widgets.button("Back", Widgets.PANEL_LIGHT, {
		Size = UDim2.fromOffset(120, Widgets.MIN_TAP - 6),
		TextColor3 = Widgets.TEXT,
		LayoutOrder = 99,
	}, factCard)
	close.Activated:Connect(function()
		factCard.Visible = false
	end)
	factCard.Visible = true
	SoundController.play("BOOK_PAGE")
end

---------------------------------------------------------------- grid

local function page(gem: any, order: number)
	local entry = State.book[gem.id]
	local found = entry and entry.found or 0
	local seen = found == 0 and entry ~= nil and entry.seen == true
	local tier = Config.Tiers.byId[gem.tier]
	local button = Widgets.new("TextButton", {
		Size = UDim2.fromOffset(CARD.X, CARD.Y),
		BackgroundColor3 = Widgets.PANEL_LIGHT,
		Text = "",
		AutoButtonColor = true,
		LayoutOrder = order,
	}, grid)
	Widgets.round(button, 8)
	Widgets.outline(button, if gem.prized then PRIZED else tier.color, if gem.prized then 3 else 2)
	local swatch = Widgets.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(34, 34),
		Rotation = 45,
		BackgroundColor3 = if found > 0 then gem.color elseif seen then SEEN else SILHOUETTE,
		BorderSizePixel = 0,
	}, button)
	Widgets.round(swatch, 4)
	Widgets.label(if found > 0 or seen then gem.name else "???", 13, {
		Position = UDim2.fromOffset(4, 52),
		Size = UDim2.new(1, -8, 0, 16),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, button)
	local sub = if found > 0 then `x{Format.short(found)}` elseif seen then "Seen" else oddsText(gem)
	Widgets.label(`{tier.badge} · {sub}`, 12, {
		Position = UDim2.fromOffset(4, 70),
		Size = UDim2.new(1, -8, 0, 14),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = if found > 0 then tier.color else Widgets.MUTED,
	}, button)
	Widgets.label(starText(found), 11, {
		Position = UDim2.fromOffset(4, 88),
		Size = UDim2.new(1, -8, 0, 14),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Widgets.GOLD,
	}, button)
	button.Activated:Connect(function()
		showFact(gem)
	end)
end

-- How a mutation's condition reads in the book.
local MUTATION_WHERE: { [string]: string } = {
	always = "Anywhere",
	cave5 = "Frostbite Depths, or the Frostbite enchant",
	cave4or12 = "Magma Veins or Heartstone Core, or the Ember enchant",
	cave6HighTide = "Sunken Grotto at high tide, or the Tidecaller enchant",
	bloomNodeDuringCrystalBloom = "Bloom nodes during a Crystal Bloom",
	meteorNodeDuringMeteorShowerOrCave11 = "Meteor nodes in a Meteor Shower; Skyfall Crater",
	cave8ThreeMushroomStacks = "Fungal Hollow with 3+ mushroom stacks",
	cave7HauntedLanterns = "Mineshaft haunted lanterns, or the Ghostlight charm",
	layer5 = "Depth layer 5 (layer 3+ with Archaeologist)",
	cave9WakeAbove75 = "Dragon's Hoard, wake meter above 75%",
	cave10 = "Void Rift, or the Voidcall enchant",
	perkDoubleStrike = "Double Strike capstone",
	bloodNodeDuringBloodMoonWithDarkArts = "Blood nodes in a Blood Moon, with Dark Arts",
	prismaticWithPrismPick = "Prismatic gems mined with the Prism Pick",
	ascension1 = "Ascension 1 and up",
	cave12TenPerfectHeartbeats = "Heartstone Core after 10 perfect heartbeats",
}

local function bookCard(order: number, color: Color3, outline: Color3, lines: { string }, onTap: (() -> ())?)
	local button = Widgets.new("TextButton", {
		Size = UDim2.fromOffset(CARD.X, CARD.Y),
		BackgroundColor3 = Widgets.PANEL_LIGHT,
		Text = "",
		AutoButtonColor = onTap ~= nil,
		LayoutOrder = order,
	}, grid)
	Widgets.round(button, 8)
	Widgets.outline(button, outline, 2)
	local swatch = Widgets.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(30, 30),
		Rotation = 45,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, button)
	Widgets.round(swatch, 4)
	for i, line in lines do
		Widgets.label(line, if i == 1 then 13 else 11, {
			Position = UDim2.fromOffset(4, 46 + (i - 1) * 16),
			Size = UDim2.new(1, -8, 0, 16),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = if i == 1 then Widgets.TEXT else Widgets.MUTED,
		}, button)
	end
	if onTap then
		button.Activated:Connect(onTap)
	end
end

local function showText(title: string, color: Color3, lines: { string })
	for _, child in factCard:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	Widgets.list(factCard, 4)
	Widgets.label(title, 24, { Size = UDim2.new(1, 0, 0, 30), TextColor3 = color, LayoutOrder = 1 }, factCard)
	for i, line in lines do
		Widgets.label(line, 16, {
			Size = UDim2.new(1, 0, 0, 22),
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 1 + i,
		}, factCard)
	end
	local close = Widgets.button("Back", Widgets.PANEL_LIGHT, {
		Size = UDim2.fromOffset(120, Widgets.MIN_TAP - 6),
		TextColor3 = Widgets.TEXT,
		LayoutOrder = 99,
	}, factCard)
	close.Activated:Connect(function()
		factCard.Visible = false
	end)
	factCard.Visible = true
	SoundController.play("BOOK_PAGE")
end

-- A Mutation Book page: found or not, multiplier, rarity and where it can happen.
local function mutationPage(mutation: any, order: number)
	local found = State.mutationsFound[mutation.id] ~= nil
	local spread = 0
	for _, entry in State.book do
		if entry.mutations and entry.mutations[mutation.id] then
			spread += 1
		end
	end
	local color = if found then Color3.fromRGB(200, 150, 255) else SILHOUETTE
	bookCard(order, color, if found then Color3.fromRGB(200, 150, 255) else Widgets.MUTED, {
		mutation.id,
		`x{mutation.multiplier} · {mutation.rarity}`,
		if found then `on {spread} gem{if spread == 1 then "" else "s"}` else "not found",
	}, function()
		showText(mutation.id, color, {
			`Value x{mutation.multiplier} · {mutation.rarity}`,
			`Where: {MUTATION_WHERE[mutation.rule] or mutation.rule}`,
			if found then `Found on {spread} gem{if spread == 1 then "" else "s"}.` else "Not found yet.",
			`Socket bonus: {mutation.socketBonus.stat} +{mutation.socketBonus.value} (sockets come later)`,
		})
	end)
end

-- A secret page: a dark silhouette and its riddle until found, then the real condition.
local function secretPage(secret: any, order: number)
	local found = State.secrets[secret.id] ~= nil
	local tier = Config.Tiers.byId[secret.valueClass]
	bookCard(order, if found then secret.color else SILHOUETTE, if found then tier.color else Widgets.MUTED, {
		if found then secret.name else "???",
		if found then `{tier.name} class` else "Secret",
		if found then "found" else "",
	}, function()
		showText(if found then secret.name else "???", if found then tier.color else Widgets.MUTED, {
			`"{secret.riddle}"`,
			if found then `Condition: {secret.rule}` else "Find it to learn how.",
			if found then `Chance: 1 in {Format.commas(secret.oneIn)} when the condition is met` else "",
		})
	end)
end

local function refresh()
	if not gui.Enabled then
		return
	end
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	Widgets.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(CARD.X, CARD.Y),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	if cave == 0 then
		for i, mutation in Config.Mutations.list do
			mutationPage(mutation, i)
		end
	elseif cave == -1 then
		for i, secret in Config.Secrets.list do
			secretPage(secret, i)
		end
	else
		for i, gem in gemsOf(cave) do
			page(gem, i)
		end
	end
	local total, foundCount, setCount = #Config.Gems.list, 0, 0
	for _, gem in Config.Gems.list do
		local entry = State.book[gem.id]
		if entry and entry.found > 0 then
			foundCount += 1
		end
	end
	for _ in State.sets do
		setCount += 1
	end
	local mutationCount, secretCount = 0, 0
	for _ in State.mutationsFound do
		mutationCount += 1
	end
	for _ in State.secrets do
		secretCount += 1
	end
	local caveDone = if cave == 0
		then ` · {mutationCount}/{#Config.Mutations.list} mutations`
		elseif cave == -1 then ` · {secretCount}/{#Config.Secrets.list} secrets`
		elseif caveSetDone(cave) then ' · <font color="#ffc83c">cave set done</font>'
		else ""
	summary.Text = `{foundCount}/{total} gems · {setCount} sets done{caveDone}`
	for id, button in caveTabs do
		button.BackgroundColor3 = if id == cave then Widgets.GOLD else Widgets.PANEL_LIGHT
		button.TextColor3 = if id == cave then Color3.fromRGB(20, 18, 28) else Widgets.TEXT
	end
end

function BookScreen.toggle()
	gui.Enabled = not gui.Enabled
	factCard.Visible = false
	SoundController.play("UI_CLICK")
	if gui.Enabled then
		refresh()
		Widgets.pulse(panel, 1.04)
	end
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "Book",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 6,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	panel = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.94, 0.86),
	}, gui)
	Widgets.new("UISizeConstraint", { MaxSize = Vector2.new(720, 540) }, panel)
	Widgets.pad(panel, 12)
	Widgets.label("Collection Book", 26, { Size = UDim2.new(1, -60, 0, 32), TextColor3 = Widgets.GOLD }, panel)
	summary = Widgets.label("", 15, {
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, -60, 0, 20),
		TextColor3 = Widgets.MUTED,
	}, panel)
	local close = Widgets.button("X", Widgets.BAD, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 8),
	}, panel)
	close.Activated:Connect(BookScreen.toggle)

	local tabs = Widgets.new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 56),
		Size = UDim2.new(1, 0, 0, Widgets.MIN_TAP),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 4,
	}, panel)
	Widgets.list(tabs, 6, true)
	for _, caveConfig in Config.Caves.list do
		local button = Widgets.button(tostring(caveConfig.id), Widgets.PANEL_LIGHT, {
			Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 6),
			LayoutOrder = caveConfig.id,
		}, tabs)
		button.Activated:Connect(function()
			cave = caveConfig.id
			SoundController.play("UI_CLICK")
			refresh()
		end)
		caveTabs[caveConfig.id] = button
	end
	for i, extra in { { id = 0, text = "Mutations" }, { id = -1, text = "Secrets" } } do
		local button = Widgets.button(extra.text, Widgets.PANEL_LIGHT, {
			Size = UDim2.fromOffset(104, Widgets.MIN_TAP - 6),
			LayoutOrder = 100 + i,
		}, tabs)
		button.Activated:Connect(function()
			cave = extra.id
			SoundController.play("UI_CLICK")
			refresh()
		end)
		caveTabs[extra.id] = button
	end

	grid = Widgets.new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 56 + Widgets.MIN_TAP + 6),
		Size = UDim2.new(1, 0, 1, -(56 + Widgets.MIN_TAP + 6)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
	}, panel)

	factCard = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromScale(0.86, 0.72),
		BackgroundColor3 = Widgets.PANEL_LIGHT,
		Visible = false,
		ZIndex = 5,
	}, panel)
	Widgets.pad(factCard, 14)
end

function BookScreen.start()
	build()
	State.changed:Connect(function(what)
		if what == "book" or what == "stats" or what == "secrets" then
			refresh()
		end
	end)
end

return BookScreen
