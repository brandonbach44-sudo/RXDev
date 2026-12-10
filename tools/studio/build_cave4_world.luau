--!nocheck
-- Cave 4 rebuild, step 2 (docs/caves/cave04-magma-veins.md): everything on top of the terrain
-- and structure from build_cave4_veins.luau. Run in Studio's Edit data model (Studio MCP
-- execute_luau) after that script and before build_exploration.luau and place_nodes.luau.
-- Re-running replaces what it built (tag "Cave4World").
--
--   * Area boxes: one band per stage (z ranges along the delta, each from 6 under its floor to
--     60 over it), which holds the stair down from the stage above (behind that stair's
--     blocker); plus a small FastTravel Area by each stair's foot. L1 starts behind the sluice,
--     so the lava tube is no cave's ground (as before).
--   * Cave4.Gate, the Slag Sluice, in the tube's mouth in the dam: the iron sluice rises on its
--     chains, the winch wheels turn, a surge of lava blobs races down the Mother Vein from the
--     grating, and the cracks in the tube flare in a wave from the gate outward (open poses).
--   * Layer blockers at the head of each stair (StairTop marks): an obsidian slab that shatters
--     (2), a slag dam that crumbles (3), an iron portcullis in a basalt arch that lifts on chains
--     (4), a fallen basalt column that splits in two (5).
--   * The camp from ServerStorage.Cave4Parked, at the foot of the Lava Falls on the middle ridge.
--   * Props (low-poly parts; only the altar chamber's walls and the hopping columns collide):
--     the tube's ribs and cracks, the Forge Ruins (frames, anvils, furnaces, chimneys, bellows,
--     the duck's fireproof bucket), the rail causeway's track and minecart, the obsidian altar
--     chamber, the lava curtain over the west ledge, cinder cones, Fire Agate and Sunstone wall
--     glints, basalt columns and the hopping course, capillary lava under glass, slag mounds,
--     smoke and chimneys, the sealed forge's foundry, obsidian shards and the ruined cart track,
--     sulfur crystals and vents, white-hot floor veins, the Crucible's rim of teeth and its core,
--     the Core Vent's plume, ruby clusters, the frost in the exit tunnel, zone signs and lights.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local TAG = "Cave4World"
local cave4 = workspace.World.Caves.Cave4
local marks = cave4:FindFirstChild("MagmaMarks")
assert(marks, "Cave4.MagmaMarks is missing: run build_cave4_veins.luau first")
local rng = Random.new(404)
local M = Enum.Material

local Y = { -254, -274, -294, -314, -334 } -- the walking surface of each stage (build_cave4_veins W)
local TUBE = -256 -- the lava tube's part floor
local B = { 944, 1032, 1100, 1172, 1244, 1352 }
local XA, XB = -212, 228
local STAIR = { { -60, -46 }, { 50, 64 }, { -76, -62 }, { 50, 64 } }
local RUN = 44

local C = {
	lava = Color3.fromRGB(255, 104, 26),
	lavaHot = Color3.fromRGB(255, 190, 90),
	crust = Color3.fromRGB(30, 26, 26),
	basalt = Color3.fromRGB(52, 46, 44),
	obsidian = Color3.fromRGB(18, 14, 22),
	iron = Color3.fromRGB(74, 66, 62),
	ironDark = Color3.fromRGB(46, 42, 40),
	bronze = Color3.fromRGB(196, 128, 64),
	carnelian = Color3.fromRGB(190, 70, 40),
	copper = Color3.fromRGB(220, 140, 90),
	sulfur = Color3.fromRGB(240, 220, 60),
	ruby = Color3.fromRGB(200, 20, 50),
	spinel = Color3.fromRGB(255, 120, 190),
	ash = Color3.fromRGB(120, 116, 112),
	frost = Color3.fromRGB(200, 230, 255),
	glow = Color3.fromRGB(255, 150, 70),
	sign = Color3.fromRGB(44, 36, 32),
	text = Color3.fromRGB(255, 200, 140),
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

local function lamp(parent, pos, color, range, brightness)
	return light(ghost(parent, "Light", Vector3.one, CFrame.new(pos)), color, range, brightness)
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
		t.TextColor3 = color or C.text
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

-- Particles: "smoke", "steam", "embers", "ash".
local function particles(parent, name, size, cf, kind, rate)
	local box = ghost(parent, name, size, cf)
	local pe = Instance.new("ParticleEmitter")
	if kind == "embers" then
		pe.Color = ColorSequence.new(C.lavaHot, C.lava)
		pe.LightEmission = 1
		pe.Size = NumberSequence.new(0.18, 0.05)
		pe.Lifetime = NumberRange.new(2, 4)
		pe.Speed = NumberRange.new(1, 3)
		pe.Acceleration = Vector3.new(0, 2, 0)
		pe.SpreadAngle = Vector2.new(60, 60)
	elseif kind == "ash" then
		pe.Color = ColorSequence.new(C.ash)
		pe.Size = NumberSequence.new(0.2)
		pe.Transparency = NumberSequence.new(0.3)
		pe.Lifetime = NumberRange.new(5, 8)
		pe.Speed = NumberRange.new(0.3, 1)
		pe.Acceleration = Vector3.new(0.4, -0.4, 0)
		pe.SpreadAngle = Vector2.new(180, 180)
	else
		local steam = kind == "steam"
		pe.Color = ColorSequence.new(if steam then Color3.fromRGB(235, 240, 240) else Color3.fromRGB(70, 62, 60))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, if steam then 5 else 9) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, if steam then 0.75 else 0.8), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(4, 7)
		pe.Speed = NumberRange.new(1, 3)
		pe.Acceleration = Vector3.new(0, if steam then 1.5 else 0.6, 0)
		pe.SpreadAngle = Vector2.new(30, 30)
		pe.EmissionDirection = Enum.NormalId.Top
	end
	pe.Rate = rate or 6
	pe.Parent = box
	return box
end

local function mark(name, filter)
	for _, m in marks:GetChildren() do
		if m.Name == name and (not filter or filter(m)) then
			return m
		end
	end
	error(`Cave4.MagmaMarks.{name} is missing`)
end

-- A pointed shard standing at `base`, leaning by `lean` radians.
local function shard(parent, base, h, w, color, material, lean, extra)
	local cf = CFrame.new(base) * CFrame.Angles(lean or 0, rng:NextNumber(0, math.pi * 2), (lean or 0) * 0.6)
	local body = soft(parent, "Shard", Vector3.new(w, h * 0.75, w), cf * CFrame.new(0, h * 0.375, 0), color, material, extra)
	soft(parent, "ShardTip", Vector3.new(w * 0.6, h * 0.3, w * 0.6), cf * CFrame.new(0, h * 0.85, 0) * CFrame.Angles(0, math.rad(45), 0), color, material, extra)
	return body
