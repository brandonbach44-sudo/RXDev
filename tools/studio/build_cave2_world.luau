--!nocheck
-- Cave 2 rebuild, step 2 (docs/caves/cave02-mossy-tunnels.md): everything on top of the
-- terrain from build_cave2_tunnels.luau. Run in Studio's Edit data model (Studio MCP
-- execute_luau) after that script and before build_exploration.luau and place_nodes.luau.
-- Re-running replaces what it built (tag "Cave2World").
--
--   * Area boxes, one set per layer (layers lie side by side, so each is a plan rectangle with
--     a height band), split at the gates. Layers 2-5 each get a small FastTravel Area on open
--     floor (TravelService puts Fast Travel there).
--   * Gates: Cave2.Gate is the Root Gate (a timber double door in a stone arch, sealed by
--     roots, a sign on the roots, a green glowing crack over it). Its pieces carry open poses
--     (GateController): the roots pull aside, the door swings in. Layer gates sit on the
--     stream path: a root curtain (2, pulls up into the roof), a mossy log jam (3, bursts), a
--     fallen stone arch with roots (4, bursts), a rusted grate held by roots (5, the roots pull
--     back and the grate swings open). Every collider reaches below the stream bed and up to
--     the roof, so no one gets round it.
--   * The camp from ServerStorage.Cave2Parked, at the bottom of the hollow root, with the
--     Appraiser's stall (the camp's sell cart, tag SellPoint) along its south wall.
--   * Props, built from parts in the low-poly look (docs/assets.md), one of each kind kept in
--     ServerStorage.ModelLibrary: roots (arches, curtains, the Mother Root), boulders,
--     stalactites, ferns, mushrooms (the big talking one), glowing fungus, glowworm strings,
--     lily pads, frogs, timber supports, a broken cart and rails, lanterns, signposts,
--     rope-and-plank bridges. Roots, plants and glowworms never collide; the few solid props
--     stand against walls. Lights get greener and dimmer with depth.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local TAG = "Cave2World"
local Terrain = workspace.Terrain
local cave2 = workspace.World.Caves.Cave2
local marks = cave2:FindFirstChild("CaveMarks")
assert(marks, "Cave2.CaveMarks is missing: run build_cave2_tunnels.luau first")
local rng = Random.new(23)

local F1, F2, F3, F4, F5 = -84, -96, -112, -120, -132
local RC = Vector3.new(-14, 0, 282) -- the hollow root's axis
local WELL = Vector3.new(-118, F5, 460)

local C = {
	root = Color3.fromRGB(104, 76, 50),
	rootDark = Color3.fromRGB(78, 58, 40),
	bark = Color3.fromRGB(122, 92, 60),
	wood = Color3.fromRGB(150, 108, 66),
	woodDark = Color3.fromRGB(100, 72, 44),
	moss = Color3.fromRGB(96, 150, 70),
	mossDark = Color3.fromRGB(66, 112, 56),
	fern = Color3.fromRGB(88, 166, 80),
	stone = Color3.fromRGB(118, 116, 108),
	stoneDark = Color3.fromRGB(84, 84, 80),
	rust = Color3.fromRGB(138, 82, 52),
	metal = Color3.fromRGB(92, 96, 100),
	lamp = Color3.fromRGB(255, 186, 110),
	glow = Color3.fromRGB(140, 255, 170),
	worm = Color3.fromRGB(150, 255, 230),
	fungus = Color3.fromRGB(110, 255, 210),
	pale = Color3.fromRGB(214, 232, 190),
	cap = Color3.fromRGB(196, 84, 62),
	stalk = Color3.fromRGB(236, 226, 204),
	frog = Color3.fromRGB(96, 170, 70),
	cloth = Color3.fromRGB(226, 214, 170),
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

local SOFT = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }

local function ghost(parent, name, size, cf)
	return part(parent, name, size, cf, Color3.new(1, 1, 1), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
end

-- A round, non-colliding limb from a to b, `d` thick.
local function limb(parent, name, a, b, d, color, material, props)
	local len = (b - a).Magnitude
	local p = part(
		parent,
		name,
		Vector3.new(len + d * 0.3, d, d),
		CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0),
		color,
		material or M.Wood,
		props or SOFT
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent, name, pos, d, color, material, props)
	local p = part(parent, name, Vector3.new(d, d, d), CFrame.new(pos), color, material, props or SOFT)
	p.Shape = Enum.PartType.Ball
	return p
end

local function light(p, color, range, brightness, shadows)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = shadows or false
	l.Parent = p
	return l
end

local function label(board, text, color)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.5
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = color or Color3.fromRGB(240, 255, 210)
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

local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include
solid.FilterDescendantsInstances = { Terrain }
solid.IgnoreWater = true
local wet = RaycastParams.new()
wet.FilterType = Enum.RaycastFilterType.Include
wet.FilterDescendantsInstances = { Terrain }

-- The floor under (x, z) of a space whose floor was carved at `floor`: nil if it is water or
-- not near that floor (a hole, a step, a bulge).
local function ground(x, z, floor, wetOk)
	local from = Vector3.new(x, floor + 10, z)
	local r = workspace:Raycast(from, Vector3.new(0, -18, 0), if wetOk then solid else wet)
	if not r or r.Material == M.Water then
		return nil
	end
	if r.Position.Y < floor - 1 or r.Position.Y > floor + 4 then
		return nil
	end
	return r.Position.Y
end

-- The roof over (x, y, z).
local function roof(x, y, z)
	local r = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, 60, 0), solid)
	return r and r.Position.Y
end

-- The wall from (x, y, z) along dir: its point and normal.
local function wallHit(pos, dir)
	local r = workspace:Raycast(pos, dir * 40, solid)
	return r and r.Position, r and r.Normal
end

local function newModel(name)
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function place(model, parent, pos, yaw)
	model.WorldPivot = CFrame.identity
	model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0))
	model.Parent = parent
	return model
end

local function mark(name, filter)
	for _, m in marks:GetChildren() do
		if m.Name == name and (not filter or filter(m)) then
			return m
		end
	end
	error(`Cave2.CaveMarks.{name} is missing`)
end

---------------------------------------------------------------- prop kinds
-- Each builds a model at the origin standing on y = 0, facing -Z.

local Props = {}

function Props.Fern(scale)
	local m = newModel("Fern")
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2
		local len = rng:NextNumber(1.6, 2.4) * scale
		local frond = part(
			m,
			"Frond",
			Vector3.new(0.12, len * 0.35, len),
			CFrame.Angles(0, a, 0) * CFrame.new(0, len * 0.3, -len * 0.42) * CFrame.Angles(math.rad(35), 0, 0),
			if i % 2 == 0 then C.fern else C.moss,
			M.LeafyGrass,
			SOFT
		)
		frond.Shape = Enum.PartType.Block
	end
	return m
end

function Props.Mushroom(scale, glow, capColor)
	local m = newModel("Mushroom")
	part(m, "Stalk", Vector3.new(0.7, 2.2, 0.7) * scale, CFrame.new(0, 1.1 * scale, 0), C.stalk, M.SmoothPlastic, SOFT)
	local cap = part(
		m,
		"Cap",
		Vector3.new(2.6, 1.1, 2.6) * scale,
		CFrame.new(0, 2.3 * scale, 0),
		capColor or (if glow then C.fungus else C.cap),
		if glow then M.Neon else M.SmoothPlastic,
		SOFT
	)
	cap.Shape = Enum.PartType.Ball
	if glow then
		light(cap, C.fungus, 8 * scale, 0.8)
	end
	return m
end

function Props.FungusCluster()
	local m = newModel("FungusCluster")
	for i = 1, 6 do
		local a = i * 1.7
		local s = rng:NextNumber(0.5, 1.1)
		local pos = Vector3.new(math.cos(a) * 1.3, 0, math.sin(a) * 1.3)
		part(
			m,
			"Stalk",
			Vector3.new(0.25, s * 0.9, 0.25),
			CFrame.new(pos + Vector3.new(0, s * 0.45, 0)),
			C.stalk,
			M.SmoothPlastic,
			SOFT
		)
		local cap = part(
			m,
			"Cap",
			Vector3.new(s, s * 0.4, s),
			CFrame.new(pos + Vector3.new(0, s * 0.9, 0)),
			C.fungus,
			M.Neon,
			SOFT
		)
		cap.Shape = Enum.PartType.Ball
	end
	light(m:FindFirstChild("Cap"), C.fungus, 12, 0.9)
	return m
end

