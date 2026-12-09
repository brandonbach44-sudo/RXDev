--!nocheck
-- Cave 1 rebuild, step 2 (docs/gdd/08-caves.md, Cave rework): everything on top of the
-- terrain from build_cave1_quarry.luau. Run in Studio's Edit data model (Studio MCP
-- execute_luau) after that script and before build_exploration.luau and place_nodes.luau.
-- Re-running replaces what it built (tag "Cave1World").
--
--   * Area boxes: one height band per layer (each level of the pit is ~18 studs below the
--     last), so standing on a terrace puts you in its layer. Bands: rim -6..40, terrace 2
--     -24..-6, terrace 3 -42..-24, terrace 4 -60..-42, floor -100..-60.
--   * Gates on the haul road, each with a themed blocker (child parts named "Piece"): a
--     rockslide (layer 2), a wooden barricade (3), a fallen crane arm (4), a collapsed
--     scaffold (5). Cave 2's gate sits at the end of the floor tunnel, with Cave 2's Area
--     along the climb to its hall.
--   * The camp moves to the rim beside the mine entrance (from ServerStorage.Cave1Parked if
--     build_cave1_quarry parked it).
--   * The waterfall, the Crane Yard (cranes, scaffolding, the site office), mine carts and
--     rails along the haul road, crates, barrels, TNT, wheelbarrows, a drill rig, gallery
--     supports and lanterns, safety fences, signposts, rubble, bushes and trees.
-- Every prop is built from parts in the game's stylised low-poly look (docs/assets.md: no
-- free model in that style worked without scripts); one copy of each kind is kept in
-- ServerStorage.ModelLibrary. Nothing is placed on the haul road, against the rock walls
-- where rocks grow, or on spawn points.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local TAG = "Cave1World"
local Terrain = workspace.Terrain
local Caves = workspace.World.Caves
local cave1, cave2 = Caves.Cave1, Caves.Cave2
local rng = Random.new(11)

local LEVEL_Y = { 0, -18, -36, -54, -72 }

local C = {
	wood = Color3.fromRGB(160, 112, 66),
	woodDark = Color3.fromRGB(112, 78, 46),
	metal = Color3.fromRGB(98, 102, 110),
	yellow = Color3.fromRGB(240, 186, 52),
	red = Color3.fromRGB(205, 62, 46),
	rope = Color3.fromRGB(196, 168, 118),
	leaf = Color3.fromRGB(104, 170, 74),
	leaf2 = Color3.fromRGB(78, 142, 62),
	trunk = Color3.fromRGB(122, 86, 56),
	rock = Color3.fromRGB(128, 120, 110),
	rockDark = Color3.fromRGB(96, 90, 84),
	light = Color3.fromRGB(255, 192, 122),
	water = Color3.fromRGB(170, 215, 240),
	white = Color3.fromRGB(240, 236, 226),
}
local M = Enum.Material

---------------------------------------------------------------- helpers

local function tag(i)
	CollectionService:AddTag(i, TAG)
	return i
end

local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if f then
		return f
	end
	f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return tag(f)
end

local function part(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function ghost(parent, name, size, cf)
	return part(parent, name, size, cf, Color3.new(1, 1, 1), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
end

-- A beam (block) from a to b, `w` thick.
local function beam(parent, name, a, b, w, color, material, props)
	local len = (b - a).Magnitude
	return part(parent, name, Vector3.new(w, w, len), CFrame.lookAt((a + b) / 2, b), color, material, props)
end

-- A round pole from a to b.
local function pole(parent, name, a, b, d, color, material, props)
	local len = (b - a).Magnitude
	local p = part(
		parent,
		name,
		Vector3.new(len, d, d),
		CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0),
		color,
		material,
		props
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { Terrain }

-- The ground's height at (x, z), searching down from `from` (default: above the cliff top).
local function ground(x, z, from)
	local r = workspace:Raycast(Vector3.new(x, from or 60, z), Vector3.new(0, -220, 0), terrainOnly)
	return if r then r.Position.Y else nil
end

-- A model built at the origin (base centre at 0,0,0), moved to stand at `pos` facing `yaw`.
local function place(model, parent, pos, yaw)
	model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0))
	model.Parent = parent
	return model
end

local function newModel(name)
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function light(parentPart, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = C.light
	l.Range = range or 16
	l.Brightness = brightness or 1.4
	l.Shadows = true
	l.Parent = parentPart
	return l
end

local function label(board, text, size)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.6
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 236, 190)
		t.TextStrokeTransparency = 0.4
		t.Text = text
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.06, 0)
		pad.PaddingRight = UDim.new(0.06, 0)
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = t
		t.Parent = gui
		gui.Parent = board
	end
end

---------------------------------------------------------------- prop kinds
-- Each builds a model at the origin standing on y = 0, facing -Z.

local Props = {}

function Props.Barrel()
	local m = newModel("Barrel")
	local body = part(
		m,
		"Body",
		Vector3.new(3.2, 2.6, 2.6),
		CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		C.wood,
		M.Wood
	)
	body.Shape = Enum.PartType.Cylinder
	for _, y in { 0.6, 2.6 } do
		local hoop = part(
			m,
			"Hoop",
			Vector3.new(0.3, 2.75, 2.75),
			CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)),
			C.metal,
			M.Metal
		)
		hoop.Shape = Enum.PartType.Cylinder
	end
	local lid = part(
		m,
		"Lid",
		Vector3.new(0.1, 2.3, 2.3),
		CFrame.new(0, 3.22, 0) * CFrame.Angles(0, 0, math.rad(90)),
		C.woodDark,
		M.Wood
	)
	lid.Shape = Enum.PartType.Cylinder
	return m
end

function Props.Crate()
	local m = newModel("Crate")
	part(m, "Box", Vector3.new(3, 3, 3), CFrame.new(0, 1.5, 0), C.wood, M.WoodPlanks)
	for _, s in { -1, 1 } do
		part(m, "Edge", Vector3.new(3.1, 0.35, 0.35), CFrame.new(0, 1.5 + s * 1.35, -1.4), C.woodDark, M.Wood)
		part(m, "Edge", Vector3.new(3.1, 0.35, 0.35), CFrame.new(0, 1.5 + s * 1.35, 1.4), C.woodDark, M.Wood)
	end
	part(
		m,
		"Brace",
		Vector3.new(0.35, 4, 0.2),
		CFrame.new(0, 1.5, -1.55) * CFrame.Angles(0, 0, math.rad(45)),
		C.woodDark,
		M.Wood
	)
	return m
end

function Props.TNTCrate()
	local m = newModel("TNTCrate")
	part(m, "Box", Vector3.new(3.2, 2.2, 2.4), CFrame.new(0, 1.1, 0), C.woodDark, M.WoodPlanks)
	local band = part(m, "Band", Vector3.new(3.25, 0.8, 2.45), CFrame.new(0, 1.2, 0), C.red, M.SmoothPlastic)
	label(band, "TNT")
	for i = -1, 1 do
		local stick = part(
			m,
			"Stick",
			Vector3.new(2, 0.6, 0.6),
			CFrame.new(i * 0.7, 2.45, 0) * CFrame.Angles(0, math.rad(90), 0),
			C.red,
			M.SmoothPlastic
		)
		stick.Shape = Enum.PartType.Cylinder
	end
	part(m, "Fuse", Vector3.new(0.12, 0.8, 0.12), CFrame.new(0, 2.95, 0.4) * CFrame.Angles(0.5, 0, 0), C.rope, M.Fabric)
	return m
end