end

local function cluster(parent, base, size, color, material)
	for i = 1, 4 do
		local off = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * size * 0.6
		shard(parent, base + off, size * rng:NextNumber(0.6, 1.4), size * 0.3, color, material, rng:NextNumber(-0.4, 0.4))
	end
end

-- A hexagonal basalt column (three rotated blocks), `h` tall from `base`.
local function hexColumn(parent, base, h, w, color, props)
	for i = 0, 2 do
		local cf = CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, math.rad(i * 60), 0)
		part(parent, "Column", Vector3.new(w, h, w * 0.577), cf, color, M.Basalt, props)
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
	local f = cave4:FindFirstChild(`Layer{l}`)
	if not f then
		f = Instance.new("Folder")
		f.Name = `Layer{l}`
		f.Parent = cave4
	end
	L[l] = f
end
for _, holder in { cave4, L[1], L[2], L[3], L[4], L[5] } do
	for _, c in holder:GetChildren() do
		if (c.Name == "Area" or c.Name == "Gate") and c:IsA("BasePart") then
			c:Destroy()
		end
	end
end
local dressing = folder(cave4, "Dressing")
local lights = folder(dressing, "Lights")

---------------------------------------------------------------- Area boxes

local function area(holder, x0, x1, z0, z1, y0, y1, fastTravel)
	local a = ghost(holder, "Area", Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
	if fastTravel then
		a:SetAttribute("FastTravel", true)
	end
	return tag(a)
end
area(cave4, XA, XB, 942, B[2], Y[1] - 6, Y[1] + 60)
for l = 2, 5 do
	area(L[l], XA, XB, B[l], if l == 5 then 1388 else B[l + 1], Y[l] - 6, Y[l] + 60)
end
for k, s in ipairs(STAIR) do
	local p = Vector3.new((s[1] + s[2]) / 2, Y[k + 1], B[k + 1] + RUN + 10)
	area(L[k + 1], p.X - 6, p.X + 6, p.Z - 6, p.Z + 6, p.Y, p.Y + 12, true)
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
	return tag(part(parent, "Gate", Vector3.new(w, h, 1.5), CFrame.lookAt(pos, pos + dir), C.iron, M.SmoothPlastic, { Transparency = 1 }))
end

-- The Slag Sluice, filling the tube's mouth (x -24..-4, 20 high).
do
	local at = mark("Sluice").Position
	local y = TUBE
	local g = gate(cave4, at, y - 1, Vector3.zAxis, 21, 22)
	g:SetAttribute("PeekSeconds", 4)
	local up = Vector3.new(0, 19, 0)
	-- The sluice: an iron panel with bands and rivets, orange light leaking round its edges.
	local panel = CFrame.new(at.X, y + 9.5, at.Z + 0.6)
	piece(g, Vector3.new(19.6, 19, 1.2), panel, C.ironDark, M.DiamondPlate, { OpenCFrame = panel + up, OpenDelay = 0.5 })
	for _, dy in { -6, 0, 6 } do
		local band = panel * CFrame.new(0, dy, -0.7)
		piece(g, Vector3.new(19.8, 1.2, 0.3), band, C.iron, M.Metal, { OpenCFrame = band + up, OpenDelay = 0.5 })
	end
	for _, dx in { -9.6, 9.6 } do
		local leak = panel * CFrame.new(dx, 0, -0.2)
		piece(g, Vector3.new(0.3, 18.6, 0.4), leak, C.lava, M.Neon, { OpenCFrame = leak + up, OpenDelay = 0.5, OpenTransparency = 1 })
	end
	local seam = panel * CFrame.new(0, -9.4, -0.2)
	piece(g, Vector3.new(19, 0.3, 0.4), seam, C.lava, M.Neon, { OpenCFrame = seam + up, OpenDelay = 0.5, OpenTransparency = 1 })
	-- Chains from the panel's top into the rock above (they draw up with it).
	for _, dx in { -7, 7 } do
		local chain = CFrame.new(at.X + dx, y + 19.5, at.Z - 0.4)
		piece(g, Vector3.new(0.5, 2, 0.5), chain, C.iron, M.Metal, { OpenCFrame = chain + up, OpenDelay = 0.5 })
	end
	-- Winch wheels on the tube walls: they turn as the sluice rises.
	for _, x in { -23, -5 } do
		local wheel = CFrame.new(x, y + 8, at.Z - 3) * CFrame.Angles(0, 0, 0)
		piece(g, Vector3.new(1, 6, 6), wheel, C.iron, M.Metal, {
			OpenCFrame = wheel * CFrame.Angles(math.rad(170), 0, 0),
			OpenDelay = 0.1,
		}, Enum.PartType.Cylinder)
		local spoke = wheel * CFrame.new(0, 0, 0)
		piece(g, Vector3.new(1.2, 5.6, 0.6), spoke, C.ironDark, M.Metal, {
			OpenCFrame = spoke * CFrame.Angles(math.rad(170), 0, 0),
			OpenDelay = 0.1,
		})
	end
	-- The scorched iron sign, hung on the panel's face toward the tube.
	local signCf = CFrame.new(at.X, y + 13, at.Z - 0.3) * CFrame.Angles(0, math.rad(180), 0)
	local sign = piece(g, Vector3.new(12, 3, 0.4), signCf, C.sign, M.Metal, { OpenCFrame = signCf + up, OpenDelay = 0.5 })
	label(sign, "MAGMA VEINS", C.text)
	g:SetAttribute("LabelHeight", y + 17 - g.Position.Y)
	-- The surge: lava blobs burst from under the grating and race down the Mother Vein.
	for i = 1, 7 do
		local start = CFrame.new(7, Y[1] - 2.6, 942.5)
		local final = CFrame.new(7 + rng:NextNumber(-4, 4), Y[1] - 2.6, 944 + i * 11)
		local blob = piece(g, Vector3.new(6, 2.2, 7), start, C.lavaHot, M.Neon, {
			OpenCFrame = final,
			OpenDelay = 0.7 + i * 0.12,
			OpenTransparency = 0.15,
		}, Enum.PartType.Ball)
		blob.Transparency = 1
	end
	-- The tube's cracks flare in a wave from the gate outward.
	for z = 938, 888, -5 do
		for _, x in { -23.7, -4.3 } do
			local cf = CFrame.new(x, y + rng:NextNumber(3, 16), z) * CFrame.Angles(rng:NextNumber(-0.8, 0.8), 0, 0)
			piece(g, Vector3.new(0.3, rng:NextNumber(5, 9), 0.35), cf, C.lavaHot, M.Neon, {
				OpenCFrame = cf,
				OpenDelay = 0.6 + (941 - z) * 0.025,
				OpenTransparency = 0.1,
			}).Transparency = 1
		end
	end
end
task.wait()

-- The layer blockers: at the head of stair k, the gate into layer k + 1.
local function blocker(k)
	local s = STAIR[k]
	local at = Vector3.new((s[1] + s[2]) / 2, 0, B[k + 1] - 1)
	local y = Y[k]
	local g = gate(L[k + 1], at, y - 1, Vector3.zAxis, 16, 23)
	g:SetAttribute("LabelHeight", y + 13 - g.Position.Y)
	return g, CFrame.new(at.X, y, at.Z), y
end

-- 2: a black obsidian slab, cracked; it shatters.
do
	local g, f = blocker(1)
	piece(g, Vector3.new(14, 18, 2.4), f * CFrame.new(0, 9, 0) * CFrame.Angles(0, 0, math.rad(3)), C.obsidian, M.Glass, { OpenTransparency = 1 }).Reflectance = 0.15
	for _ = 1, 3 do
		piece(g, Vector3.new(4, 3, 3), f * CFrame.new(rng:NextNumber(-5, 5), 1.5, -1.5), C.obsidian, M.Glass)
	end
	for _ = 1, 6 do
		piece(g, Vector3.new(0.25, rng:NextNumber(3, 7), 0.3), f * CFrame.new(rng:NextNumber(-6, 6), rng:NextNumber(4, 15), -1.3) * CFrame.Angles(0, 0, rng:NextNumber(-1, 1)), C.lava, M.Neon)
	end
end

-- 3: a slag dam of cooled lava with glowing cracks; it crumbles.
do
	local g, f = blocker(2)
	for row = 0, 3 do
		for col = -2, 2 do
			local size = Vector3.new(rng:NextNumber(3.5, 4.5), rng:NextNumber(4, 5.5), rng:NextNumber(2.5, 4))
			local cf = f * CFrame.new(col * 3 + rng:NextNumber(-0.4, 0.4), 2.4 + row * 4.4, rng:NextNumber(-0.5, 0.5)) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.2, 0.2))
			piece(g, size, cf, if (row + col) % 3 == 0 then C.basalt else C.crust, M.Basalt)
		end
	end
	for _ = 1, 8 do
		piece(g, Vector3.new(0.3, rng:NextNumber(2, 5), 0.3), f * CFrame.new(rng:NextNumber(-6, 6), rng:NextNumber(2, 16), -2) * CFrame.Angles(0, 0, rng:NextNumber(-1.2, 1.2)), C.lava, M.Neon)
	end