function Props.Boulder(s)
	local m = newModel("MossyBoulder")
	part(
		m,
		"Stone",
		Vector3.new(s * 1.2, s * 0.8, s),
		CFrame.new(0, s * 0.35, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), 0.1),
		C.stone,
		M.Slate,
		{
			Shape = Enum.PartType.Ball,
		}
	)
	part(m, "Moss", Vector3.new(s * 1.05, s * 0.35, s * 0.9), CFrame.new(0, s * 0.62, 0), C.moss, M.LeafyGrass, SOFT).Shape =
		Enum.PartType.Ball
	return m
end

function Props.Support()
	local m = newModel("RootSupport")
	for _, x in { -2.6, 2.6 } do
		part(
			m,
			"Post",
			Vector3.new(0.9, 9, 0.9),
			CFrame.new(x, 4.5, 0) * CFrame.Angles(0, 0, x * 0.012),
			C.woodDark,
			M.Wood
		)
	end
	part(m, "Cap", Vector3.new(7, 0.9, 1.1), CFrame.new(0, 9.2, 0), C.wood, M.Wood)
	-- Roots eating it.
	limb(m, "Root", Vector3.new(-3.2, 0, -0.4), Vector3.new(-1.5, 8.6, 0.2), 0.7, C.root)
	limb(m, "Root", Vector3.new(3.4, 9.6, 0.5), Vector3.new(1, 3, -0.3), 0.5, C.root)
	part(m, "Moss", Vector3.new(7.2, 0.3, 1.2), CFrame.new(0, 9.75, 0), C.moss, M.LeafyGrass, SOFT)
	return m
end

function Props.Lantern(hanging)
	local m = newModel("MossLantern")
	if not hanging then
		part(m, "Post", Vector3.new(0.35, 4, 0.35), CFrame.new(0, 2, 0), C.woodDark, M.Wood, SOFT)
		part(m, "Arm", Vector3.new(0.3, 0.3, 1.2), CFrame.new(0, 3.9, -0.5), C.woodDark, M.Wood, SOFT)
	end
	local y = if hanging then 0 else 3.3
	part(m, "Cage", Vector3.new(0.8, 1, 0.8), CFrame.new(0, y, -1), C.metal, M.Metal, SOFT)
	local lamp = part(m, "Lamp", Vector3.new(0.55, 0.7, 0.55), CFrame.new(0, y, -1), C.lamp, M.Neon, SOFT)
	light(lamp, C.lamp, 18, 1.1, true)
	return m
end

function Props.Signpost(text)
	local m = newModel("MossSignpost") -- not "Signpost": that is Cave 1's ModelLibrary copy
	part(m, "Post", Vector3.new(0.4, 4.4, 0.4), CFrame.new(0, 2.2, 0), C.woodDark, M.Wood, SOFT)
	local board = part(
		m,
		"Board",
		Vector3.new(5, 1.3, 0.25),
		CFrame.new(0, 3.6, -0.3) * CFrame.Angles(0, 0, 0.04),
		C.wood,
		M.WoodPlanks,
		SOFT
	)
	label(board, text, Color3.fromRGB(255, 236, 190))
	part(m, "Moss", Vector3.new(1.8, 0.3, 0.35), CFrame.new(-1.3, 4.3, -0.3), C.moss, M.LeafyGrass, SOFT)
	return m
end

function Props.BrokenCart()
	local m = newModel("BrokenCart")
	for _, x in { -1.6, 1.6 } do
		part(m, "Rail", Vector3.new(0.3, 0.3, 14), CFrame.new(x, 0.15, 0), C.rust, M.CorrodedMetal, SOFT)
	end
	for z = -6, 6, 2 do
		part(m, "Sleeper", Vector3.new(4.4, 0.3, 0.8), CFrame.new(0, 0.05, z), C.woodDark, M.Wood, SOFT)
	end
	local body = CFrame.new(0.8, 1.3, 2) * CFrame.Angles(0.15, 0.3, 0.35)
	part(m, "Body", Vector3.new(3.4, 2, 4.4), body, C.rust, M.CorrodedMetal)
	part(m, "Moss", Vector3.new(3.4, 0.3, 4.4), body * CFrame.new(0, 1.1, 0), C.moss, M.LeafyGrass, SOFT)
	local wheel = part(
		m,
		"Wheel",
		Vector3.new(0.4, 1.4, 1.4),
		CFrame.new(-1.6, 0.6, 5.5) * CFrame.Angles(0, 0, 1.4),
		C.metal,
		M.Metal,
		SOFT
	)
	wheel.Shape = Enum.PartType.Cylinder
	limb(m, "Root", Vector3.new(-3, 0, 0), Vector3.new(2.6, 2.6, 2.6), 0.6, C.root)
	return m
end

-- A rope-and-plank bridge `span` long along -Z, planks `w` wide, on y = 0.
function Props.Bridge(span, w)
	local m = newModel("RopeBridge")
	for z = -span / 2 + 0.6, span / 2 - 0.6, 1.2 do
		part(
			m,
			"Plank",
			Vector3.new(w, 0.35, 1),
			CFrame.new(0, 0, z) * CFrame.Angles(0, rng:NextNumber(-0.04, 0.04), 0),
			C.wood,
			M.WoodPlanks
		)
	end
	for _, x in { -w / 2 - 0.2, w / 2 + 0.2 } do
		for _, z in { -span / 2, span / 2 } do
			part(m, "Post", Vector3.new(0.35, 3, 0.35), CFrame.new(x, 1.2, z), C.woodDark, M.Wood, SOFT)
		end
		limb(m, "Rope", Vector3.new(x, 2.5, -span / 2), Vector3.new(x, 2.2, span / 2), 0.18, C.cloth, M.Fabric)
	end
	return m
end

function Props.LilyPad(d)
	local m = newModel("LilyPad")
	local pad = part(
		m,
		"Pad",
		Vector3.new(0.12, d, d),
		CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)),
		C.moss,
		M.SmoothPlastic,
		SOFT
	)
	pad.Shape = Enum.PartType.Cylinder
	if rng:NextNumber() < 0.35 then
		ball(m, "Flower", Vector3.new(d * 0.15, 0.3, 0), 0.6, Color3.fromRGB(250, 200, 220), M.SmoothPlastic)
	end
	return m
end

function Props.Frog()
	local m = newModel("Frog")
	part(m, "Body", Vector3.new(1.3, 0.8, 1.5), CFrame.new(0, 0.45, 0), C.frog, M.SmoothPlastic, SOFT).Shape =
		Enum.PartType.Ball
	for _, x in { -0.35, 0.35 } do
		ball(m, "Eye", Vector3.new(x, 0.95, -0.45), 0.42, Color3.fromRGB(240, 240, 200), M.SmoothPlastic)
		ball(m, "Pupil", Vector3.new(x, 0.98, -0.62), 0.18, Color3.fromRGB(20, 20, 20), M.SmoothPlastic)
	end
	return m
end

function Props.TalkingMushroom()
	local m = newModel("TalkingMushroom")
	m:SetAttribute("TalkingMushroom", true)
	part(m, "Stalk", Vector3.new(2.4, 6, 2.4), CFrame.new(0, 3, 0), C.stalk, M.SmoothPlastic)
	part(m, "Cap", Vector3.new(9, 3.6, 9), CFrame.new(0, 6.6, 0), C.cap, M.SmoothPlastic).Shape = Enum.PartType.Ball
	for i = 1, 7 do
		local a = i * 0.9
		ball(m, "Spot", Vector3.new(math.cos(a) * 3, 7.8, math.sin(a) * 3), 1, C.stalk, M.SmoothPlastic)
	end
	for _, x in { -0.5, 0.5 } do
		ball(m, "Eye", Vector3.new(x, 4.4, -1.15), 0.5, Color3.fromRGB(30, 26, 22), M.SmoothPlastic)
	end
	part(
		m,
		"Mouth",
		Vector3.new(0.9, 0.25, 0.2),
		CFrame.new(0, 3.6, -1.2),
		Color3.fromRGB(60, 30, 26),
		M.SmoothPlastic,
		SOFT
	)
	local glow = ball(m, "Glow", Vector3.new(0, 7.5, 0), 0.5, C.glow, M.Neon)
	glow.Transparency = 1
	light(glow, Color3.fromRGB(255, 200, 170), 16, 0.8)
	return m
end