function Props.Wheelbarrow()
	local m = newModel("Wheelbarrow")
	part(
		m,
		"Tray",
		Vector3.new(2.6, 1.2, 3.6),
		CFrame.new(0, 1.9, 0) * CFrame.Angles(math.rad(-6), 0, 0),
		C.metal,
		M.Metal
	)
	part(m, "Load", Vector3.new(2.2, 0.6, 3), CFrame.new(0, 2.55, 0), C.rock, M.Slate)
	local wheel = part(m, "Wheel", Vector3.new(0.5, 1.6, 1.6), CFrame.new(0, 0.8, -2.2), C.woodDark, M.Wood)
	wheel.Shape = Enum.PartType.Cylinder
	for _, x in { -1, 1 } do
		beam(m, "Handle", Vector3.new(x * 0.9, 1.4, -2.2), Vector3.new(x * 1.1, 2.4, 3.4), 0.3, C.wood, M.Wood)
		beam(m, "Leg", Vector3.new(x * 0.9, 1.4, 1.4), Vector3.new(x * 0.9, 0, 1.6), 0.3, C.wood, M.Wood)
	end
	return m
end

function Props.MineCart(loaded)
	local m = newModel("MineCart")
	part(m, "Body", Vector3.new(3.4, 2.4, 5), CFrame.new(0, 2.1, 0), C.metal, M.CorrodedMetal)
	part(m, "Rim", Vector3.new(3.7, 0.35, 5.3), CFrame.new(0, 3.35, 0), C.woodDark, M.Wood)
	for _, x in { -1, 1 } do
		for _, z in { -1.6, 1.6 } do
			local w = part(
				m,
				"Wheel",
				Vector3.new(0.4, 1.2, 1.2),
				CFrame.new(x * 1.6, 0.6, z),
				Color3.fromRGB(60, 60, 66),
				M.Metal
			)
			w.Shape = Enum.PartType.Cylinder
		end
	end
	if loaded ~= false then
		for _ = 1, 5 do
			local s = rng:NextNumber(0.9, 1.5)
			local ore = part(
				m,
				"Ore",
				Vector3.new(s, s, s),
				CFrame.new(rng:NextNumber(-0.9, 0.9), 3.4, rng:NextNumber(-1.6, 1.6))
					* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
				C.rock,
				M.Slate
			)
			ore.Shape = Enum.PartType.Ball
		end
	end
	return m
end

function Props.Lantern()
	local m = newModel("Lantern")
	part(m, "Cap", Vector3.new(1, 0.3, 1), CFrame.new(0, 1.55, 0), C.metal, M.Metal)
	part(m, "Base", Vector3.new(1, 0.25, 1), CFrame.new(0, 0.125, 0), C.metal, M.Metal)
	local glow = part(m, "Glow", Vector3.new(0.7, 1.15, 0.7), CFrame.new(0, 0.85, 0), C.light, M.Neon)
	light(glow)
	part(m, "Ring", Vector3.new(0.2, 0.5, 0.2), CFrame.new(0, 1.9, 0), C.metal, M.Metal)
	return m
end

function Props.LanternPost()
	local m = newModel("LanternPost")
	part(m, "Post", Vector3.new(0.6, 7, 0.6), CFrame.new(0, 3.5, 0), C.woodDark, M.Wood)
	part(m, "Arm", Vector3.new(0.4, 0.4, 2), CFrame.new(0, 6.8, -0.8), C.woodDark, M.Wood)
	local lamp = Props.Lantern()
	lamp:PivotTo(CFrame.new(0, 4.9, -1.6))
	lamp.Parent = m
	return m
end

function Props.Support(width, height)
	width, height = width or 8, height or 8.6
	local m = newModel("Support")
	for _, x in { -1, 1 } do
		part(
			m,
			"Post",
			Vector3.new(0.8, height, 0.8),
			CFrame.new(x * (width / 2 - 0.5), height / 2, 0),
			C.woodDark,
			M.Wood
		)
	end
	part(m, "Header", Vector3.new(width, 0.9, 1), CFrame.new(0, height - 0.45, 0), C.woodDark, M.Wood)
	for _, x in { -1, 1 } do
		beam(
			m,
			"Brace",
			Vector3.new(x * (width / 2 - 0.5), height - 2, 0),
			Vector3.new(x * (width / 2 - 2), height - 0.6, 0),
			0.4,
			C.woodDark,
			M.Wood
		)
	end
	return m
end

function Props.Signpost(text)
	local m = newModel("Signpost")
	part(m, "Post", Vector3.new(0.6, 5.5, 0.6), CFrame.new(0, 2.75, 0), C.woodDark, M.Wood)
	local board = part(m, "Board", Vector3.new(6, 1.8, 0.3), CFrame.new(0, 4.6, -0.3), C.wood, M.WoodPlanks)
	label(board, text or "")
	return m
end

function Props.Bush(scale)
	scale = scale or 1
	local m = newModel("Bush")
	for i = 1, 3 do
		local s = rng:NextNumber(2.2, 3.4) * scale
		local b = part(
			m,
			"Leaves",
			Vector3.new(s, s * 0.8, s),
			CFrame.new(rng:NextNumber(-1, 1) * scale, s * 0.35, rng:NextNumber(-1, 1) * scale),
			if i == 2 then C.leaf2 else C.leaf,
			M.Grass,
			{ CanCollide = false }
		)
		b.Shape = Enum.PartType.Ball
	end
	return m
end

function Props.Tree(scale)
	scale = scale or 1
	local m = newModel("Tree")
	local h = 6 * scale
	local trunk = part(
		m,
		"Trunk",
		Vector3.new(h, 1.2 * scale, 1.2 * scale),
		CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		C.trunk,
		M.Wood
	)
	trunk.Shape = Enum.PartType.Cylinder
	for i, s in { 6.5, 5, 3.4 } do
		local ball = part(
			m,
			"Leaves",
			Vector3.new(s, s * 0.85, s) * scale,
			CFrame.new(rng:NextNumber(-0.4, 0.4) * scale, h + (i - 1) * 2.1 * scale, rng:NextNumber(-0.4, 0.4) * scale),
			if i == 2 then C.leaf2 else C.leaf,
			M.Grass
		)
		ball.Shape = Enum.PartType.Ball
	end
	return m
end

function Props.Rubble(radius)
	radius = radius or 3
	local m = newModel("Rubble")
	for _ = 1, math.floor(radius * 3) do
		local s = rng:NextNumber(0.8, 2.2)
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(0, radius)
		part(
			m,
			"Rock",
			Vector3.new(s, s * rng:NextNumber(0.5, 0.9), s * rng:NextNumber(0.7, 1.2)),
			CFrame.new(math.cos(a) * r, s * 0.3 * (1 - r / radius) + 0.2, math.sin(a) * r)
				* CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6), rng:NextNumber(-0.5, 0.5)),
			if rng:NextNumber() < 0.5 then C.rock else C.rockDark,
			M.Slate,
			{ CanCollide = false }
		)
	end
	return m
end

-- A scaffold frame: w x d footprint, `levels` decks `step` apart. Decks are optional.
function Props.Scaffold(w, d, levels, step, decks)
	local m = newModel("Scaffold")
	local h = levels * step
	for _, x in { -w / 2, w / 2 } do
		for _, z in { -d / 2, d / 2 } do
			pole(m, "Pole", Vector3.new(x, 0, z), Vector3.new(x, h + 3, z), 0.45, C.metal, M.Metal)
		end
	end
	for l = 1, levels do
		local y = l * step
		for _, z in { -d / 2, d / 2 } do
			pole(m, "Ledger", Vector3.new(-w / 2, y, z), Vector3.new(w / 2, y, z), 0.35, C.metal, M.Metal)
		end
		for _, x in { -w / 2, w / 2 } do
			pole(m, "Ledger", Vector3.new(x, y, -d / 2), Vector3.new(x, y, d / 2), 0.35, C.metal, M.Metal)
		end
		pole(m, "Brace", Vector3.new(-w / 2, y - step, -d / 2), Vector3.new(w / 2, y, -d / 2), 0.25, C.metal, M.Metal)
		if decks and decks[l] then
			part(m, "Deck", Vector3.new(w, 0.4, d), CFrame.new(0, y + 0.2, 0), C.wood, M.WoodPlanks)
		end
	end
	return m