end

-- 4: an iron portcullis in a basalt arch; it lifts on chains.
do
	local g, f, y = blocker(3)
	local lift = Vector3.new(0, 18, 0)
	for i = -3, 3 do
		local cf = f * CFrame.new(i * 2.2, 9.5, 0)
		piece(g, Vector3.new(0.8, 19, 0.8), cf, C.iron, M.Metal, { OpenCFrame = cf + lift, OpenDelay = 0.3 })
	end
	for j = 0, 3 do
		local cf = f * CFrame.new(0, 2 + j * 5, 0)
		piece(g, Vector3.new(15, 0.7, 0.9), cf, C.ironDark, M.Metal, { OpenCFrame = cf + lift, OpenDelay = 0.3 })
	end
	for _, dx in { -5, 5 } do
		local cf = f * CFrame.new(dx, 20.5, 0)
		piece(g, Vector3.new(0.5, 2, 0.5), cf, C.iron, M.Metal, { OpenCFrame = cf + lift, OpenDelay = 0.3 })
	end
	-- The arch (stays): pillars beside the stair head and a lintel over it.
	local arch = folder(dressing, "PortcullisArch")
	for _, dx in { -9, 9 } do
		soft(arch, "ArchPillar", Vector3.new(3, 22, 3), f * CFrame.new(dx, 11, 0), C.basalt, M.Basalt)
	end
	soft(arch, "ArchLintel", Vector3.new(21, 3, 3.4), f * CFrame.new(0, 23.5, 0), C.basalt, M.Basalt)
	light(soft(arch, "ArchGlow", Vector3.new(14, 0.3, 0.3), f * CFrame.new(0, 21.9, -1.6), C.lava, M.Neon), C.glow, 18, 0.8)
end

-- 5: a fallen giant basalt column across the stair; it splits in two and the halves slide apart.
do
	local g, f = blocker(4)
	for _, side in { -1, 1 } do
		local cf = f * CFrame.new(side * 4.1, 4, 0) * CFrame.Angles(0, 0, math.rad(side * 4))
		local open = f * CFrame.new(side * 15, 3.6, 0.5) * CFrame.Angles(0, math.rad(side * 18), math.rad(side * 10))
		for i = 0, 2 do
			piece(g, Vector3.new(8, 8, 4.6), cf * CFrame.Angles(math.rad(i * 60), 0, 0), C.basalt, M.Basalt, { OpenCFrame = open * CFrame.Angles(math.rad(i * 60), 0, 0), OpenDelay = 0.4 })
		end
		local crack = f * CFrame.new(side * 0.2, 4, -2.4)
		piece(g, Vector3.new(0.3, 7, 0.3), crack, C.lavaHot, M.Neon, { OpenCFrame = crack, OpenTransparency = 1 })
	end
	-- A second drum lying on top, higher up the gate.
	local top = f * CFrame.new(0, 11, 0.4) * CFrame.Angles(0, 0, math.rad(90))
	for i = 0, 2 do
		piece(g, Vector3.new(6, 9, 3.4), top * CFrame.Angles(0, math.rad(i * 60), 0), C.crust, M.Basalt, { OpenCFrame = top * CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(i * 60), 0) + Vector3.new(0, 10, 0), OpenDelay = 0.2, OpenTransparency = 1 })
	end
end
task.wait()

---------------------------------------------------------------- the camp, at the foot of the Lava Falls

do
	local parked = ServerStorage:FindFirstChild("Cave4Parked")
	local camp = cave4:FindFirstChild("Camp") or (parked and parked:FindFirstChild("Camp"))
	assert(camp, "Cave 4's camp is in neither Cave4 nor ServerStorage.Cave4Parked")
	local arrival = camp:FindFirstChild("Arrival")
	local oldFloor = arrival.Position - Vector3.new(0, arrival.Size.Y / 2, 0)
	local target = mark("Camp").Position -- (-50, -256, 966)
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
	camp.Parent = cave4
	for _, dx in { -16, 16 } do
		local post = soft(dressing, "CampBrazier", Vector3.new(2.4, 3, 2.4), CFrame.new(target.X + dx, Y[1] + 1.5, target.Z + 12), C.iron, M.Metal)
		soft(dressing, "BrazierFire", Vector3.new(1.8, 1, 1.8), CFrame.new(target.X + dx, Y[1] + 3.3, target.Z + 12), C.lavaHot, M.Neon)
		light(post, C.glow, 30, 1.1)
	end
