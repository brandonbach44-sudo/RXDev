--!strict
-- The Geode Station (a part tagged "GeodeStation"): your closed geodes by cave, with Crack 1
-- and Crack all (up to 10 at once). Cracking uses your luck right now, so the screen says when a
-- Gem Rush is on. Results play on the roll reel (GEODE_CRACK).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)
local RollReel = require(script.Parent.RollReel)

local GeodeScreen = {}

local STATION_TAG = "GeodeStation"
local CLOSE_DISTANCE = Config.Economy.standRangeStuds + 8
local REASONS = {
	far = "Walk back to the Geode Station",
	none = "No geodes from that cave",
	bag = "Your bag is full: sell first",
	unknown = "That didn't work",
}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local content: ScrollingFrame
local note: TextLabel
local openedAt: BasePart? = nil

local function kindOf(cave: number): { [string]: any }
	for _, kind in Config.Economy.geodes.kinds do
		if cave >= kind.fromCave and cave <= kind.toCave then
			return kind
		end
	end
	return Config.Economy.geodes.kinds[1]
end

local function crack(button: TextButton, cave: number, count: number)
	button.Active = false
	local ok, reason, results = Net.invoke("CrackGeode", cave, count)
	if button.Parent then
		button.Active = true
	end
	if not ok then
		Widgets.shake(button)
		SoundController.play("CANT_AFFORD")
		note.Text = REASONS[reason or "unknown"] or REASONS.unknown
		note.TextColor3 = Widgets.BAD
		return
	end
	RollReel.geode(kindOf(cave).name, results or {})
end

local function refresh()
	if not gui.Enabled then
		return
	end
	for _, child in content:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local rolls = State.stats.geodeRolls or Config.Economy.geodes.rolls
	local rush = State.rushUntil > os.time()
	note.TextColor3 = if rush then Widgets.GOLD else Widgets.MUTED
	note.Text = (if rush then "GEM RUSH is on: x2 luck on every crack!\n" else "")
		.. `Each geode gives {rolls} rolls with x{Config.Economy.geodes.luck} Gem Luck.`
	local any = false
	for _, cave in Config.Caves.list do
		local count = State.geodes[tostring(cave.id)] or 0
		if count <= 0 then
			continue
		end
		any = true
		local kind = kindOf(cave.id)
		local frame = Widgets.panel({
			Size = UDim2.new(1, -8, 0, 64),
			BackgroundColor3 = Widgets.PANEL_LIGHT,
			LayoutOrder = cave.id,
		}, content)
		local swatch = Widgets.new("Frame", {
			Position = UDim2.fromOffset(10, 12),
			Size = UDim2.fromOffset(40, 40),
			BackgroundColor3 = kind.color,
			BorderSizePixel = 0,
		}, frame)
		Widgets.round(swatch, 20)
		Widgets.label(`{kind.name} x{count}`, 18, {
			Position = UDim2.fromOffset(60, 8),
			Size = UDim2.new(1, -280, 0, 24),
		}, frame)
		Widgets.label(`From {cave.name}`, 14, {
			Position = UDim2.fromOffset(60, 32),
			Size = UDim2.new(1, -280, 0, 20),
			TextColor3 = Widgets.MUTED,
		}, frame)
		local one = Widgets.button("Crack 1", Widgets.GOLD, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -112, 0.5, 0),
			Size = UDim2.fromOffset(96, Widgets.MIN_TAP),
			TextSize = 15,
		}, frame)
		one.Activated:Connect(function()
			crack(one, cave.id, 1)
		end)
		local all = Widgets.button("Crack all", Color3.fromRGB(200, 150, 255), {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(96, Widgets.MIN_TAP),
			TextSize = 15,
		}, frame)
		all.Activated:Connect(function()
			crack(all, cave.id, math.min(count, Config.Economy.geodes.maxPerCrack))
		end)
	end
	if not any then
		Widgets.label("No geodes yet. Geode nodes are round, lumpy rocks with a purple glint.", 16, {
			Size = UDim2.new(1, -8, 0, 50),
			TextWrapped = true,
			TextColor3 = Widgets.MUTED,
		}, content)
	end
end

function GeodeScreen.open(station: BasePart)
	openedAt = station
	gui.Enabled = true
	SoundController.play("UI_CLICK")
	refresh()
	Widgets.pulse(panel, 1.05)
end

function GeodeScreen.close()
	gui.Enabled = false
	openedAt = nil
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "Geodes",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	panel = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.9, 0.8),
	}, gui)
	Widgets.new("UISizeConstraint", { MaxSize = Vector2.new(520, 420) }, panel)
	Widgets.pad(panel, 12)
	Widgets.label("Geode Station", 24, { Size = UDim2.new(1, -60, 0, 32), TextColor3 = Widgets.GOLD }, panel)
	local close = Widgets.button("X", Widgets.BAD, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 8),
	}, panel)
	close.Activated:Connect(GeodeScreen.close)
	note = Widgets.label("", 14, {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 36),
		TextWrapped = true,
		TextColor3 = Widgets.MUTED,
	}, panel)
	content = Widgets.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 76),
		Size = UDim2.new(1, 0, 1, -76),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
	}, panel)
	Widgets.list(content, 6)
end

local function hookStation(station: Instance)
	if not station:IsA("BasePart") then
		return
	end
	local function hookPrompt(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function()
				GeodeScreen.open(station)
			end)
		end
	end
	for _, child in station:GetChildren() do
		hookPrompt(child)
	end
	station.ChildAdded:Connect(hookPrompt)
end

function GeodeScreen.start()
	build()
	for _, station in CollectionService:GetTagged(STATION_TAG) do
		hookStation(station)
	end
	CollectionService:GetInstanceAddedSignal(STATION_TAG):Connect(hookStation)
	-- Auto-Crack: geodes cracked where they dropped play on the reel too.
	Net.listen("GeodesCracked", function(name: string, results: { any })
		RollReel.geode(name, results)
	end)
	State.changed:Connect(function(what)
		if what == "geodes" or what == "event" or what == "stats" then
			refresh()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local at = openedAt
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if gui.Enabled and at and root and (root.Position - at.Position).Magnitude > CLOSE_DISTANCE then
				GeodeScreen.close()
			end
		end
	end)
end

return GeodeScreen