end

-- A lattice crane: tower `h` tall, jib `jib` long toward -Z, counter-jib and weight behind,
-- a cab on the tower's -Z face at `cabY` (open to -Z, a door on the +X side), a cable to a
-- hook `drop` below the jib's tip.
function Props.Crane(h, jib, drop, cabY)
	local m = newModel("Crane")
	local s = 2
	for _, x in { -s, s } do
		for _, z in { -s, s } do
			beam(m, "Mast", Vector3.new(x, 0, z), Vector3.new(x, h, z), 0.5, C.yellow, M.Metal)
		end
	end
	for y = 4, h, 4 do
		for i, a in { { -s, -s, s, -s }, { s, -s, s, s }, { s, s, -s, s }, { -s, s, -s, -s } } do
			beam(m, "Lattice", Vector3.new(a[1], y, a[2]), Vector3.new(a[3], y, a[4]), 0.3, C.yellow, M.Metal)
			if i % 2 == y % 8 / 4 then
				beam(m, "Lattice", Vector3.new(a[1], y - 4, a[2]), Vector3.new(a[3], y, a[4]), 0.25, C.yellow, M.Metal)
			end
		end
	end
	part(m, "Base", Vector3.new(6, 1, 6), CFrame.new(0, 0.5, 0), C.metal, M.Concrete)
	part(m, "Slew", Vector3.new(5, 1.2, 5), CFrame.new(0, h + 0.6, 0), C.metal, M.Metal)
	-- Jib toward -Z.
	for _, x in { -0.9, 0.9 } do
		beam(m, "Jib", Vector3.new(x, h + 1.2, 1), Vector3.new(x, h + 1.2, -jib), 0.35, C.yellow, M.Metal)
	end
	beam(m, "Jib", Vector3.new(0, h + 3.2, 1), Vector3.new(0, h + 1.6, -jib), 0.35, C.yellow, M.Metal)
	for z = 0, jib - 3, 3 do
		beam(
			m,
			"Lattice",
			Vector3.new(-0.9, h + 1.2, -z),
			Vector3.new(0, h + 3.2 - z / jib * 1.6, -z - 1.5),
			0.2,
			C.yellow,
			M.Metal
		)
		beam(
			m,
			"Lattice",
			Vector3.new(0.9, h + 1.2, -z),
			Vector3.new(0, h + 3.2 - z / jib * 1.6, -z - 1.5),
			0.2,
			C.yellow,
			M.Metal
		)
	end
	-- Counter-jib and its weight.
	beam(m, "CounterJib", Vector3.new(0, h + 1.2, 1), Vector3.new(0, h + 1.2, jib * 0.4), 0.6, C.yellow, M.Metal)
	part(m, "Counterweight", Vector3.new(3, 2.4, 2.4), CFrame.new(0, h + 0.2, jib * 0.4 - 1), C.metal, M.Concrete)
	part(m, "Peak", Vector3.new(0.6, 4, 0.6), CFrame.new(0, h + 3, 0), C.yellow, M.Metal)
	beam(m, "Tie", Vector3.new(0, h + 5, 0), Vector3.new(0, h + 1.6, -jib * 0.7), 0.15, C.metal, M.Metal)
	beam(m, "Tie", Vector3.new(0, h + 5, 0), Vector3.new(0, h + 1.2, jib * 0.4), 0.15, C.metal, M.Metal)
	-- Cable and hook.
	local tip = Vector3.new(0, h + 1, -jib + 1.5)
	part(m, "Trolley", Vector3.new(2, 0.6, 1.2), CFrame.new(tip + Vector3.new(0, 0.2, 0)), C.metal, M.Metal)
	beam(m, "Cable", tip, tip - Vector3.new(0, drop, 0), 0.12, Color3.fromRGB(50, 50, 55), M.Metal)
	local hookAt = tip - Vector3.new(0, drop, 0)
	part(m, "HookBlock", Vector3.new(1.2, 1.4, 0.8), CFrame.new(hookAt + Vector3.new(0, -0.6, 0)), C.yellow, M.Metal)
	part(m, "Hook", Vector3.new(0.35, 1.2, 0.35), CFrame.new(hookAt + Vector3.new(0, -1.8, 0)), C.metal, M.Metal)
	part(m, "HookCurl", Vector3.new(0.35, 0.35, 1), CFrame.new(hookAt + Vector3.new(0, -2.35, -0.35)), C.metal, M.Metal)
	m:SetAttribute("HookOffset", hookAt + Vector3.new(0, -2.4, -0.7))
	-- The cab.
	if cabY then
		local cab = newModel("Cab")
		local cz = -s - 2.2
		part(cab, "Floor", Vector3.new(6, 0.5, 4.4), CFrame.new(0, cabY - 0.25, cz), C.metal, M.Metal)
		part(cab, "Roof", Vector3.new(6.4, 0.5, 4.8), CFrame.new(0, cabY + 5.25, cz), C.yellow, M.Metal)
		part(cab, "Back", Vector3.new(6, 5, 0.3), CFrame.new(0, cabY + 2.5, -s - 0.15), C.yellow, M.Metal)
		part(cab, "Front", Vector3.new(6, 1.6, 0.3), CFrame.new(0, cabY + 0.8, cz - 2.05), C.yellow, M.Metal)
		part(
			cab,
			"Window",
			Vector3.new(6, 3.2, 0.15),
			CFrame.new(0, cabY + 3.2, cz - 2.05),
			Color3.fromRGB(170, 210, 230),
			M.Glass,
			{ Transparency = 0.6 }
		)
		part(cab, "Side", Vector3.new(0.3, 5, 4.4), CFrame.new(3, cabY + 2.5, cz), C.yellow, M.Metal)
		part(cab, "SideLow", Vector3.new(0.3, 1.2, 4.4), CFrame.new(-3, cabY + 0.6, cz), C.yellow, M.Metal) -- the door side (-X)
		part(cab, "Seat", Vector3.new(1.6, 1, 1.6), CFrame.new(-1.2, cabY + 0.5, cz + 0.6), C.woodDark, M.Fabric)
		part(cab, "Levers", Vector3.new(2, 1.2, 0.6), CFrame.new(0.6, cabY + 1.4, cz - 1.5), C.metal, M.Metal)
		cab.Parent = m
		m:SetAttribute("CabOffset", Vector3.new(0, cabY + 2.5, cz))
	end
	return m
end

function Props.DrillRig()
	local m = newModel("DrillRig")
	part(m, "Skid", Vector3.new(6, 0.8, 7), CFrame.new(0, 0.4, 0), C.metal, M.DiamondPlate)
	part(m, "Engine", Vector3.new(3.4, 2.6, 2.6), CFrame.new(-1, 2.1, 2), C.yellow, M.Metal)
	part(m, "Exhaust", Vector3.new(0.5, 2, 0.5), CFrame.new(-2.2, 4, 2.6), C.metal, M.Metal)
	local top = Vector3.new(0.8, 11, -1.2)
	for _, foot in { Vector3.new(-2.2, 0.8, -3), Vector3.new(2.6, 0.8, -3), Vector3.new(0.8, 0.8, 1.2) } do
		beam(m, "Leg", foot, top, 0.45, C.yellow, M.Metal)
	end
	part(m, "Head", Vector3.new(1.6, 1.6, 1.6), CFrame.new(top), C.metal, M.Metal)
	pole(
		m,
		"Drill",
		top - Vector3.new(0, 1, 0),
		Vector3.new(0.8, -1.5, -1.2),
		0.6,
		Color3.fromRGB(150, 150, 158),
		M.Metal
	)
	beam(m, "Hose", Vector3.new(-1, 2.8, 0.7), top - Vector3.new(0, 2, -0.2), 0.3, Color3.fromRGB(40, 40, 44), M.Rubber)
	return m
