--!nocheck
-- Cave 3 rework, step 2 (docs/caves/cave03-crystal-caverns.md, "REWORK 2026-12-10"): everything on
-- top of the terrain and structure from build_cave3_caverns.luau. Run in Studio's Edit data model
-- (Studio MCP execute_luau) after that script and before build_exploration.luau and
-- place_nodes.luau. Re-running replaces what it built (tag "Cave3World").
--
--   * KingStatue: the Sleeping Dwarf King, a placeholder of big parts (throne, body, bowed head
--     with closed eyes, selenite beard, crown, arms, cloak, armour, the pickaxe planted between
--     his knees), about 100 tall, its pivot at the centre of the throne base on the Great
--     Cavern's floor against the north wall, facing the entrance (-z). Nothing in it collides, is
--     hit by rays or is touched. Its two lights (the crown jewel and the chest glow) are separate
--     parts in Dressing.Lights, so a custom model can replace the statue by pivot. The rock the
--     throne is carved from (terrain) grows over its back.
--   * Cave3.Gate, the Chime Gate: a cluster of tuned crystals at the end of Cave 2's ledge,
--     blocking the crack. Bought, they ring a rising scale and rise away, then a crystal ribbon
--     grows across the crack shard by shard to Echo Hall's mouth (GateController open poses;
--     Chime and PeekSeconds attributes). The walkable deck is Structure.Floors.ChimeBridgeDeck.
--   * Layer blockers in the passages out of each layer (CaveMarks.Gate): crystal bars that pull
--     up into the roof (2), a frosted selenite wall that cracks and slides apart (3), a fallen
--     giant crystal that bursts into shards (4), a red-veined door in a ring of lit crystals that
--     sinks into the floor (5).
--   * The camp at the north end of Echo Hall.
--   * Props (low-poly parts; none collide except the Shard Bridge's tiles): every crystal comes
--     from one crystalCluster function (5 to 9 tapered spires at varied tilts); stalactites and
--     stalagmites; selenite wands; the hanging prism and its five singing crystals; the vault
--     door; crystal chimes; the gem cutter's workshop; mirror plates in the Glass Narrows;
--     fluorite and iolite; geode shells; the Mirror Pool; quartz spires; leaning crystal
--     columns and the light lattice; the halo; web patches; the throne's crystal roots; garnet
--     seams; crystal outcrops on the edges; floating glints. Tags read by
--     CrystalCaveController: SingingCrystal, VaultDoor, CrystalChime, ChimeStep, BreathingLight,
--     RefractionBeam, ShardTile.

local CollectionService = game:GetService("CollectionService")

local TAG = "Cave3World"
local cave3 = workspace.World.Caves.Cave3
local marks = cave3:FindFirstChild("CaveMarks")
assert(marks, "Cave3.CaveMarks is missing: run build_cave3_caverns.luau first")
local rng = Random.new(33)
local M = Enum.Material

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
	rock = Color3.fromRGB(78, 76, 98),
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

local function mark(name, filter)
	for _, m in marks:GetChildren() do
		if m.Name == name and (not filter or filter(m)) then
			return m
		end
	end
	error(`Cave3.CaveMarks.{name} is missing`)
end

---------------------------------------------------------------- placing things on the rock

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain, cave3.Structure.Floors }

-- The walking surface under (x, z), searching down from `y` + 12 (nil over a drop).
local function ground(x, z, y)
	local r = workspace:Raycast(Vector3.new(x, y + 12, z), Vector3.new(0, -26, 0), rayParams)
	return r and r.Position.Y, r and r.Normal
end
-- The ceiling over a point and its height above it.
local function ceiling(at)
	local r = workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, 160, 0), rayParams)
	return r and r.Position, r and r.Normal
end
-- The wall from a point in a direction (hit position and normal).
local function wallFrom(at, dir, reach)
	local r = workspace:Raycast(at, dir.Unit * (reach or 60), rayParams)
	return r and r.Position, r and r.Normal
end

-- One crystal cluster: 5 to 9 tapered spires (a prism body and a pointed tip) round `base`,
-- leaning out from the middle, each a different height, tilt and shade. `up` is the surface
-- normal (clusters grow out of walls and ceilings too). Used for every crystal in the cave.
local function crystalCluster(parent, base, size, colors, opts)
	opts = opts or {}
	local up = (opts.up or Vector3.yAxis).Unit
	local side = if math.abs(up.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local right = up:Cross(side).Unit
	local fwd = right:Cross(up).Unit
	local n = opts.n or rng:NextInteger(5, 9)
	local first
	for i = 1, n do
		local a = rng:NextNumber(0, math.pi * 2)
		local spread = if i == 1 then 0 else rng:NextNumber(0.15, 0.45) * size
		local off = (right * math.cos(a) + fwd * math.sin(a)) * spread
		local h = size * (if i == 1 then rng:NextNumber(0.95, 1.25) else rng:NextNumber(0.4, 0.95))
		local w = h * rng:NextNumber(0.16, 0.26)
		local lean = (if i == 1 then 0.08 else rng:NextNumber(0.2, 0.6)) * (opts.lean or 1)
		local axis = (up + (right * math.cos(a) + fwd * math.sin(a)) * math.tan(lean)).Unit
		local root = base + off - axis * w * 0.4
		local cf = CFrame.lookAt(root, root + axis)
			* CFrame.Angles(-math.pi / 2, 0, 0)
			* CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		local color = colors[(i - 1) % #colors + 1]
		color = color:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.18))
		local mat = opts.material or M.Glass
		local props = { Transparency = opts.transparency or 0.12, CanQuery = opts.canQuery or false }
		local body = soft(
			parent,
			opts.name or "Crystal",
			Vector3.new(w, h * 0.72, w),
			cf * CFrame.new(0, h * 0.36, 0) * CFrame.Angles(0, math.rad(45), 0),
			color,
			mat,
			props
		)
		if h >= 6 or opts.glowTips then -- small spires are one part
			local tip = soft(
				parent,
				"CrystalTip",
				Vector3.new(w * 0.72, h * 0.3, w * 0.72),
				cf * CFrame.new(0, h * 0.72 + h * 0.15, 0) * CFrame.Angles(0, math.rad(45), 0),
				color:Lerp(Color3.new(1, 1, 1), 0.25),
				if opts.glowTips then M.Neon else mat,
				props
			)
			tip.Shape = Enum.PartType.Wedge
		end
		first = first or body
	end
	return first
end