function Props.AppraiserStall()
	local m = newModel("AppraiserStall")
	for _, x in { -4, 4 } do
		for _, z in { -1.8, 1.8 } do
			part(m, "Post", Vector3.new(0.5, 6.5, 0.5), CFrame.new(x, 3.25, z), C.woodDark, M.Wood)
		end
	end
	for i = 0, 4 do
		part(
			m,
			"Awning",
			Vector3.new(1.8, 0.2, 5),
			CFrame.new(-3.6 + i * 1.8, 6.7, -0.4) * CFrame.Angles(math.rad(-12), 0, 0),
			if i % 2 == 0 then Color3.fromRGB(80, 150, 90) else C.cloth,
			M.Fabric,
			SOFT
		)
	end
	local board = part(m, "Board", Vector3.new(7, 1.4, 0.25), CFrame.new(0, 5.6, -2.1), C.wood, M.WoodPlanks, SOFT)
	label(board, "APPRAISER", Color3.fromRGB(255, 226, 150))
	-- The Appraiser: a crystal crab with a monocle (placeholder).
	local body = CFrame.new(-2.6, 3.4, 0.8)
	part(m, "Crab", Vector3.new(2.2, 1.2, 1.8), body, Color3.fromRGB(240, 120, 90), M.SmoothPlastic, SOFT).Shape =
		Enum.PartType.Ball
	for _, x in { -0.45, 0.45 } do
		part(
			m,
			"Stalk",
			Vector3.new(0.15, 0.7, 0.15),
			body * CFrame.new(x, 0.8, -0.5),
			Color3.fromRGB(240, 120, 90),
			M.SmoothPlastic,
			SOFT
		)
		ball(m, "Eye", (body * CFrame.new(x, 1.2, -0.5)).Position, 0.3, Color3.fromRGB(20, 20, 20), M.SmoothPlastic)
	end
	local mono = part(
		m,
		"Monocle",
		Vector3.new(0.05, 0.55, 0.55),
		body * CFrame.new(0.45, 1.2, -0.68) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(230, 200, 90),
		M.Metal,
		SOFT
	)
	mono.Shape = Enum.PartType.Cylinder
	part(
		m,
		"Crystal",
		Vector3.new(0.6, 1.2, 0.6),
		body * CFrame.new(0, 0.9, 0.3) * CFrame.Angles(0, 0.5, 0.3),
		Color3.fromRGB(160, 220, 255),
		M.Glass,
		SOFT
	)
	local lamp = part(m, "Lamp", Vector3.new(0.6, 0.8, 0.6), CFrame.new(3.6, 5.8, -1.8), C.lamp, M.Neon, SOFT)
	light(lamp, C.lamp, 16, 1.1, true)
	return m
end

---------------------------------------------------------------- start: clear and fetch

for _, old in CollectionService:GetTagged(TAG) do
	if old.Parent then
		old:Destroy()
	end
end
for _, holder in
	{
		cave2,
		cave2:FindFirstChild("Layer2"),
		cave2:FindFirstChild("Layer3"),
		cave2:FindFirstChild("Layer4"),
		cave2:FindFirstChild("Layer5"),
	}
do
	for _, c in holder and holder:GetChildren() or {} do
		if (c.Name == "Area" or c.Name == "Gate") and c:IsA("BasePart") then
			c:Destroy()
		end
	end
end

local dressing = folder(cave2, "Dressing")
local library = ServerStorage:FindFirstChild("ModelLibrary")
local LIB_FOLDERS = {
	Fern = "Plants & Nature",
	Mushroom = "Plants & Nature",
	FungusCluster = "Plants & Nature",
	LilyPad = "Plants & Nature",
	Boulder = "Crystals & Rocks",
	Support = "Supports & Structures",
	Bridge = "Supports & Structures",
	AppraiserStall = "Supports & Structures",
	Lantern = "Lights",
	BrokenCart = "Carts & Rails",
	Signpost = "Misc",
	Frog = "Misc",
	TalkingMushroom = "Misc",
}
local saved = {}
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
		copy.WorldPivot = CFrame.identity
		copy.Parent = into
		tag(copy)
	end
	return m
end

-- Puts a prop on the floor at (x, z) of a space carved at `floor`; skipped over water or a hole.
local function put(kind, parent, x, z, floor, yaw, ...)
	local y = ground(x, z, floor)
	if not y then
		return nil
	end
	return place(make(kind, ...), parent, Vector3.new(x, y - 0.1, z), yaw or rng:NextNumber(0, math.pi * 2))
end

---------------------------------------------------------------- roots

-- A root along a curve through `points`, tapering from d0 to d1, with knuckles at the joints.
local function rootPath(parent, points, d0, d1, color)
	local n = #points
	for i = 1, n - 1 do
		local d = d0 + (d1 - d0) * (i - 1) / math.max(n - 2, 1)
		limb(parent, "Root", points[i], points[i + 1], d, color or C.root)
		if i > 1 then
			ball(parent, "Knuckle", points[i], d * 1.08, color or C.root, M.Wood)
		end
	end
end

-- A root arching from a to b, `rise` above the straight line, in 8 pieces.
local function rootArch(parent, a, b, rise, d0, d1, color)
	local pts = {}
	local mid = (a + b) / 2 + Vector3.new(0, rise, 0)
	for i = 0, 8 do
		local t = i / 8
		local p = a:Lerp(mid, t):Lerp(mid:Lerp(b, t), t)
		table.insert(pts, p + Vector3.new(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4)))
	end
	rootPath(parent, pts, d0, d1 or d0 * 0.7, color)
end

-- Thin roots hanging from the roof between a and b (a horizontal line), `len` long at most.
local function hangingRoots(parent, a, b, count, floor)
	for i = 1, count do
		local p = a:Lerp(b, (i - 0.5) / count) + Vector3.new(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6))
		local top = roof(p.X, floor + 3, p.Z) or (floor + 14)
		local len = math.min(top - floor - 7, rng:NextNumber(3, 7))
		if len > 1 then
			local tip = Vector3.new(p.X + rng:NextNumber(-0.5, 0.5), top - len, p.Z + rng:NextNumber(-0.5, 0.5))
			limb(parent, "HangingRoot", Vector3.new(p.X, top + 1, p.Z), tip, rng:NextNumber(0.25, 0.5), C.root)
		end
	end
end

-- Glowworm strings hanging from the roof over (x, z).
local function glowworms(parent, x, z, floor, count, spread, withLight)
	for i = 1, count do
		local px, pz = x + rng:NextNumber(-spread, spread), z + rng:NextNumber(-spread, spread)
		local top = roof(px, floor + 3, pz)
		if top and top - floor > 9 then
			local len = math.min(rng:NextNumber(1.5, 4), top - floor - 8)
			part(
				parent,
				"Thread",
				Vector3.new(0.06, len, 0.06),
				CFrame.new(px, top - len / 2, pz),
				C.pale,
				M.SmoothPlastic,
				SOFT
			)
			local dot =
				ball(parent, "Glowworm", Vector3.new(px, top - len, pz), rng:NextNumber(0.25, 0.4), C.worm, M.Neon)
			if withLight and i % 4 == 1 then
				light(dot, C.worm, 14, 0.9)
			end
		end
	end
end

-- A soft fill light near the roof over (x, z), so no hall is ever pitch dark.
local function fill(parent, x, z, floor, color, range, brightness)
	local top = roof(x, floor + 3, z) or (floor + 16)
	local p = ghost(parent, "FillLight", Vector3.new(1, 1, 1), CFrame.new(x, math.min(top - 2, floor + 14), z))
	light(p, color, range, brightness)
end

---------------------------------------------------------------- Area boxes

-- An Area: plan rectangle x0..x1, z0..z1, height band y0..y1.
local function area(holder, x0, x1, z0, z1, y0, y1, fastTravel)
	local a = ghost(
		holder,
		"Area",
		Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	)
	if fastTravel then
		a:SetAttribute("FastTravel", true)
	end
	return tag(a)
end
-- Layer folders are shared with build_exploration and place_nodes (pockets, NodeSpawns), so
-- they are never tagged: a rerun must not delete what the other scripts put in them.
local L = {}
for l = 2, 5 do
	local f = cave2:FindFirstChild(`Layer{l}`)
	if not f then
		f = Instance.new("Folder")
		f.Name = `Layer{l}`
		f.Parent = cave2
	end
	L[l] = f