end
task.wait()

---------------------------------------------------------------- the lava tube from Cave 3

do
	local f = folder(dressing, "Tube")
	for z = 888, 936, 8 do
		local k = (z - 888) / 48
		for _, x in { -23.4, -4.6 } do
			soft(f, "Rib", Vector3.new(1.4, 20, 2), CFrame.new(x, TUBE + 10, z), C.crust, M.Basalt)
			-- Hairline cracks, thicker and brighter toward the gate.
			soft(f, "Crack", Vector3.new(0.3, 3 + k * 6, 0.15 + k * 0.25), CFrame.new(x + (if x < -10 then 0.9 else -0.9), TUBE + rng:NextNumber(4, 14), z + 4) * CFrame.Angles(rng:NextNumber(-0.7, 0.7), 0, 0), C.lava, M.Neon, { Transparency = 0.6 - k * 0.5 })
		end
		soft(f, "Rib", Vector3.new(20, 1.4, 2), CFrame.new(-14, TUBE + 19.6, z), C.crust, M.Basalt)
	end
	for i, z in { 890, 914, 934 } do
		lamp(f, Vector3.new(-14, TUBE + 15, z), C.lava, 18 + i * 4, 0.35 + i * 0.2)
	end
	particles(f, "Embers", Vector3.new(16, 2, 52), CFrame.new(-14, TUBE + 1, 912), "embers", 5)
	sound(ghost(f, "Rumble", Vector3.one, CFrame.new(-14, TUBE + 8, 930)), 9125879362, 0.3, 0.2, 60)
	-- The dam's cavern face: black crust with glowing cracks round the doorway.
	for _ = 1, 12 do
		local x = rng:NextNumber(-60, 40)
		if x > -26 and x < -2 then
			x += 30
		end
		soft(f, "DamCrack", Vector3.new(0.4, rng:NextNumber(4, 12), 0.3), CFrame.new(x, Y[1] + rng:NextNumber(3, 30), B[1] + 0.3) * CFrame.Angles(0, 0, rng:NextNumber(-1, 1)), C.lava, M.Neon, { Transparency = 0.2 })
	end
end

---------------------------------------------------------------- zone signs

local function zoneSign(text, x, z, l, facing)
	local pos = Vector3.new(x, Y[l], z)
	local cf = CFrame.lookAt(pos, pos + (facing or Vector3.new(0, 0, -1)))
	local f = folder(dressing, "Signs")
	soft(f, "SignPost", Vector3.new(0.6, 5, 0.6), cf * CFrame.new(0, 2.5, 0), C.iron, M.Metal)
	local board = soft(f, "ZoneSign", Vector3.new(7, 2, 0.3), cf * CFrame.new(0, 5.6, 0), C.sign, M.Metal)
	label(board, text, C.text)
end
zoneSign("LAVA FALLS", -30, 954, 1)
zoneSign("FORGE RUINS", -66, 990, 1, Vector3.new(1, 0, -1))
zoneSign("OBSIDIAN ALTAR", 28, 978, 1, Vector3.new(-1, 0, 0))
zoneSign("ASH RUN", -112, 1054, 2, Vector3.new(1, 0, 0))
zoneSign("CINDER HALL", -38, 1080, 2, Vector3.new(0, 0, 1))
zoneSign("BASALT TEETH", 118, 1052, 2, Vector3.new(-1, 0, 0))
zoneSign("EMBER TUNNELS", -110, 1124, 3, Vector3.new(1, 0, 0))
zoneSign("SLAG PITS", -32, 1146, 3, Vector3.new(0, 0, 1))
zoneSign("SMOKE GALLERY", 120, 1124, 3, Vector3.new(-1, 0, 0))
zoneSign("MAGMA DEEP", -46, 1196, 4, Vector3.new(-1, 0, 0))
zoneSign("GLASS SHORE", -80, 1180, 4, Vector3.new(1, 0, 0))
zoneSign("BRIMSTONE HALL", 54, 1218, 4, Vector3.new(1, 0, 0))
zoneSign("BURNING BEDROCK", -44, 1290, 5, Vector3.new(-1, 0, 0))
zoneSign("CORE VENT", 108, 1300, 5, Vector3.new(-1, 0, 0))
zoneSign("THE CRUCIBLE", 66, 1300, 5, Vector3.new(-1, 0, 0))
task.wait()

---------------------------------------------------------------- layer 1: Lava Falls, Forge Ruins, Obsidian Altar

do
	local f = folder(dressing, "LavaFalls")
	particles(f, "FallSteam", Vector3.new(14, 2, 6), CFrame.new(7, Y[1] - 1, 948), "steam", 8)
	particles(f, "FallEmbers", Vector3.new(14, 4, 6), CFrame.new(7, Y[1] + 2, 948), "embers", 14)
	lamp(lights, Vector3.new(7, Y[1] + 10, 952), C.lava, 60, 2)
	lamp(lights, Vector3.new(7, Y[1] + 30, 948), C.lava, 50, 1.2)
	sound(ghost(f, "FallRoar", Vector3.one, CFrame.new(7, Y[1] + 6, 950)), 9125879362, 0.5, 0.15, 90)
	-- The west ledge behind a thin curtain of lava from a crack in the north wall.
	soft(f, "LavaCurtain", Vector3.new(18, 30, 0.4), CFrame.new(-120, Y[1] + 25, 952), C.lava, M.Neon, { Transparency = 0.45 })
	soft(f, "CurtainLip", Vector3.new(20, 1.4, 3), CFrame.new(-120, Y[1] + 40.5, 951), C.crust, M.Basalt)
	particles(f, "CurtainEmbers", Vector3.new(18, 2, 2), CFrame.new(-120, Y[1] + 10, 952), "embers", 8)
	lamp(lights, Vector3.new(-120, Y[1] + 12, 956), C.lava, 30, 1)
	-- Fill lights along the Mother Vein.
	for z = 970, 1020, 25 do
		lamp(lights, Vector3.new(7, Y[1] + 4, z), C.lava, 34, 1)
	end
end