end

function Props.SiteOffice()
	local m = newModel("SiteOffice")
	local W, D, H = 12, 9, 8
	part(m, "Floor", Vector3.new(W, 1, D), CFrame.new(0, 0.5, 0), C.woodDark, M.WoodPlanks)
	part(m, "WallBack", Vector3.new(W, H, 0.6), CFrame.new(0, H / 2 + 1, D / 2 - 0.3), C.wood, M.WoodPlanks)
	part(m, "WallLeft", Vector3.new(0.6, H, D), CFrame.new(-W / 2 + 0.3, H / 2 + 1, 0), C.wood, M.WoodPlanks)
	part(m, "WallRight", Vector3.new(0.6, H, D), CFrame.new(W / 2 - 0.3, H / 2 + 1, 0), C.wood, M.WoodPlanks)
	-- Front (-Z): a door gap and a window.
	part(m, "FrontL", Vector3.new(3, H, 0.6), CFrame.new(-W / 2 + 1.5, H / 2 + 1, -D / 2 + 0.3), C.wood, M.WoodPlanks)
	part(m, "FrontR", Vector3.new(4.5, H, 0.6), CFrame.new(W / 2 - 2.25, H / 2 + 1, -D / 2 + 0.3), C.wood, M.WoodPlanks)
	part(m, "FrontTop", Vector3.new(4.5, 2, 0.6), CFrame.new(-W / 2 + 5.25, H, -D / 2 + 0.3), C.wood, M.WoodPlanks)
	part(
		m,
		"Window",
		Vector3.new(3, 2, 0.2),
		CFrame.new(W / 2 - 2.25, H / 2 + 2, -D / 2 - 0.05),
		Color3.fromRGB(170, 210, 230),
		M.Glass,
		{ Transparency = 0.5 }
	)
	part(
		m,
		"Roof",
		Vector3.new(W + 2, 0.6, D + 2.4),
		CFrame.new(0, H + 1.6, 0) * CFrame.Angles(math.rad(-8), 0, 0),
		C.red,
		M.CorrodedMetal
	)
	part(m, "Desk", Vector3.new(4, 2.4, 2), CFrame.new(2.5, 2.2, 2.6), C.woodDark, M.Wood)
	part(m, "Plans", Vector3.new(2.4, 0.05, 1.6), CFrame.new(2.5, 3.43, 2.6), C.white, M.SmoothPlastic)
	for i = 1, 3 do
		part(
			m,
			"Step",
			Vector3.new(4, 0.5, 1),
			CFrame.new(-W / 2 + 5.25, 1 - i * 0.33, -D / 2 - 0.5 - (i - 1)),
			C.woodDark,
			M.WoodPlanks
		)
	end
	local sign = part(m, "Sign", Vector3.new(7, 1.6, 0.3), CFrame.new(0, H + 0.3, -D / 2 - 0.5), C.wood, M.WoodPlanks)
	label(sign, "SITE OFFICE")
	local lampAt = part(m, "Lamp", Vector3.new(0.8, 0.8, 0.8), CFrame.new(0, H - 0.2, 0), C.light, M.Neon)
	light(lampAt, 14, 1)
	return m
end

-- A new Model's pivot is the centre of its bounding box; every prop above is built standing on
-- y = 0 at the origin, so pin its pivot there and `place` stands it on the ground.
for kind, build in Props do
	Props[kind] = function(...)
		local m = build(...)
		m.WorldPivot = CFrame.identity
		return m
	end
end

---------------------------------------------------------------- start: clear and fetch

for _, old in CollectionService:GetTagged(TAG) do
	if old.Parent then
		old:Destroy()
	end
end
for _, name in { "Area", "Gate" } do
	for _, c in cave1:GetChildren() do
		if c.Name == name and c:IsA("BasePart") then
			c:Destroy()
		end
	end
end

local dressing = folder(cave1, "Dressing")
local library = ServerStorage:FindFirstChild("ModelLibrary")
local LIB_FOLDERS = {
	Barrel = "Crates & Barrels",
	Crate = "Crates & Barrels",
	TNTCrate = "Crates & Barrels",
	Wheelbarrow = "Tools & Machinery",
	DrillRig = "Tools & Machinery",
	Crane = "Tools & Machinery",
	MineCart = "Carts & Rails",
	Lantern = "Lights",
	LanternPost = "Lights",
	Support = "Supports & Structures",
	Scaffold = "Supports & Structures",
	SiteOffice = "Supports & Structures",
	Signpost = "Misc",
	Rubble = "Plants & Nature",
	Bush = "Plants & Nature",
	Tree = "Plants & Nature",
}
local saved = {}
-- Builds a prop and keeps the first of each kind in ModelLibrary.
local function make(kind, ...)
	local m = Props[kind](...)
	if library and not saved[kind] then
		saved[kind] = true
		local into = library:FindFirstChild(LIB_FOLDERS[kind] or "Misc") or library
		local old = into:FindFirstChild(m.Name)
		if old then
			old:Destroy()
		end
		local copy = m:Clone()
		copy.Parent = into
		tag(copy)
	end
	return m
end

-- Puts a prop on the ground at (x, z).
local function put(kind, parent, x, z, yaw, ...)
	local y = ground(x, z)
	if not y then
		return nil
	end
	return place(make(kind, ...), parent, Vector3.new(x, y - 0.1, z), yaw or rng:NextNumber(0, math.pi * 2))
end

---------------------------------------------------------------- Area boxes

local W, X0 = 356, 0
local function area(parent, y0, y1, z0, z1, x0, x1)
	x0, x1 = x0 or -W / 2, x1 or W / 2
	local a = ghost(
		parent,
		"Area",
		Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	)
	tag(a)
	return a
end
local BANDS = { { -6, 40 }, { -24, -6 }, { -42, -24 }, { -60, -42 }, { -100, -60 } }
local ZMAIN = { 77, 257.2 }
for l, band in BANDS do
	local holder = if l == 1 then cave1 else folder(cave1, `Layer{l}`)
	area(holder, band[1], band[2], ZMAIN[1], ZMAIN[2])
	if l == 1 then
		area(holder, band[1], band[2], ZMAIN[2], 316) -- the north rim and its pocket
	elseif l == 2 then
		area(holder, band[1], band[2], ZMAIN[2], 300) -- terrace 2's north side
	elseif l == 3 then
		area(holder, band[1], band[2], ZMAIN[2], 290)
	end
end
task.wait()

---------------------------------------------------------------- gates

local function piece(g, size, cf, color, material, shape)
	local p = part(g, "Piece", size, cf, color, material, { CanCollide = false, CanQuery = false, CanTouch = false })
	if shape then
		p.Shape = shape
	end
	return p
end

local BLOCKERS = {}