-- A stalactite hanging from `at` (on a ceiling): three tapering pieces, a little lean.
local function stalactite(parent, at, len, color, material)
	local lean = CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, 6.28), rng:NextNumber(-0.12, 0.12))
	local cf = CFrame.new(at) * lean
	local r = len * rng:NextNumber(0.16, 0.24)
	local y = 0
	for k, s in { { 1, 0.45 }, { 0.62, 0.33 }, { 0.32, 0.22 } } do
		local h = len * s[2]
		local p = soft(
			parent,
			"Stalactite",
			Vector3.new(h, r * 2 * s[1], r * 2 * s[1]),
			cf * CFrame.new(0, -(y + h / 2) + 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
			color,
			material or M.Slate
		)
		p.Shape = Enum.PartType.Cylinder
		y += h * 0.85
		if k == 3 and rng:NextNumber() < 0.35 then
			soft(
				parent,
				"Drip",
				Vector3.new(r * 0.5, r * 0.5, r * 0.5),
				cf * CFrame.new(0, -(y + 0.2), 0),
				Color3.fromRGB(190, 200, 255),
				M.Neon,
				{ Shape = Enum.PartType.Ball, Transparency = 0.2 }
			)
		end
	end
end

-- A stalagmite standing at `at`.
local function stalagmite(parent, at, len, color)
	local cf = CFrame.new(at) * CFrame.Angles(rng:NextNumber(-0.08, 0.08), 0, rng:NextNumber(-0.08, 0.08))
	local r = len * rng:NextNumber(0.2, 0.28)
	local y = -0.5
	for _, s in { { 1, 0.45 }, { 0.65, 0.33 }, { 0.34, 0.22 } } do
		local h = len * s[2]
		local p = soft(
			parent,
			"Stalagmite",
			Vector3.new(h, r * 2 * s[1], r * 2 * s[1]),
			cf * CFrame.new(0, y + h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			color,
			M.Slate
		)
		p.Shape = Enum.PartType.Cylinder
		y += h * 0.85
	end
end

-- Points along a path { {x, z, y}, ... } every `step` studs, with a sideways offset.
local function along(path, step, fn)
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local d = Vector2.new(b[1] - a[1], b[2] - a[2])
		local n = math.max(1, math.floor(d.Magnitude / step))
		local side = Vector2.new(-d.Y, d.X).Unit
		for k = 0, n - 1 do
			local t = (k + rng:NextNumber(0, 1)) / n
			fn(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, side)
		end
	end
end

-- Ceiling dressing over a path: stalactites and hanging crystal clusters.
local function dressCeiling(parent, path, step, colors, stoneColor)
	along(path, step, function(x, z, y, side)
		local at = Vector3.new(x, y + 4, z) + Vector3.new(side.X, 0, side.Y) * rng:NextNumber(-10, 10)
		local top, normal = ceiling(at)
		if not top or top.Y - y < 16 then
			return
		end
		if rng:NextNumber() < 0.65 then
			stalactite(parent, top + Vector3.new(0, 0.5, 0), rng:NextNumber(4, 11), stoneColor or C.rock)
		else
			crystalCluster(
				parent,
				top,
				rng:NextNumber(3, 6),
				colors,
				{ up = normal, n = rng:NextInteger(5, 7), transparency = 0.15 }
			)
		end
	end)
end

-- Wall dressing beside a path: clusters growing out of the walls at chest height.
local function dressWalls(parent, path, step, colors, size)
	along(path, step, function(x, z, y, side)
		local fy = ground(x, z, y)
		if not fy then
			return
		end
		local s = if rng:NextNumber() < 0.5 then 1 else -1
		local hit, normal =
			wallFrom(Vector3.new(x, fy + rng:NextNumber(5, 10), z), Vector3.new(side.X, 0, side.Y) * s, 40)
		if hit then
			crystalCluster(parent, hit, size * rng:NextNumber(0.7, 1.3), colors, { up = normal })
		end
	end)
end

-- Lights along a path, `h` over the floor.
local function pathLights(parent, path, step, color, range, brightness, h)
	along(path, step, function(x, z, y)
		local fy = ground(x, z, y) or y
		local p = ghost(parent, "FillLight", Vector3.one, CFrame.new(x, fy + (h or 14), z))
		light(p, color, range or 44, brightness or 0.9)
	end)
end

local function zoneSign(parent, text, pos, facing, color)
	local cf = CFrame.lookAt(pos, pos + facing * Vector3.new(1, 0, 1))
	soft(parent, "SignPost", Vector3.new(0.6, 5, 0.6), cf * CFrame.new(0, 2.5, 0), C.iolite, M.Glass)
	local board = soft(
		parent,
		"ZoneSign",
		Vector3.new(7, 2, 0.3),
		cf * CFrame.new(0, 5.6, 0),
		Color3.fromRGB(60, 58, 100),
		M.Glass,
		{ Transparency = 0.1 }
	)
	label(board, text, color)
	return board
end

---------------------------------------------------------------- clear an earlier run

for _, old in CollectionService:GetTagged(TAG) do
	if old.Parent then
		old:Destroy()
	end
end
local L = {}
for l = 1, 5 do
	L[l] = cave3:FindFirstChild(`Layer{l}`)
end
for _, holder in { cave3, L[2], L[3], L[4], L[5] } do
	for _, c in holder:GetChildren() do
		if c.Name == "Gate" and c:IsA("BasePart") then
			c:Destroy()
		end
	end
end
local dressing = folder(cave3, "Dressing")
local lights = folder(dressing, "Lights")

local kingMark = mark("King")
local KX, KY, KZ = kingMark.Position.X, kingMark.Position.Y, kingMark.Position.Z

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
		k(
			"GoldFleck",
			Vector3.new(1.4, 1.4, 0.6),
			O * CFrame.new(rng:NextNumber(-12, 12), rng:NextNumber(48, 64), -3.8),
			C.gold,
			M.Neon
		)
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
	local haft = k(
		"PickHaft",
		Vector3.new(56, 3.5, 3.5),
		O * CFrame.new(0, 28, -26) * CFrame.Angles(0, 0, math.rad(90)),
		C.wood,
		M.Wood
	)
	haft.Shape = Enum.PartType.Cylinder
	k("PickHead", Vector3.new(36, 6, 6), O * CFrame.new(0, 3, -26), C.prism, M.Glass, { Transparency = 0.1 })
	for _, s in { -1, 1 } do
		local point = k(
			"PickPoint",
			Vector3.new(6, 6, 8),
			O * CFrame.new(s * 21, 3, -26) * CFrame.Angles(0, math.rad(s * 90), 0),
			C.prism,
			M.Glass
		)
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
		k(
			"HairStrand",
			Vector3.new(4, 26, 4),
			head * CFrame.new(s * 12, -6, 6) * CFrame.Angles(0, 0, math.rad(s * 6)),
			C.selenite,
			M.Glass
		)
	end
	k("Moustache", Vector3.new(16, 3, 4), head * CFrame.new(0, -5, -12), C.selenite, M.Glass)
	k(
		"Beard",
		Vector3.new(24, 30, 8),
		O * CFrame.new(0, 55, -10) * CFrame.Angles(math.rad(-8), 0, 0),
		C.selenite,
		M.Glass,
		{ Transparency = 0.05 }
	)
	for _, x in { -8, 0, 8 } do
		k("BeardStrand", Vector3.new(5, 14, 5), O * CFrame.new(x, 37, -12), C.selenite, M.Glass)
	end
	k("CrownBand", Vector3.new(26, 6, 24), head * CFrame.new(0, 14, 0), C.gold, M.Metal)
	for i = -2, 2 do
		local spike = k("CrownPoint", Vector3.new(4, 8, 3), head * CFrame.new(i * 5.5, 21, -10.5), C.iolite, M.Glass)
		spike.Shape = Enum.PartType.Wedge
	end
	king.WorldPivot = CFrame.identity
	king:PivotTo(CFrame.new(KX, KY, KZ))
	king.Parent = cave3
	tag(king)
	-- The lights stay outside the model: the crown jewel and the slow glow in his chest.
	local headWorld = CFrame.new(KX, KY, KZ) * head
	local jewel = soft(
		lights,
		"CrownJewel",
		Vector3.new(5, 5, 5),
		headWorld * CFrame.new(0, 15, -12.6) * CFrame.Angles(0, 0, math.rad(45)),
		C.prism,
		M.Neon
	)
	light(jewel, Color3.fromRGB(220, 235, 255), 60, 2)
	CollectionService:AddTag(jewel, "BreathingLight")
	local chest = soft(
		lights,
		"ChestGlow",
		Vector3.new(9, 9, 9),
		CFrame.new(KX, KY + 56, KZ - 4.4),
		Color3.fromRGB(150, 120, 255),
		M.Neon,
		{ Shape = Enum.PartType.Ball, Transparency = 0.2 }
	)
	light(chest, Color3.fromRGB(150, 120, 255), 60, 3)
	CollectionService:AddTag(chest, "BreathingLight")
	-- Soft violet fill round his body, so he reads from every ring.
	for _, h in { 20, 50, 85 } do
		for _, s in { -1, 1 } do
			local p = ghost(lights, "KingFill", Vector3.one, CFrame.new(KX + s * 44, KY + h, KZ - 30))
			light(p, Color3.fromRGB(130, 120, 255), 50, 0.8)
		end
	end
end

---------------------------------------------------------------- gates

local function piece(g, size, cf, color, material, attrs, shape)
	local p = part(
		g,
		"Piece",
		size,
		cf,
		color,
		material,
		{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	)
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
	return tag(
		part(
			parent,
			"Gate",
			Vector3.new(w, h, 1.5),
			CFrame.lookAt(pos, pos + dir),
			C.prism,
			M.SmoothPlastic,
			{ Transparency = 1 }
		)
	)
end

-- The Chime Gate: a cluster of tuned crystals at the ledge's end, across the crack.
do
	local m = mark("ChimeGate")
	local at = m.Position -- (-1, -130, 562), facing +x over the crack
	local y = at.Y
	local g = gate(cave3, at, y - 1, Vector3.xAxis, 24, 24)
	g:SetAttribute("PeekSeconds", 4.8)
	local NOTES = { C.selenite, C.opal, C.iolite, C.fluorite, C.sapphire, C.iolite, C.prism }
	for i = 1, 7 do
		local z = at.Z - 6.6 + (i - 1) * 2.2
		local h = 8 + i * 1.4 + rng:NextNumber(-1, 1)
		local cf = CFrame.new(at.X + rng:NextNumber(-0.8, 0.8), y + h / 2 - 0.5, z)
			* CFrame.Angles(rng:NextNumber(-0.12, 0.12), 0, rng:NextNumber(-0.12, 0.12))
		local p = piece(g, Vector3.new(1.9, h, 1.9), cf * CFrame.Angles(0, math.rad(45), 0), NOTES[i], M.Glass, {
			OpenCFrame = cf * CFrame.new(0, 28 + i * 1.5, 0) * CFrame.Angles(0, math.rad(135), 0),
			OpenDelay = (i - 1) * 0.16,
			OpenTransparency = 1,
			Chime = 0.75 + (i - 1) * 0.09,
		})
		p.Transparency = 0.1
		local tip = piece(
			g,
			Vector3.new(1.5, 2.6, 1.5),
			cf * CFrame.new(0, h / 2 + 1.2, 0) * CFrame.Angles(0, math.rad(45), 0),
			NOTES[i]:Lerp(Color3.new(1, 1, 1), 0.4),
			M.Neon,
			{
				OpenCFrame = cf * CFrame.new(0, 28 + i * 1.5 + h / 2 + 1.2, 0),
				OpenDelay = (i - 1) * 0.16,
				OpenTransparency = 1,
			}
		)
		tip.Shape = Enum.PartType.Wedge
	end
	-- The sign hangs on the crystals (facing Cave 2's tunnel); it rises with them.
	local signCf = CFrame.new(at.X - 1.4, y + 6, at.Z) * CFrame.Angles(0, math.rad(90), 0)
	local sign = piece(g, Vector3.new(11, 3, 0.4), signCf, Color3.fromRGB(70, 66, 120), M.Glass, {
		OpenCFrame = signCf + Vector3.new(0, 40, 0),
		OpenDelay = 0.5,
		OpenTransparency = 1,
	})
	label(sign, "CRYSTAL CAVERNS", Color3.fromRGB(220, 230, 255))
	g:SetAttribute("LabelHeight", y + 15 - g.Position.Y)
	-- The bridge grows out of the crystal: 16 rows of uneven faceted shards from the ledge to
	-- Echo Hall's mouth, each rising from under its place and fading in, with jagged shards
	-- along the edges; about 4 s in all.
	local x1 = mark("BridgeEnd").Position.X
	local rows = 16
	for row = 0, rows - 1 do
		local x = at.X + 0.5 + (row + 0.5) * (x1 - at.X - 0.5) / rows
		local delay = 1.2 + row * 0.18
		local final = CFrame.new(x, y - 0.55, at.Z + rng:NextNumber(-0.4, 0.4))
			* CFrame.Angles(rng:NextNumber(-0.03, 0.03), rng:NextNumber(-0.12, 0.12), rng:NextNumber(-0.03, 0.03))
		piece(
			g,
			Vector3.new(3.3, 1.1, rng:NextNumber(17, 19)),
			final - Vector3.new(0, 7, 0),
			if row % 2 == 0 then C.prism else C.opal,
			M.Glass,
			{
				OpenCFrame = final,
				OpenDelay = delay,
				OpenTransparency = 0.15,
				Chime = if row % 3 == 0 then 1.2 + row * 0.03 else nil,
			}
		).Transparency =
			1
		for _, s in { -1, 1 } do
			local h = rng:NextNumber(1.2, 3.2)
			local edge = CFrame.new(x + rng:NextNumber(-1, 1), y + h / 2 - 0.4, at.Z + s * rng:NextNumber(8.6, 9.6))
				* CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 6), s * rng:NextNumber(0.1, 0.4))
			piece(
				g,
				Vector3.new(0.9, h, 0.9),
				edge - Vector3.new(0, 7, 0),
				C.iolite:Lerp(C.prism, rng:NextNumber(0, 0.6)),
				M.Glass,
				{
					OpenCFrame = edge,
					OpenDelay = delay + 0.1,
					OpenTransparency = 0.2,
				}
			).Transparency =
				1
		end
		if row % 2 == 1 then
			local glint = CFrame.new(x, y + 0.05, at.Z + rng:NextNumber(-3, 3))
			piece(g, Vector3.new(0.4, 0.1, 2.4), glint - Vector3.new(0, 7, 0), Color3.fromRGB(170, 200, 255), M.Neon, {
				OpenCFrame = glint,
				OpenDelay = delay + 0.15,
				OpenTransparency = 0.2,
			}).Transparency =
				1
		end
	end
	-- The walkable deck under the grown bridge chimes faintly when walked on.
	CollectionService:AddTag(cave3.Structure.Floors.ChimeBridgeDeck, "ChimeStep")
end
task.wait()

-- The layer blockers: each across its passage at a Gate mark (the mark looks down the passage).
local function blockerAt(layer)
	local m = mark("Gate", function(x)
		return x:GetAttribute("Layer") == layer
	end)
	local f = CFrame.fromMatrix(m.Position, m.CFrame.LookVector, Vector3.yAxis) -- X down the passage
	local r, h = m:GetAttribute("Radius"), m:GetAttribute("Height")
	local g = gate(L[layer], m.Position, m.Position.Y - 3, m.CFrame.LookVector, r * 3 + 4, h * 1.3 + 4)
	g:SetAttribute("LabelHeight", 10 - (g.Position.Y - m.Position.Y))
	return g, f, r * 1.75, h -- the piece spans `w` across
end

-- 2: a lattice of crystal bars; it pulls up into the roof.
do
	local g, f, w, h = blockerAt(2)
	local n = math.floor(w / 2.1)
	for i = -n / 2, n / 2 do
		local cf = f * CFrame.new(0, 9.5, i * 2.1)
		piece(g, Vector3.new(1, 21, 1), cf * CFrame.Angles(0, math.rad(45), 0), C.opal, M.Glass, {
			OpenCFrame = cf + Vector3.new(0, h + 4, 0),
			OpenDelay = math.abs(i) * 0.05,
			OpenTransparency = 0.7,
		}).Transparency =
			0.15
	end
	for j = 0, 2 do
		local cf = f * CFrame.new(0, 3 + j * 6.5, 0)
		piece(g, Vector3.new(1, 0.8, w), cf, C.fluorite, M.Glass, {
			OpenCFrame = cf + Vector3.new(0, h + 4, 0),
			OpenTransparency = 0.7,
		}).Transparency =
			0.15
	end
end

-- 3: a frosted selenite wall; it cracks and its halves slide apart into the walls.
do
	local g, f, w = blockerAt(3)
	for _, s in { -1, 1 } do
		local cf = f * CFrame.new(0, 10, s * w / 4)
		piece(g, Vector3.new(1.8, 22, w / 2 + 0.4), cf, C.selenite, M.Glass, {
			OpenCFrame = cf * CFrame.new(0, 0, s * (w / 2 + 2)),
			OpenDelay = 0.15,
		}).Transparency =
			0.2
	end
	for _ = 1, 5 do
		local cf = f
			* CFrame.new(-1, rng:NextNumber(4, 17), rng:NextNumber(-3, 3))
			* CFrame.Angles(rng:NextNumber(-0.9, 0.9), 0, 0)
		piece(g, Vector3.new(0.2, 5, 0.25), cf, Color3.fromRGB(200, 220, 255), M.Neon, {
			OpenCFrame = cf,
			OpenTransparency = 1,
		})
	end
end

-- 4: a fallen giant crystal wedged across the passage; it bursts into shards.
do
	local g, f, w = blockerAt(4)
	piece(g, Vector3.new(5, w + 6, 5), f * CFrame.new(0, 7, 0) * CFrame.Angles(math.rad(75), 0, 0), C.sapphire, M.Glass)
	piece(
		g,
		Vector3.new(3.4, 14, 3.4),
		f * CFrame.new(0.5, 4.5, w / 4) * CFrame.Angles(math.rad(-40), 0, 0),
		C.iolite,
		M.Glass
	)
	piece(g, Vector3.new(3, 12, 3), f * CFrame.new(0, 14, -w / 5) * CFrame.Angles(math.rad(25), 0, 0), C.prism, M.Glass)
	piece(
		g,
		Vector3.new(2.6, 10, 2.6),
		f * CFrame.new(-0.5, 17, w / 6) * CFrame.Angles(math.rad(-15), 0, math.rad(12)),
		C.iolite,
		M.Glass
	)
	for _ = 1, 8 do
		piece(
			g,
			Vector3.new(1.4, 1.8, 1.4),
			f
				* CFrame.new(rng:NextNumber(-1, 1), rng:NextNumber(0.8, 3), rng:NextNumber(-w / 2, w / 2))
				* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
			C.iolite,
			M.Glass
		)
	end
end

-- 5: a red-veined sealed door in a ring of lit crystals; it sinks into the floor.
do
	local g, f, w = blockerAt(5)
	local door = f * CFrame.new(0, 10, 0)
	local down = Vector3.new(0, -24, 0)
	piece(
		g,
		Vector3.new(2.2, 21, w),
		door,
		Color3.fromRGB(58, 40, 48),
		M.Basalt,
		{ OpenCFrame = door + down, OpenDelay = 0.2 }
	)
	for _ = 1, 6 do
		local cf = door
			* CFrame.new(-1.15, rng:NextNumber(-8, 8), rng:NextNumber(-w / 2 + 1, w / 2 - 1))
			* CFrame.Angles(rng:NextNumber(-1.2, 1.2), 0, 0)
		piece(
			g,
			Vector3.new(0.2, rng:NextNumber(4, 8), 0.3),
			cf,
			C.garnetGlow,
			M.Neon,
			{ OpenCFrame = cf + down, OpenDelay = 0.2 }
		)
	end
	-- The ring of lit crystals round the doorway (stays).
	local ring = folder(dressing, "DoorRing")
	for i = 0, 10 do
		local a = math.rad(-100 + i * 20)
		local p = (f * CFrame.new(-1.6, 10 + math.sin(a + math.pi / 2) * 11, math.cos(a + math.pi / 2) * (w / 2 + 1))).Position
		local c = soft(
			ring,
			"RingCrystal",
			Vector3.new(1.4, 2.8, 1.4),
			CFrame.lookAt(p, p - f.XVector) * CFrame.Angles(0, 0, a),
			C.garnetGlow,
			M.Neon
		)
		if i % 4 == 0 then
			light(c, C.garnetGlow, 14, 1)
		end
	end
end
task.wait()

---------------------------------------------------------------- the camp, at the north end of Echo Hall

do
	local camp = cave3:FindFirstChild("Camp")
	assert(camp, "Cave3.Camp is missing")
	local arrival = camp:FindFirstChild("Arrival")
	local oldFloor = arrival.Position - Vector3.new(0, arrival.Size.Y / 2, 0)
	local target = mark("Camp").Position
	local delta = target - oldFloor
	for _, d in camp:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame += delta
		end
	end
	-- Each camp part on the ground under it.
	for _, d in camp:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "Arrival" and d.Name ~= "LiftRope" then
			local fy = ground(d.Position.X, d.Position.Z, target.Y)
			if fy then
				local bottom = d.Position.Y - d.Size.Y / 2
				if math.abs(bottom - fy) < 6 then
					d.CFrame += Vector3.new(0, fy - bottom, 0)
				end
			end
		end
	end
	for _, dx in { -12, 12 } do
		local fy = ground(target.X + dx, target.Z + 8, target.Y) or target.Y
		local lamp = crystalCluster(
			dressing,
			Vector3.new(target.X + dx, fy, target.Z + 8),
			4,
			{ C.prism, C.opal },
			{ glowTips = true, n = 5 }
		)
		light(lamp, C.lamp, 30, 1)
	end
end
task.wait()

---------------------------------------------------------------- the way in: Cave 2's tunnel turns to crystal

do
	local f = folder(dressing, "Entrance")
	for z = 520, 552, 2.5 do
		local k = (z - 520) / 32
		for _, x in { -22.6, -5.4 } do
			if rng:NextNumber() < 0.3 + k * 0.7 then
				local y = -128 + rng:NextNumber(0, 12)
				soft(
					f,
					"QuartzThread",
					Vector3.new(0.3, rng:NextNumber(2, 5) * (0.5 + k), 0.3),
					CFrame.new(x, y, z) * CFrame.Angles(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)),
					C.prism:Lerp(C.iolite, k),
					if k > 0.5 then M.Neon else M.Glass,
					{ Transparency = 0.2 }
				)
			end
		end
	end
	local glitter = ghost(f, "Glitter", Vector3.new(14, 14, 16), CFrame.new(-14, -122, 545))
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(Color3.fromRGB(200, 210, 255))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.15)
	pe.Rate = 8
	pe.Lifetime = NumberRange.new(1.5, 2.5)
	pe.Speed = NumberRange.new(0.2, 0.6)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Parent = glitter
	for i, z in { 518, 534, 550 } do
		local p = ghost(f, "TunnelLight", Vector3.one, CFrame.new(-14, -118, z))
		light(p, Color3.fromRGB(150, 255, 170):Lerp(Color3.fromRGB(160, 140, 255), (i - 1) / 2), 22, 0.8)
	end
	sound(ghost(f, "Hum", Vector3.one, CFrame.new(-14, -122, 552)), 9125879362, 0.25, 0.35, 50)
	-- The ledge: a few crystals at its edges, the reveal across the void.
	crystalCluster(f, Vector3.new(-24, -130, 574), 5, { C.prism, C.iolite })
	crystalCluster(f, Vector3.new(-6, -130, 577), 4, { C.opal, C.prism })
	local ll = ghost(f, "LedgeLight", Vector3.one, CFrame.new(-14, -118, 566))
	light(ll, ACCENT[1], 30, 0.8)