do
	local f = folder(dressing, "ForgeRuins")
	-- Iron frames: posts and beams of a burnt-out hall.
	for _, fr in { { -124, 994 }, { -100, 994 }, { -124, 1022 }, { -100, 1022 }, { -76, 994 }, { -76, 1022 } } do
		soft(f, "FramePost", Vector3.new(1.4, 16, 1.4), CFrame.new(fr[1], Y[1] + 8, fr[2]), C.iron, M.Metal)
	end
	for _, z in { 994, 1022 } do
		soft(f, "FrameBeam", Vector3.new(50, 1.2, 1.2), CFrame.new(-100, Y[1] + 15.4, z), C.ironDark, M.Metal)
	end
	soft(f, "FrameBeam", Vector3.new(1.2, 1.2, 28), CFrame.new(-112, Y[1] + 15.4, 1008) * CFrame.Angles(0, 0, math.rad(12)), C.ironDark, M.Metal)
	-- Anvils; the one at (-110, 1004) is still warm (note 1 lies by it).
	for i, a in { { -110, 1004 }, { -90, 1012 }, { -118, 1016 }, { -84, 998 } } do
		local cf = CFrame.new(a[1], Y[1], a[2]) * CFrame.Angles(0, rng:NextNumber(0, 3), 0)
		soft(f, "AnvilBase", Vector3.new(1.6, 2, 1.6), cf * CFrame.new(0, 1, 0), C.ironDark, M.Metal)
		local top = soft(f, "Anvil", Vector3.new(3.4, 1.2, 1.6), cf * CFrame.new(0, 2.6, 0), if i == 1 then Color3.fromRGB(150, 70, 40) else C.iron, M.Metal)
		if i == 1 then
			soft(f, "AnvilGlow", Vector3.new(3.5, 0.15, 1.7), cf * CFrame.new(0, 3.26, 0), C.lava, M.Neon, { Transparency = 0.6 })
			light(top, C.glow, 8, 0.6)
		end
	end
	-- Cold furnaces with dark mouths, chimneys up into the smoke.
	for _, fu in { { -126, 1008 }, { -98, 1026 } } do
		soft(f, "Furnace", Vector3.new(8, 9, 7), CFrame.new(fu[1], Y[1] + 4.5, fu[2]), C.carnelian:Lerp(C.crust, 0.5), M.Brick)
		soft(f, "FurnaceMouth", Vector3.new(4, 3, 0.3), CFrame.new(fu[1] + (if fu[1] < -110 then 4.1 else 0), Y[1] + 3, fu[2] - (if fu[1] < -110 then 0 else 3.6)) * CFrame.Angles(0, if fu[1] < -110 then math.rad(90) else 0, 0), C.obsidian, M.SmoothPlastic)
		soft(f, "Chimney", Vector3.new(3, 36, 3), CFrame.new(fu[1], Y[1] + 27, fu[2]), C.crust, M.Brick)
		particles(f, "ChimneySmoke", Vector3.new(3, 1, 3), CFrame.new(fu[1], Y[1] + 45, fu[2]), "smoke", 2)
	end
	-- Bellows by the first furnace.
	soft(f, "Bellows", Vector3.new(3, 1.6, 5), CFrame.new(-120, Y[1] + 1.6, 1000) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(110, 70, 45), M.Fabric)
	soft(f, "BellowsNozzle", Vector3.new(0.6, 0.6, 2.4), CFrame.new(-120, Y[1] + 1.4, 1003.5), C.bronze, M.Metal)
	-- The fireproof bucket (the duck sits in it: build_exploration).
	soft(f, "Bucket", Vector3.new(2.4, 2.6, 2.6), CFrame.new(-80, Y[1] + 1.3, 1006) * CFrame.Angles(0, 0, math.rad(90)), C.iron, M.DiamondPlate, { Shape = Enum.PartType.Cylinder })
	soft(f, "BucketHandle", Vector3.new(0.2, 2.6, 0.2), CFrame.new(-80, Y[1] + 3, 1006) * CFrame.Angles(0, 0, math.rad(90)), C.ironDark, M.Metal)
	-- Carnelian stone round the ruins.
	for _ = 1, 4 do
		cluster(f, Vector3.new(rng:NextNumber(-128, -72), Y[1], rng:NextNumber(990, 1026)) + Vector3.new(0, 0, 0), 2, C.carnelian, M.Glass)
	end
	lamp(lights, Vector3.new(-100, Y[1] + 12, 1008), C.glow, 40, 0.8)
	lamp(lights, Vector3.new(-50, Y[1] + 14, 1010), C.glow, 36, 0.6)
end
task.wait()

do
	local f = folder(dressing, "AltarCauseway")
	-- Rails and sleepers along the rail causeway (z 983..997), the minecart at the island.
	for _, z in { 987.5, 992.5 } do
		soft(f, "Rail", Vector3.new(102, 0.4, 0.4), CFrame.new(44, Y[1] + 0.25, z), C.iron, M.Metal)
	end
	for x = -6, 94, 5 do
		soft(f, "Sleeper", Vector3.new(1.2, 0.2, 7), CFrame.new(x, Y[1] + 0.1, 990), Color3.fromRGB(70, 50, 36), M.WoodPlanks)
	end
	local cart = CFrame.new(88, Y[1], 990)
	soft(f, "Minecart", Vector3.new(5, 3, 4), cart * CFrame.new(0, 2.2, 0), C.iron, M.DiamondPlate)
	soft(f, "MinecartRim", Vector3.new(5.4, 0.4, 4.4), cart * CFrame.new(0, 3.8, 0), C.bronze, M.Metal)
	for _, dx in { -1.6, 1.6 } do
		for _, dz in { -2.5, 2.5 } do
			soft(f, "Wheel", Vector3.new(0.4, 1.4, 1.4), cart * CFrame.new(dx, 0.7, dz) * CFrame.Angles(0, math.rad(90), 0), C.ironDark, M.Metal, { Shape = Enum.PartType.Cylinder })
		end
	end
	for x = 50, 80, 30 do
		lamp(lights, Vector3.new(x, Y[1] + 5, 990), C.lava, 26, 0.8)
	end

	-- The obsidian altar chamber: a domed room of black glass on the island, its doorway south.
	local a = mark("Altar").Position -- (108, -256, 990)
	local R, n = 7.5, 16
	for i = 0, n - 1 do
		local deg = (i + 0.5) * 360 / n
		if deg > 45 and deg < 135 then
			continue -- the doorway, facing +z
		end
		local t = math.rad(deg)
		local p = a + Vector3.new(R * math.cos(t), 6, R * math.sin(t))
		part(f, "AltarWall", Vector3.new(1, 12, 2 * R * math.sin(math.pi / n) + 0.4), CFrame.lookAt(p, Vector3.new(a.X, p.Y, a.Z)) * CFrame.Angles(0, math.rad(90), 0), C.obsidian, M.Glass, { Reflectance = 0.2, Transparency = 0.15 })
	end
	soft(f, "AltarDome", Vector3.new(16, 16, 16), CFrame.new(a + Vector3.new(0, 10, 0)), C.obsidian, M.Glass, { Shape = Enum.PartType.Ball, Transparency = 0.35, Reflectance = 0.2 })
	soft(f, "Altar", Vector3.new(3, 3, 3), CFrame.new(a + Vector3.new(0, 1.5, -2.5)), C.obsidian, M.Glass, { Reflectance = 0.3 })
	local heart = soft(f, "EmberHeartSource", Vector3.new(1.6, 1.6, 1.6), CFrame.new(a + Vector3.new(0, 3.9, -2.5)), C.lava, M.Neon, { Shape = Enum.PartType.Ball })
	light(heart, C.glow, 14, 1.2)
	particles(f, "AltarEmbers", Vector3.new(2, 1, 2), CFrame.new(a + Vector3.new(0, 4, -2.5)), "embers", 4)