end
-- Layer 1 (from the Root Gate, z 259): the vestibule, the hollow root, camp, maze, halls.
area(cave2, -40, 14, 260, 296, F1 - 4, -46)
area(cave2, -180, 128, 296, 340, F1 - 4, -46)
-- Layer 2 (from its gate, z 340): the steps, Fern Hollow, Puddle Walk, the Lichen Wall, the
-- hidden room and the narrow up to the Moss Stair's gate (z 408); its pocket (z 336..352).
area(L[2], -124, -112, 372, 388, F2 + 1, F2 + 13, true)
area(L[2], -180, 132, 340, 408, F2 - 4, -60)
area(L[2], 36, 60, 334, 340, F2 - 4, F1 - 2)
-- Layer 3 (from z 408, east of its gate at x 38 on the way down): the Moss Stair, the Spring
-- Pool, Tangle Bend.
area(L[3], 58, 70, 448, 456, F3 + 1, F3 + 13, true)
area(L[3], 38, 136, 408, 496, F3 - 6, -64)
-- Layer 4 (west of x 38, east of its gate at x -58): Rootknot Deep, Fungus Bank, Still Water.
area(L[4], 2, 14, 434, 446, F4 + 1, F4 + 13, true)
area(L[4], -58, 38, 404, 494, F4 - 6, -86)
area(L[4], -44, -20, 386, 404, F4 - 6, -96)
-- Layer 5 (west of x -58): Green Bedrock, Dark Loam, the Old Well, the cellar, the exit.
area(L[5], -90, -78, 418, 430, F5 + 1, F5 + 13, true)
area(L[5], -180, -58, 386, 520, F5 - 16, -76)
area(L[5], -58, -2, 494, 520, F5 - 6, -100)
task.wait()

---------------------------------------------------------------- gates

local function piece(g, size, cf, color, material, shape, attrs)
	local p = part(g, "Piece", size, cf, color, material, { CanCollide = false, CanQuery = false, CanTouch = false })
	if shape then
		p.Shape = shape
	end
	for k, v in attrs or {} do
		p:SetAttribute(k, v)
	end
	return p
end

-- A root piece from a to b (a cylinder) with open-pose attributes.
local function rootPiece(g, a, b, d, attrs, color)
	local len = (b - a).Magnitude
	return piece(
		g,
		Vector3.new(len + d * 0.3, d, d),
		CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0),
		color or C.root,
		M.Wood,
		Enum.PartType.Cylinder,
		attrs
	)
end

-- The gate collider: `w` wide and `h` tall from `bottom`, at `at` (x, z), facing `dir`.
local function gate(parent, at, bottom, dir, w, h)
	local pos = Vector3.new(at.X, bottom + h / 2, at.Z)
	local g = part(
		parent,
		"Gate",
		Vector3.new(w, h, 1.5),
		CFrame.lookAt(pos, pos + dir),
		C.wood,
		M.SmoothPlastic,
		{ Transparency = 1 }
	)
	return tag(g)
end

-- Cave 2's Root Gate, at the end of Cave 1's floor tunnel. Floor -72 (shows at about -70.3).
do
	local floorY = ground(-14, 256, -72) or -70.3
	local g = gate(cave2, Vector3.new(-14, 0, 259), -73, Vector3.new(0, 0, 1), 16, 21)
	-- The stone arch (stays when the door opens).
	local arch = folder(dressing, "RootGateArch")
	for _, x in { -20.2, -7.8 } do
		part(arch, "Pillar", Vector3.new(1.8, 16, 2.2), CFrame.new(x, floorY + 7, 259), C.stone, M.Slate)
	end
	part(arch, "Lintel", Vector3.new(15, 2, 2.4), CFrame.new(-14, floorY + 15, 259), C.stoneDark, M.Slate) -- 14 clear under it
	part(arch, "Keystone", Vector3.new(2.2, 2.6, 2.6), CFrame.new(-14, floorY + 15.2, 258.9), C.stone, M.Slate)
	-- The green glowing crack over the door.
	local crack = {}
	for i, seg in { { -17.5, 0.2 }, { -15.4, -0.25 }, { -13, 0.3 }, { -10.8, -0.2 } } do
		crack[i] = part(
			arch,
			"Crack",
			Vector3.new(2.6, 0.22, 0.2),
			CFrame.new(seg[1], floorY + 12.6, 258.4) * CFrame.Angles(0, 0, seg[2]),
			C.glow,
			M.Neon,
			SOFT
		)
	end
	light(crack[2], C.glow, 14, 1.4)
	local beyond = ghost(arch, "Beyond", Vector3.new(1, 1, 1), CFrame.new(-14, floorY + 6, 264))
	light(beyond, C.glow, 20, 0.8)
	-- The door: two timber leaves, hinged on the pillars, swinging in (+z).
	for _, side in { -1, 1 } do
		local hinge = Vector3.new(-14 + side * 5.1, floorY, 259.3)
		local attrs = { HingeAt = hinge, HingeTurn = side * 100, OpenDelay = 0.55 }
		for i = 0, 2 do
			local x = hinge.X - side * (0.85 + i * 1.7)
			piece(
				g,
				Vector3.new(1.62, 11.4, 0.7),
				CFrame.new(x, floorY + 5.75, 259.3),
				if i == 1 then C.wood else C.woodDark,
				M.WoodPlanks,
				nil,
				attrs
			)
		end
		for _, y in { 2.2, 9.2 } do
			piece(
				g,
				Vector3.new(4.9, 0.5, 0.85),
				CFrame.new(hinge.X - side * 2.55, floorY + y, 259.3),
				C.metal,
				M.Metal,
				nil,
				attrs
			)
		end
		piece(
			g,
			Vector3.new(0.5, 0.5, 0.5),
			CFrame.new(hinge.X - side * 4.4, floorY + 5.6, 258.85),
			C.metal,
			M.Metal,
			Enum.PartType.Ball,
			attrs
		)
	end
	-- Living roots across it (the Cave 1 side), pulled aside like curtains when it opens.
	local ROOTS = {
		{ Vector3.new(-20, floorY + 12.5, 258.2), Vector3.new(-8.6, floorY + 0.5, 258.4), 1.2 },
		{ Vector3.new(-7.8, floorY + 11.5, 258.1), Vector3.new(-19.4, floorY + 1, 258.3), 1.1 },
		{ Vector3.new(-17, floorY + 12.6, 258), Vector3.new(-18.6, floorY, 258.2), 0.9 },
		{ Vector3.new(-10.5, floorY + 12.6, 258), Vector3.new(-9.2, floorY, 258.2), 0.95 },
		{ Vector3.new(-20, floorY + 6.5, 257.9), Vector3.new(-8, floorY + 8.4, 258), 0.7 },
		{ Vector3.new(-14.8, floorY + 12.8, 257.8), Vector3.new(-13.4, floorY + 3, 258), 0.6 },
	}
	-- Open, each root pulls back flat against the nearer pillar's face, hanging from the lintel,
	-- so the doorway between the pillars is clear.
	local hugged = { [-1] = 0, [1] = 0 }
	local function hug(s: number, len: number): CFrame
		hugged[s] += 1
		local k = hugged[s]
		local x = (if s < 0 then -20.2 else -7.8) + (k % 2 - 0.5) * 0.5
		local top = floorY + 14.2
		local cy = math.max(top - len / 2, floorY + len / 2 - 0.5)
		return CFrame.new(x, cy, 257.5 - k * 0.35) * CFrame.Angles(0, 0, math.rad(90 + (k - 1.5) * 4))
	end
	for _, r in ROOTS do
		local mid = (r[1] + r[2]) / 2
		local s = if mid.X < -14 then -1 else 1
		local p = rootPiece(g, r[1], r[2], r[3])
		p:SetAttribute("OpenCFrame", hug(s, p.Size.X))
		local leafAt = p:GetAttribute("OpenCFrame").Position
		for i = 1, 2 do
			local leaf = piece(
				g,
				Vector3.new(0.9, 0.12, 0.6),
				CFrame.new(r[1]:Lerp(r[2], rng:NextNumber(0.2, 0.8)) + Vector3.new(0, 0.6, -0.5))
					* CFrame.Angles(0, rng:NextNumber(0, 6), 0.4),
				C.fern,
				M.LeafyGrass
			)
			leaf:SetAttribute(
				"OpenCFrame",
				CFrame.new(leafAt + Vector3.new(-s * 0.5, (i - 1.5) * 5, -0.6)) * CFrame.Angles(0, i * 2, 0.4)
			)
		end
	end
	-- The weathered sign hung on the roots (GateController puts the name and price above it).
	local sign = piece(
		g,
		Vector3.new(6.4, 2, 0.3),
		CFrame.new(-14, floorY + 8.6, 257.4) * CFrame.Angles(0, 0, -0.05),
		C.wood,
		M.WoodPlanks
	)
	label(sign, "MOSSY TUNNELS", Color3.fromRGB(220, 255, 190))
	-- Open, it drops to hang on end from one rope against the left pillar.
	sign:SetAttribute("OpenCFrame", CFrame.new(-20.2, floorY + 7.2, 256.6) * CFrame.Angles(0, 0, math.rad(84)))
	for i, x in { -16.6, -11.4 } do
		local rope = piece(g, Vector3.new(0.15, 2, 0.15), CFrame.new(x, floorY + 10.4, 257.4), C.cloth, M.Fabric)
		rope:SetAttribute("OpenCFrame", CFrame.new(-20.2 + (i - 1.5) * 0.4, floorY + 11.2, 256.6))
	end
	g:SetAttribute("LabelHeight", floorY + 11 - g.Position.Y)
	-- Cave 1's tunnel turns green toward the gate: roots through the walls, moss, drips.
	local tunnel = folder(dressing, "TunnelEnd")
	for z = 236, 254, 6 do
		for _, x in { -21, -7 } do
			local s = if x < -14 then 1 else -1
			rootPath(tunnel, {
				Vector3.new(x - s * 1.5, -64 + rng:NextNumber(-2, 2), z),
				Vector3.new(x + s * 1.4, -66 + rng:NextNumber(-2, 2), z + rng:NextNumber(-2, 2)),
				Vector3.new(x + s * 0.2, -70.5, z + rng:NextNumber(-1, 3)),
			}, 1 - (254 - z) / 30, 0.4)
		end
	end
	local green = ghost(tunnel, "Glow", Vector3.new(1, 1, 1), CFrame.new(-14, -62, 252))
	light(green, C.glow, 22, 0.7)
	local drip = ghost(tunnel, "Drips", Vector3.new(10, 0.5, 18), CFrame.new(-14, -55, 248))
	local d = Instance.new("ParticleEmitter")
	d.Color = ColorSequence.new(Color3.fromRGB(190, 230, 210))
	d.Size = NumberSequence.new(0.18)
	d.Rate = 6
	d.Lifetime = NumberRange.new(0.8, 1)
	d.Acceleration = Vector3.new(0, -60, 0)
	d.Speed = NumberRange.new(0)
	d.Parent = drip
