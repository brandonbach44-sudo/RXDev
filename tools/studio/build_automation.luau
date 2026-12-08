--!nocheck
-- Milestone 6 placeholders, run once in Studio's Edit data model (Studio MCP execute_luau).
-- World content lives in the cloud-saved place, not git; this script is kept so they can be
-- rebuilt the same way. Running it again replaces what it built.
--
-- Builds:
--   Cave<N>.Camp.DroneBay (every cave build_caves.luau has made): a drone bay console with 2 plot pads beside the camp,
--     tagged "DroneBay" with a Cave attribute and a ProximityPrompt (AutomationService)
--   GemPlaza.GeodeStation: a geode cracking table, tagged "GeodeStation" with a ProximityPrompt
--     (GeodeService)
-- Everything it makes is tagged "M6Build" so a rerun can clear it first.

local CollectionService = game:GetService("CollectionService")

local BUILD_TAG = "M6Build"
local World = workspace.World

for _, old in CollectionService:GetTagged(BUILD_TAG) do
	old:Destroy()
end

local function part(parent, name, size, cframe, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	CollectionService:AddTag(p, BUILD_TAG)
	return p
end

local function prompt(parent, action, object)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

local function sign(parent, position, text, color)
	local board = part(parent, "Sign", Vector3.new(6, 1.6, 0.3), CFrame.new(position), Color3.fromRGB(70, 50, 30), Enum.Material.WoodPlanks)
	board.CanCollide = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	return board
end

-- Drone bays: a console and two plot pads, a few studs from each camp's arrival pad,
-- on the far side of the lift rope (-X) from the sell cart (+X).
for id = 1, 12 do
	local caveFolder = World.Caves:FindFirstChild(`Cave{id}`)
	local camp = caveFolder and caveFolder:FindFirstChild("Camp")
	if not (camp and camp:FindFirstChild("Arrival")) then
		continue
	end
	local arrival = camp.Arrival.Position
	local base = Vector3.new(arrival.X, arrival.Y - 0.5, arrival.Z) + Vector3.new(-15, 0, 0)
	local console = part(camp, "DroneBay", Vector3.new(3, 3.5, 2), CFrame.new(base + Vector3.new(0, 1.75, 0)), Color3.fromRGB(70, 90, 110), Enum.Material.DiamondPlate)
	console:SetAttribute("Cave", id)
	CollectionService:AddTag(console, "DroneBay")
	prompt(console, "Open", "Drone Bay").KeyboardKeyCode = Enum.KeyCode.E
	part(camp, "DroneScreen", Vector3.new(2.4, 1.4, 0.2), CFrame.new(base + Vector3.new(0, 3.2, 1.05)), Color3.fromRGB(120, 220, 255), Enum.Material.Neon).CanCollide = false
	for plot = 1, 2 do
		local pad = part(camp, `DronePad{plot}`, Vector3.new(4, 0.4, 4), CFrame.new(base + Vector3.new(-3.5 - (plot - 1) * 5, 0.2, 0)), Color3.fromRGB(90, 90, 100), Enum.Material.Metal)
		pad.CanCollide = false
		part(camp, `DronePadRing{plot}`, Vector3.new(0.2, 3.6, 3.6), pad.CFrame * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(255, 200, 60), Enum.Material.Neon, Enum.PartType.Cylinder).CanCollide = false
	end
	sign(camp, base + Vector3.new(-6, 4.5, 0), "DRONE BAY", Color3.fromRGB(150, 220, 255))
end

-- The Geode Station in Gem Plaza, near the Forge.
local plaza = World.GemPlaza
local table_ = part(plaza, "GeodeStation", Vector3.new(6, 3, 4), CFrame.new(-14, 1.5, 40), Color3.fromRGB(90, 70, 110), Enum.Material.Slate)
CollectionService:AddTag(table_, "GeodeStation")
prompt(table_, "Crack geodes", "Geode Station").KeyboardKeyCode = Enum.KeyCode.E
part(plaza, "GeodeDisplay", Vector3.new(2.2, 2.2, 2.2), CFrame.new(-14, 4.1, 40), Color3.fromRGB(180, 130, 255), Enum.Material.Glass, Enum.PartType.Ball).CanCollide = false
sign(plaza, Vector3.new(-14, 6.5, 37.6), "GEODES", Color3.fromRGB(200, 170, 255))

return `drone bays: {#CollectionService:GetTagged("DroneBay")}, geode stations: {#CollectionService:GetTagged("GeodeStation")}`
