--!strict
-- The drone bay in each cave camp (a part tagged "DroneBay" with a Cave attribute): that cave's
-- 2 plots, each with its drone, fuel tank and vault. Buy a drone onto an empty plot (or a
-- better one over a weaker one), fill its tank with Common gems from the bag, and collect its
-- vault into the bag. Closes when you walk away. BUY_DRONE plays on a purchase.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

local DroneScreen = {}

local BAY_TAG = "DroneBay"
local CLOSE_DISTANCE = Config.Economy.standRangeStuds + 8

local REASONS = {
	cash = "Not enough cash",
	far = "Walk back to the drone bay",
	locked = "Open that drone's cave first",
	owned = "This plot already has that drone or better",
	empty = "Nothing there yet",
	max = "The tank is full",
	gems = "No Common gems in your bag to burn",
	bag = "Your bag is full",
	unknown = "That didn't work",
}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local title: TextLabel
local content: Frame
local toast: TextLabel
local cave = 1
local openedAt: BasePart? = nil

local function showToast(text: string, color: Color3?)
	toast.Text = text
	toast.TextColor3 = color or Widgets.TEXT
	toast.Visible = true
	local stamp = os.clock()
	toast:SetAttribute("At", stamp)
	task.delay(2.2, function()
		if toast:GetAttribute("At") == stamp then
			toast.Visible = false
		end
	end)
end

local function request(button: TextButton, name: string, ...: any): boolean
	button.Active = false
	local ok, reason = Net.invoke(name, ...)
	if button.Parent then
		button.Active = true
	end
	if ok then
		return true
	end
	if button.Parent then
		Widgets.shake(button)
	end
	SoundController.play("CANT_AFFORD")
	showToast(REASONS[reason or "unknown"] or REASONS.unknown, Widgets.BAD)
	return false
end

-- The best drone this player can buy for a plot holding `current` (nil if none is better).
local function nextDrone(current: string?): any
	local currentPrice = if current then Config.Drones.byId[current].price else -1
	local best = nil
	for _, drone in Config.Drones.list do
		if drone.price > currentPrice and State.ownsCave(drone.unlockCave) then
			best = drone
		end
	end
	return best
end

local function button(parent: Instance, text: string, color: Color3, order: number): TextButton
	return Widgets.button(text, color, {
		Size = UDim2.new(1 / 3, -6, 0, Widgets.MIN_TAP),
		LayoutOrder = order,
		TextSize = 15,
	}, parent)
end

local function refresh()
	if not gui.Enabled then
		return
	end
	title.Text = `Drone Bay · {Config.Caves.list[cave].name}`
	for _, child in content:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local plots = State.drones[tostring(cave)] or {}
	for index = 1, math.max(#plots, Config.Drones.plotsPerCave + (State.stats.dronePlots or 0)) do
		local plot = plots[index] or { fuel = 0, tank = 0, stored = 0, vaultSize = 0 }
		local drone = plot.drone and Config.Drones.byId[plot.drone]
		local frame = Widgets.panel({
			Size = UDim2.new(1, 0, 0, 132),
			BackgroundColor3 = Widgets.PANEL_LIGHT,
			LayoutOrder = index,
		}, content)
		Widgets.pad(frame, 8)
		local detail = if drone
			then `Rolls every {drone.rollSeconds} s at x{drone.luck} luck\nFuel {Format.commas(plot.fuel)}/{Format.commas(
				plot.tank
			)} rolls · Vault {Format.commas(plot.stored)}/{Format.commas(plot.vaultSize)}`
			else "Empty plot"
		Widgets.label(
			`Plot {index}: {if drone then drone.name else "—"}`,
			18,
			{ Size = UDim2.new(1, 0, 0, 22) },
			frame
		)
		Widgets.label(detail, 14, {
			Position = UDim2.fromOffset(0, 24),
			Size = UDim2.new(1, 0, 0, 40),
			TextColor3 = Widgets.MUTED,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, frame)
		local actions = Widgets.new("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 1, -Widgets.MIN_TAP),
			Size = UDim2.new(1, 0, 0, Widgets.MIN_TAP),
		}, frame)
		Widgets.list(actions, 8, true)
		local offer = nextDrone(plot.drone)
		if offer then
			local affordable = State.cash >= offer.price
			local buy = button(
				actions,
				`{offer.name} ${Format.short(offer.price)}`,
				if affordable then Widgets.GOLD else Widgets.PANEL,
				1
			)
			buy.TextSize = 13
			buy.Activated:Connect(function()
				if request(buy, "BuyDrone", cave, index, offer.id) then
					SoundController.play("BUY_DRONE")
					Widgets.pulse(frame, 1.06)
				end
			end)
		end
		if drone then
			local fuel = button(actions, "Fuel", Color3.fromRGB(240, 160, 80), 2)
			fuel.Activated:Connect(function()
				if request(fuel, "FuelDrone", cave, index) then
					SoundController.play("UI_CLICK")
				end
			end)
			local collect = button(actions, "Collect", Widgets.GOOD, 3)
			collect.Activated:Connect(function()
				if request(collect, "CollectDrone", cave, index) then
					SoundController.play("GEM_COLLECT")
				end
			end)
		end
	end
	Widgets.label(
		`Drones burn 1 Common gem per {Config.Drones.rollsPerCommon} rolls and keep rolling offline at {math.floor(
			Config.Drones.offlineEfficiency * 100
		)}%.`,
		13,
		{
			Size = UDim2.new(1, 0, 0, 34),
			TextColor3 = Widgets.MUTED,
			TextWrapped = true,
			LayoutOrder = 10,
		},
		content
	)
end

function DroneScreen.open(bay: BasePart)
	local id = bay:GetAttribute("Cave")
	cave = if type(id) == "number" then id else 1
	openedAt = bay
	gui.Enabled = true
	SoundController.play("UI_CLICK")
	task.spawn(function()
		local drones = Net.invoke("GetDrones")
		if drones then
			State.drones = drones
		end
		refresh()
	end)
	refresh()
	Widgets.pulse(panel, 1.05)
end

function DroneScreen.close()
	gui.Enabled = false
	openedAt = nil
end

local function build()
	gui = Widgets.new("ScreenGui", {
		Name = "Drones",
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
	title = Widgets.label("Drone Bay", 24, { Size = UDim2.new(1, -60, 0, 32), TextColor3 = Widgets.GOLD }, panel)
	local close = Widgets.button("X", Widgets.BAD, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(Widgets.MIN_TAP, Widgets.MIN_TAP - 8),
	}, panel)
	close.Activated:Connect(DroneScreen.close)
	content = Widgets.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44 - 26),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
	}, panel)
	Widgets.list(content, 8)
	toast = Widgets.label("", 16, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, panel)
end

local function hookBay(bay: Instance)
	if not bay:IsA("BasePart") then
		return
	end
	local function hookPrompt(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function()
				DroneScreen.open(bay)
			end)
		end
	end
	for _, child in bay:GetChildren() do
		hookPrompt(child)
	end
	bay.ChildAdded:Connect(hookPrompt)
end

function DroneScreen.start()
	build()
	for _, bay in CollectionService:GetTagged(BAY_TAG) do
		hookBay(bay)
	end
	CollectionService:GetInstanceAddedSignal(BAY_TAG):Connect(hookBay)
	State.changed:Connect(function(what)
		if what == "drones" or what == "cash" then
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
				DroneScreen.close()
			end
		end
	end)
end

return DroneScreen