function BLOCKERS.rockslide(g, base, w, height)
	for _ = 1, 24 do
		local x = rng:NextNumber(-w / 2 + 0.5, w / 2 - 0.5)
		local top = height * (1 - 0.45 * (math.abs(x) / (w / 2)) ^ 2)
		local s = rng:NextNumber(1.8, 4)
		piece(
			g,
			Vector3.new(s, s * rng:NextNumber(0.6, 1), s * rng:NextNumber(0.7, 1.2)),
			base
				* CFrame.new(x, rng:NextNumber(s / 2, math.max(top - s / 2, s / 2)), rng:NextNumber(-1.5, 1.5))
				* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)),
			if rng:NextNumber() < 0.5 then C.rock else Color3.fromRGB(196, 170, 120),
			M.Slate
		)
	end
	for _, x in { -w / 4, w / 5 } do
		piece(g, Vector3.new(4.5, 4.5, 4.5), base * CFrame.new(x, 2, 0.5), C.rockDark, M.Slate, Enum.PartType.Ball)
	end
end

function BLOCKERS.barricade(g, base, w, height)
	for _, x in { -w / 2 + 0.6, 0, w / 2 - 0.6 } do
		piece(g, Vector3.new(0.8, height + 0.6, 0.8), base * CFrame.new(x, (height + 0.6) / 2, 0), C.woodDark, M.Wood)
	end
	for i = 1, 3 do
		piece(
			g,
			Vector3.new(w - 0.4, 0.9, 0.35),
			base * CFrame.new(0, i * height / 3.3, -0.55) * CFrame.Angles(0, 0, rng:NextNumber(-0.06, 0.06)),
			C.wood,
			M.WoodPlanks
		)
	end
	for _, s in { 1, -1 } do
		piece(
			g,
			Vector3.new(w * 0.55, 0.7, 0.3),
			base * CFrame.new(s * w / 4, height / 2, -0.9) * CFrame.Angles(0, 0, s * 0.55),
			C.wood,
			M.WoodPlanks
		)
	end
	local sign =
		piece(g, Vector3.new(4.5, 1.6, 0.2), base * CFrame.new(0, height * 0.62, -1.15), C.yellow, M.SmoothPlastic)
	label(sign, "KEEP OUT")
	piece(g, Vector3.new(0.9, 1.4, 0.9), base * CFrame.new(w / 2 + 0.6, 0.7, -1.5), C.red, M.SmoothPlastic) -- a cone
end

function BLOCKERS.craneArm(g, base, w, height)
	local len = w * 1.25
	local arm = base * CFrame.new(0, height * 0.45, 0) * CFrame.Angles(0, math.rad(14), math.rad(-12))
	for _, o in { Vector3.new(0, 0.9, 0.8), Vector3.new(0, 0.9, -0.8), Vector3.new(0, -0.9, 0) } do
		piece(g, Vector3.new(len, 0.35, 0.35), arm * CFrame.new(o), C.yellow, M.Metal)
	end
	for x = -len / 2 + 1, len / 2 - 1, 1.6 do
		piece(g, Vector3.new(0.2, 2.1, 0.2), arm * CFrame.new(x, 0, 0.8) * CFrame.Angles(0, 0, 0.6), C.yellow, M.Metal)
		piece(
			g,
			Vector3.new(0.2, 2.1, 0.2),
			arm * CFrame.new(x, 0, -0.8) * CFrame.Angles(0, 0, -0.6),
			C.yellow,
			M.Metal
		)
	end
	piece(
		g,
		Vector3.new(1.4, 1.6, 1),
		base * CFrame.new(w / 2 - 2, 0.8, -2) * CFrame.Angles(0.3, 0.8, 0.2),
		C.yellow,
		M.Metal
	)
	for _ = 1, 8 do
		local s = rng:NextNumber(1, 2.2)
		piece(
			g,
			Vector3.new(s, s * 0.7, s),
			base
				* CFrame.new(rng:NextNumber(-w / 2, w / 2), s * 0.3, rng:NextNumber(-1.5, 1.5))
				* CFrame.Angles(0, rng:NextNumber(0, 6), 0.3),
			C.rock,
			M.Slate
		)
	end
end

function BLOCKERS.scaffold(g, base, w, height)
	for _ = 1, 7 do
		local x = rng:NextNumber(-w / 2 + 1, w / 2 - 1)
		local tilt = rng:NextNumber(-1.1, 1.1)
		local p = piece(
			g,
			Vector3.new(height * 1.3, 0.45, 0.45),
			base
				* CFrame.new(x, height * 0.45, rng:NextNumber(-1, 1))
				* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 3), tilt + math.rad(90)),
			C.metal,
			M.Metal,
			Enum.PartType.Cylinder
		)
		p.Size = Vector3.new(rng:NextNumber(height * 0.9, height * 1.4), 0.45, 0.45)
	end
	for _ = 1, 5 do
		piece(
			g,
			Vector3.new(rng:NextNumber(5, 8), 0.4, 1.6),
			base
				* CFrame.new(
					rng:NextNumber(-w / 3, w / 3),
					rng:NextNumber(0.6, height * 0.8),
					rng:NextNumber(-1.2, 1.2)
				)
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.7, 0.7)),
			C.wood,
			M.WoodPlanks
		)
	end
end

local function gate(parent, at, dir, w, h, style, blockerH)
	local pos = at + Vector3.new(0, h / 2 - 1, 0)
	local g = part(
		parent,
		"Gate",
		Vector3.new(w, h, 1.5),
		CFrame.lookAt(pos, pos + dir),
		Color3.fromRGB(150, 110, 60),
		M.SmoothPlastic,
		{ Transparency = 1 }
	)
	tag(g)
	local base = g.CFrame * CFrame.new(0, -h / 2 + 1, 0)
	BLOCKERS[style](g, base, w, blockerH)
	g:SetAttribute("LabelHeight", -h / 2 + 1 + blockerH + 2.5)
	return g
end

-- Each gate stands 4 studs down its ramp, across the road.
local roadY = function(top, bottom, from, to, at)
	return top + (bottom - top) * (at - from) / (to - from)
end
gate(
	folder(cave1, "Layer2"),
	Vector3.new(44, roadY(0, -18, 40, 110, 44), 108),
	Vector3.new(1, 0, 0),
	15,
	16,
	"rockslide",
	6
)
gate(
	folder(cave1, "Layer3"),
	Vector3.new(101, roadY(-18, -36, 150, 220, 154), 154),
	Vector3.new(0, 0, 1),
	15,
	16,
	"barricade",
	5.5
)
gate(
	folder(cave1, "Layer4"),
	Vector3.new(46, roadY(-36, -54, 50, -20, 46), 231),
	Vector3.new(-1, 0, 0),
	15,
	16,
	"craneArm",
	5
)
gate(
	folder(cave1, "Layer5"),
	Vector3.new(-37, roadY(-54, -72, 214, 154, 210), 210),
	Vector3.new(0, 0, -1),
	15,
	16,
	"scaffold",
	6
)

-- Cave 2: its gate at the end of the floor tunnel, and its Area up the climb to the hall.
local c2gate = gate(cave2, Vector3.new(-14, -71, 258), Vector3.new(0, 0, 1), 15, 14, "rockslide", 6)
c2gate.Name = "Gate"
do
	local a, b = Vector3.new(-14, -72, 259), Vector3.new(-14, -38, 336.5)
	local mid = (a + b) / 2
	local box =
		ghost(cave2, "Area", Vector3.new(16, 16, (b - a).Magnitude), CFrame.lookAt(mid, b) * CFrame.new(0, 8, 0))
	tag(box)
end
task.wait()

---------------------------------------------------------------- the camp, on the rim

-- The seam between Gem Plaza's ground slab (it ends at z 70, top y 0) and the rim: solid
-- ground up to the plaza's level, so nobody drops into the gap on the way in.
Terrain:FillBlock(CFrame.new(0, -7, 74), Vector3.new(200, 14, 12), M.Ground)
Terrain:FillBlock(CFrame.new(0, -0.5, 74), Vector3.new(200, 1, 12), M.Grass)