end
task.wait()

-- Layer 2: a curtain of thick roots grown across the stream channel at z 340 (they pull up
-- into the roof). The strip is carved x -152..-128 at floor -84.
do
	local g = gate(L[2], Vector3.new(-140, 0, 340), -90, Vector3.new(0, 0, 1), 26, 26)
	local floorY = ground(-136, 340, F1) or (F1 + 1.7)
	for i = 0, 9 do
		local x = -151 + i * 2.45 + rng:NextNumber(-0.3, 0.3)
		local top = (roof(x, floorY + 2, 340) or (floorY + 17)) + 1.5
		local bottom = if x < -144 then F1 - 2.6 else floorY
		local d = rng:NextNumber(0.8, 1.3)
		local p = rootPiece(
			g,
			Vector3.new(x, top, 340),
			Vector3.new(x + rng:NextNumber(-0.8, 0.8), bottom, 340 + rng:NextNumber(-0.4, 0.4)),
			d
		)
		p:SetAttribute("OpenCFrame", p.CFrame + Vector3.new(0, top - bottom - 1.5, 0))
		p:SetAttribute("OpenDelay", rng:NextNumber(0, 0.3))
		if i % 2 == 0 then
			local leaf = piece(
				g,
				Vector3.new(1, 0.12, 0.7),
				CFrame.new(x, floorY + rng:NextNumber(3, 9), 339.4) * CFrame.Angles(0, rng:NextNumber(0, 6), 0.5),
				C.fern,
				M.LeafyGrass
			)
			leaf:SetAttribute("OpenCFrame", leaf.CFrame + Vector3.new(0, top - bottom - 1.5, 0))
			leaf:SetAttribute("OpenDelay", p:GetAttribute("OpenDelay"))
		end
	end
	g:SetAttribute("LabelHeight", floorY + 7.5 - g.Position.Y)
end

-- Layer 3: a mossy log jam wedged in the narrow at z 408 (x 62..90, floor -96, the stream at
-- x 84).
do
	local g = gate(L[3], Vector3.new(76, 0, 408), -104, Vector3.new(0, 0, 1), 32, 30)
	local floorY = ground(70, 408, F2) or (F2 + 1.7)
	local LOGS = {
		{ 63, 0.8, 90, 1.2, 1.3 },
		{ 64, 2.6, 89, 2, 1.2 },
		{ 66, 4.4, 87, 4, 1.1 },
		{ 70, 5.9, 85, 6.4, 1 },
		{ 64, 3, 72, 7, 0.9 },
		{ 83, 1, 90, 5.5, 1 },
	}
	for i, l in LOGS do
		local a = Vector3.new(l[1], floorY + l[2], 408 + rng:NextNumber(-0.8, 0.8))
		local b = Vector3.new(l[3], floorY + l[4], 408 + rng:NextNumber(-0.8, 0.8))
		rootPiece(g, a, b, l[5] * 2, nil, if i % 2 == 0 then C.wood else C.woodDark)
		piece(
			g,
			Vector3.new((b - a).Magnitude * 0.7, 0.3, l[5] * 1.4),
			CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, l[5] * 0.95, 0),
			C.moss,
			M.LeafyGrass
		)
	end
	g:SetAttribute("LabelHeight", floorY + 10 - g.Position.Y)
end

-- Layer 4: a fallen stone arch overgrown with roots, at x 38 in the corridor (z 460..486,
-- floor -112, the stream at z 480).
do
	local g = gate(L[4], Vector3.new(38, 0, 473), -121, Vector3.new(-1, 0, 0), 30, 30)
	local floorY = ground(38, 468, F3) or (F3 + 1.7)
	local BLOCKS = {
		{ 461.5, 1.5, 3, 3.2, 0.2 },
		{ 465, 2, 3.2, 4, 0.5 },
		{ 469, 3, 3.4, 3.2, -0.3 },
		{ 473.5, 3.4, 3.6, 3.4, 0.8 },
		{ 478, 2.6, 3.2, 3.6, -0.6 },
		{ 482, 1.6, 3, 3.4, 0.3 },
		{ 485, 1.2, 2.6, 2.6, -0.2 },
	}
	for _, b in BLOCKS do
		piece(
			g,
			Vector3.new(b[3], b[4], 2.8),
			CFrame.new(38, floorY + b[2], b[1]) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), b[5]),
			C.stone,
			M.Slate
		)
	end
	piece(
		g,
		Vector3.new(2.6, 2.6, 6),
		CFrame.new(38.4, floorY + 6, 471) * CFrame.Angles(0.9, 0.2, 0),
		C.stoneDark,
		M.Slate
	)
	for _, r in { { 460, 0, 486, 5.5, 1 }, { 462, 4, 478, 6.4, 0.8 }, { 470, 6, 486, 1, 0.9 } } do
		rootPiece(g, Vector3.new(38.8, floorY + r[2], r[1]), Vector3.new(37.6, floorY + r[4], r[3]), r[5])
	end
	g:SetAttribute("LabelHeight", floorY + 10 - g.Position.Y)
end

-- Layer 5: a rusted iron grate over the steps down to the Old Well, held by roots; at x -58
-- in the corridor (z 420..440, floor -120, the stream at z 436). The roots pull back and the
-- grate swings open toward the well.
do
	local g = gate(L[5], Vector3.new(-58, 0, 430), -128, Vector3.new(-1, 0, 0), 24, 28)
	local floorY = ground(-58, 426, F4) or (F4 + 1.7)
	local hinge = Vector3.new(-58, floorY, 421.6)
	local grate = { HingeAt = hinge, HingeTurn = -95, OpenDelay = 0.6 }
	for _, y in { 0.6, 4.5, 8.4 } do
		piece(g, Vector3.new(0.5, 0.5, 17), CFrame.new(-58, floorY + y, 430.1), C.rust, M.CorrodedMetal, nil, grate)
	end
	for z = 422.4, 438.2, 1.3 do
		piece(g, Vector3.new(0.3, 8.6, 0.3), CFrame.new(-58, floorY + 4.3, z), C.rust, M.CorrodedMetal, nil, grate)
	end
	-- Below the floor at the stream, so nothing swims under: bars down into the channel.
	for z = 432.4, 439.6, 1.3 do
		piece(g, Vector3.new(0.3, 4, 0.3), CFrame.new(-58, F4 - 2.5, z), C.rust, M.CorrodedMetal, nil, grate)
	end
	for _, r in
		{
			{ Vector3.new(-57.4, floorY + 11, 420), Vector3.new(-57.6, floorY + 1, 427), 1 },
			{ Vector3.new(-57.3, floorY + 11, 440), Vector3.new(-57.6, floorY + 3, 433), 1.1 },
			{ Vector3.new(-57.5, floorY + 6.5, 420), Vector3.new(-57.5, floorY + 7.5, 440), 0.7 },
		}
	do
		local p = rootPiece(g, r[1], r[2], r[3])
		p:SetAttribute("OpenCFrame", p.CFrame + Vector3.new(2.5, 2, if r[1].Z < 430 then -4 else 4))
	end
	g:SetAttribute("LabelHeight", floorY + 11 - g.Position.Y)