end
task.wait()

---------------------------------------------------------------- layer 2: Ash Run, Cinder Hall, Basalt Teeth

do
	local f = folder(dressing, "AshRun")
	particles(f, "Ash", Vector3.new(66, 4, 66), CFrame.new(-133, Y[2] + 14, 1065), "ash", 10)
	for _, z in { 1040, 1072, 1094 } do
		soft(f, "AgateGlint", Vector3.new(0.4, rng:NextNumber(3, 6), rng:NextNumber(5, 9)), CFrame.new(-167.6, Y[2] + rng:NextNumber(4, 12), z), C.bronze, M.Foil, { Reflectance = 0.3 })
	end
	lamp(lights, Vector3.new(-130, Y[2] + 14, 1066), C.glow, 50, 0.7)
	lamp(lights, Vector3.new(-89, Y[2] + 4, 1050), C.lava, 30, 1)

	local h = folder(dressing, "CinderHall")
	for _, c in { { -74, 1048 }, { -36, 1092 }, { 30, 1074 }, { 72, 1040 }, { 82, 1090 }, { -12, 1048 } } do
		local base = Vector3.new(c[1], Y[2], c[2])
		for i = 0, 2 do
			soft(h, "Cone", Vector3.new(3, 10 - i * 4, 10 - i * 4), CFrame.new(base + Vector3.new(0, 1.5 + i * 3, 0)) * CFrame.Angles(0, 0, math.rad(90)), C.crust:Lerp(C.carnelian, i * 0.15), M.Basalt, { Shape = Enum.PartType.Cylinder })
		end
		local tip = soft(h, "ConeGlow", Vector3.new(2.2, 2.2, 2.2), CFrame.new(base + Vector3.new(0, 8.6, 0)), C.lava, M.Neon, { Shape = Enum.PartType.Ball })
		light(tip, C.glow, 22, 0.8)
		particles(h, "ConeEmbers", Vector3.new(2, 1, 2), CFrame.new(base + Vector3.new(0, 9.5, 0)), "embers", 3)
	end
	for _, z in { 1050, 1090 } do
		soft(h, "AgateGlint", Vector3.new(6, 4, 0.4), CFrame.new(-40, Y[2] + 30, z), C.bronze, M.Foil, { Reflectance = 0.3, Transparency = 0.2 })
	end
	lamp(lights, Vector3.new(7, Y[2] + 4, 1060), C.lava, 36, 1)

	local t = folder(dressing, "BasaltTeeth")
	for _, c in { { 118, 1036, 14 }, { 124, 1040, 9 }, { 118, 1094, 18 }, { 180, 1048, 22 }, { 180, 1080, 16 }, { 126, 1096, 11 } } do
		hexColumn(t, Vector3.new(c[1], Y[2], c[2]), c[3], 5, C.basalt, SOFT)
	end
	for _, z in { 1036, 1094 } do
		soft(t, "SunstoneFleck", Vector3.new(0.3, 2, 2), CFrame.new(183.6, Y[2] + 8, z), C.copper, M.Foil, { Reflectance = 0.5 })
	end
	-- The hopping course: columns over the pit's lava, tops level with the floor or a little
	-- higher, 2 to 3 studs apart; they collide (players hop them).
	local course = folder(dressing, "HopCourse")
	local hops = { { 132, 1062, 0.5 }, { 139, 1064, 1.5 }, { 146, 1061, 0.5 }, { 153, 1064, 2 }, { 160, 1061, 1 }, { 167, 1063, 0.5 } }
	for _, c in hops do
		local h2 = 8 + c[3]
		hexColumn(course, Vector3.new(c[1], Y[2] - 8, c[2]), h2, 4.6, C.basalt:Lerp(C.crust, 0.4), nil)
		soft(course, "HopGlow", Vector3.new(4.7, 0.15, 2.65), CFrame.new(c[1], Y[2] + c[3] + 0.08, c[2]), C.lava, M.Neon, { Transparency = 0.55 })
	end
	lamp(lights, Vector3.new(150, Y[2] + 10, 1064), C.lava, 40, 1)
	particles(course, "PitEmbers", Vector3.new(40, 1, 36), CFrame.new(150, Y[2] - 6, 1064), "embers", 8)
	lamp(lights, Vector3.new(103, Y[2] + 4, 1060), C.lava, 30, 1)
end
task.wait()

---------------------------------------------------------------- layer 3: Ember Tunnels, Slag Pits, Smoke Gallery