do
	local parked = ServerStorage:FindFirstChild("Cave1Parked")
	local camp = cave1:FindFirstChild("Camp") or (parked and parked:FindFirstChild("Camp"))
	if camp then
		local arrival = camp:FindFirstChild("Arrival")
		-- Its floor was 0.5 under the Arrival part's centre; the new floor is y = 0.
		local oldFloor = arrival.Position - Vector3.new(0, arrival.Size.Y / 2, 0)
		local delta = Vector3.new(-35, 0, 86) - Vector3.new(oldFloor.X, oldFloor.Y, oldFloor.Z)
		if delta.Magnitude > 0.5 then
			Terrain:FillBlock(CFrame.new(-40, 7, 88), Vector3.new(48, 14, 18), M.Air)
			Terrain:FillBlock(CFrame.new(-40, -2, 88), Vector3.new(48, 4, 18), M.Ground)
			for _, d in camp:GetDescendants() do
				if d:IsA("BasePart") then
					d.CFrame = d.CFrame + delta
				end
			end
		end
		camp.Parent = cave1
	end
end

---------------------------------------------------------------- the haul road: rails and carts

local RAMPS = {
	{ axis = "x", from = 40, to = 110, rail = 104, top = 0, bottom = -18 },
	{ axis = "z", from = 150, to = 220, rail = 105, top = -18, bottom = -36 },
	{ axis = "x", from = 50, to = -20, rail = 235, top = -36, bottom = -54 },
	{ axis = "z", from = 214, to = 154, rail = -41, top = -54, bottom = -72 },
}
local rails = folder(dressing, "Rails")
local function railLine(a, b)
	-- Two rails and sleepers from a to b (floor points), just above the ground.
	local dir = (b - a).Unit
	local side = dir:Cross(Vector3.yAxis).Unit
	local lift = Vector3.new(0, 0.25, 0)
	for _, s in { -1, 1 } do
		beam(
			rails,
			"Rail",
			a + side * s * 1.4 + lift * 2,
			b + side * s * 1.4 + lift * 2,
			0.25,
			Color3.fromRGB(110, 110, 118),
			M.Metal,
			{ CanCollide = false }
		)
	end
	local len = (b - a).Magnitude
	for d = 1, len, 2.5 do
		local p = a + dir * d
		part(
			rails,
			"Sleeper",
			Vector3.new(3.8, 0.25, 0.8),
			CFrame.lookAt(p + lift, p + lift + side) * CFrame.Angles(0, math.rad(90), 0),
			C.woodDark,
			M.Wood,
			{ CanCollide = false }
		)
	end
end
for _, r in RAMPS do
	local function at(t)
		local along = r.from + (r.to - r.from) * t
		local y = r.top + (r.bottom - r.top) * t
		return if r.axis == "x" then Vector3.new(along, y, r.rail) else Vector3.new(r.rail, y, along)
	end
	railLine(at(-0.08), at(1.08))
end
-- Sidings off the road with parked carts.
local carts = folder(dressing, "Carts")
local function siding(a, b, cartAt, yaw)
	local ga, gb = ground(a.X, a.Z), ground(b.X, b.Z)
	if ga and gb then
		railLine(Vector3.new(a.X, ga, a.Z), Vector3.new(b.X, gb, b.Z))
	end
	if cartAt then
		put("MineCart", carts, cartAt.X, cartAt.Z, yaw)
	end
end
siding(Vector3.new(128, 0, 104), Vector3.new(136, 0, 128), Vector3.new(132, 0, 114), math.rad(-18))
siding(Vector3.new(0, 0, 196), Vector3.new(0, 0, 214), Vector3.new(0, 0, 205), 0)
siding(Vector3.new(74, 0, 249), Vector3.new(90, 0, 249), Vector3.new(82, 0, 249), math.rad(90))
do -- a cart tipped over on the floor, ore spilled
	local y = ground(30, 178)
	if y then
		local cart = make("MineCart", false)
		cart:PivotTo(CFrame.new(30, y + 1.6, 178) * CFrame.Angles(0, 0.6, math.rad(100)))
		cart.Parent = carts
		place(make("Rubble", 2.2), carts, Vector3.new(27, y, 176), 0)
	end
end
task.wait()

---------------------------------------------------------------- the Crane Yard (west rim)

local yard = folder(dressing, "CraneYard")
local CRANE = Vector3.new(-152, 0, 172)
local SCAFFOLD = Vector3.new(-154, 0, 150)
do
	local gy = ground(CRANE.X, CRANE.Z)
	local crane = make("Crane", 30, 20, 24, 22)
	-- Jib toward +X (into the pit): the model's -Z turns to +X.
	place(crane, yard, Vector3.new(CRANE.X, gy, CRANE.Z), math.rad(-90))
	crane.Name = "BigCrane"
	-- Where the hook and the cab ended up (exploration reads these).
	local pivot = crane:GetPivot()
	local hook = pivot:PointToWorldSpace(crane:GetAttribute("HookOffset"))
	local cab = pivot:PointToWorldSpace(crane:GetAttribute("CabOffset"))
	local marks = cave1:FindFirstChild("QuarryMarks")
	if marks then
		for _, name in { "CraneHook", "CraneCab", "ScaffoldTower" } do
			local old = marks:FindFirstChild(name)
			if old then
				old:Destroy()
			end
		end
		tag(ghost(marks, "CraneHook", Vector3.one, CFrame.new(hook)))
		tag(ghost(marks, "CraneCab", Vector3.new(6, 5, 4.4), CFrame.new(cab) * pivot.Rotation))
		local sy = ground(SCAFFOLD.X, SCAFFOLD.Z)
		tag(ghost(marks, "ScaffoldTower", Vector3.one, CFrame.new(SCAFFOLD.X, sy, SCAFFOLD.Z)))
		-- A plank walkway from the scaffold's top (the challenge finish) to the cab's door.
		local fromP = Vector3.new(SCAFFOLD.X + 2, sy + 22.2, SCAFFOLD.Z + 2.5)
		local cabFloor = cab - Vector3.new(0, 2.5, 0)
		local toP = Vector3.new(cabFloor.X, cabFloor.Y - 0.2, cabFloor.Z - 3.4)
		local mid = (fromP + toP) / 2
		local len = (toP - fromP).Magnitude
		part(yard, "Walkway", Vector3.new(3, 0.4, len), CFrame.lookAt(mid, toP), C.wood, M.WoodPlanks)
		for _, s in { -1.5, 1.5 } do
			local side = CFrame.lookAt(mid, toP) * CFrame.new(s, 1.4, 0)
			part(yard, "Rail", Vector3.new(0.2, 0.2, len), side, C.rope, M.Fabric, { CanCollide = false })
		end
	end
	-- The scaffolding around the challenge tower (exploration adds the steps and the finish).
	local sy = ground(SCAFFOLD.X, SCAFFOLD.Z)
	place(make("Scaffold", 13, 13, 4, 5.5, nil), yard, Vector3.new(SCAFFOLD.X, sy, SCAFFOLD.Z), 0)
	-- The duck's perch: a short plank out on the scaffold's west side, half way up.
	part(
		yard,
		"DuckPerch",
		Vector3.new(3, 0.4, 2),
		CFrame.new(SCAFFOLD.X - 7.5, sy + 11.2, SCAFFOLD.Z + 2),
		C.wood,
		M.WoodPlanks
	)
	if marks then
		local old = marks:FindFirstChild("DuckPerch")
		if old then
			old:Destroy()
		end
		tag(ghost(marks, "DuckPerch", Vector3.one, CFrame.new(SCAFFOLD.X - 7.5, sy + 11.4, SCAFFOLD.Z + 2)))
	end
	-- The site office, its door toward the pit.
	local office = put("SiteOffice", yard, -156, 112, math.rad(-90))
	if marks and office then
		local old = marks:FindFirstChild("SiteOffice")
		if old then
			old:Destroy()
		end
		tag(ghost(marks, "SiteOffice", Vector3.one, office:GetPivot() * CFrame.new(-2.5, 1, 2)))
	end
	-- A second crane on the north rim, its hook over terrace 2.
	local ny = ground(100, 283)
	place(make("Crane", 22, 16, 14, nil), yard, Vector3.new(100, ny, 283), 0).Name = "NorthCrane"
	put("Signpost", yard, -146, 160, math.rad(-90), "CRANE YARD")
	-- Stores around the yard.
	for _, p in { { -147, 122 }, { -150, 196 }, { -158, 206 }, { -150, 232 }, { -157, 252 } } do
		put("Crate", yard, p[1], p[2])
		put("Barrel", yard, p[1] + 3.5, p[2] + rng:NextNumber(-2, 2))
		if rng:NextNumber() < 0.6 then
			put("Crate", yard, p[1] - 1, p[2] + 3.4)
		end
	end
	put("Wheelbarrow", yard, -146, 204)
	put("LanternPost", yard, -145, 140, math.rad(-90))
	put("LanternPost", yard, -145, 188, math.rad(-90))