end
task.wait()

---------------------------------------------------------------- the camp, at the bottom of the hollow root

do
	local parked = ServerStorage:FindFirstChild("Cave2Parked")
	local camp = cave2:FindFirstChild("Camp") or (parked and parked:FindFirstChild("Camp"))
	assert(camp, "Cave 2's camp is in neither Cave2 nor ServerStorage.Cave2Parked")
	local y = ground(-14, 314, F1) or (F1 + 1.7)
	local arrival = camp:FindFirstChild("Arrival")
	local oldFloor = arrival.Position - Vector3.new(0, arrival.Size.Y / 2, 0)
	local base = Vector3.new(-14, y, 314) - oldFloor -- Arrival, lantern, sign, lift rope
	local bay = camp:FindFirstChild("DroneBay")
	local bayY = bay.Position.Y - bay.Size.Y / 2
	local bayDelta = Vector3.new(10 - bay.Position.X, y - bayY, 322 - bay.Position.Z) -- the drone bay: north-east
	local cart = camp:FindFirstChild("SellCart")
	local cartDelta = Vector3.new(0, y + cart.Size.Y / 2, 308.5) - cart.Position
	for _, d in camp:GetChildren() do
		local delta = base
		if string.find(d.Name, "Drone") or d.Name == "Sign" then
			delta = bayDelta
		elseif d.Name == "SellCart" then
			delta = cartDelta
		end
		for _, p in d:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame += delta
			end
		end
		if d:IsA("BasePart") then
			d.CFrame += delta
		end
	end
	camp.Parent = cave2
	-- The Appraiser's stall around the sell cart (the cart stays the sell point).
	place(make("AppraiserStall"), dressing, Vector3.new(0, y - 0.1, 309.5), math.pi)
	put("Lantern", dressing, -27, 322, F1, math.rad(200))
	put("Lantern", dressing, 4, 312, F1, math.rad(30))
	for _, s in { { -36, 310, 1.2 }, { 10, 326, 1 }, { -36, 330, 0.9 } } do
		put("Mushroom", dressing, s[1], s[2], F1, nil, s[3], false)
	end
	-- Roots arching over the camp, the cradle it sits in.
	rootArch(dressing, Vector3.new(-41, F1 + 2, 312), Vector3.new(15, F1 + 3, 328), 17, 2.6, 1.6)
	rootArch(dressing, Vector3.new(-30, F1 + 2, 336), Vector3.new(6, F1 + 2, 305), 18, 2.2, 1.4)
	-- The spring: bubbles where the stream rises.
	local spring = ghost(dressing, "Spring", Vector3.new(6, 0.5, 6), CFrame.new(8, F1 - 1, 330))
	local b = Instance.new("ParticleEmitter")
	b.Color = ColorSequence.new(Color3.fromRGB(220, 255, 240))
	b.Size = NumberSequence.new(0.3, 0.6)
	b.Transparency = NumberSequence.new(0.2, 1)
	b.Rate = 12
	b.Lifetime = NumberRange.new(0.6, 1)
	b.Speed = NumberRange.new(1, 2)
	b.Parent = spring
	fill(dressing, -14, 320, F1, C.lamp, 40, 0.6)
end
task.wait()

---------------------------------------------------------------- layer 1

do
	local f = folder(dressing, "Layer1")
	-- The hollow root: light through gaps in the bark, glowworms on the core.
	for _, deg in { 20, 75, 140, 230, 300 } do
		local t = math.rad(deg)
		local dir = Vector3.new(math.cos(t), 0, math.sin(t))
		local pos = Vector3.new(RC.X, -66, RC.Z) + dir * 19.2
		local slit = part(
			f,
			"BarkGap",
			Vector3.new(0.3, 9, 1.3),
			CFrame.lookAt(pos, pos + dir),
			Color3.fromRGB(240, 255, 200),
			M.Neon,
			SOFT
		)
		local beam = Instance.new("SpotLight")
		beam.Face = Enum.NormalId.Back
		beam.Color = Color3.fromRGB(240, 255, 210)
		beam.Range = 26
		beam.Angle = 40
		beam.Brightness = 2
		beam.Parent = slit
	end
	glowworms(f, RC.X, RC.Z, -72, 14, 8, true)
	-- The Root Maze: a glowworm trail along the stream's lanes (the way through), roots on the
	-- junctions.
	local MX = { -68, -92, -116, -140 }
	local MZ = { 278, 302, 326 }
	local route = { { 1, 3 }, { 2, 3 }, { 2, 2 }, { 2, 1 }, { 3, 1 }, { 4, 1 }, { 4, 2 }, { 4, 3 } }
	for i = 1, #route - 1 do
		local a = Vector3.new(MX[route[i][1]], 0, MZ[route[i][2]])
		local b = Vector3.new(MX[route[i + 1][1]], 0, MZ[route[i + 1][2]])
		for t = 0, 0.99, 0.25 do
			local p = a:Lerp(b, t)
			glowworms(f, p.X, p.Z, F1, 2, 2, t == 0)
		end
	end
	for _, x in MX do
		for _, z in MZ do
			hangingRoots(f, Vector3.new(x - 5, 0, z - 5), Vector3.new(x + 5, 0, z + 5), 3, F1)
		end
	end
	for _, s in { { -60, 270, 0.9 }, { -150, 290, 1.1 }, { -126, 312, 0.8 }, { -76, 314, 1 } } do
		put("Mushroom", f, s[1], s[2], F1, nil, s[3], true)
	end
	put("Signpost", f, -48, 309, F1, math.rad(90), "ROOT MAZE")
	fill(f, -104, 300, F1, C.worm, 46, 0.35)
	-- Dripping Hall: stalactites, drips, mossy pillars, an old mine's supports and cart.
	for _ = 1, 26 do
		local x, z = rng:NextNumber(34, 80), rng:NextNumber(276, 332)
		local top = roof(x, F1 + 3, z)
		if top and top - F1 > 18 then
			local len = rng:NextNumber(2, 6)
			local stal = part(
				f,
				"Stalactite",
				Vector3.new(len * 0.35, len, len * 0.35),
				CFrame.new(x, top - len / 2 + 0.5, z) * CFrame.Angles(0, rng:NextNumber(0, 3), 0),
				C.stone,
				M.Limestone,
				SOFT
			)
			stal.Shape = Enum.PartType.Block
			part(
				f,
				"Tip",
				Vector3.new(len * 0.18, len * 0.5, len * 0.18),
				CFrame.new(x, top - len - len * 0.1, z),
				C.stone,
				M.Limestone,
				SOFT
			)
		end
	end
	for _, p in { { 44, 284 }, { 72, 286 }, { 66, 330 } } do
		local gy = ground(p[1], p[2], F1)
		local top = roof(p[1], F1 + 3, p[2])
		if gy and top then
			local col = part(
				f,
				"MossPillar",
				Vector3.new(top - gy + 2, 5, 5),
				CFrame.new(p[1], (gy + top) / 2, p[2]) * CFrame.Angles(0, 0, math.rad(90)),
				C.stone,
				M.Slate
			)
			col.Shape = Enum.PartType.Cylinder
			part(f, "Moss", Vector3.new(5.4, 4, 5.4), CFrame.new(p[1], gy + 2, p[2]), C.moss, M.LeafyGrass, SOFT).Shape =
				Enum.PartType.Cylinder
			rootPath(f, {
				Vector3.new(p[1] + 2.4, top, p[2]),
				Vector3.new(p[1] + 2.9, (gy + top) / 2, p[2] + 1),
				Vector3.new(p[1] + 2.2, gy, p[2] + 2.6),
			}, 0.9, 0.5)
		end
	end
	for _, z in { 278, 330 } do
		put("Support", f, 33.5, z, F1, math.rad(90))
	end
	put("Support", f, 80.5, 286, F1, math.rad(-90))
	put("BrokenCart", f, 74, 324, F1, math.rad(70))
	put("Lantern", f, 33, 302, F1, math.rad(90))
	put("Lantern", f, 81, 318, F1, math.rad(-90))
	local drips = ghost(f, "Drips", Vector3.new(44, 0.5, 52), CFrame.new(57, F1 + 26, 304))
	local d = Instance.new("ParticleEmitter")
	d.Color = ColorSequence.new(Color3.fromRGB(190, 230, 220))
	d.Size = NumberSequence.new(0.2)
	d.Rate = 14
	d.Lifetime = NumberRange.new(0.9, 1.1)
	d.Acceleration = Vector3.new(0, -60, 0)
	d.Speed = NumberRange.new(0)
	d.Parent = drips
	fill(f, 57, 304, F1, Color3.fromRGB(190, 230, 200), 50, 0.5)
	-- Glowworm Grotto: a low roof full of glowworms.
	glowworms(f, 107, 306, F1, 60, 13, true)
	fill(f, 107, 306, F1, C.worm, 30, 0.4)
	for _, s in { { 96, 288 }, { 118, 324 }, { 117, 290 } } do
		put("FungusCluster", f, s[1], s[2], F1)
	end