end
task.wait()

---------------------------------------------------------------- props along every cavern

-- Paths through each cavern { x, z, floor } (the caverns script's tube centre lines).
local P = {
	echo = {
		{ 60, 566, -130 },
		{ 82, 574, -130 },
		{ 118, 592, -129 },
		{ 142, 630, -128 },
		{ 150, 680, -128 },
		{ 150, 730, -129 },
		{ 146, 775, -130 },
		{ 138, 805, -130 },
	},
	narrows = {
		{ 108, 822, -131 },
		{ 82, 828, -136 },
		{ 52, 822, -141 },
		{ 22, 832, -146 },
		{ -8, 826, -150 },
		{ -40, 834, -152 },
		{ -75, 826, -152 },
		{ -110, 818, -151 },
	},
	chime = { { -150, 808, -150 }, { -178, 785, -152 }, { -190, 745, -155 }, { -186, 700, -158 }, { -177, 664, -162 } },
	violet = { { -182, 642, -164 }, { -200, 615, -165 }, { -203, 595, -165 } },
	toShelf = { { -158, 628, -165 }, { -122, 636, -174 } },
	shelf = {
		{ -118, 640, -174 },
		{ -90, 618, -174 },
		{ -50, 604, -174 },
		{ 0, 600, -174 },
		{ 40, 604, -174 },
		{ 70, 610, -174 },
	},
	toRef = { { 75, 608, -175 }, { 120, 590, -186 }, { 140, 580, -194 } },
	refraction = { { 165, 545, -197 }, { 158, 575, -196 }, { 150, 610, -196 }, { 140, 630, -198 } },
	throat = { { 140, 630, -198 }, { 128, 645, -203 }, { 114, 655, -209 }, { 96, 660, -216 } },
	great = {
		{ -90, 660, -218 },
		{ -40, 650, -218 },
		{ 20, 660, -218 },
		{ 70, 680, -218 },
		{ 60, 730, -218 },
		{ -70, 735, -218 },
	},
	exit = { { -10, 812, -228 }, { -40, 830, -232 }, { -55, 852, -240 }, { -40, 866, -249 }, { -20, 871, -256 } },
}

-- Layer 1: Echo Hall, the Shard Bridge, the Prism Chamber.
do
	local f = folder(dressing, "Layer1")
	pathLights(f, P.echo, 30, ACCENT[1], 50, 1, 16)
	dressCeiling(f, P.echo, 13, { C.selenite, C.prism, C.iolite }, Color3.fromRGB(150, 156, 186))
	-- The selenite wands: a forest of tall frosted wands along both sides of the gallery.
	along(P.echo, 7, function(x, z, y, side)
		local s = if rng:NextNumber() < 0.5 then 1 else -1
		local o = Vector3.new(x, y, z) + Vector3.new(side.X, 0, side.Y) * s * rng:NextNumber(9, 15)
		local fy = ground(o.X, o.Z, y)
		if not fy or math.abs(fy - y) > 5 or (o - mark("Camp").Position).Magnitude < 16 then
			return
		end
		crystalCluster(
			f,
			Vector3.new(o.X, fy, o.Z),
			rng:NextNumber(9, 20),
			{ C.selenite, C.opal },
			{ n = rng:NextInteger(5, 6), lean = 0.4, transparency = 0.1 }
		)
	end)
	-- The Shard Bridge: a ribbon of crystal tiles over the chasm (they collide: the bridge's
	-- deck under them is invisible). Glowing tiles end the challenge (ChallengeFail).
	do
		local s, e = mark("ShardFinish").Position, mark("ShardStart").Position
		local deck = cave3.Structure.Floors.ShardBridgeDeck
		local x0, x1 = deck.Position.X - deck.Size.X / 2 + 2, deck.Position.X + deck.Size.X / 2 - 2
		local rows = math.floor((x1 - x0) / 4)
		local GLOW =
			{ { 2 }, { 1 }, { 3 }, { 1, 2 }, { 3 }, { 2, 3 }, { 1 }, { 1, 3 }, { 2 }, { 2, 3 }, { 1 }, { 3 }, { 1, 2 } }
		for row = 1, rows do
			local x = x0 + (row - 0.5) * (x1 - x0) / rows
			for col = 1, 3 do
				local z = deck.Position.Z + (col - 2) * 4
				local glow = row > 1 and row < rows and table.find(GLOW[(row - 2) % #GLOW + 1], col) ~= nil
				local tile = part(
					f,
					if glow then "ChallengeFail" else "ShardTile",
					Vector3.new(3.8, 1, 3.8),
					CFrame.new(x, s.Y - 0.5, z) * CFrame.Angles(0, rng:NextNumber(-0.2, 0.2), 0),
					if glow then Color3.fromRGB(150, 225, 255) else Color3.fromRGB(214, 236, 255),
					if glow then M.Neon else M.Glass,
					{ Transparency = if glow then 0.1 else 0.25, Reflectance = 0.1 }
				)
				CollectionService:AddTag(tile, "ShardTile")
				if glow then
					tile:SetAttribute("Discovery", "3.challenge")
				end
			end
		end
		-- Crystal shards along its edges, so it reads as one grown ribbon.
		for x = x0, x1, 5 do
			for _, sz in { -1, 1 } do
				crystalCluster(
					f,
					Vector3.new(x + rng:NextNumber(-1, 1), s.Y - 0.5, deck.Position.Z + sz * 6.4),
					rng:NextNumber(1.2, 2.6),
					{ C.prism, C.iolite },
					{ n = 1, lean = 0.6 }
				)
			end
		end
		-- The spur's far end: a crystal outcrop and a light.
		crystalCluster(f, s + Vector3.new(-8, 0, 5), 7, { C.prism, C.opal, C.iolite })
		local sl = ghost(f, "SpurLight", Vector3.one, CFrame.new(s + Vector3.new(0, 10, 0)))
		light(sl, ACCENT[1], 30, 1)
		-- Under the spur, crystal grows down its face.
		for k = 1, 4 do
			crystalCluster(
				f,
				s + Vector3.new(-6 - k, -10 - k * 14, rng:NextNumber(-6, 6)),
				rng:NextNumber(6, 10),
				{ C.iolite, C.prism },
				{ up = Vector3.new(-1, -0.2, 0), n = 5 }
			)
		end
	end
	-- The Prism Chamber: a giant prism crystal hangs from the ceiling over the floor; its beams
	-- fall in a rainbow toward the vault door; the five singing crystals ring it.
	local room = mark("PrismChamber").CFrame -- looks +x, into the rock
	local centre = room * CFrame.new(0, 0, -1)
	local top = ceiling(centre.Position + Vector3.new(0, 4, 0)) or (centre.Position + Vector3.new(0, 24, 0))
	local prism = soft(
		f,
		"PrismJewel",
		Vector3.new(4.5, 9, 4.5),
		CFrame.new(top - Vector3.new(0, 7, 0)) * CFrame.Angles(0, math.rad(30), 0),
		C.prism,
		M.Glass,
		{ Transparency = 0.05 }
	)
	light(prism, Color3.fromRGB(240, 245, 255), 26, 1.6)
	crystalCluster(f, top + Vector3.new(0, 0.5, 0), 5, { C.prism, C.opal }, { up = -Vector3.yAxis })
	local RAINBOW = {
		Color3.fromRGB(230, 70, 80),
		Color3.fromRGB(245, 150, 60),
		Color3.fromRGB(245, 225, 90),
		Color3.fromRGB(90, 220, 140),
		Color3.fromRGB(130, 110, 245),
	}
	local fy = ground(centre.Position.X, centre.Position.Z, centre.Position.Y) or centre.Position.Y
	for i, c in RAINBOW do
		local off = (i - 3) * 1.1
		local p0 = top - Vector3.new(0, 9, 0)
		local p1 = Vector3.new(centre.Position.X + 12, fy + 0.1, centre.Position.Z + off * 2)
		soft(
			f,
			"PrismBeam",
			Vector3.new(0.4, 0.4, (p1 - p0).Magnitude),
			CFrame.lookAt((p0 + p1) / 2, p1),
			c,
			M.Neon,
			{ Transparency = 0.45 }
		)
		soft(
			f,
			"PrismBand",
			Vector3.new(6, 0.1, 0.8),
			CFrame.new(p1 + Vector3.new(-3, 0, 0)),
			c,
			M.Neon,
			{ Transparency = 0.25 }
		)
	end
	-- The singing crystals, scattered round the prism (not in order).
	local spots = { { -6, 8 }, { -9, -5 }, { 4, -9 }, { 6, 9 }, { -2, 0 } }
	local orderAt = { 3, 1, 5, 2, 4 } -- spot i holds the crystal sung orderAt[i]-th
	for i, s in spots do
		local order = orderAt[i]
		local p = (centre * CFrame.new(s[1], 0, s[2])).Position
		local gy = ground(p.X, p.Z, p.Y) or p.Y
		local c = crystalCluster(
			f,
			Vector3.new(p.X, gy, p.Z),
			7,
			{ RAINBOW[order] },
			{ n = 5, canQuery = true, transparency = 0.1 }
		)
		c.Name = "SingingCrystal"
		c:SetAttribute("Order", order)
		c:SetAttribute("Pitch", 0.7 + (order - 1) * 0.14)
		CollectionService:AddTag(c, "SingingCrystal")
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Strike"
		pr.ObjectText = "Singing crystal"
		pr.HoldDuration = 0
		pr.MaxActivationDistance = 10
		pr.RequiresLineOfSight = false
		pr.Parent = c
		light(c, RAINBOW[order], 10, 0.6)
	end
	-- The vault door: a sheet of crystal grown across the narrow way behind the prism.
	local doorway = mark("VaultDoorway").CFrame
	local door = part(
		f,
		"VaultDoor",
		Vector3.new(2, 19, 17),
		doorway * CFrame.new(0, 8.5, 0) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(150, 160, 210),
		M.Glass,
		{ Transparency = 0.15, Reflectance = 0.2 }
	)
	door.CFrame = CFrame.new(doorway.Position + Vector3.new(0, 8.5, 0))
	door.Size = Vector3.new(2, 19, 17)
	CollectionService:AddTag(door, "VaultDoor")
	for i, c in RAINBOW do
		soft(
			door,
			"Band",
			Vector3.new(0.2, 1.4, 13),
			CFrame.new(doorway.Position + Vector3.new(-1.05, 2 + i * 2.4, 0)),
			c,
			M.Neon
		)
	end
	local vault = mark("Vault")
	local vl = ghost(f, "VaultLight", Vector3.one, vault.CFrame * CFrame.new(0, 10, 0))
	light(vl, Color3.fromRGB(240, 240, 255), 24, 1.4)
	crystalCluster(f, (vault.CFrame * CFrame.new(5, 0, 0)).Position, 6, { C.prism, C.opal, C.iolite })
	for _, s in { { 8, 10 }, { 6, -10 }, { -10, 12 } } do
		local p = (room * CFrame.new(s[1], 0, s[2])).Position
		local gy = ground(p.X, p.Z, p.Y)
		if gy then
			crystalCluster(f, Vector3.new(p.X, gy, p.Z), 5, { C.iolite, C.opal })
		end
	end
	local cm = mark("Camp").Position
	zoneSign(f, "ECHO HALL", cm + Vector3.new(-8, 0, -14), Vector3.new(0, 0, -1), ACCENT[1])
	zoneSign(f, "ECHO HALL", Vector3.new(62, ground(62, 572, -130) or -130, 574), Vector3.new(-1, 0, 0), ACCENT[1])
	zoneSign(f, "SHARD BRIDGE", mark("ShardStart").Position + Vector3.new(4, 0, 9), Vector3.new(-1, 0, 0), ACCENT[1])
	zoneSign(
		f,
		"PRISM CHAMBER",
		Vector3.new(160, ground(160, 712, -130) or -130, 710),
		Vector3.new(-1, 0, 0),
		ACCENT[1]
	)
end
task.wait()

-- Layer 2: the Glass Narrows, the Chime Gallery, Violet Hollow, the geode heart.
do
	local f = folder(dressing, "Layer2")
	pathLights(f, P.narrows, 34, ACCENT[2], 40, 0.9, 10)
	pathLights(f, P.chime, 26, ACCENT[2], 56, 1.1, 18)
	dressCeiling(f, P.narrows, 14, { C.prism, C.iolite })
	dressCeiling(f, P.chime, 11, { C.fluorite, C.prism, C.opal }, Color3.fromRGB(176, 168, 156))
	-- The Glass Narrows: mirrored crystal plates on both walls.
	along(P.narrows, 9, function(x, z, y, side)
		local fy = ground(x, z, y)
		if not fy then
			return
		end
		for _, s in { -1, 1 } do
			local hit, normal = wallFrom(Vector3.new(x, fy + 6, z), Vector3.new(side.X, 0, side.Y) * s, 20)
			if hit then
				local cf = CFrame.lookAt(hit + normal * 0.3, hit + normal * 2)
					* CFrame.Angles(0, 0, rng:NextNumber(-0.3, 0.3))
				soft(
					f,
					"MirrorPlate",
					Vector3.new(rng:NextNumber(4, 7), rng:NextNumber(6, 10), 0.4),
					cf,
					Color3.fromRGB(150, 170, 220),
					M.Glass,
					{ Reflectance = 0.55, Transparency = 0.05 }
				)
			end
		end
	end)
	-- The Chime Gallery: crystal flowstone terraces down the floor, chimes of every size hanging
	-- from the ceiling (they ring as you pass).
	along(P.chime, 11, function(x, z, y, side)
		local o = Vector3.new(x, y, z) + Vector3.new(side.X, 0, side.Y) * rng:NextNumber(-14, 14)
		local fy = ground(o.X, o.Z, y)
		if fy then
			soft(
				f,
				"Flowstone",
				Vector3.new(rng:NextNumber(8, 14), 0.6, rng:NextNumber(2, 3.5)),
				CFrame.new(o.X, fy + 0.15, o.Z) * CFrame.Angles(0, math.atan2(side.X, side.Y), 0),
				Color3.fromRGB(226, 214, 240),
				M.Glass,
				{ Transparency = 0.35 }
			)
		end
		local top = ceiling(Vector3.new(o.X, (fy or y) + 4, o.Z))
		if top and top.Y - (fy or y) > 14 then
			local len = rng:NextNumber(3, 9)
			local hang = math.min(rng:NextNumber(4, 14), top.Y - (fy or y) - 10)
			local c = soft(
				f,
				"Chime",
				Vector3.new(0.6, len, 0.6),
				CFrame.new(top - Vector3.new(0, hang + len / 2, 0)),
				if rng:NextNumber() < 0.3 then C.opal else C.prism,
				M.Glass,
				{ Transparency = 0.1 }
			)
			soft(
				f,
				"ChimeCord",
				Vector3.new(0.1, hang, 0.1),
				CFrame.new(top - Vector3.new(0, hang / 2, 0)),
				C.gold,
				M.Metal
			)
			CollectionService:AddTag(c, "CrystalChime")
		end
	end)
	dressWalls(f, P.chime, 16, { C.fluorite, C.opal, C.prism }, 5)
	-- The gem cutter's workshop (abandoned) on a wide terrace.
	local w = mark("Workshop").CFrame
	local wheel = soft(
		f,
		"CuttingWheel",
		Vector3.new(0.8, 5, 5),
		w * CFrame.new(-4, 3.5, 0),
		C.stone,
		M.Slate,
		{ Shape = Enum.PartType.Cylinder }
	)
	wheel.CFrame = w * CFrame.new(-4, 3.5, 0)
	soft(f, "WheelStand", Vector3.new(3, 2.5, 2), w * CFrame.new(-4, 1.25, 0), C.wood, M.Wood)
	for _, dz in { 4, 10 } do
		soft(f, "Bench", Vector3.new(5, 3, 3), w * CFrame.new(1, 1.5, dz), C.wood, M.WoodPlanks)
		crystalCluster(f, (w * CFrame.new(1, 3, dz)).Position, 1.6, { C.fluorite, C.iolite }, { n = 5 })
	end
	local lantern = soft(f, "Lantern", Vector3.new(1, 1.6, 1), w * CFrame.new(1, 3.8, 4), C.lamp, M.Neon)
	light(lantern, C.lamp, 18, 1)
	soft(f, "Crate", Vector3.new(2.5, 2.5, 2.5), w * CFrame.new(5, 1.25, 12), C.wood, M.WoodPlanks)
	-- Scale cue: a dwarf's pickaxe, half swallowed by a crystal beside the workshop.
	local pick = w * CFrame.new(6, 0, -6)
	soft(
		f,
		"TinyPickHaft",
		Vector3.new(0.3, 3.2, 0.3),
		pick * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, 0, 0.5),
		C.wood,
		M.Wood
	)
	soft(
		f,
		"TinyPickHead",
		Vector3.new(2, 0.4, 0.4),
		pick * CFrame.new(-0.8, 3.2, 0) * CFrame.Angles(0, 0, 0.5),
		C.stone,
		M.Metal
	)
	crystalCluster(f, pick.Position, 6, { C.fluorite, C.prism }, { n = 6 })
	-- Violet Hollow: banded fluorite and violet iolite.
	dressWalls(f, P.violet, 7, { C.fluorite, C.fluoriteGreen, C.iolite }, 6)
	dressCeiling(f, P.violet, 9, { C.fluorite, C.iolite })
	local vh = mark("VioletHollow").Position
	local vl = ghost(f, "VioletLight", Vector3.one, CFrame.new(vh + Vector3.new(0, 12, 0)))
	light(vl, Color3.fromRGB(170, 110, 255), 36, 1.2)
	-- The glinting seam toward the geode heart (the pocket's cracked wall is in its mouth).
	local entry = mark("GeodeEntry").CFrame
	for i = 1, 7 do
		local g = soft(
			f,
			"SeamGlint",
			Vector3.new(0.3, 0.3, 0.3),
			entry * CFrame.new(rng:NextNumber(-5, 5), rng:NextNumber(1, 11), -2),
			Color3.fromRGB(255, 240, 200),
			M.Neon,
			{ Shape = Enum.PartType.Ball }
		)
		if i == 1 then
			light(g, Color3.fromRGB(255, 220, 170), 9, 1)
		end
	end
	-- The geode heart: a split-open giant geode, crystal on every face, a slow pulse.
	local gh = mark("GeodeHeart").Position
	local pulse = soft(
		f,
		"GeodeGlow",
		Vector3.new(3, 3, 3),
		CFrame.new(gh + Vector3.new(0, 11, 0)),
		Color3.fromRGB(200, 120, 255),
		M.Neon,
		{ Shape = Enum.PartType.Ball, Transparency = 0.3 }
	)
	light(pulse, Color3.fromRGB(200, 120, 255), 24, 1.5)
	CollectionService:AddTag(pulse, "BreathingLight")
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		local dir = Vector3.new(math.cos(a), rng:NextNumber(-0.1, 0.6), math.sin(a))
		local hit, normal = wallFrom(gh + Vector3.new(0, 5, 0), dir, 20)
		if hit then
			crystalCluster(f, hit, rng:NextNumber(3, 5), { C.fluorite, C.prism, C.iolite }, { up = normal, n = 6 })
		end
	end
	zoneSign(f, "GLASS NARROWS", Vector3.new(86, ground(86, 822, -135) or -135, 819), Vector3.new(-1, 0, 0), ACCENT[2])
	zoneSign(
		f,
		"CHIME GALLERY",
		Vector3.new(-150, ground(-150, 812, -150) or -150, 800),
		Vector3.new(0, 0, -1),
		ACCENT[2]
	)
	zoneSign(
		f,
		"VIOLET HOLLOW",
		Vector3.new(-188, ground(-188, 636, -164) or -164, 636),
		Vector3.new(-0.5, 0, -1),
		ACCENT[2]
	)
end
task.wait()

-- Layer 3: the Mirror Pool, the Quartz Forest, the Singing Ledge (the Great Cavern's shelf).
do
	local f = folder(dressing, "Layer3")
	pathLights(f, P.shelf, 32, ACCENT[3], 50, 1, 14)
	dressCeiling(f, P.toShelf, 9, { C.iolite, C.prism })
	-- The Mirror Pool: a still, deep-blue pool in a hollow of the shelf, with a lip of stone.
	local b = mark("BasinCentre").Position
	local poolTop = b.Y + 0.1
	local pool = soft(
		f,
		"MirrorPool",
		Vector3.new(0.4, 26, 18),
		CFrame.new(b.X, poolTop, b.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(24, 40, 120),
		M.Glass,
		{ Shape = Enum.PartType.Cylinder, Reflectance = 0.6, Transparency = 0.05 }
	)
	pool.Size = Vector3.new(0.4, 26, 26)
	for k = 0, 13 do
		local a = k / 14 * math.pi * 2
		local p = b + Vector3.new(math.cos(a) * 13.5, 0, math.sin(a) * 13.5)
		local gy = ground(p.X, p.Z, b.Y) or b.Y
		soft(
			f,
			"PoolLip",
			Vector3.new(rng:NextNumber(3, 5), rng:NextNumber(0.6, 1.2), rng:NextNumber(1.5, 2.5)),
			CFrame.new(p.X, gy + 0.3, p.Z) * CFrame.Angles(0, -a, 0),
			C.stone,
			M.Slate
		)
	end
	local pl = ghost(f, "PoolLight", Vector3.one, CFrame.new(b + Vector3.new(0, 10, 0)))
	light(pl, Color3.fromRGB(80, 120, 255), 32, 1.2)
	CollectionService:AddTag(pl, "BreathingLight")
	-- The crown crystal stands at the pool's edge (the egg's spot is beside it, left empty).
	local egg = mark("EasterEggSpot").Position
	crystalCluster(f, egg + Vector3.new(-4, 0, -3), 4, { C.iolite, C.gold }, { n = 5 })
	-- The Quartz Forest: tall quartz spires on the shelf's west half.
	local qf = mark("QuartzForest").Position
	for _ = 1, 20 do
		local p = qf + Vector3.new(rng:NextNumber(-30, 30), 0, rng:NextNumber(-18, 22))
		local gy = ground(p.X, p.Z, qf.Y)
		if gy and math.abs(gy - qf.Y) < 4 then
			crystalCluster(
				f,
				Vector3.new(p.X, gy, p.Z),
				rng:NextNumber(9, 18),
				{ C.prism, C.opal, C.prism },
				{ n = rng:NextInteger(5, 7), lean = 0.35, transparency = 0.18 }
			)
		end
	end
	-- The Singing Ledge: crystals that ring in the draught; the pickaxe's prism head below.
	local s = mark("SingingLedge").Position
	for _, o in { { -5, 5 }, { 5, 4 }, { 6, -6 } } do
		local c = crystalCluster(f, s + Vector3.new(o[1], 0, o[2]), 4, { C.prism }, { n = 5 })
		CollectionService:AddTag(c, "CrystalChime")
	end
	local glint = soft(
		f,
		"PickGlint",
		Vector3.new(2, 2, 2),
		CFrame.new(KX + 18, KY + 4, KZ - 26),
		C.prism,
		M.Neon,
		{ Shape = Enum.PartType.Ball, Transparency = 0.3 }
	)
	light(glint, Color3.fromRGB(230, 240, 255), 26, 1.4)
	zoneSign(f, "MIRROR POOL", b + Vector3.new(-16, 0, -6), Vector3.new(0, 0, 1), ACCENT[3])
	zoneSign(
		f,
		"QUARTZ FOREST",
		Vector3.new(-122, ground(-122, 636, -174) or -174, 634),
		Vector3.new(1, 0, 0),
		ACCENT[3]
	)
	zoneSign(f, "SINGING LEDGE", s + Vector3.new(-6, 0, -14), Vector3.new(0, 0, 1), ACCENT[3])
end
task.wait()

-- Layer 4: Refraction Deep, the Halo Cave, the Crystal Throat.
do
	local f = folder(dressing, "Layer4")
	pathLights(f, P.refraction, 24, ACCENT[4], 44, 1, 16)
	pathLights(f, P.throat, 26, Color3.fromRGB(90, 140, 230), 36, 0.9, 10)
	dressCeiling(f, P.refraction, 11, { C.iolite, C.prism }, Color3.fromRGB(70, 72, 92))
	dressCeiling(f, P.throat, 12, { C.lapis, C.iolite }, Color3.fromRGB(70, 72, 92))
	-- Leaning crystal columns along the walls.
	along(P.refraction, 8, function(x, z, y, side)
		local fy = ground(x, z, y)
		if not fy then
			return
		end
		local s = if rng:NextNumber() < 0.5 then 1 else -1
		local hit = wallFrom(Vector3.new(x, fy + 3, z), Vector3.new(side.X, 0, side.Y) * s, 30)
		if hit then
			local base = Vector3.new(hit.X, fy, hit.Z) - Vector3.new(side.X, 0, side.Y) * s * 3
			local h = rng:NextNumber(18, 34)
			local lean =
				CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 6), s * rng:NextNumber(0.15, 0.35))
			local cf = CFrame.new(base) * lean
			soft(
				f,
				"CrystalColumn",
				Vector3.new(2.6, h, 2.6),
				cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(45), 0),
				if rng:NextNumber() < 0.5 then C.iolite else C.prism,
				M.Glass,
				{ Transparency = 0.25 }
			)
		end
	end)
	-- The light lattice: beams from the prism head cross the cavern; walking through them tints the room.
	local RAINBOW = {
		Color3.fromRGB(255, 110, 120),
		Color3.fromRGB(255, 200, 90),
		Color3.fromRGB(120, 255, 160),
		Color3.fromRGB(110, 190, 255),
		Color3.fromRGB(190, 130, 255),
	}
	for i = 1, 12 do
		local a0 = P.refraction[rng:NextInteger(1, 2)]
		local a1 = P.refraction[rng:NextInteger(3, 4)]
		local pa =
			Vector3.new(a0[1] + rng:NextNumber(-10, 10), a0[3] + rng:NextNumber(3, 12), a0[2] + rng:NextNumber(-8, 8))
		local pb =
			Vector3.new(a1[1] + rng:NextNumber(-10, 10), a1[3] + rng:NextNumber(2, 14), a1[2] + rng:NextNumber(-8, 8))
		local beam = soft(
			f,
			"RefractionBeam",
			Vector3.new(0.35, 0.35, (pb - pa).Magnitude),
			CFrame.lookAt((pa + pb) / 2, pb),
			RAINBOW[(i - 1) % 5 + 1],
			M.Neon,
			{ Transparency = 0.35 }
		)
		CollectionService:AddTag(beam, "RefractionBeam")
	end
	-- The Halo Cave: a ring of light round its opening.
	local hc = mark("HaloCave").Position
	local mouth = Vector3.new(172, hc.Y, 618)
	local facing = (hc - mouth) * Vector3.new(1, 0, 1)
	local hf = CFrame.lookAt(mouth, mouth + facing)
	for i = 0, 17 do
		local a = math.rad(i * 20)
		local p = hf * CFrame.new(math.cos(a) * 9, 9 + math.sin(a) * 8, 0)
		soft(
			f,
			"Halo",
			Vector3.new(0.7, 0.7, 3.4),
			p * CFrame.Angles(0, math.rad(90), a),
			C.iolite:Lerp(Color3.new(1, 1, 1), 0.4),
			M.Neon,
			{ Transparency = 0.15 }
		)
	end
	local hl = ghost(f, "HaloLight", Vector3.one, CFrame.new(hc + Vector3.new(0, 12, 0)))
	light(hl, C.iolite, 30, 1.3)
	dressWalls(f, { { 172, 618, -196 }, { 190, 626, -196 } }, 4, { C.iolite, C.prism }, 5)
	-- The Crystal Throat: lapis plates and pale web patches toward its narrow end.
	dressWalls(f, P.throat, 9, { C.lapis, C.gold }, 4)
	local t = mark("CrystalThroat").Position
	for _ = 1, 6 do
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.1, 0.8), rng:NextNumber(-1, 1))
		local hit, normal = wallFrom(t + Vector3.new(0, 6, 0), dir, 20)
		if hit then
			soft(
				f,
				"WebPatch",
				Vector3.new(rng:NextNumber(3, 6), rng:NextNumber(3, 6), 0.1),
				CFrame.lookAt(hit + normal * 0.2, hit + normal),
				C.web,
				M.Fabric,
				{ Transparency = 0.45 }
			)
		end
	end
	zoneSign(
		f,
		"REFRACTION DEEP",
		Vector3.new(134, ground(134, 586, -190) or -190, 584),
		Vector3.new(-1, 0, 0),
		ACCENT[4]
	)
	zoneSign(f, "HALO CAVE", Vector3.new(168, ground(168, 612, -196) or -196, 610), Vector3.new(-1, 0, -0.3), ACCENT[4])
	zoneSign(
		f,
		"CRYSTAL THROAT",
		Vector3.new(136, ground(136, 636, -198) or -198, 640),
		Vector3.new(0, 0, -1),
		ACCENT[4]
	)
