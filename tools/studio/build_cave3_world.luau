--!nocheck
-- Cave 3 rebuild, step 2 (docs/caves/cave03-crystal-caverns.md): everything on top of the
-- terrain and structure from build_cave3_cathedral.luau. Run in Studio's Edit data model
-- (Studio MCP execute_luau) after that script and before build_exploration.luau and
-- place_nodes.luau. Re-running replaces what it built (tag "Cave3World").
--
--   * KingStatue: the Sleeping Dwarf King, a placeholder of big parts (throne, body, bowed head
--     with closed eyes, selenite beard, crown, arms, cloak, armour, the pickaxe planted between
--     his knees), about 100 tall, pivot at the centre of the throne base on the floor, facing
--     the entrance (-z). Nothing in it collides, is hit by rays or is touched; players never
--     come within 12 studs of it. Its two lights (the crown jewel and the chest glow) are
--     separate parts in Dressing.Lights, so a custom model can replace the statue by pivot.
--   * Area boxes: one height band per layer over the whole dome (L1 leaves out the entrance
--     ledge, which is Cave 2's side of the Chime Gate), plus a small FastTravel Area on each
--     lower layer by the stair's foot.
--   * Cave3.Gate, the Chime Gate: a row of tuned crystals at the end of the entrance ledge,
--     the sign on them. Bought, they ring a rising scale and rise away, then the crystal bridge
--     grows tile by tile to Echo Hall's landing (GateController open poses: each tile starts
--     hidden under its place; Chime and PeekSeconds attributes). The walkable deck under it is
--     Structure.Floors.ChimeBridgeDeck, behind the gate.
--   * Layer blockers in the stair's top mouths: a lattice of crystal bars that pulls up into
--     the roof (2), a frosted selenite wall that cracks and slides apart (3), a fallen giant
--     crystal that bursts into shards (4), a red-veined door in a ring of lit crystals that
--     sinks into the floor (5).
--   * The camp from ServerStorage.Cave3Parked at the north end of Echo Hall.
--   * Props (low-poly parts, none of them collide): selenite wands, crystal chimes, the gem
--     cutter's workshop, mirror plates (these do collide: they make the Glass Narrows),
--     fluorite and iolite clusters, geode shells, the scrying basin, quartz spires, the light
--     lattice, the halo, web patches, the throne's crystal roots, garnet glow, the prism jewel
--     and its five singing crystals, the vault door, zone signs, and the entrance tunnel's
--     quartz threads. Tags read by CrystalCaveController: SingingCrystal, VaultDoor,
--     CrystalChime, ChimeStep, BreathingLight, RefractionBeam (ShardTile is the cathedral's).

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local TAG = "Cave3World"
local cave3 = workspace.World.Caves.Cave3
local marks = cave3:FindFirstChild("CaveMarks")
assert(marks, "Cave3.CaveMarks is missing: run build_cave3_cathedral.luau first")
local rng = Random.new(33)
local M = Enum.Material

local KX, KZ = -14, 690
local Y = { -130, -152, -174, -196, -218 }
local HUM_Y = -256

local C = {
	sapphire = Color3.fromRGB(58, 64, 168),
	sapphireDark = Color3.fromRGB(36, 40, 112),
	violet = Color3.fromRGB(96, 72, 170),
	selenite = Color3.fromRGB(235, 235, 225),
	iolite = Color3.fromRGB(100, 100, 210),
	lapis = Color3.fromRGB(35, 60, 150),
	gold = Color3.fromRGB(226, 186, 92),
	fluorite = Color3.fromRGB(140, 110, 190),
	fluoriteGreen = Color3.fromRGB(110, 190, 150),
	opal = Color3.fromRGB(230, 220, 240),
	prism = Color3.fromRGB(225, 240, 255),
	garnet = Color3.fromRGB(140, 20, 35),
	garnetGlow = Color3.fromRGB(255, 70, 60),
	wood = Color3.fromRGB(120, 86, 56),
	stone = Color3.fromRGB(96, 96, 112),
	lamp = Color3.fromRGB(255, 196, 130),
	web = Color3.fromRGB(230, 232, 240),
}
-- Each layer's accent light.
local ACCENT = {
	Color3.fromRGB(205, 225, 255),
	Color3.fromRGB(176, 146, 255),
	Color3.fromRGB(110, 150, 255),
	Color3.fromRGB(100, 210, 255),
	Color3.fromRGB(255, 96, 76),
}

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

local function soft(parent, name, size, cf, color, material, extra)
	local props = table.clone(SOFT)
	for k, v in extra or {} do
		props[k] = v
	end
	return part(parent, name, size, cf, color, material, props)
end

local function ghost(parent, name, size, cf)
	return part(parent, name, size, cf, Color3.new(1, 1, 1), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
end

local function light(p, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
	return l
end

local function sound(p, id, volume, speed, range)
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Looped = true
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.RollOffMaxDistance = range or 60
	s.RollOffMinDistance = 6
	s.Playing = true
	s.Parent = p
	return s
end

local function label(board, text, color)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.3
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = color or Color3.fromRGB(230, 240, 255)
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

local function polar(r, deg, y)
	local t = math.rad(deg)
	return Vector3.new(KX + r * math.cos(t), y or 0, KZ + r * math.sin(t))
end

-- X along the radius (outward), Z along the ring, Y up.
local function frame(r, deg, y)
	local t = math.rad(deg)
	return CFrame.fromMatrix(polar(r, deg, y), Vector3.new(math.cos(t), 0, math.sin(t)), Vector3.yAxis)
end

local function mark(name, filter)
	for _, m in marks:GetChildren() do
		if m.Name == name and (not filter or filter(m)) then
			return m
		end
	end
	error(`Cave3.CaveMarks.{name} is missing`)
end

-- A pointed crystal: a prism with a tapered tip, standing at `base` leaning by `lean`.
local function crystal(parent, base, h, w, color, material, lean, extra)
	local cf = CFrame.new(base) * (lean or CFrame.identity)
	local body = soft(
		parent,
		"Crystal",
		Vector3.new(w, h * 0.75, w),
		cf * CFrame.new(0, h * 0.375, 0) * CFrame.Angles(0, math.rad(45), 0),
		color,
		material or M.Glass,
		extra
	)
	local tip = soft(
		parent,
		"CrystalTip",
		Vector3.new(w * 0.7, h * 0.3, w * 0.7),
		cf * CFrame.new(0, h * 0.75 + h * 0.13, 0) * CFrame.Angles(0, math.rad(45), 0),
		color:Lerp(Color3.new(1, 1, 1), 0.25),
		material or M.Glass,
		extra
	)
	tip.Shape = Enum.PartType.Wedge
	tip.CFrame = cf * CFrame.new(0, h * 0.75 + h * 0.12, 0) * CFrame.Angles(0, math.rad(45), 0)
	return body
end

-- A cluster of 3 to 5 crystals around `base`.
local function cluster(parent, base, size, colors, material)
	local n = rng:NextInteger(3, 5)
	for i = 1, n do
		local a = rng:NextNumber(0, math.pi * 2)
		local off = Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(0, size * 0.4)
		local lean = CFrame.Angles(rng:NextNumber(-0.45, 0.45), rng:NextNumber(0, 6), rng:NextNumber(-0.45, 0.45))
		crystal(
			parent,
			base + off,
			size * rng:NextNumber(0.6, 1.2),
			size * rng:NextNumber(0.18, 0.3),
			colors[(i - 1) % #colors + 1],
			material,
			lean,
			{ Transparency = 0.15 }
		)
	end
end

---------------------------------------------------------------- clear an earlier run

for _, old in CollectionService:GetTagged(TAG) do
	if old.Parent then
		old:Destroy()
	end
end
-- Layer folders are shared with build_exploration and place_nodes (pockets, NodeSpawns), so
-- they are never tagged: a rerun must not delete what the other scripts put in them.
local L = {}
for l = 1, 5 do
	local f = cave3:FindFirstChild(`Layer{l}`)
	if not f then
		f = Instance.new("Folder")
		f.Name = `Layer{l}`
		f.Parent = cave3
	end
	L[l] = f
end
for _, holder in { cave3, L[2], L[3], L[4], L[5] } do
	for _, c in holder:GetChildren() do
		if (c.Name == "Area" or c.Name == "Gate") and c:IsA("BasePart") then
			c:Destroy()
		end
	end
end
local dressing = folder(cave3, "Dressing")
local lights = folder(dressing, "Lights")

---------------------------------------------------------------- the Sleeping King

do
	local old = cave3:FindFirstChild("KingStatue")
	if old then
		old:Destroy()
	end
	local king = Instance.new("Model")
	king.Name = "KingStatue"
	local function k(name, size, cf, color, material, extra)
		local props = table.clone(SOFT)
		for key, v in extra or {} do
			props[key] = v
		end
		return part(king, name, size, cf, color, material or M.Glass, props)
	end
	local O = CFrame.identity -- built at the origin, moved by pivot at the end
	-- The throne.
	k("ThroneBase", Vector3.new(60, 20, 50), O * CFrame.new(0, 10, 4), C.sapphireDark, M.Glass)
	k("ThroneStep", Vector3.new(50, 4, 8), O * CFrame.new(0, 2, -25), C.sapphireDark, M.Glass)
	k("ThroneBack", Vector3.new(56, 78, 8), O * CFrame.new(0, 59, 26), C.sapphireDark, M.Glass)
	for i, x in { -20, 0, 20 } do
		local h = if i == 2 then 22 else 14
		local spike = k("ThroneSpike", Vector3.new(8, h, 6), O * CFrame.new(x, 98 + h / 2, 26), C.iolite, M.Glass)
		spike.Shape = Enum.PartType.Wedge
	end
	for _, s in { -1, 1 } do
		k("ThroneArm", Vector3.new(8, 14, 38), O * CFrame.new(s * 31, 27, 4), C.sapphireDark, M.Glass)
		k("ArmGem", Vector3.new(6, 6, 6), O * CFrame.new(s * 31, 36, -14), C.opal, M.Glass)
	end
	-- Legs, boots, the lap.
	k("Lap", Vector3.new(40, 12, 26), O * CFrame.new(0, 26, 6), C.sapphire)
	for _, s in { -1, 1 } do
		k("Thigh", Vector3.new(14, 12, 30), O * CFrame.new(s * 11, 26, -10), C.sapphire)
		k("Shin", Vector3.new(12, 26, 12), O * CFrame.new(s * 12, 13, -26), C.lapis, M.Glass)
		k("Boot", Vector3.new(14, 8, 18), O * CFrame.new(s * 12, 4, -30), C.sapphireDark)
		k("KneePlate", Vector3.new(13, 8, 4), O * CFrame.new(s * 12, 27, -26), C.lapis, M.Glass)
	end
	-- Body, armour, cloak.
	k("Torso", Vector3.new(40, 38, 24), O * CFrame.new(0, 51, 10), C.sapphire)
	k("Breastplate", Vector3.new(30, 22, 2), O * CFrame.new(0, 56, -2.5), C.lapis, M.Glass)
	for i = 1, 5 do
		k("GoldFleck", Vector3.new(1.4, 1.4, 0.6), O * CFrame.new(rng:NextNumber(-12, 12), rng:NextNumber(48, 64), -3.8), C.gold, M.Neon)
	end
	k("Belt", Vector3.new(42, 5, 26), O * CFrame.new(0, 34, 9), C.gold, M.Metal)
	k("Cloak", Vector3.new(54, 52, 4), O * CFrame.new(0, 46, 22), C.fluorite, M.Glass)
	for _, s in { -1, 1 } do
		k("CloakFold", Vector3.new(6, 44, 8), O * CFrame.new(s * 27, 44, 18), C.fluoriteGreen, M.Glass)
		k("Pauldron", Vector3.new(16, 10, 22), O * CFrame.new(s * 26, 66, 10), C.lapis, M.Glass)
		k("UpperArm", Vector3.new(11, 26, 11), O * CFrame.new(s * 25, 50, 2), C.sapphire)
		k("Forearm", Vector3.new(10, 10, 24), O * CFrame.new(s * 15, 40, -10), C.sapphire)
		k("Hand", Vector3.new(9, 10, 9), O * CFrame.new(s * 6, 40, -24), C.sapphire)
	end
	-- The pickaxe, planted point-down between his knees; its prism head in the floor.
	local haft = k("PickHaft", Vector3.new(56, 3.5, 3.5), O * CFrame.new(0, 28, -26) * CFrame.Angles(0, 0, math.rad(90)), C.wood, M.Wood)
	haft.Shape = Enum.PartType.Cylinder
	k("PickHead", Vector3.new(36, 6, 6), O * CFrame.new(0, 3, -26), C.prism, M.Glass, { Transparency = 0.1 })
	for _, s in { -1, 1 } do
		local point = k("PickPoint", Vector3.new(6, 6, 8), O * CFrame.new(s * 21, 3, -26) * CFrame.Angles(0, math.rad(s * 90), 0), C.prism, M.Glass)
		point.Shape = Enum.PartType.Wedge
	end
	-- Neck, the bowed head, the closed eyes, the beard, the crown.
	k("Neck", Vector3.new(14, 6, 14), O * CFrame.new(0, 72, 6), C.sapphire)
	local head = O * CFrame.new(0, 82, 0) * CFrame.Angles(math.rad(-20), 0, 0)
	k("Head", Vector3.new(24, 24, 22), head, C.sapphire)
	k("Nose", Vector3.new(5, 7, 5), head * CFrame.new(0, -1, -12), C.sapphire)
	for _, s in { -1, 1 } do
		k("ClosedEye", Vector3.new(6, 0.8, 0.8), head * CFrame.new(s * 6, 3, -11.2), C.sapphireDark, M.SmoothPlastic)
		k("Brow", Vector3.new(8, 2, 3), head * CFrame.new(s * 6, 6, -11), C.selenite, M.Glass)
		k("HairStrand", Vector3.new(4, 26, 4), head * CFrame.new(s * 12, -6, 6) * CFrame.Angles(0, 0, math.rad(s * 6)), C.selenite, M.Glass)
	end
	k("Moustache", Vector3.new(16, 3, 4), head * CFrame.new(0, -5, -12), C.selenite, M.Glass)
	k("Beard", Vector3.new(24, 30, 8), O * CFrame.new(0, 55, -10) * CFrame.Angles(math.rad(-8), 0, 0), C.selenite, M.Glass, { Transparency = 0.05 })
	for _, x in { -8, 0, 8 } do
		k("BeardStrand", Vector3.new(5, 14, 5), O * CFrame.new(x, 37, -12), C.selenite, M.Glass)
	end
	k("CrownBand", Vector3.new(26, 6, 24), head * CFrame.new(0, 14, 0), C.gold, M.Metal)
	for i = -2, 2 do
		local spike = k("CrownPoint", Vector3.new(4, 8, 3), head * CFrame.new(i * 5.5, 21, -10.5), C.iolite, M.Glass)
		spike.Shape = Enum.PartType.Wedge
	end
	king.WorldPivot = CFrame.identity
	king:PivotTo(CFrame.new(KX, Y[5], KZ))
	king.Parent = cave3
	tag(king)
	-- The lights stay outside the model: the crown jewel and the slow glow in his chest.
	local headWorld = CFrame.new(KX, Y[5], KZ) * head
	local jewel = soft(lights, "CrownJewel", Vector3.new(5, 5, 5), headWorld * CFrame.new(0, 15, -12.6) * CFrame.Angles(0, 0, math.rad(45)), C.prism, M.Neon)
	light(jewel, Color3.fromRGB(220, 235, 255), 60, 2)
	CollectionService:AddTag(jewel, "BreathingLight")
	local chest = soft(lights, "ChestGlow", Vector3.new(9, 9, 9), CFrame.new(KX, Y[5] + 56, KZ - 4.4), Color3.fromRGB(150, 120, 255), M.Neon, { Shape = Enum.PartType.Ball, Transparency = 0.2 })
	light(chest, Color3.fromRGB(150, 120, 255), 60, 3)
	CollectionService:AddTag(chest, "BreathingLight")
	-- Soft violet fill round his body, so he reads from every ring.
	for _, h in { 20, 50, 85 } do
		for _, s in { -1, 1 } do
			local p = ghost(lights, "KingFill", Vector3.one, CFrame.new(KX + s * 44, Y[5] + h, KZ - 30))
			light(p, Color3.fromRGB(130, 120, 255), 50, 0.8)
		end
	end
end
task.wait()

---------------------------------------------------------------- Area boxes

local function area(holder, x0, x1, z0, z1, y0, y1, fastTravel)
	local a = ghost(holder, "Area", Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
	if fastTravel then
		a:SetAttribute("FastTravel", true)
	end
	return tag(a)
end
local XA, XB, ZA, ZB = KX - 216, KX + 216, 516, 906
-- L1 (from the Chime Gate at z 569; the ledge x -28..0 south of it is Cave 2's side).
area(cave3, XA, XB, 572, ZB, Y[1] - 4, -100)
area(cave3, XA, -28, ZA + 4, 572, Y[1] - 4, -100)
area(cave3, 0, XB, ZA + 4, 572, Y[1] - 4, -100)
-- L2 to L4: bands between the decks; L5 down to the Hum Chamber and the exit tunnel.
for l = 2, 4 do
	area(L[l], XA, XB, ZA, ZB, Y[l] - 4, Y[l - 1] - 4)
end
area(L[5], XA, XB, ZA, 880, -262, Y[4] - 4)
-- Fast Travel spots by each stair's foot.
for l, deg in { [2] = 28, [3] = 118, [4] = 208, [5] = 298 } do
	local p = polar(124, deg, Y[l])
	area(L[l], p.X - 6, p.X + 6, p.Z - 6, p.Z + 6, Y[l], Y[l] + 12, true)
end
task.wait()

---------------------------------------------------------------- gates

local function piece(g, size, cf, color, material, attrs, shape)
	local p = part(g, "Piece", size, cf, color, material, { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	if shape then
		p.Shape = shape
	end
	for key, v in attrs or {} do
		p:SetAttribute(key, v)
	end
	return p
end

-- A gate collider: `w` wide, `h` tall from `bottom`, centred at `at`, facing `dir`.
local function gate(parent, at, bottom, dir, w, h)
	local pos = Vector3.new(at.X, bottom + h / 2, at.Z)
	return tag(part(parent, "Gate", Vector3.new(w, h, 1.5), CFrame.lookAt(pos, pos + dir), C.prism, M.SmoothPlastic, { Transparency = 1 }))
end

-- The Chime Gate.
do
	local at = mark("ChimeGate").Position -- (-14, -130, 569)
	local g = gate(cave3, at, Y[1] - 1, Vector3.zAxis, 16, 22)
	g:SetAttribute("PeekSeconds", 4.2)
	local NOTES = { C.selenite, C.opal, C.iolite, C.fluorite, C.sapphire, C.iolite, C.prism }
	for i = 1, 7 do
		local x = at.X - 6.6 + (i - 1) * 2.2
		local h = 7 + i * 1.3
		local cf = CFrame.new(x, Y[1] + h / 2, at.Z)
		local p = piece(g, Vector3.new(1.8, h, 1.8), cf * CFrame.Angles(0, math.rad(45), 0), NOTES[i], M.Glass, {
			OpenCFrame = cf * CFrame.new(0, 26 + i * 1.5, 0) * CFrame.Angles(0, math.rad(45 + 90), 0),
			OpenDelay = (i - 1) * 0.16,
			OpenTransparency = 1,
			Chime = 0.75 + (i - 1) * 0.09,
		})
		p.Transparency = 0.1
		local tip = piece(g, Vector3.new(1.4, 2.4, 1.4), cf * CFrame.new(0, h / 2 + 1.1, 0), NOTES[i]:Lerp(Color3.new(1, 1, 1), 0.4), M.Neon, {
			OpenCFrame = cf * CFrame.new(0, 26 + i * 1.5 + h / 2 + 1.1, 0),
			OpenDelay = (i - 1) * 0.16,
			OpenTransparency = 1,
		})
		tip.Shape = Enum.PartType.Ball
	end
	-- The sign hangs on the crystals; it rises with them.
	local signCf = CFrame.new(at.X, Y[1] + 6, at.Z - 1.4) * CFrame.Angles(0, math.rad(180), 0)
	local sign = piece(g, Vector3.new(11, 3, 0.4), signCf, Color3.fromRGB(70, 66, 120), M.Glass, {
		OpenCFrame = signCf + Vector3.new(0, 40, 0),
		OpenDelay = 0.5,
		OpenTransparency = 1,
	})
	label(sign, "CRYSTAL CAVERNS", Color3.fromRGB(220, 230, 255))
	g:SetAttribute("LabelHeight", Y[1] + 14 - g.Position.Y)
	-- The bridge grows: 10 rows of tiles from the ledge to the landing, each rising from 6
	-- studs under its place and fading in, with rails; about 3 s in all.
	for row = 0, 9 do
		local z = at.Z + 1.5 + row * 3
		local final = CFrame.new(at.X, Y[1] - 0.5, z)
		local delay = 1.2 + row * 0.25
		piece(g, Vector3.new(11.6, 1, 2.9), final - Vector3.new(0, 6, 0), if row % 2 == 0 then C.prism else C.opal, M.Glass, {
			OpenCFrame = final,
			OpenDelay = delay,
			OpenTransparency = 0.15,
			Chime = if row % 3 == 0 then 1.2 + row * 0.04 else nil,
		}).Transparency = 1
		for _, s in { -1, 1 } do
			local rail = CFrame.new(at.X + s * 5.6, Y[1] + 1.3, z)
			piece(g, Vector3.new(0.6, 2.6, 3), rail - Vector3.new(0, 6, 0), C.iolite, M.Glass, {
				OpenCFrame = rail,
				OpenDelay = delay + 0.1,
				OpenTransparency = 0.3,
			}).Transparency = 1
		end
		local glint = CFrame.new(at.X, Y[1] + 0.05, z)
		piece(g, Vector3.new(0.4, 0.1, 2.6), glint - Vector3.new(0, 6, 0), Color3.fromRGB(170, 200, 255), M.Neon, {
			OpenCFrame = glint,
			OpenDelay = delay + 0.15,
			OpenTransparency = 0.2,
		}).Transparency = 1
	end
	-- The walkable deck under the grown bridge chimes faintly when walked on.
	local deck = cave3.Structure.Floors:FindFirstChild("ChimeBridgeDeck")
	if deck then
		CollectionService:AddTag(deck, "ChimeStep")
	end
end
task.wait()

-- The layer blockers, in the stair's top mouths (StairTop marks: frame at r 150 on the upper
-- deck; the collider stands across the mouth at r 146).
local function blockerAt(flight)
	local m = mark("StairTop", function(x)
		return x:GetAttribute("Flight") == flight
	end)
	local deg = m:GetAttribute("Deg")
	return deg, frame(146, deg, Y[flight]), Y[flight]
end

-- 2: a lattice of crystal bars; it pulls up into the roof.
do
	local deg, f, y = blockerAt(1)
	local g = gate(L[2], f.Position, y - 1, f.XVector, 18, 23)
	for i = -3, 3 do
		local cf = f * CFrame.new(0, 9, i * 2.1)
		piece(g, Vector3.new(1, 19, 1), cf, C.opal, M.Glass, {
			OpenCFrame = cf + Vector3.new(0, 18, 0),
			OpenDelay = math.abs(i) * 0.05,
			OpenTransparency = 0.6,
		}).Transparency = 0.15
	end
	for j = 0, 2 do
		local cf = f * CFrame.new(0, 3 + j * 6, 0)
		piece(g, Vector3.new(1, 0.8, 14.5), cf, C.fluorite, M.Glass, {
			OpenCFrame = cf + Vector3.new(0, 18, 0),
			OpenTransparency = 0.6,
		}).Transparency = 0.15
	end
	g:SetAttribute("LabelHeight", y + 9 - g.Position.Y)
end

-- 3: a frosted selenite wall; it cracks and its halves slide apart into the walls.
do
	local deg, f, y = blockerAt(2)
	local g = gate(L[3], f.Position, y - 1, f.XVector, 18, 23)
	for _, s in { -1, 1 } do
		local cf = f * CFrame.new(0, 9, s * 3.6)
		piece(g, Vector3.new(1.6, 19, 7.4), cf, C.selenite, M.Glass, {
			OpenCFrame = cf * CFrame.new(0, 0, s * 8),
			OpenDelay = 0.15,
		}).Transparency = 0.2
	end
	for i = 1, 4 do
		local cf = f * CFrame.new(-0.9, rng:NextNumber(4, 15), rng:NextNumber(-3, 3)) * CFrame.Angles(rng:NextNumber(-0.9, 0.9), 0, 0)
		piece(g, Vector3.new(0.2, 5, 0.25), cf, Color3.fromRGB(200, 220, 255), M.Neon, {
			OpenCFrame = cf,
			OpenTransparency = 1,
		})
	end
	g:SetAttribute("LabelHeight", y + 9 - g.Position.Y)
end

-- 4: a fallen giant crystal wedged across the stair; it bursts into shards.
do
	local deg, f, y = blockerAt(3)
	local g = gate(L[4], f.Position, y - 1, f.XVector, 18, 23)
	piece(g, Vector3.new(4.5, 22, 4.5), f * CFrame.new(-0.5, 7, 0) * CFrame.Angles(math.rad(62), 0, 0), C.sapphire, M.Glass)
	piece(g, Vector3.new(3, 12, 3), f * CFrame.new(0.5, 4, 4) * CFrame.Angles(math.rad(-40), 0, 0), C.iolite, M.Glass)
	piece(g, Vector3.new(2.6, 10, 2.6), f * CFrame.new(0, 13, -3) * CFrame.Angles(math.rad(25), 0, 0), C.prism, M.Glass)
	for _ = 1, 6 do
		piece(g, Vector3.new(1.4, 1.6, 1.4), f * CFrame.new(rng:NextNumber(-1, 1), rng:NextNumber(0.8, 3), rng:NextNumber(-6, 6)) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), C.iolite, M.Glass)
	end
	g:SetAttribute("LabelHeight", y + 9 - g.Position.Y)
end

-- 5: a red-veined sealed door in a ring of lit crystals; it sinks into the floor.
do
	local deg, f, y = blockerAt(4)
	local g = gate(L[5], f.Position, y - 1, f.XVector, 18, 23)
	local door = f * CFrame.new(0, 9, 0)
	local down = Vector3.new(0, -21, 0)
	piece(g, Vector3.new(2, 19, 14), door, Color3.fromRGB(58, 40, 48), M.Basalt, { OpenCFrame = door + down, OpenDelay = 0.2 })
	for i = 1, 5 do
		local cf = door * CFrame.new(-1.05, rng:NextNumber(-7, 7), rng:NextNumber(-5, 5)) * CFrame.Angles(rng:NextNumber(-1.2, 1.2), 0, 0)
		piece(g, Vector3.new(0.2, rng:NextNumber(4, 8), 0.3), cf, C.garnetGlow, M.Neon, { OpenCFrame = cf + down, OpenDelay = 0.2 })
	end
	-- The ring of lit crystals round the doorway (stays).
	local ring = folder(dressing, "DoorRing")
	for i = 0, 8 do
		local a = math.rad(-90 + i * 22.5)
		local p = (f * CFrame.new(-1.6, 9 + math.sin(a + math.pi / 2) * 10.5, math.cos(a + math.pi / 2) * 8.5)).Position
		local c = soft(ring, "RingCrystal", Vector3.new(1.4, 2.6, 1.4), CFrame.lookAt(p, p + f.XVector) * CFrame.Angles(0, 0, a), C.garnetGlow, M.Neon)
		if i % 4 == 0 then
			light(c, C.garnetGlow, 14, 1)
		end
	end
	g:SetAttribute("LabelHeight", y + 9 - g.Position.Y)
end
task.wait()

---------------------------------------------------------------- the camp, at the north end of Echo Hall

do
	local parked = ServerStorage:FindFirstChild("Cave3Parked")
	local camp = cave3:FindFirstChild("Camp") or (parked and parked:FindFirstChild("Camp"))
	assert(camp, "Cave 3's camp is in neither Cave3 nor ServerStorage.Cave3Parked")
	local arrival = camp:FindFirstChild("Arrival")
	local oldFloor = arrival.Position - Vector3.new(0, arrival.Size.Y / 2, 0)
	local target = mark("Camp").Position + Vector3.new(0, 0, -6) -- (-14, -130, 811)
	local delta = target - oldFloor
	for _, d in camp:GetChildren() do
		for _, p in d:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame += delta
			end
		end
		if d:IsA("BasePart") then
			d.CFrame += delta
		end
	end
	camp.Parent = cave3
	-- Crystal lamps round the camp.
	for _, dx in { -30, 6 } do
		local lamp = soft(dressing, "CampLamp", Vector3.new(1.6, 6, 1.6), CFrame.new(target.X + dx, Y[1] + 3, target.Z + 10), C.prism, M.Neon, { Transparency = 0.2 })
		light(lamp, C.lamp, 30, 1)
	end
end
task.wait()

---------------------------------------------------------------- the way in: Cave 2's tunnel turns to crystal

do
	local f = folder(dressing, "Entrance")
	-- Quartz threads, then glittering walls, from z 520 to the dome.
	for z = 522, 548, 2.5 do
		local k = (z - 522) / 26
		for _, x in { -22.6, -5.4 } do
			if rng:NextNumber() < 0.3 + k * 0.7 then
				local y = -128 + rng:NextNumber(0, 12)
				soft(f, "QuartzThread", Vector3.new(0.3, rng:NextNumber(2, 5) * (0.5 + k), 0.3), CFrame.new(x, y, z) * CFrame.Angles(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)), C.prism:Lerp(C.iolite, k), if k > 0.5 then M.Neon else M.Glass, { Transparency = 0.2 })
			end
		end
	end
	local glitter = ghost(f, "Glitter", Vector3.new(14, 14, 16), CFrame.new(-14, -122, 542))
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(Color3.fromRGB(200, 210, 255))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.15)
	pe.Rate = 8
	pe.Lifetime = NumberRange.new(1.5, 2.5)
	pe.Speed = NumberRange.new(0.2, 0.6)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Parent = glitter
	-- The light shifts from green to blue-violet, and a faint hum rises.
	for i, z in { 516, 530, 544 } do
		local p = ghost(f, "TunnelLight", Vector3.one, CFrame.new(-14, -116, z))
		light(p, Color3.fromRGB(150, 255, 170):Lerp(Color3.fromRGB(160, 140, 255), (i - 1) / 2), 22, 0.8)
	end
	sound(ghost(f, "Hum", Vector3.one, CFrame.new(-14, -122, 548)), 9125879362, 0.25, 0.35, 50)
end

---------------------------------------------------------------- zone signs

local function zoneSign(parent, text, pos, facing, color)
	local cf = CFrame.lookAt(pos, pos + facing)
	soft(parent, "SignPost", Vector3.new(0.6, 5, 0.6), cf * CFrame.new(0, 2.5, 0), C.iolite, M.Glass)
	local board = soft(parent, "ZoneSign", Vector3.new(7, 2, 0.3), cf * CFrame.new(0, 5.6, 0), Color3.fromRGB(60, 58, 100), M.Glass, { Transparency = 0.1 })
	label(board, text, color)
	return board
end

-- A sign on deck `l` at angle `deg`, against the wall, facing the void.
local function ringSign(parent, l, deg, text)
	local p = polar(134, deg, Y[l])
	zoneSign(parent, text, p, (Vector3.new(KX, Y[l], KZ) - p) * Vector3.new(1, 0, 1), ACCENT[l])
end

-- Fill lights along a ring, under the deck above, so no gallery is dark.
local function ringLights(parent, l, from, to, n, r, h, range, brightness)
	for i = 0, n - 1 do
		local deg = from + (to - from) * (i + 0.5) / n
		local p = ghost(parent, "FillLight", Vector3.one, CFrame.new(polar(r or 128, deg, Y[l] + (h or 12))))
		light(p, ACCENT[l], range or 44, brightness or 0.9)
	end
end

---------------------------------------------------------------- layer 1: Echo Hall, the Shard Bridge, the Prism Chamber

do
	local f = folder(dressing, "Layer1")
	ringLights(f, 1, 292, 608, 10, 128, 14, 50, 1)
	-- Selenite wands, like frozen strands of hair, along the wall of Echo Hall and the landing.
	for deg = 296, 460, 7 do
		if deg % 360 > 80 and deg % 360 < 100 then
			continue -- the camp
		end
		local base = polar(rng:NextNumber(137, 140), deg, Y[1])
		crystal(f, base, rng:NextNumber(14, 24), rng:NextNumber(1.2, 2), C.selenite, M.Glass, CFrame.Angles(rng:NextNumber(-0.25, 0.25), 0, rng:NextNumber(-0.25, 0.25)), { Transparency = 0.1 })
	end
	for _, x in { -34, 6 } do
		for _, z in { 600, 624 } do
			crystal(f, Vector3.new(x, Y[1], z), 12, 1.4, C.selenite, M.Glass, CFrame.Angles(0, 0, x < -14 and -0.15 or 0.15), { Transparency = 0.1 })
		end
	end
	-- Crystal pillars under the landing, standing on L3 (scenery).
	for _, x in { -32, 4 } do
		local p = soft(f, "LandingPillar", Vector3.new(3, 40, 3), CFrame.new(x, Y[1] - 24, 610) * CFrame.Angles(0, math.rad(45), 0), C.iolite, M.Glass, { Transparency = 0.2 })
		light(p, ACCENT[1], 18, 0.6)
	end
	local landingLight = ghost(f, "LandingLight", Vector3.one, CFrame.new(-14, Y[1] + 12, 612))
	light(landingLight, ACCENT[1], 40, 0.9)
	-- A crystal under the shoulder platform, so it reads as grown, not floating.
	crystal(f, Vector3.new(-70, Y[1] - 26, 690), 24, 5, C.iolite, M.Glass, CFrame.identity, { Transparency = 0.15 })
	cluster(f, Vector3.new(-65, Y[1], 697), 5, { C.prism, C.opal })
	-- Signs.
	zoneSign(f, "ECHO HALL", Vector3.new(-31, Y[1], 623), Vector3.new(0.6, 0, -1), ACCENT[1])
	ringSign(f, 1, 75, "ECHO HALL")
	ringSign(f, 1, 196, "SHARD BRIDGE")
	ringSign(f, 1, 120, "PRISM CHAMBER")
	-- The Prism Chamber: the prism jewel on a pedestal, its beams, the five singing crystals,
	-- the vault door with the rainbow on it (lowest band first: the order to play them).
	local room = mark("PrismChamber")
	local rf = room.CFrame -- X out from the dome, Z along the wall
	local centre = rf * CFrame.new(-2, 0, 0)
	soft(f, "Pedestal", Vector3.new(4, 3, 4), centre * CFrame.new(0, 1.5, 0), C.stone, M.Marble)
	local prism = soft(f, "PrismJewel", Vector3.new(3.5, 3.5, 3.5), centre * CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(45), math.rad(30), math.rad(45)), C.prism, M.Glass, { Transparency = 0.05 })
	light(prism, Color3.fromRGB(240, 245, 255), 24, 1.5)
	local RAINBOW = {
		Color3.fromRGB(230, 70, 80),
		Color3.fromRGB(245, 150, 60),
		Color3.fromRGB(245, 225, 90),
		Color3.fromRGB(90, 220, 140),
		Color3.fromRGB(130, 110, 245),
	}
	-- Beams across the floor toward the vault, red nearest the jewel's left.
	for i, c in RAINBOW do
		local off = (i - 3) * 1.1
		soft(f, "PrismBeam", Vector3.new(14, 0.1, 0.8), centre * CFrame.new(7.5, 0.06, off) * CFrame.Angles(0, (i - 3) * 0.05, 0), c, M.Neon, { Transparency = 0.25 })
	end
	-- The singing crystals, scattered round the jewel (not in order).
	local spots = { { 4, 9 }, { -8, -6 }, { 6, -9 }, { -9, 7 }, { 10, 2 } }
	local orderAt = { 3, 1, 5, 2, 4 } -- spot i holds the crystal sung orderAt[i]-th
	for i, s in spots do
		local order = orderAt[i]
		local base = (centre * CFrame.new(s[1], 0, s[2])).Position
		local c = crystal(f, base, 7, 1.8, RAINBOW[order], M.Glass, CFrame.identity, { Transparency = 0.1, CanQuery = true })
		c.Name = "SingingCrystal"
		c:SetAttribute("Order", order)
		c:SetAttribute("Pitch", 0.7 + (order - 1) * 0.14)
		CollectionService:AddTag(c, "SingingCrystal")
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Strike"
		pr.ObjectText = "Singing crystal"
		pr.HoldDuration = 0
		pr.MaxActivationDistance = 9
		pr.RequiresLineOfSight = false
		pr.Parent = c
		light(c, RAINBOW[order], 10, 0.6)
	end
	-- The vault door, in the doorway behind the jewel.
	local doorway = mark("VaultDoorway").CFrame
	local door = part(f, "VaultDoor", Vector3.new(2, 16, 13), doorway * CFrame.new(-2, 8, 0), Color3.fromRGB(150, 160, 210), M.Glass, { Transparency = 0.15, Reflectance = 0.2 })
	CollectionService:AddTag(door, "VaultDoor")
	for i, c in RAINBOW do
		soft(door, "Band", Vector3.new(0.2, 1.4, 11), doorway * CFrame.new(-3.05, 2 + i * 2.2, 0), c, M.Neon)
	end
	-- The vault: a soft white glow, light pours out when it opens.
	local vault = mark("Vault")
	local vl = ghost(f, "VaultLight", Vector3.one, vault.CFrame * CFrame.new(0, 9, 0))
	light(vl, Color3.fromRGB(240, 240, 255), 24, 1.4)
	cluster(f, (vault.CFrame * CFrame.new(5, 0, 7)).Position, 6, { C.prism, C.opal, C.iolite })
	cluster(f, (vault.CFrame * CFrame.new(5, 0, -7)).Position, 5, { C.opal, C.prism })
	-- Iolite clusters in the chamber's corners.
	for _, s in { { 14, 13 }, { 14, -13 }, { -14, 13 } } do
		cluster(f, (rf * CFrame.new(s[1], 0, s[2])).Position, 5, { C.iolite, C.opal })
	end
end
task.wait()

---------------------------------------------------------------- layer 2: the Chime Gallery, the Glass Narrows, Violet Hollow

do
	local f = folder(dressing, "Layer2")
	ringLights(f, 2, 0, 360, 10, 126, 12, 46, 1)
	-- Crystal chimes hanging from Echo Hall's deck, like bells braided in his beard.
	for deg = 4, 128, 6 do
		local r = rng:NextNumber(116, 136)
		local len = rng:NextNumber(3, 7)
		local top = Y[1] - 4
		local c = soft(f, "Chime", Vector3.new(0.6, len, 0.6), CFrame.new(polar(r, deg, top - len / 2)), if deg % 12 == 4 then C.opal else C.prism, M.Glass, { Transparency = 0.1 })
		soft(f, "ChimeCord", Vector3.new(0.1, 1, 0.1), CFrame.new(polar(r, deg, top - 0.5)), C.gold, M.Metal)
		CollectionService:AddTag(c, "CrystalChime")
	end
	-- The gem cutter's workshop (abandoned) at 100 degrees, against the wall.
	local w = frame(132, 100, Y[2])
	local wheel = soft(f, "CuttingWheel", Vector3.new(0.8, 5, 5), w * CFrame.new(0, 3.5, -4), C.stone, M.Slate, { Shape = Enum.PartType.Cylinder })
	wheel.CFrame = w * CFrame.new(0, 3.5, -4) * CFrame.Angles(0, math.rad(90), 0)
	soft(f, "WheelStand", Vector3.new(2, 2.5, 3), w * CFrame.new(0, 1.25, -4), C.wood, M.Wood)
	for _, dz in { 3, 9 } do
		soft(f, "Bench", Vector3.new(3, 3, 5), w * CFrame.new(-1, 1.5, dz), C.wood, M.WoodPlanks)
		cluster(f, (w * CFrame.new(-1, 3, dz)).Position, 1.6, { C.fluorite, C.iolite })
	end
	local lantern = soft(f, "Lantern", Vector3.new(1, 1.6, 1), w * CFrame.new(-1, 3.8, 3), C.lamp, M.Neon)
	light(lantern, C.lamp, 18, 1)
	soft(f, "Crate", Vector3.new(2.5, 2.5, 2.5), w * CFrame.new(1, 1.25, 13), C.wood, M.WoodPlanks)
	-- The Glass Narrows: mirrored armour plates from the void side in to r 126, so the way
	-- through is a cut 12 wide along the wall (they collide).
	local narrows = folder(f, "Narrows")
	for i, deg in { 160, 168, 176, 184, 192 } do
		local r0 = 97
		local r1 = 126 + (i % 2)
		part(narrows, "MirrorPlate", Vector3.new(r1 - r0, 17.6, 9), frame((r0 + r1) / 2, deg, Y[2] + 8.8) * CFrame.Angles(0, math.rad(if i % 2 == 0 then 6 else -6), 0), Color3.fromRGB(150, 170, 220), M.Glass, {
			Reflectance = 0.55,
			Transparency = 0.05,
		})
	end
	-- Violet Hollow: banded fluorite and violet iolite, cloak folds on the walls.
	local vh = mark("VioletHollow").CFrame
	for _, s in { { -6, 16 }, { 6, 15 }, { 14, -14 }, { -8, -16 }, { 16, 6 } } do
		cluster(f, (vh * CFrame.new(s[1], 0, s[2])).Position, rng:NextNumber(5, 8), { C.fluorite, C.fluoriteGreen, C.iolite })
	end
	for deg = 205, 255, 10 do
		cluster(f, polar(137, deg, Y[2]), 5, { C.fluorite, C.fluoriteGreen })
	end
	local vl = ghost(f, "VioletLight", Vector3.one, vh * CFrame.new(0, 12, 0))
	light(vl, Color3.fromRGB(170, 110, 255), 34, 1.2)
	-- The glinting seam toward the geode heart (the pocket's cracked wall goes in its mouth).
	local entry = mark("GeodeEntry").CFrame
	for i = 1, 6 do
		local g = soft(f, "SeamGlint", Vector3.new(0.3, 0.3, 0.3), entry * CFrame.new(-5, rng:NextNumber(1, 11), rng:NextNumber(-4, 4)), Color3.fromRGB(255, 240, 200), M.Neon, { Shape = Enum.PartType.Ball })
		if i == 1 then
			light(g, Color3.fromRGB(255, 220, 170), 8, 1)
		end
	end
	-- The geode heart: a slow pulse and geode shells round the room.
	local gh = mark("GeodeHeart").CFrame
	local pulse = soft(f, "GeodeGlow", Vector3.new(3, 3, 3), gh * CFrame.new(0, 10, 0), Color3.fromRGB(200, 120, 255), M.Neon, { Shape = Enum.PartType.Ball, Transparency = 0.3 })
	light(pulse, Color3.fromRGB(200, 120, 255), 22, 1.5)
	CollectionService:AddTag(pulse, "BreathingLight")
	for _, s in { { 7, 8 }, { 7, -8 }, { -2, 9 } } do
		local shell = soft(f, "GeodeShell", Vector3.new(4, 4, 4), gh * CFrame.new(s[1], 1.4, s[2]), C.stone, M.Slate, { Shape = Enum.PartType.Ball })
		cluster(f, shell.Position + Vector3.new(0, 1, 0), 2.4, { C.fluorite, C.prism })
	end
	ringSign(f, 2, 48, "CHIME GALLERY")
	ringSign(f, 2, 150, "GLASS NARROWS")
	ringSign(f, 2, 212, "VIOLET HOLLOW")
end
task.wait()

---------------------------------------------------------------- layer 3: the Mirror Pool, the Quartz Forest, the Singing Ledge

do
	local f = folder(dressing, "Layer3")
	ringLights(f, 3, 0, 360, 10, 124, 12, 46, 1)
	-- The scrying basin in front of his lap: a still, deep-blue pool with a rim.
	local b = mark("BasinCentre").Position
	soft(f, "BasinPool", Vector3.new(24, 0.3, 10), CFrame.new(b.X, Y[3] + 0.16, b.Z + 1), Color3.fromRGB(24, 40, 120), M.Glass, { Reflectance = 0.6 })
	for _, s in { -1, 1 } do
		soft(f, "BasinRim", Vector3.new(26, 0.8, 1), CFrame.new(b.X, Y[3] + 0.4, b.Z + 1 + s * 5.5), C.opal, M.Marble)
		soft(f, "BasinRim", Vector3.new(1, 0.8, 10), CFrame.new(b.X + s * 12.5, Y[3] + 0.4, b.Z + 1), C.opal, M.Marble)
	end
	local pl = ghost(f, "PoolLight", Vector3.one, CFrame.new(b.X, Y[3] + 10, b.Z))
	light(pl, Color3.fromRGB(80, 120, 255), 30, 1.2)
	-- The Quartz Forest: tall spires on the deck from 165 to 235 degrees.
	for i = 1, 22 do
		local deg = 165 + (i - 1) * 3.2 + rng:NextNumber(-1, 1)
		local r = rng:NextNumber(84, 136)
		crystal(f, polar(r, deg, Y[3]), rng:NextNumber(9, 17), rng:NextNumber(1.2, 2.4), if i % 3 == 0 then C.opal else C.prism, M.Glass, CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)), { Transparency = 0.2 })
	end
	-- The Singing Ledge: crystals that ring in the draught; the pickaxe's prism head below.
	local s = mark("SingingLedge").Position
	for _, o in { { -6, 7 }, { 4, 8 }, { 7, -7 } } do
		local c = crystal(f, s + Vector3.new(o[1], 0, o[2]), 5, 1.2, C.prism, M.Glass, CFrame.identity, { Transparency = 0.1 })
		CollectionService:AddTag(c, "CrystalChime")
	end
	local glint = soft(f, "PickGlint", Vector3.new(2, 2, 2), CFrame.new(KX + 18, Y[5] + 4, KZ - 26), C.prism, M.Neon, { Shape = Enum.PartType.Ball, Transparency = 0.3 })
	light(glint, Color3.fromRGB(230, 240, 255), 26, 1.4)
	ringSign(f, 3, 262, "MIRROR POOL")
	ringSign(f, 3, 168, "QUARTZ FOREST")
	ringSign(f, 3, 340, "SINGING LEDGE")
end
task.wait()

---------------------------------------------------------------- layer 4: Refraction Deep, the Halo Cave, the Crystal Throat

do
	local f = folder(dressing, "Layer4")
	ringLights(f, 4, 0, 360, 10, 122, 12, 46, 1)
	-- The light lattice: beams from the prism head across the deck, 200 to 300 degrees.
	local RAINBOW = { Color3.fromRGB(255, 110, 120), Color3.fromRGB(255, 200, 90), Color3.fromRGB(120, 255, 160), Color3.fromRGB(110, 190, 255), Color3.fromRGB(190, 130, 255) }
	for i = 1, 10 do
		local d0, d1 = 196 + i * 9, 206 + i * 9 + rng:NextNumber(10, 30)
		local a = polar(rng:NextNumber(60, 80), d0, Y[4] + rng:NextNumber(3, 9))
		local bpt = polar(rng:NextNumber(120, 138), d1, Y[4] + rng:NextNumber(2, 10))
		local beam = soft(f, "RefractionBeam", Vector3.new(0.35, 0.35, (bpt - a).Magnitude), CFrame.lookAt((a + bpt) / 2, bpt), RAINBOW[(i - 1) % 5 + 1], M.Neon, { Transparency = 0.35 })
		CollectionService:AddTag(beam, "RefractionBeam")
	end
	-- Lapis armour plates on the wall, flecked with gold.
	for deg = 205, 295, 15 do
		local cf = frame(139, deg, Y[4] + 8)
		soft(f, "LapisPlate", Vector3.new(1, 10, 8), cf, C.lapis, M.Glass)
		soft(f, "GoldFleck", Vector3.new(0.4, 0.8, 0.8), cf * CFrame.new(-0.6, 2, 1), C.gold, M.Neon)
	end
	-- The Halo Cave: a ring of light round its mouth.
	local hf = frame(139, 0, Y[4])
	for i = 0, 15 do
		local a = math.rad(i * 22.5)
		local p = hf * CFrame.new(0, 10 + math.sin(a) * 9, math.cos(a) * 15)
		soft(f, "Halo", Vector3.new(0.6, 0.6, 6.2), p * CFrame.Angles(a + math.pi / 2, 0, 0), C.iolite:Lerp(Color3.new(1, 1, 1), 0.4), M.Neon, { Transparency = 0.15 })
	end
	local hl = ghost(f, "HaloLight", Vector3.one, (mark("HaloCave").CFrame * CFrame.new(0, 12, 0)))
	light(hl, C.iolite, 30, 1.3)
	for _, s in { { 12, 12 }, { -10, -12 }, { 14, -10 } } do
		cluster(f, (mark("HaloCave").CFrame * CFrame.new(s[1], 0, s[2])).Position, 5, { C.iolite, C.prism })
	end
	-- The Crystal Throat: lapis plates and pale web patches at its narrow end.
	local t = mark("CrystalThroat").CFrame
	for i = 1, 4 do
		soft(f, "WebPatch", Vector3.new(0.1, rng:NextNumber(3, 6), rng:NextNumber(3, 6)), t * CFrame.new(rng:NextNumber(8, 28), rng:NextNumber(5, 12), rng:NextNumber(-5, 5)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.6, 0.6), 0), C.web, M.Fabric, { Transparency = 0.45 })
	end
	local tl = ghost(f, "ThroatLight", Vector3.one, t * CFrame.new(0, 12, 0))
	light(tl, Color3.fromRGB(90, 140, 230), 30, 0.9)
	ringSign(f, 4, 212, "REFRACTION DEEP")
	ringSign(f, 4, 340, "HALO CAVE")
	ringSign(f, 4, 56, "CRYSTAL THROAT")
end
task.wait()

---------------------------------------------------------------- layer 5: Prism Bedrock, the Glass Root, the Hum Chamber

do
	local f = folder(dressing, "Layer5")
	ringLights(f, 5, 0, 360, 10, 118, 14, 50, 1)
	-- The throne's crystal roots run out into the floor (Glass Root).
	for i = 0, 9 do
		local deg = 30 + i * 24 + rng:NextNumber(-6, 6)
		local a = polar(44, deg, Y[5] + 6)
		local bpt = polar(rng:NextNumber(84, 118), deg + rng:NextNumber(-8, 8), Y[5] + 0.4)
		local d = rng:NextNumber(3, 5)
		local root = soft(f, "CrystalRoot", Vector3.new((bpt - a).Magnitude, d, d), CFrame.lookAt((a + bpt) / 2, bpt) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(80, 74, 112), M.Glass, { Shape = Enum.PartType.Cylinder, Transparency = 0.2 })
		root.Name = "CrystalRoot"
	end
	-- Garnet glow: red seams in the floor under the throne.
	for i = 1, 10 do
		local deg = 270 + i * 12
		local p = polar(rng:NextNumber(60, 120), deg, Y[5] + 0.06)
		local seam = soft(f, "GarnetSeam", Vector3.new(rng:NextNumber(5, 10), 0.1, 0.8), CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), C.garnetGlow, M.Neon, { Transparency = 0.2 })
		if i % 3 == 0 then
			light(seam, C.garnetGlow, 24, 1)
		end
		cluster(f, polar(137, deg, Y[5]), 4, { C.garnet, Color3.fromRGB(90, 80, 100) })
	end
	-- The Hum Chamber: the hum is loudest here; violet and red light.
	local hc = mark("HumChamber").Position
	local hum = ghost(f, "HumCore", Vector3.one, CFrame.new(hc + Vector3.new(0, 12, 0)))
	light(hum, Color3.fromRGB(200, 90, 140), 50, 1.2)
	sound(hum, 9125879362, 0.5, 0.3, 70)
	for i = 0, 5 do
		local p = hc + Vector3.new(math.cos(i) * 28, 0, math.sin(i) * 28)
		cluster(f, p, 5, { C.garnet, C.iolite })
	end
	-- The exit tunnel: warmer and redder toward Cave 4.
	for i, z in { 750, 790, 830, 866 } do
		local p = ghost(f, "ExitLight", Vector3.one, CFrame.new(-14, HUM_Y + 14, z))
		light(p, Color3.fromRGB(255, 150, 90):Lerp(Color3.fromRGB(255, 60, 30), (i - 1) / 3), 30, 0.8 + i * 0.2)
	end
	ringSign(f, 5, 318, "PRISM BEDROCK")
	ringSign(f, 5, 120, "GLASS ROOT")
	zoneSign(f, "HUM CHAMBER", hc + Vector3.new(0, 0, 26), Vector3.new(0, 0, -1), ACCENT[5])
end
task.wait()

-- The void: big soft lights at each ring's height, so the King and the rings read across it.
for l = 1, 5 do
	for _, deg in { 45, 135, 225, 315 } do
		local p = ghost(lights, "VoidLight", Vector3.one, CFrame.new(polar(72, deg, Y[l] + 8)))
		light(p, ACCENT[l], 60, 0.7)
	end
end

local count = 0
for _, d in CollectionService:GetTagged(TAG) do
	if d:IsA("BasePart") then
		count += 1
	end
	for _, x in d:GetDescendants() do
		if x:IsA("BasePart") then
			count += 1
		end
	end
end
return `cave 3 world written: about {count} parts`