do
	local f = folder(dressing, "EmberTunnels")
	-- Capillaries: thin lava channels in the floor, under glass.
	for _, c in { { -150, 1136, 0 }, { -132, 1108, 30 }, { -112, 1140, 80 }, { -140, 1162, 10 }, { -106, 1110, 60 } } do
		local cf = CFrame.new(c[1], Y[3] + 0.06, c[2]) * CFrame.Angles(0, math.rad(c[3]), 0)
		soft(f, "Capillary", Vector3.new(1, 0.1, 16), cf, C.lava, M.Neon)
		soft(f, "CapillaryGlass", Vector3.new(2, 0.12, 16.4), cf * CFrame.new(0, 0.05, 0), Color3.fromRGB(60, 40, 30), M.Glass, { Transparency = 0.6 })
	end
	lamp(lights, Vector3.new(-134, Y[3] + 10, 1136), C.glow, 44, 0.7)
	lamp(lights, Vector3.new(-89, Y[3] + 4, 1120), C.lava, 30, 1)

	local s = folder(dressing, "SlagPits")
	for _, c in { { -60, 1112 }, { -20, 1158 }, { 40, 1110 }, { 70, 1150 }, { -48, 1160 }, { 30, 1162 } } do
		local base = Vector3.new(c[1], Y[3] - 2, c[2])
		soft(s, "SlagMound", Vector3.new(8, 6, 8), CFrame.new(base), C.crust, M.Slate, { Shape = Enum.PartType.Ball })
		for _ = 1, 3 do
			soft(s, "SlagSpot", Vector3.new(1.4, 1.4, 1.4), CFrame.new(base + Vector3.new(rng:NextNumber(-2.5, 2.5), 2.6, rng:NextNumber(-2.5, 2.5))), C.lava, M.Neon, { Shape = Enum.PartType.Ball })
		end
	end
	lamp(lights, Vector3.new(7, Y[3] + 4, 1130), C.lava, 40, 1.2)
	lamp(lights, Vector3.new(-40, Y[3] + 12, 1136), C.glow, 40, 0.6)
	lamp(lights, Vector3.new(50, Y[3] + 12, 1136), C.glow, 40, 0.6)

	local g = folder(dressing, "SmokeGallery")
	for _, z in { 1112, 1140, 1160 } do
		particles(g, "Smoke", Vector3.new(60, 2, 20), CFrame.new(150, Y[3] + 6, z), "smoke", 3)
	end
	for _, c in { { 130, 1120 }, { 160, 1150 }, { 176, 1112 } } do
		soft(g, "ChimneyGlow", Vector3.new(4, 14, 4), CFrame.new(c[1], Y[3] + 53, c[2]), C.crust, M.Brick)
		light(soft(g, "ChimneyMouth", Vector3.new(3, 0.4, 3), CFrame.new(c[1], Y[3] + 45.8, c[2]), C.lava, M.Neon), C.glow, 24, 0.7)
	end
	lamp(lights, Vector3.new(103, Y[3] + 4, 1120), C.lava, 30, 1)

	-- The sealed forge: a dwarven foundry vault (hidden area 2), behind the pocket wall.
	local forge = mark("SealedForge").Position
	local v = folder(dressing, "SealedForge")
	soft(v, "Crucible", Vector3.new(4, 4, 4), CFrame.new(forge + Vector3.new(4, 2, -6)), C.iron, M.Metal, { Shape = Enum.PartType.Ball })
	light(soft(v, "MoltenGold", Vector3.new(3, 0.3, 3), CFrame.new(forge + Vector3.new(4, 3.6, -6)), C.lavaHot, M.Neon), C.glow, 18, 1)
	soft(v, "Mould", Vector3.new(6, 1, 3), CFrame.new(forge + Vector3.new(-2, 0.5, 6)), C.ironDark, M.Metal)
	soft(v, "ForgeAnvil", Vector3.new(3.4, 1.2, 1.6), CFrame.new(forge + Vector3.new(-4, 2.4, -6)), C.iron, M.Metal)
	soft(v, "ForgeAnvilBase", Vector3.new(1.6, 1.8, 1.6), CFrame.new(forge + Vector3.new(-4, 0.9, -6)), C.ironDark, M.Metal)
end
task.wait()

---------------------------------------------------------------- layer 4: Magma Deep, Glass Shore, Brimstone Hall

do
	local f = folder(dressing, "MagmaDeep")
	for _, p in { { -10, 1188 }, { 26, 1190 }, { -20, 1226 }, { 30, 1228 } } do
		lamp(lights, Vector3.new(p[1], Y[4] + 3, p[2]), C.lava, 40, 1.3)
	end
	particles(f, "LakeEmbers", Vector3.new(70, 1, 50), CFrame.new(2, Y[4] - 1, 1207), "embers", 14)
	particles(f, "LakeHaze", Vector3.new(70, 1, 50), CFrame.new(2, Y[4], 1207), "smoke", 2)
	for _, x in { -30, 34 } do
		lamp(lights, Vector3.new(x, Y[4] + 6, 1206), C.glow, 24, 0.6)
	end

	local g = folder(dressing, "GlassShore")
	for _ = 1, 12 do
		local x, z = rng:NextNumber(-160, -100), rng:NextNumber(1176, 1240)
		shard(g, Vector3.new(x, Y[4], z), rng:NextNumber(3, 7), rng:NextNumber(1.2, 2.2), C.obsidian, M.Glass, rng:NextNumber(-0.5, 0.5), { Reflectance = 0.35 })
	end
	for _, z in { 1186, 1214 } do
		soft(g, "ObsidianSlab", Vector3.new(0.6, 10, 14), CFrame.new(-167.4, Y[4] + 6, z), C.obsidian, M.Glass, { Reflectance = 0.4 })
	end
	-- The ruined cart track: broken rails heading for the lava, a tipped cart.
	for i = 0, 4 do
		local x = -150 + i * 9
		local cf = CFrame.new(x, Y[4] + 0.2, 1214 + i * 0.6) * CFrame.Angles(0, rng:NextNumber(-0.15, 0.15), rng:NextNumber(-0.08, 0.08))
		soft(g, "BrokenRail", Vector3.new(7, 0.4, 0.4), cf * CFrame.new(0, 0, -2.5), C.iron, M.CorrodedMetal)
		soft(g, "BrokenRail", Vector3.new(6, 0.4, 0.4), cf * CFrame.new(0.5, 0, 2.5), C.iron, M.CorrodedMetal)
		soft(g, "Sleeper", Vector3.new(1.2, 0.2, 7), cf * CFrame.new(-2, -0.1, 0), Color3.fromRGB(50, 38, 30), M.WoodPlanks)
	end
	soft(g, "TippedCart", Vector3.new(5, 3, 4), CFrame.new(-108, Y[4] + 1.8, 1220) * CFrame.Angles(0, 0.4, math.rad(70)), C.iron, M.CorrodedMetal)
	lamp(lights, Vector3.new(-130, Y[4] + 12, 1206), C.glow, 44, 0.6)
	lamp(lights, Vector3.new(-89, Y[4] + 4, 1200), C.lava, 30, 1)

	local b = folder(dressing, "Brimstone")
	for _, c in { { 60, 1180 }, { 84, 1236 }, { 124, 1180 }, { 150, 1236 }, { 178, 1200 }, { 126, 1222 } } do
		cluster(b, Vector3.new(c[1], Y[4], c[2]), 2.6, C.sulfur, M.Glass)
	end
	for _, c in { { 70, 1214 }, { 140, 1196 }, { 166, 1226 } } do
		soft(b, "Vent", Vector3.new(1, 4, 4), CFrame.new(c[1], Y[4] + 0.4, c[2]) * CFrame.Angles(0, 0, math.rad(90)), C.sulfur:Lerp(C.crust, 0.5), M.Sandstone, { Shape = Enum.PartType.Cylinder })
		particles(b, "VentSteam", Vector3.new(2, 1, 2), CFrame.new(c[1], Y[4] + 1, c[2]), "steam", 3)
	end
	for _, z in { 1186, 1220 } do
		soft(b, "SunstoneFleck", Vector3.new(0.3, 2.4, 2.4), CFrame.new(183.6, Y[4] + 7, z), C.copper, M.Foil, { Reflectance = 0.5 })
	end
	lamp(lights, Vector3.new(146, Y[4] + 12, 1206), C.sulfur, 50, 0.7)
	lamp(lights, Vector3.new(72, Y[4] + 10, 1206), C.sulfur, 34, 0.5)
	lamp(lights, Vector3.new(103, Y[4] + 4, 1200), C.lava, 30, 1)