end
task.wait()

---------------------------------------------------------------- terraces, floor and galleries

local site = folder(dressing, "Site")
-- Blasting supplies by the gallery mouths (not in them), wheelbarrows, the drill rig.
for _, p in { { -130, 128 }, { 68, 208 }, { -68, 178 }, { -100, 184 } } do
	put("TNTCrate", site, p[1], p[2])
	put("Barrel", site, p[1] + 3, p[2] - 2)
end
put("Crate", site, 132, 162)
put("Crate", site, 134, 166)
put("Barrel", site, 131, 200)
put("Wheelbarrow", site, 128, 136)
put("Wheelbarrow", site, 12, 206)
put("DrillRig", site, -4, 162, math.rad(30))
put("Crate", site, 2, 156)
-- Rubble at the rockfall heaps, around the collapse and the boulders.
for _, p in
	{
		{ -134, 175, 3 },
		{ -92, 236, 3 },
		{ 60, 150, 2.5 },
		{ 30, 212, 3 },
		{ 124, 245, 3 },
		{ -150, 255, 3 },
		{ -92, 138, 4 },
		{ -86, 132, 3 },
		{ 22, 170, 2 },
		{ -16, 180, 2 },
	}
do
	put("Rubble", site, p[1], p[2], 0, p[3])
end

-- Signposts and lanterns where the road reaches each level.
for _, s in
	{
		{ 48, 90, "HAUL ROAD", 0 },
		{ 127, 122, "TERRACE 2", math.rad(90) },
		{ 62, 249, "TERRACE 3", math.rad(180) },
		{ -48, 226, "TERRACE 4", math.rad(-90) },
		{ -16, 146, "QUARRY FLOOR", math.rad(180) },
	}
do
	put("Signpost", site, s[1], s[2], s[4], s[3])
	put("LanternPost", site, s[1] + 3, s[2] + 1.5, s[4])
end

-- The plank bridge over the collapse on terrace 3's west side.
do
	local bridge = folder(dressing, "Bridge")
	local x = -92
	local za, zb = 124, 152
	local ya, yb = ground(x, za, -20), ground(x, zb, -20)
	if ya and yb then
		local a, b = Vector3.new(x, ya + 0.3, za), Vector3.new(x, yb + 0.3, zb)
		local dir = (b - a).Unit
		local len = (b - a).Magnitude
		for d = 0.5, len, 1.1 do
			local p = a + dir * d + Vector3.new(0, math.sin(d / len * math.pi) * -1.2, 0)
			part(
				bridge,
				"Plank",
				Vector3.new(4.5, 0.35, 0.95),
				CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, rng:NextNumber(-0.04, 0.04)),
				C.wood,
				M.WoodPlanks
			)
		end
		for _, s in { -2.4, 2.4 } do
			for _, e in { a, b } do
				part(
					bridge,
					"Post",
					Vector3.new(0.5, 3.5, 0.5),
					CFrame.new(e + Vector3.new(s, 1.5, 0)),
					C.woodDark,
					M.Wood
				)
			end
			beam(
				bridge,
				"Rope",
				a + Vector3.new(s, 2.9, 0),
				b + Vector3.new(s, 2.9, 0),
				0.18,
				C.rope,
				M.Fabric,
				{ CanCollide = false }
			)
		end
	end
end

-- Gallery supports and lanterns (the gallery shapes come from build_cave1_quarry.luau).
local GALLERIES = {
	{ layer = 2, wall = -140, z = 140, out = -1, bend = 1, name = "2A" },
	{ layer = 2, wall = 140, z = 222, out = 1, bend = -1, name = "2B" },
	{ layer = 3, wall = -108, z = 196, out = -1, bend = -1, name = "3A" },
	{ layer = 3, wall = 108, z = 234, out = 1, bend = -1, name = "3B" },
	{ layer = 4, wall = -76, z = 168, out = -1, bend = 1, name = "4A" },
	{ layer = 4, wall = 76, z = 196, out = 1, bend = -1, name = "4B" },
}
local galleries = folder(dressing, "Galleries")
for _, g in GALLERIES do
	local y = LEVEL_Y[g.layer]
	local x1 = g.wall + g.out * 22
	local z2 = g.z + g.bend * 16
	-- Frames along the first leg (across Z) and the second (across X).
	for i, k in { 1, 7, 13, 19 } do
		local sup = make("Support", 8, 8.6)
		place(sup, galleries, Vector3.new(g.wall + g.out * k, y, g.z), math.rad(90))
		if i == 1 then
			local sign = part(
				galleries,
				"GallerySign",
				Vector3.new(4, 1.2, 0.25),
				CFrame.new(g.wall - g.out * 1.5, y + 9.8, g.z) * CFrame.Angles(0, math.rad(90), 0),
				C.wood,
				M.WoodPlanks
			)
			label(sign, `GALLERY {g.name}`)
		end
		if i == 2 or i == 4 then
			local lamp = make("Lantern")
			lamp:PivotTo(CFrame.new(g.wall + g.out * k, y + 6.6, g.z))
			lamp.Parent = galleries
		end
	end
	for _, k in { 6, 12 } do
		place(make("Support", 8, 8.6), galleries, Vector3.new(x1, y, g.z + g.bend * k), 0)
	end
	local room = Vector3.new(x1 + g.out * 4, y, z2 + g.bend * 8)
	local lamp = make("Lantern")
	lamp:PivotTo(CFrame.new(room + Vector3.new(0, 7.2, 0)))
	lamp.Parent = galleries
	part(galleries, "Chain", Vector3.new(0.15, 2, 0.15), CFrame.new(room + Vector3.new(0, 9.2, 0)), C.metal, M.Metal)
	task.wait()
end

-- The hidden room behind the falls: two lanterns and some old stores.
do
	local hidden = folder(dressing, "HiddenRoom")
	local c = Vector3.new(-6, LEVEL_Y[3], 92)
	for _, x in { -5, 5 } do
		local lamp = make("Lantern")
		lamp:PivotTo(CFrame.new(c + Vector3.new(x, 5.5, -4.6)))
		lamp.Parent = hidden
	end
	place(make("Barrel"), hidden, c + Vector3.new(5, 0, -3.5), 0.3)
	place(make("Crate"), hidden, c + Vector3.new(4.5, 0, 3), 0.2)
end