end
task.wait()

---------------------------------------------------------------- layer 2

do
	local f = folder(dressing, "Layer2")
	-- Fern Hollow: ferns everywhere, a light shaft down through the roots.
	for _ = 1, 40 do
		put("Fern", f, rng:NextNumber(-152, -84), rng:NextNumber(364, 400), F2, nil, rng:NextNumber(0.8, 1.6))
	end
	for _ = 1, 10 do
		put("Fern", f, rng:NextNumber(-150, -130), rng:NextNumber(344, 352), F1 - 6, nil, 0.8)
	end
	local shaft = mark("LightShaft")
	local top = Vector3.new(shaft.Position.X, -50, shaft.Position.Z)
	local beam = part(
		f,
		"LightShaft",
		Vector3.new(40, 10, 10),
		CFrame.new(top.X, F2 + 22, top.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(255, 250, 210),
		M.Neon,
		SOFT
	)
	beam.Shape = Enum.PartType.Cylinder
	beam.Transparency = 0.88
	local sun = ghost(f, "Sun", Vector3.new(1, 1, 1), CFrame.new(top.X, -52, top.Z))
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Color = Color3.fromRGB(255, 248, 215)
	spot.Range = 60
	spot.Angle = 50
	spot.Brightness = 4
	spot.Shadows = true
	spot.Parent = sun
	local motes = ghost(f, "Motes", Vector3.new(9, 30, 9), CFrame.new(top.X, F2 + 16, top.Z))
	local m = Instance.new("ParticleEmitter")
	m.Color = ColorSequence.new(Color3.fromRGB(255, 250, 220))
	m.LightEmission = 0.6
	m.Size = NumberSequence.new(0.15)
	m.Rate = 8
	m.Lifetime = NumberRange.new(4, 6)
	m.Speed = NumberRange.new(0.2, 0.5)
	m.SpreadAngle = Vector2.new(180, 180)
	m.Parent = motes
	rootArch(f, Vector3.new(-156, F2 + 4, 360), Vector3.new(-80, F2 + 6, 398), 20, 3, 2)
	rootArch(f, Vector3.new(-140, F2 + 2, 404), Vector3.new(-96, F2 + 3, 352), 22, 2.6, 1.6)
	fill(f, -130, 372, F2, Color3.fromRGB(210, 255, 190), 50, 0.6)
	-- The talking mushroom's nook, off the west wall.
	local nook = mark("MushroomNook")
	local ny = ground(nook.Position.X, nook.Position.Z, F2)
	if ny then
		place(make("TalkingMushroom"), f, Vector3.new(nook.Position.X - 1.5, ny - 0.1, nook.Position.Z), math.rad(-90))
	end
	for _, dz in { -6, 6 } do
		put("Mushroom", f, nook.Position.X + 2, nook.Position.Z + dz, F2, nil, 0.8, true)
	end
	-- Puddle Walk: mossy boulders by the walls, ferns, a lantern.
	for _, b in { { -60, 392, 4 }, { -20, 393, 5 }, { 8, 392, 3.5 }, { -44, 362, 3.5 } } do
		put("Boulder", f, b[1], b[2], F2, nil, b[3])
	end
	for _ = 1, 14 do
		put("Fern", f, rng:NextNumber(-62, 10), rng:NextNumber(362, 394), F2, nil, rng:NextNumber(0.7, 1.2))
	end
	put("Lantern", f, -62, 378, F2, math.rad(90))
	fill(f, -26, 376, F2, Color3.fromRGB(200, 255, 200), 44, 0.5)
	-- The Lichen Wall: pale glowing lichen on its north wall.
	for _ = 1, 40 do
		local x, y = rng:NextNumber(32, 96), F2 + rng:NextNumber(4, 18)
		local at, normal = wallHit(Vector3.new(x, y, 384), Vector3.new(0, 0, 1))
		if at and normal.Z < -0.3 then
			local s = rng:NextNumber(0.8, 2.2)
			local p = part(
				f,
				"Lichen",
				Vector3.new(s, s * 0.7, 0.2),
				CFrame.lookAt(at + normal * 0.05, at + normal),
				C.pale,
				if rng:NextNumber() < 0.4 then M.Neon else M.SmoothPlastic,
				SOFT
			)
			p.Transparency = if p.Material == M.Neon then 0.35 else 0
		end
	end
	fill(f, 64, 384, F2, C.pale, 50, 0.45)
	put("Support", f, 31.5, 392, F2, math.rad(90))
	-- Hidden area 1: hanging roots across the passage east of the Lichen Wall (walk through).
	local curtain = mark("RootCurtain")
	for z = 364.5, 377.5, 0.9 do
		local top2 = roof(100.4, F2 + 3, z) or (F2 + 16)
		local gy = ground(100.4, z, F2) or (F2 + 1.7)
		limb(
			f,
			"CurtainRoot",
			Vector3.new(100.4 + rng:NextNumber(-0.3, 0.3), top2 + 1, z),
			Vector3.new(100.4 + rng:NextNumber(-0.4, 0.4), gy + rng:NextNumber(0, 0.6), z + rng:NextNumber(-0.3, 0.3)),
			rng:NextNumber(0.35, 0.6),
			if rng:NextNumber() < 0.5 then C.root else C.rootDark
		)
	end
	local _ = curtain
	put("Lantern", f, 124, 366, F2, math.rad(-90))
	-- The narrow to the Moss Stair: a signpost.
	put("Signpost", f, 64, 398, F2, math.rad(180), "MOSS STAIR")
end
task.wait()

---------------------------------------------------------------- layer 3

do
	local f = folder(dressing, "Layer3")
	-- Rope-and-plank bridges over the stream on the Moss Stair (it runs north at x 84).
	for _, s in { { 426, -100 }, { 442, -108 } } do
		local yl, yr = ground(77, s[1], s[2]), ground(91, s[1], s[2])
		if yl and yr then
			place(make("Bridge", 15, 4), f, Vector3.new(84, math.max(yl, yr) + 0.1, s[1]), math.rad(90))
		end
	end
	-- Stepping stones across where the stream leaves the stair foot.
	for _, x in { 80.5, 83.5, 86.5 } do
		local p = part(
			f,
			"SteppingStone",
			Vector3.new(1.4, 2.6, 2.6),
			CFrame.new(x, F3 + 0.6, 466) * CFrame.Angles(0, 0, math.rad(90)),
			C.stone,
			M.Slate
		)
		p.Shape = Enum.PartType.Cylinder
	end
	for _ = 1, 22 do
		local x = if rng:NextNumber() < 0.5 then rng:NextNumber(55, 72) else rng:NextNumber(96, 109)
		local z = rng:NextNumber(416, 456)
		local floor = if z < 422
			then -96
			elseif z < 430 then -100
			elseif z < 438 then -104
			elseif z < 446 then -108
			else -112
		put("Fern", f, x, z, floor, nil, rng:NextNumber(0.8, 1.4))
	end
	for _, b in { { 56, 420, -96, 4 }, { 108, 436, -104, 4.5 }, { 56, 450, -112, 3.5 } } do
		put("Boulder", f, b[1], b[2], b[3], nil, b[4])
	end
	put("Lantern", f, 54, 426, -100, math.rad(90))
	put("Lantern", f, 110, 446, -108, math.rad(-90))
	fill(f, 82, 436, -104, Color3.fromRGB(170, 255, 200), 50, 0.45)
	-- Spring Pool: lily pads and bubbles.
	for _ = 1, 9 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(1, 6.5)
		place(
			make("LilyPad", rng:NextNumber(1.6, 2.6)),
			f,
			Vector3.new(104 + math.cos(a) * r, F3 - 0.75, 474 + math.sin(a) * r),
			rng:NextNumber(0, 6)
		)
	end
	local spring = ghost(f, "Spring", Vector3.new(4, 0.5, 4), CFrame.new(104, F3 - 2, 474))
	local b = Instance.new("ParticleEmitter")
	b.Color = ColorSequence.new(Color3.fromRGB(220, 255, 240))
	b.Size = NumberSequence.new(0.3, 0.6)
	b.Transparency = NumberSequence.new(0.2, 1)
	b.Rate = 16
	b.Lifetime = NumberRange.new(0.6, 1)
	b.Speed = NumberRange.new(1.5, 3)
	b.Parent = spring
	for _, s in { { 116, 460 }, { 118, 488 }, { 92, 489 } } do
		put("Mushroom", f, s[1], s[2], F3, nil, 0.9, true)
	end
	fill(f, 104, 474, F3, C.fungus, 40, 0.5)
	-- Tangle Bend: a knot of roots arching over the bend.
	for _ = 1, 7 do
		local a = Vector3.new(rng:NextNumber(42, 86), F3 + rng:NextNumber(1, 4), 459)
		local b2 = Vector3.new(rng:NextNumber(42, 86), F3 + rng:NextNumber(1, 4), 489)
		rootArch(f, a, b2, rng:NextNumber(12, 17), rng:NextNumber(1.4, 2.4), 1)
	end
	hangingRoots(f, Vector3.new(44, 0, 462), Vector3.new(84, 0, 486), 16, F3)
	put("Support", f, 42.5, 488, F3, math.rad(90))
	fill(f, 62, 474, F3, Color3.fromRGB(170, 240, 180), 40, 0.4)
end
task.wait()

---------------------------------------------------------------- layer 4

do
	local f = folder(dressing, "Layer4")
	-- Rootknot Deep: roots as thick as houses.
	rootArch(f, Vector3.new(-12, F4 - 2, 432), Vector3.new(26, F4 - 2, 470), 26, 7, 4, C.rootDark)
	rootArch(f, Vector3.new(-10, F4 - 2, 484), Vector3.new(24, F4 + 2, 442), 24, 6, 3.5, C.rootDark)
	rootArch(f, Vector3.new(24, F4 + 14, 430), Vector3.new(-12, F4 + 18, 486), 8, 3.5, 2.5, C.root)
	fill(f, 7, 458, F4, Color3.fromRGB(120, 230, 180), 44, 0.35)
	-- Fungus Bank: glowing fungus along the stream's banks.
	for _, s in
		{
			{ -36, 470 },
			{ -30, 482 },
			{ -18, 476 },
			{ -12, 462 },
			{ -38, 458 },
			{ -22, 462 },
			{ 4, 474 },
			{ 12, 450 },
			{ -14, 450 },
		}
	do
		put("FungusCluster", f, s[1], s[2], F4)
	end
	for _, s in { { -40, 484, 1.4 }, { -10, 484, 1.2 }, { 18, 436, 1.3 } } do
		put("Mushroom", f, s[1], s[2], F4, nil, s[3], true)
	end
	fill(f, -25, 470, F4, C.fungus, 36, 0.35)
	-- Still Water: lily pads on the black-green pool.
	for _ = 1, 12 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(1, 7)
		place(
			make("LilyPad", rng:NextNumber(1.6, 2.8)),
			f,
			Vector3.new(-32 + math.cos(a) * r, F4 - 0.75, 432 + math.sin(a) * r),
			rng:NextNumber(0, 6)
		)
	end
	fill(f, -32, 432, F4, Color3.fromRGB(90, 200, 150), 36, 0.35)
	-- Bridges over the stream where the walk crosses it.
	for _, s in { { -4, 468, 0 }, { -16, 456, math.rad(90) } } do
		local y = ground(s[1] + (if s[3] == 0 then 6 else 0), s[2] + (if s[3] == 0 then 0 else 6), F4)
		if y then
			place(make("Bridge", 14, 4), f, Vector3.new(s[1], y + 0.1, s[2]), s[3] + math.rad(90))
		end
	end
	put("Lantern", f, -52, 426, F4, math.rad(90))
	put("Signpost", f, -54, 436.5, F4, math.rad(90), "OLD WELL")
end
task.wait()

---------------------------------------------------------------- layer 5

do
	local f = folder(dressing, "Layer5")
	-- Green Bedrock and Dark Loam: dark, roots hanging from the roof, a few mushrooms.
	hangingRoots(f, Vector3.new(-150, 0, 420), Vector3.new(-92, 0, 420), 22, F5)
	hangingRoots(f, Vector3.new(-94, 0, 418), Vector3.new(-74, 0, 446), 10, F5)
	for _, s in { { -148, 414 }, { -136, 427 }, { -100, 414 }, { -76, 444 } } do
		put("Mushroom", f, s[1], s[2], F5, nil, 1, true)
	end
	fill(f, -84, 431, F5, Color3.fromRGB(90, 190, 130), 34, 0.3)
	fill(f, -121, 420, F5, Color3.fromRGB(90, 190, 130), 40, 0.3)
	-- The Mother Root: a colossal glowing root from the roof down into the well.
	local roofY = roof(WELL.X, F5 + 3, WELL.Z) or (F5 + 50)
	local pts = {
		Vector3.new(WELL.X + 4, roofY + 4, WELL.Z + 3),
		Vector3.new(WELL.X + 5, roofY - 10, WELL.Z + 4),
		Vector3.new(WELL.X + 2, F5 + 22, WELL.Z + 2),
		Vector3.new(WELL.X - 1, F5 + 10, WELL.Z),
		Vector3.new(WELL.X, F5 - 2, WELL.Z),
		Vector3.new(WELL.X + 1, F5 - 12, WELL.Z - 1),
	}
	local mother = folder(f, "MotherRoot")
	rootPath(mother, pts, 11, 5, C.rootDark)
	for i = 1, #pts - 1 do
		for k = 0, 2 do
			local a = pts[i]:Lerp(pts[i + 1], 0.15 + k * 0.3)
			local t = k * 2.1 + i
			local r = 5.4 - i * 0.7
			local vein = part(
				mother,
				"Vein",
				Vector3.new(0.4, 4, 0.4),
				CFrame.new(a + Vector3.new(math.cos(t) * r, 0, math.sin(t) * r)) * CFrame.Angles(0.3, t, 0.2),
				C.glow,
				M.Neon,
				SOFT
			)
			vein.Transparency = 0.1
		end
		local glow = ghost(mother, "Glow", Vector3.new(1, 1, 1), CFrame.new(pts[i]:Lerp(pts[i + 1], 0.5)))
		light(glow, C.glow, 34, 1.3)
	end
	-- Its roots across the dome to the walls.
	for _, deg in { 15, 100, 190, 260, 330 } do
		local t = math.rad(deg)
		local wall = WELL + Vector3.new(math.cos(t) * 31, 18, math.sin(t) * 31)
		rootArch(mother, pts[2] + Vector3.new(0, -4, 0), wall, 6, 3, 1.6, C.root)
	end
	-- A low stone rim round the well, open where the stream pours in.
	for i = 0, 17 do
		local t = i / 18 * math.pi * 2
		local dir = Vector3.new(math.cos(t), 0, math.sin(t))
		local inflow = math.abs(math.deg(t) - 315) < 18
		if not inflow then
			local p = WELL + dir * 10.4
			local y = ground(p.X, p.Z, F5) or (F5 + 1.7)
			part(
				f,
				"RimStone",
				Vector3.new(1.6, 1.8, 3.8),
				CFrame.lookAt(Vector3.new(p.X, y + 0.6, p.Z), Vector3.new(p.X, y + 0.6, p.Z) + dir)
					* CFrame.Angles(0, 0, rng:NextNumber(-0.06, 0.06)),
				C.stone,
				M.Slate
			)
		end
	end
	-- Hidden area 2: the frog's sunken cellar, through the ledge on the well's west side.
	local cellar = mark("Cellar")
	for i = 1, 5 do
		local a = i * 1.25
		local p = cellar.Position + Vector3.new(math.cos(a) * 4, 0, math.sin(a) * 6)
		place(make("LilyPad", 2.4), f, Vector3.new(p.X, F5 - 0.75, p.Z), a)
		place(make("Frog"), f, Vector3.new(p.X, F5 - 0.62, p.Z), a + math.pi)
	end
	local cl = ghost(f, "CellarGlow", Vector3.new(1, 1, 1), CFrame.new(cellar.Position + Vector3.new(0, 3, 0)))
	light(cl, C.glow, 18, 0.7)
	-- The exit tunnel to Cave 3's ledge: lanterns and a signpost at the lookout.
	for _, x in { -110, -80, -50 } do
		put("Lantern", f, x, 498.5, F5, math.rad(180))
	end
	local ledge = mark("ExitLedge")
	put("Signpost", f, ledge.Position.X - 12, 509, F5, math.rad(180), "CRYSTAL CAVERNS")
	fill(f, -24, 504, F5, C.lamp, 30, 0.4)
end
task.wait()

local n = 0
for _, d in dressing:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return `cave 2 world built: {n} dressing parts`