end
task.wait()

---------------------------------------------------------------- layer 5: Burning Bedrock, Core Vent, the Crucible

do
	local f = folder(dressing, "BurningBedrock")
	for _ = 1, 14 do
		local x = rng:NextNumber(-160, -48)
		local z = rng:NextNumber(1278, 1346)
		soft(f, "HotVein", Vector3.new(0.8, 0.1, rng:NextNumber(6, 14)), CFrame.new(x, Y[5] + 0.06, z) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), C.lavaHot, M.Neon)
	end
	for _ = 1, 3 do
		cluster(f, Vector3.new(rng:NextNumber(-150, -60), Y[5], rng:NextNumber(1290, 1340)), 2.4, C.ruby, M.Glass)
	end
	particles(f, "Haze", Vector3.new(110, 1, 70), CFrame.new(-104, Y[5] + 1, 1312), "smoke", 2)
	for _, x in { -130, -90, 160 } do
		lamp(lights, Vector3.new(x, Y[5] + 4, 1258), C.lava, 40, 1.3)
	end
	lamp(lights, Vector3.new(-100, Y[5] + 14, 1312), C.glow, 50, 0.6)

	-- The Core Vent: a plume of lava rising to the ceiling, pale pink round it.
	local v = folder(dressing, "CoreVent")
	local at = mark("CoreVent").Position
	soft(v, "Plume", Vector3.new(60, 6, 6), CFrame.new(at + Vector3.new(0, 28, 0)) * CFrame.Angles(0, 0, math.rad(90)), C.lavaHot, M.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.15 })
	soft(v, "PlumeHalo", Vector3.new(60, 9, 9), CFrame.new(at + Vector3.new(0, 28, 0)) * CFrame.Angles(0, 0, math.rad(90)), C.spinel, M.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.8 })
	light(soft(v, "PinkGlow", Vector3.one, CFrame.new(at + Vector3.new(0, 4, 0)), C.spinel, M.Neon, { Transparency = 1 }), C.spinel, 40, 2)
	particles(v, "VentEmbers", Vector3.new(6, 1, 6), CFrame.new(at + Vector3.new(0, 1, 0)), "embers", 12)
	sound(ghost(v, "VentRoar", Vector3.one, CFrame.new(at + Vector3.new(0, 5, 0))), 9125879362, 0.5, 0.25, 80)
	for _, c in { { 150, 1300 }, { 160, 1336 }, { 110, 1340 } } do
		cluster(v, Vector3.new(c[1], Y[5], c[2]), 2, C.spinel, M.Glass)
	end

	-- The Crucible: a ring of basalt teeth with gaps round a flat bowl, the core in the middle.
	local c = folder(dressing, "Crucible")
	local mid = mark("Crucible").Position
	for deg = 0, 350, 15 do
		-- Gaps: north (toward the basin), east (the stair's foot), south (the exit), west.
		local d = deg % 360
		if (d >= 255 and d <= 285) or (d >= 345 or d <= 15) or (d >= 75 and d <= 105) or (d >= 165 and d <= 195) then
			continue
		end
		local t = math.rad(deg)
		local p = mid + Vector3.new(40 * math.cos(t), 0, 40 * math.sin(t))
		if p.Z < 1274 or p.Z > 1349 then
			continue
		end
		local h = rng:NextNumber(6, 12)
		soft(c, "Tooth", Vector3.new(3, h, 4), CFrame.lookAt(p, Vector3.new(mid.X, p.Y, mid.Z)) * CFrame.new(0, h / 2, 0) * CFrame.Angles(math.rad(-12), 0, 0), C.basalt, M.Basalt)
	end
	soft(c, "CorePedestal", Vector3.new(6, 9, 9), CFrame.new(mid + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.rad(90)), C.crust, M.Basalt, { Shape = Enum.PartType.Cylinder })
	local core = soft(c, "Core", Vector3.new(9, 9, 9), CFrame.new(mid + Vector3.new(0, 11, 0)), C.lavaHot, M.Neon, { Shape = Enum.PartType.Ball })
	soft(c, "CoreShell", Vector3.new(11, 11, 11), CFrame.new(mid + Vector3.new(0, 11, 0)), C.lava, M.Neon, { Shape = Enum.PartType.Ball, Transparency = 0.7 })
	light(core, C.glow, 60, 2)
	particles(c, "CoreEmbers", Vector3.new(8, 1, 8), CFrame.new(mid + Vector3.new(0, 15, 0)), "embers", 10)
	for _ = 1, 4 do
		local t = rng:NextNumber(0, math.pi * 2)
		cluster(c, mid + Vector3.new(34 * math.cos(t), 0, 34 * math.sin(t)), 2.2, C.ruby, M.Glass)
	end
	for _, x in { 7 } do
		lamp(lights, Vector3.new(x, Y[5] + 4, 1258), C.lava, 40, 1.3)
	end

	-- The exit tunnel: the glow cools, frost and steam.
	local e = folder(dressing, "ExitFrost")
	for z = 1360, 1386, 4 do
		local k = (z - 1360) / 26
		for _, x in { 0.6, 15.4 } do
			if rng:NextNumber() < 0.3 + k * 0.7 then
				soft(e, "Icicle", Vector3.new(0.6, rng:NextNumber(2, 5), 0.6), CFrame.new(x, Y[5] + rng:NextNumber(3, 15), z) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6)), C.frost, M.Ice, { Transparency = 0.2 })
			end
		end
		soft(e, "Icicle", Vector3.new(0.5, 2 + k * 3, 0.5), CFrame.new(rng:NextNumber(3, 13), Y[5] + 17 - k * 1.5, z), C.frost, M.Ice, { Transparency = 0.25 })
	end
	particles(e, "Steam", Vector3.new(14, 1, 6), CFrame.new(8, Y[5] + 0.5, 1362), "steam", 6)
	lamp(e, Vector3.new(8, Y[5] + 12, 1358), C.glow, 24, 0.6)
	lamp(e, Vector3.new(8, Y[5] + 12, 1382), C.frost, 26, 0.8)
end
task.wait()

-- Lights at every fall over each cliff, so the veins read from above and below.
for k = 2, 4 do
	for _, x in { -89, 7, 103 } do
		lamp(lights, Vector3.new(x, Y[k + 1] + 4, B[k + 1] + 4), C.lava, 34, 1)
	end
end

local n = 0
for _, d in cave4:GetDescendants() do
	if d:IsA("BasePart") and CollectionService:HasTag(d, TAG) or (d:IsA("BasePart") and d:IsDescendantOf(dressing)) then
		n += 1
	end
end
return `cave 4 world written: {n} parts`