end
task.wait()

-- Layer 5: Prism Bedrock (the Great Cavern's floor), the Glass Root, the Hum Chamber.
do
	local f = folder(dressing, "Layer5")
	pathLights(f, P.great, 34, ACCENT[5], 60, 1, 16)
	-- The throne's crystal roots run out into the floor (Glass Root).
	for i = 0, 9 do
		local a = math.rad(200 + i * 14 + rng:NextNumber(-5, 5))
		local p0 = Vector3.new(KX + math.cos(a) * 28, KY + 5, KZ + math.sin(a) * 22)
		local far = rng:NextNumber(48, 80)
		local x1, z1 = KX + math.cos(a) * far, KZ + math.sin(a) * far
		local gy = ground(x1, z1, KY)
		if gy then
			local p1 = Vector3.new(x1, gy + 0.3, z1)
			local d = rng:NextNumber(3, 5)
			soft(
				f,
				"CrystalRoot",
				Vector3.new((p1 - p0).Magnitude, d, d),
				CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.rad(90), 0),
				Color3.fromRGB(80, 74, 112),
				M.Glass,
				{ Shape = Enum.PartType.Cylinder, Transparency = 0.2 }
			)
			crystalCluster(f, p1, rng:NextNumber(3, 6), { Color3.fromRGB(90, 84, 130), C.iolite }, { n = 5 })
		end
	end
	-- Garnet glow: red seams in the floor, warming toward the Hum Chamber.
	for _ = 1, 16 do
		local x, z = rng:NextNumber(-70, 60), rng:NextNumber(700, 760)
		local gy = ground(x, z, KY)
		if gy and math.abs(gy - KY) < 4 and (Vector3.new(x, 0, z) - Vector3.new(KX, 0, KZ)).Magnitude > 34 then
			local seam = soft(
				f,
				"GarnetSeam",
				Vector3.new(rng:NextNumber(5, 10), 0.1, 0.8),
				CFrame.new(x, gy + 0.06, z) * CFrame.Angles(0, rng:NextNumber(0, 3), 0),
				C.garnetGlow,
				M.Neon,
				{ Transparency = 0.2 }
			)
			if rng:NextNumber() < 0.3 then
				light(seam, C.garnetGlow, 22, 0.9)
			end
		end
	end
	-- Stalagmites and smoky crystal on the floor, against the walls.
	along(P.great, 13, function(x, z, y, side)
		local s = if rng:NextNumber() < 0.5 then 1 else -1
		local hit = wallFrom(Vector3.new(x, y + 3, z), Vector3.new(side.X, 0, side.Y) * s, 70)
		if hit then
			local p = Vector3.new(hit.X, 0, hit.Z) - Vector3.new(side.X, 0, side.Y) * s * rng:NextNumber(3, 6)
			local gy = ground(p.X, p.Z, y)
			if gy and math.abs(gy - y) < 5 then
				if rng:NextNumber() < 0.5 then
					stalagmite(f, Vector3.new(p.X, gy, p.Z), rng:NextNumber(6, 14), C.rock)
				else
					crystalCluster(
						f,
						Vector3.new(p.X, gy, p.Z),
						rng:NextNumber(5, 9),
						{ Color3.fromRGB(96, 90, 120), C.garnet, C.iolite },
						{ n = 6 }
					)
				end
			end
		end
	end)
	-- The Hum Chamber: the hum is loudest here; violet and red light, garnet in the walls.
	local hc = mark("HumChamber").Position
	local hum = ghost(f, "HumCore", Vector3.one, CFrame.new(hc + Vector3.new(0, 12, 0)))
	light(hum, Color3.fromRGB(200, 90, 140), 54, 1.3)
	sound(hum, 9125879362, 0.5, 0.3, 70)
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		local hit, normal = wallFrom(hc + Vector3.new(0, 4, 0), Vector3.new(math.cos(a), 0.2, math.sin(a)), 50)
		if hit then
			crystalCluster(f, hit, rng:NextNumber(4, 7), { C.garnet, C.iolite, C.garnetGlow }, { up = normal, n = 6 })
		end
	end
	dressCeiling(f, { { -40, 780, -228 }, { 20, 800, -228 } }, 12, { C.garnet, C.iolite })
	-- The exit tunnel: warmer and redder toward Cave 4.
	for i, p in P.exit do
		local gy = ground(p[1], p[2], p[3]) or p[3]
		local l = ghost(f, "ExitLight", Vector3.one, CFrame.new(p[1], gy + 12, p[2]))
		light(
			l,
			Color3.fromRGB(255, 150, 90):Lerp(Color3.fromRGB(255, 60, 30), (i - 1) / (#P.exit - 1)),
			30,
			0.8 + i * 0.15
		)
	end
	dressCeiling(f, P.exit, 13, { C.garnet }, Color3.fromRGB(92, 60, 58))
	zoneSign(f, "PRISM BEDROCK", Vector3.new(80, ground(80, 672, KY) or KY, 670), Vector3.new(-1, 0, 0), ACCENT[5])
	zoneSign(f, "GLASS ROOT", Vector3.new(-40, ground(-40, 672, KY) or KY, 672), Vector3.new(0, 0, -1), ACCENT[5])
	zoneSign(f, "HUM CHAMBER", hc + Vector3.new(14, 0, -20), Vector3.new(0, 0, -1), ACCENT[5])
end
task.wait()

---------------------------------------------------------------- the Great Cavern: ceiling, edges, glints

do
	local f = folder(dressing, "GreatCavern")
	-- The rock rim round the throne (build_cave3_caverns.luau, ThroneRim) grows crystals.
	for _, seg in { { -51, 666, 31, 666 }, { 31, 666, 31, 751 }, { -51, 666, -51, 751 } } do
		local len = math.max(math.abs(seg[3] - seg[1]), math.abs(seg[4] - seg[2]))
		for d = 6, len - 6, 12 do
			local t = d / len
			local x, z = seg[1] + (seg[3] - seg[1]) * t, seg[2] + (seg[4] - seg[2]) * t
			local gy = ground(x, z, -204)
			if gy and gy > -210 then
				crystalCluster(
					f,
					Vector3.new(x, gy - 0.5, z),
					rng:NextNumber(3, 5.5),
					{ C.prism, C.iolite, C.sapphire },
					{ n = rng:NextInteger(3, 5), glowTips = rng:NextNumber() < 0.25 }
				)
			end
		end
	end
	-- The roof glitters: crystal clusters and stalactites over the whole cavern.
	for _ = 1, 45 do
		local x, z = rng:NextNumber(-100, 85), rng:NextNumber(600, 755)
		local top, normal = ceiling(Vector3.new(x, -200, z))
		if top and top.Y > -150 then
			if rng:NextNumber() < 0.55 then
				crystalCluster(
					f,
					top,
					rng:NextNumber(4, 9),
					{ C.prism, C.iolite, C.opal, C.sapphire },
					{ up = normal, n = rng:NextInteger(5, 7), glowTips = rng:NextNumber() < 0.3 }
				)
			else
				stalactite(f, top + Vector3.new(0, 0.5, 0), rng:NextNumber(8, 20), C.rock)
			end
		end
	end
	-- Natural edges: crystal outcrops and rock lumps along the drops (the invisible walls'
	-- tops are their floors), every few studs, never on a walkway.
	local n = 0
	for _, w in cave3.Structure.Railings:GetChildren() do
		if w.Name == "EdgeWall" and w.Size.X >= 4 and rng:NextNumber() < 0.22 then
			local top = w:GetAttribute("Top")
			local p = Vector3.new(w.Position.X + rng:NextNumber(-w.Size.X / 2, w.Size.X / 2), top, w.Position.Z)
			if rng:NextNumber() < 0.6 then
				crystalCluster(f, p, rng:NextNumber(2.5, 4.5), { C.prism, C.iolite, C.opal }, { n = 5, lean = 0.7 })
			else
				soft(
					f,
					"RimRock",
					Vector3.new(rng:NextNumber(3, 5), rng:NextNumber(1.5, 3), rng:NextNumber(3, 5)),
					CFrame.new(p)
						* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)),
					C.rock,
					M.Slate
				)
			end
			n += 1
		end
	end
	-- Floating glints and slow dust motes in the air of the Great Cavern (soft light, no strobe).
	for _, box in
		{
			{ Vector3.new(-10, -160, 690), Vector3.new(160, 60, 120) },
			{ Vector3.new(30, -120, 640), Vector3.new(80, 30, 60) },
		}
	do
		local g = ghost(f, "Glints", box[2], CFrame.new(box[1]))
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(Color3.fromRGB(190, 200, 255), Color3.fromRGB(230, 190, 255))
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Rate = 30
		pe.Lifetime = NumberRange.new(5, 9)
		pe.Speed = NumberRange.new(0.3, 1)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Shape = Enum.ParticleEmitterShape.Box
		pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		pe.Parent = g
	end
	-- Big soft fills at each height, so the King and the caverns read across the void.
	for _, p in
		{
			{ -60, -200, 660 },
			{ 50, -200, 680 },
			{ -10, -170, 640 },
			{ 60, -150, 700 },
			{ -80, -140, 700 },
			{ -10, -110, 660 },
		}
	do
		local l = ghost(lights, "VoidLight", Vector3.one, CFrame.new(p[1], p[2], p[3]))
		light(l, Color3.fromRGB(130, 130, 255), 70, 0.7)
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