-- Lanterns in the floor tunnel, from the gate on toward Cave 2 (its mouth stays dark).
for z = 246, 330, 14 do
	local fy = if z <= 256 then -72 else -72 + (z - 256) / 82 * 34
	for _, x in { -20.2 } do
		local lamp = make("Lantern")
		lamp:PivotTo(CFrame.new(x, fy + 6, z))
		lamp.Parent = galleries
	end
end
task.wait()

---------------------------------------------------------------- the waterfall

do
	local wf = folder(dressing, "Waterfall")
	-- A drain pipe at the rim lip, and the sheet of water down the notch's south wall, in
	-- front of the wet ledge and the hidden room's door.
	pole(wf, "Pipe", Vector3.new(0, -3.5, 98), Vector3.new(0, -3.5, 103.5), 7, C.metal, M.CorrodedMetal)
	for i, t in { 0.35, 0.55 } do
		part(
			wf,
			"Falls",
			Vector3.new(15 - i * 2, 70, 1),
			CFrame.new(0, -38.5, 104 + i * 0.7),
			C.water,
			M.Glass,
			{ Transparency = t, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
		)
	end
	local mist = ghost(wf, "Mist", Vector3.new(16, 1, 6), CFrame.new(0, -72, 107))
	for _, rate in { 25 } do
		local p = Instance.new("ParticleEmitter")
		p.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
		p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 7) })
		p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		p.Lifetime = NumberRange.new(1.5, 2.5)
		p.Rate = rate
		p.Speed = NumberRange.new(2, 5)
		p.SpreadAngle = Vector2.new(60, 60)
		p.Parent = mist
	end
	local drip = ghost(wf, "Spray", Vector3.new(14, 1, 1), CFrame.new(0, -4, 104))
	local d = Instance.new("ParticleEmitter")
	d.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255))
	d.Size = NumberSequence.new(0.6, 0.2)
	d.Transparency = NumberSequence.new(0.3, 1)
	d.Lifetime = NumberRange.new(1.5, 2)
	d.Rate = 30
	d.Acceleration = Vector3.new(0, -40, 0)
	d.Speed = NumberRange.new(1, 2)
	d.Parent = drip
end

---------------------------------------------------------------- safety fences

-- Walks a line across an edge and returns the last point before the ground drops.
local function edgePoint(start, step, maxSteps, dropBelow)
	local base = ground(start.X, start.Z)
	if not base then
		return nil
	end
	local p = start
	for _ = 1, maxSteps do
		local n = p + step
		local y = ground(n.X, n.Z)
		if not y or y < base - dropBelow then
			local fy = ground(p.X, p.Z)
			return Vector3.new(p.X, fy, p.Z) - step.Unit * 1.5
		end
		p = n
	end
	return nil
end

local fences = folder(dressing, "Fences")
local function fence(points)
	local prev
	for _, pt in points do
		if pt then
			part(
				fences,
				"Post",
				Vector3.new(0.5, 3.4, 0.5),
				CFrame.new(pt + Vector3.new(0, 1.4, 0)),
				C.woodDark,
				M.Wood
			)
			if prev and (pt - prev).Magnitude < 7 then
				for _, h in { 1.4, 2.8 } do
					beam(fences, "Rail", prev + Vector3.new(0, h, 0), pt + Vector3.new(0, h, 0), 0.3, C.yellow, M.Wood)
				end
			end
		end
		prev = pt
	end
end
local function run(fromA, toA, stepA, makeStart, step, maxSteps, drop)
	local pts = {}
	for a = fromA, toA, stepA do
		table.insert(pts, edgePoint(makeStart(a), step, maxSteps, drop) or false)
	end
	local clean = {}
	for _, p in pts do
		if p then
			table.insert(clean, p)
		else
			fence(clean)
			clean = {}
		end
	end
	fence(clean)
end
-- The rim's south edge (gap at the top of ramp A, x 24..44).
run(-128, 22, 4, function(x)
	return Vector3.new(x, 0, 90)
end, Vector3.new(0, 0, 1), 16, 6)
run(46, 130, 4, function(x)
	return Vector3.new(x, 0, 90)
end, Vector3.new(0, 0, 1), 16, 6)
-- The rim's west edge (Crane Yard) and east edge.
run(104, 262, 4, function(z)
	return Vector3.new(-160, 0, z)
end, Vector3.new(1, 0, 0), 14, 6)
run(150, 262, 4, function(z)
	return Vector3.new(160, 0, z)
end, Vector3.new(-1, 0, 0), 14, 6)
-- Terrace 2's inner edge on the west side, and the collapse's north and south lips (a gap for the bridge).
run(160, 240, 4, function(z)
	return Vector3.new(-128, 0, z)
end, Vector3.new(1, 0, 0), 12, 6)
for _, side in { { 124, Vector3.new(0, 0, 1) }, { 152, Vector3.new(0, 0, -1) } } do
	run(-106, -96, 2, function(x)
		return Vector3.new(x, 0, side[1])
	end, side[2], 10, 6)
	run(-88, -78, 2, function(x)
		return Vector3.new(x, 0, side[1])
	end, side[2], 10, 6)
end
task.wait()

---------------------------------------------------------------- bushes and trees

local nature = folder(dressing, "Nature")
local KEEP_CLEAR = { -- x0, x1, z0, z1: the rim walk, the camp, the yard's buildings, the pocket door
	{ -16, 44, 76, 102 },
	{ -64, -14, 78, 98 },
	{ -166, -138, 100, 182 },
	{ 50, 70, 282, 300 },
	{ 90, 110, 274, 292 },
}
local function clearSpot(x, z)
	for _, r in KEEP_CLEAR do
		if x >= r[1] and x <= r[2] and z >= r[3] and z <= r[4] then
			return false
		end
	end
	return true
end
-- Flat enough: the ground 3 studs around is within 1.5 studs.
local function flat(x, z, lo, hi)
	local y = ground(x, z)
	if not y or y < lo or y > hi then
		return nil
	end
	for _, o in { Vector2.new(3, 0), Vector2.new(-3, 0), Vector2.new(0, 3), Vector2.new(0, -3) } do
		local y2 = ground(x + o.X, z + o.Y)
		if not y2 or math.abs(y2 - y) > 1.5 then
			return nil
		end
	end
	return y
end
local trees, bushes = 0, 0
for _ = 1, 400 do
	local x, z = rng:NextNumber(-176, 176), rng:NextNumber(80, 334)
	if clearSpot(x, z) then
		local top = flat(x, z, 18, 32)
		local rim = not top and flat(x, z, -5, 6)
		if top and trees < 34 then
			place(make("Tree", rng:NextNumber(1, 1.6)), nature, Vector3.new(x, top - 0.2, z), rng:NextNumber(0, 6))
			trees += 1
		elseif rim and bushes < 34 then
			-- On the rim, keep 6 studs back from its edge so nothing hangs over the walls.
			local nearEdge = false
			for _, o in { Vector2.new(6, 0), Vector2.new(-6, 0), Vector2.new(0, 6), Vector2.new(0, -6) } do
				local y2 = ground(x + o.X, z + o.Y)
				if not y2 or y2 < rim - 3 or y2 > rim + 4 then
					nearEdge = true
				end
			end
			if not nearEdge then
				if bushes % 4 == 3 then
					place(
						make("Tree", rng:NextNumber(0.7, 0.9)),
						nature,
						Vector3.new(x, rim - 0.2, z),
						rng:NextNumber(0, 6)
					)
				else
					place(
						make("Bush", rng:NextNumber(0.8, 1.3)),
						nature,
						Vector3.new(x, rim - 0.3, z),
						rng:NextNumber(0, 6)
					)
				end
				bushes += 1
			end
		end
	end
end

local count = 0
for _, d in dressing:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
return `world built: {count} prop parts, {trees} trees, {bushes} rim plants`
