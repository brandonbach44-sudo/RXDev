--!nocheck
-- Cave 4 rebuild, step 1: the terrain and walkable structure of "Magma Veins, the molten delta"
-- (docs/caves/cave04-magma-veins.md). Run in Studio's Edit data model (Studio MCP execute_luau)
-- after move_caves_5_12.luau. Shape only: the lava tube from Cave 3's exit, the dam doorway of
-- the Slag Sluice, five stages stepping down 20 studs each, the lava veins and pools (scenery,
-- never walkable), curbs with invisible walls, bridges, causeways, the stairs between stages,
-- the Crucible's floor, the exit to Cave 5, pocket rooms, and marker parts in Cave4.MagmaMarks.
-- Gates, the camp, props, Areas and lights come from build_cave4_world.luau.
--
-- Plan (x east, z away from Cave 3: the design file's "north" is -z, toward Cave 3's exit
-- tunnel, and its "south" is +z, toward Cave 5):
--
--   * The tube: Cave 3's exit tunnel (x -22..-6, ExitFloor at -256) runs on from z 876, 20 wide,
--     on a part floor (TubeFloor at -256), to the Slag Sluice at z 941 in the dam that is the
--     cavern's north wall (z 944), then ramps up 2 studs to the cavern's surface.
--   * Stages (terrain floors, flat, on 4-stud voxel lines; ceilings 60 above each floor):
--       L1 Lava Falls        floor -256, z  944..1032
--       L2 Ash Run           floor -276, z 1032..1100
--       L3 Ember Tunnels     floor -296, z 1100..1172
--       L4 Magma Deep        floor -316, z 1172..1244
--       L5 Burning Bedrock   floor -336, z 1244..1352 (z 1244..1270 is the lava basin where
--                            every vein falls in; the Crucible is a bowl r 40 at (8, 1312))
--     The cavern runs x -168..184. Between stages is a 20-stud cliff. Every cliff line is on
--     the 4-stud voxel grid: off it, a half-filled voxel leaves a lip past the curbs.
--   * The veins (trenches 4 deep, a Neon lava surface 2.5 under the floor, a CrackedLava bed):
--     the Mother Vein (x -2..16) pours from a notch over the dam and runs down L1; from L2 on it
--     splits into the West (x -98..-80), Middle (x -2..16) and East (x 94..112) veins, which fall
--     over each cliff. L1 also has the Altar Pool (x 40..184, z 962..1018) round the Obsidian
--     Altar's island (r 18 at (108, 990)). L4's middle vein widens into the Magma Deep lake
--     (x -36..40, z 1182..1232). L5 has the Core Vent (r 7 at (130, 1316)).
--   * Ridges: West (x -168..-98), Middle (-80..-2 and 16..94) and East (112..184).
--   * Never into lava, never down a cliff: every lava edge and every cliff edge has a basalt curb
--     with a glowing top and an invisible wall 20 tall behind it (Structure.Railings; a jump is
--     about 7). Bridges (14 wide) have both on each side. Openings only where a bridge, the rail
--     causeway or a stair joins.
--   * The Ridge Road (main route): the tube, the camp, the Forge Ruins, then down each stair
--     (14 wide, 44 long, about 24 degrees) at the head of which stands that stage's blocker:
--     stair 1 x -60..-46 (L1 -> L2), stair 2 x 50..64, stair 3 x -76..-62, stair 4 x 50..64
--     (over the L5 basin, with a pier under it at the basin's edge). It crosses the middle vein
--     on a bridge in L2 and L3 and the Magma Deep lake on an iron causeway in L4. The West and
--     East ridges are reached by bridges. The rail causeway in L1 runs from the Forge Ruins over
--     the Mother Vein and the Altar Pool to the island.
--   * The exit: a tunnel south from the Crucible (x 0..16, floor -336) to Cave 5's ramp top at
--     (8, -336, 1390), frosting over as it goes.
--   * Pocket rooms behind each stage's side walls (L3's is the sealed forge, hidden area 2).
--   * Structure.Volumes: "NoRock" boxes over the lava (place_nodes keeps rocks out of them).
--
-- Terrain floors are carved exactly on voxel lines, so their surface is flat; parts walked on
-- (bridges, stairs) sit over open trenches or air, never just above terrain. Running it again
-- rebuilds the same terrain and replaces what it built (tag Cave4Veins); then run
-- build_cave4_world.luau, build_exploration.luau and place_nodes.luau.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local TAG = "Cave4Veins"
local Terrain = workspace.Terrain
local cave4 = workspace.World.Caves.Cave4
local M = Enum.Material
local AIR = M.Air

local Y = { -256, -276, -296, -316, -336 } -- each stage's floor on the voxel grid (terrain)
-- Smooth terrain draws a flat floor about 2 studs above the voxel line its solid voxels stop
-- at, so everything walked on, stood in or touched (parts, curbs, decks, marks) uses W, the
-- surface a character actually walks on.
local W = { -254, -274, -294, -314, -334 }
local TUBE = -256 -- the tube's part floor, level with Cave 3's ExitFloor
local B = { 944, 1032, 1100, 1172, 1244, 1352 } -- stage k runs z B[k]..B[k + 1]
local X0, X1 = -168, 184 -- the cavern's side walls
local XA, XB = -212, 228 -- the rock mass
local CEIL = 60
local WALL_H = 20
local VEIN = { W = { -98, -80 }, M = { -2, 16 }, E = { 94, 112 } }
local STAIR = { { -60, -46 }, { 50, 64 }, { -76, -62 }, { 50, 64 } } -- stair k: stage k -> k + 1
local RUN = 44
local ISLAND = Vector3.new(108, 0, 990)
local CRUCIBLE = Vector3.new(8, 0, 1312)
local VENT = Vector3.new(130, 0, 1316)

local LAVA = Color3.fromRGB(255, 104, 26)
local CURB = Color3.fromRGB(38, 32, 30)
local GLOW = Color3.fromRGB(255, 120, 40)
local IRON = Color3.fromRGB(74, 66, 62)

---------------------------------------------------------------- helpers

local function tag(i)
	CollectionService:AddTag(i, TAG)
	return i
end

local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
		tag(f)
	end
	return f
end

local function part(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.Basalt
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function box(x0, x1, y0, y1, z0, z1, mat)
	Terrain:FillBlock(
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)),
		mat
	)
end

local function paint(x0, x1, y0, y1, z0, z1, from, to)
	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)):ExpandToGrid(4)
	for _, f in (if typeof(from) == "table" then from else { from }) do
		Terrain:ReplaceMaterial(region, 4, f, to)
	end
end

local rng = Random.new(44)

---------------------------------------------------------------- clear an earlier run

for _, old in CollectionService:GetTagged(TAG) do
	if old.Parent then
		old:Destroy()
	end
end
-- The first run also clears the old placeholder Cave 4 (built by build_caves.luau): its hall,
-- gate, Areas and layer gates. The camp is parked in ServerStorage until the world script
-- moves it; Layer folders stay (build_exploration and place_nodes refill them).
do
	local old = cave4:FindFirstChild("Geometry")
	if old then
		local camp = cave4:FindFirstChild("Camp")
		if camp then
			local parked = ServerStorage:FindFirstChild("Cave4Parked") or Instance.new("Folder")
			parked.Name = "Cave4Parked"
			parked.Parent = ServerStorage
			camp.Parent = parked
		end
		old:Destroy()
		for _, holder in { cave4, cave4:FindFirstChild("Layer1"), cave4:FindFirstChild("Layer2"), cave4:FindFirstChild("Layer3"), cave4:FindFirstChild("Layer4"), cave4:FindFirstChild("Layer5") } do
			for _, c in holder and holder:GetChildren() or {} do
				if c.Name == "Gate" or c.Name == "Area" or c.Name == "Exploration" or c.Name == "Mechanics" then
					c:Destroy()
				end
			end
		end
	end
end
local structure = folder(cave4, "Structure")
local railings = folder(structure, "Railings")
local floors = folder(structure, "Floors")
local lavaF = folder(structure, "Lava")
local volumes = folder(structure, "Volumes")
local marks = folder(cave4, "MagmaMarks")

local function mark(name, pos, attrs)
	local m = part(marks, name, Vector3.new(2, 2, 2), CFrame.new(pos), Color3.new(1, 1, 1), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	for k, v in attrs or {} do
		m:SetAttribute(k, v)
	end
	return m
end

---------------------------------------------------------------- terrain: the rock mass

-- Row by row along z, from Cave 3's side (z 876) to Cave 5's first wall (z 1388).
for z = 876, 1384, 8 do
	box(XA, XB, -372, -164, z, math.min(z + 8, 1388), M.Basalt)
	if z % 64 == 0 then
		task.wait()
	end
end
task.wait()

---------------------------------------------------------------- terrain: the stages

for k = 1, 5 do
	box(X0, X1, Y[k], Y[k] + CEIL, B[k], B[k + 1], AIR)
	-- Bays in the side walls (more wall to mine, a rougher outline), kept off the cliffs and
	-- the pocket doorways; a few domes in the ceiling.
	for _ = 1, 3 do
		for _, x in { X0 - 2, X1 + 2 } do
			local z = rng:NextNumber(B[k] + 16, B[k + 1] - 16)
			Terrain:FillBall(Vector3.new(x, Y[k] + 12, z), rng:NextNumber(9, 13), AIR)
		end
		local c = Vector3.new(rng:NextNumber(X0 + 30, X1 - 30), Y[k] + CEIL, rng:NextNumber(B[k] + 20, B[k + 1] - 20))
		Terrain:FillBall(c, rng:NextNumber(12, 18), AIR)
	end
	task.wait()
end
-- Bays in L1's north wall, either side of the dam.
for _, x in { -120, -80, 60, 110, 150 } do
	Terrain:FillBall(Vector3.new(x, Y[1] + 14, B[1] - 2), 12, AIR)
end
-- Floors: refill under every stage so the bays leave no holes, flat on the voxel lines.
for k = 1, 5 do
	box(XA, XB, Y[k] - 12, Y[k], B[k], B[k + 1], M.Basalt)
end
task.wait()

-- The tube from Cave 3's exit tunnel (x -22..-6, its ExitFloor part at -256), 20 wide from
-- z 876, carved to -260 under a part floor at -256 (TubeFloor), which ramps up to the cavern's
-- surface (-254) past the dam. Its roof is at about -234.
box(-24, -4, Y[1] - 4, Y[1] + 24, 876, B[1] + 16, AIR)
box(-4, 0, Y[1] - 4, Y[1], B[1] - 8, B[1] + 16, AIR) -- no strip of rock between the ramp and the vein
-- Four of Cave 3's layer 5 rock markers stood on the old tunnel's walls and floor past z 875
-- (Cave 3's Area runs to z 880); the wider tube takes those faces away, so they go.
for _, m in workspace.World.Caves.Cave3.Layer5.NodeSpawns:GetChildren() do
	if m.Position.Z > 875 and m.Position.X > -24 and m.Position.X < -4 then
		m:Destroy()
	end
end
-- The Lava Falls' notch high in the dam wall, over the Mother Vein's head.
box(0, 14, -206, -194, 934, B[1] + 2, AIR)
-- The exit tunnel to Cave 5's ramp top (8, -336, 1390): about 16 high above its surface.
box(0, 16, Y[5], Y[5] + 20, B[6] - 4, 1392, AIR)
task.wait()

---------------------------------------------------------------- terrain: lava

-- Every lava rectangle: { x0, x1, z0, z1, stage, name }.
local LAVA_RECTS = {
	{ -2, 16, 936, B[2], 1, "MotherVein" },
	{ 40, X1, 962, 1018, 1, "AltarPool" },
	{ -30, -18, B[2], 1040, 2, "EggPuddle" },
	{ -2, 16, B[4], 1182, 4, "LakeInlet" },
	{ -36, 40, 1182, 1232, 4, "MagmaDeep" },
	{ -2, 16, 1232, B[5], 4, "LakeOutlet" },
	{ X0, X1, B[5], 1270, 5, "Basin" },
}
for k = 2, 4 do
	table.insert(LAVA_RECTS, { VEIN.W[1], VEIN.W[2], B[k], B[k + 1], k, "WestVein" })
	table.insert(LAVA_RECTS, { VEIN.E[1], VEIN.E[2], B[k], B[k + 1], k, "EastVein" })
	if k < 4 then
		table.insert(LAVA_RECTS, { VEIN.M[1], VEIN.M[2], B[k], B[k + 1], k, "MiddleVein" })
	end
end
for _, r in LAVA_RECTS do
	local y = Y[r[5]]
	box(r[1], r[2], y - 4, y, r[3], r[4], AIR)
	box(r[1], r[2], y - 8, y - 4, r[3], r[4], M.CrackedLava)
end
-- The island in the Altar Pool, and two rocks in the Magma Deep lake.
Terrain:FillCylinder(CFrame.new(ISLAND.X, Y[1] - 6, ISLAND.Z), 12, 18, M.Basalt)
for _, r in { { -14, 1194, 5 }, { 22, 1224, 4 } } do
	Terrain:FillCylinder(CFrame.new(r[1], Y[4] - 2, r[2]), 8, r[3], M.Basalt)
end
-- The Core Vent: a round pit in L5's floor.
Terrain:FillCylinder(CFrame.new(VENT.X, Y[5] - 2, VENT.Z), 4, 7, AIR)
Terrain:FillCylinder(CFrame.new(VENT.X, Y[5] - 6, VENT.Z), 4, 7, M.CrackedLava)
-- Basalt Teeth's hopping pit (L2): 8 deep, a catch grating 4 down, lava under it.
local HOP = { 128, 172, 1044, 1084 }
box(HOP[1], HOP[2], Y[2] - 8, Y[2], HOP[3], HOP[4], AIR)
box(HOP[1], HOP[2], Y[2] - 12, Y[2] - 8, HOP[3], HOP[4], M.CrackedLava)
-- Rock spurs from the pit's east end to the east wall, so the finish nook (x 172..184) is
-- reached only across the columns (the way back is the catch grating and its ramp).
box(HOP[2] - 4, XB, Y[2], Y[2] + CEIL, B[2], HOP[3], M.Basalt)
box(HOP[2] - 4, XB, Y[2], Y[2] + CEIL, HOP[4], B[3], M.Basalt)
task.wait()

---------------------------------------------------------------- terrain: pockets and the sealed forge

-- { stage, side (-1 west wall, 1 east wall), z centre, room depth, room width, name }
local POCKETS = {
	{ 1, -1, 1007, 16, 16, "Pocket1" },
	{ 2, -1, 1086, 16, 16, "Pocket2" },
	{ 3, 1, 1135, 20, 22, "SealedForge" },
	{ 4, 1, 1203, 16, 16, "Pocket4" },
	{ 5, -1, 1316, 16, 16, "Pocket5" },
}
for _, p in POCKETS do
	local k, side, z, depth, width = p[1], p[2], p[3], p[4], p[5]
	local wallX = if side < 0 then X0 else X1
	-- Solid rock round the room first, so no wall bay opens into it from the side.
	local s0, s1 = wallX + side * 2, wallX + side * (16 + depth)
	box(math.min(s0, s1), math.max(s0, s1), Y[k], Y[k] + CEIL, z - width / 2 - 8, z + width / 2 + 8, M.Basalt)
	-- The doorway (12 wide, about 14 high over its surface) through 8 studs of wall, then the room.
	local d0, d1 = wallX - side * 2, wallX + side * 8
	box(math.min(d0, d1), math.max(d0, d1), Y[k], Y[k] + 16, z - 6, z + 6, AIR)
	local r0, r1 = wallX + side * 8, wallX + side * (8 + depth)
	box(math.min(r0, r1), math.max(r0, r1), Y[k], Y[k] + 16, z - width / 2, z + width / 2, AIR)
	task.wait()
end

-- Ember Tunnels (L3, West ridge): rock pillars floor to ceiling, so the ridge is a knot of
-- tubes (at least 10 wide between them, the walls and the vein).
for _, p in { { -152, 1114 }, { -118, 1122 }, { -150, 1158 }, { -116, 1152 } } do
	Terrain:FillCylinder(CFrame.new(p[1], Y[3] + CEIL / 2, p[2]), CEIL, 6, M.Basalt)
end

---------------------------------------------------------------- terrain: paint

-- Ash in L2 (Ash Run, Cinder Hall), sulfur in Brimstone Hall, black glass on Glass Shore,
-- cracked glow in the walls low down, frost at the end of the exit tunnel.
paint(XA, XB, Y[2] - 6, Y[2] + 2, B[2], B[3], M.Basalt, M.Ground)
paint(VEIN.E[2], XB, Y[4] - 2, Y[4] + CEIL, B[4], B[5], M.Basalt, M.Sandstone)
paint(XA, VEIN.W[2], Y[4] - 6, Y[4] + 1, B[4], B[5], M.Basalt, M.Asphalt)
paint(XA, XB, Y[3] + 4, Y[3] + CEIL, B[3], B[4], M.Basalt, M.Slate)
paint(XA, XB, Y[5] + 2, Y[5] + 14, B[5], B[6], M.Basalt, M.CrackedLava)
paint(-8, 24, Y[5] - 4, Y[5] + 22, 1368, 1392, { M.Basalt, M.CrackedLava }, M.Glacier)
paint(-8, 24, Y[5] - 4, Y[5] + 22, 1380, 1392, M.Glacier, M.Ice)
task.wait()

---------------------------------------------------------------- structure: lava surfaces

local SOFT = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
local function lava(name, size, cf)
	return part(lavaF, name, size, cf, LAVA, M.Neon, SOFT)
end
for _, r in LAVA_RECTS do
	local y = W[r[5]]
	if r[6] ~= "AltarPool" then
		lava(r[6], Vector3.new(r[2] - r[1], 1, r[4] - r[3]), CFrame.new((r[1] + r[2]) / 2, y - 3, (r[3] + r[4]) / 2))
	else
		-- Round the island: four strips.
		lava(r[6], Vector3.new(ISLAND.X - 18 - r[1], 1, r[4] - r[3]), CFrame.new((r[1] + ISLAND.X - 18) / 2, y - 3, (r[3] + r[4]) / 2))
		lava(r[6], Vector3.new(r[2] - ISLAND.X - 18, 1, r[4] - r[3]), CFrame.new((r[2] + ISLAND.X + 18) / 2, y - 3, (r[3] + r[4]) / 2))
		lava(r[6], Vector3.new(36, 1, ISLAND.Z - 18 - r[3]), CFrame.new(ISLAND.X, y - 3, (r[3] + ISLAND.Z - 18) / 2))
		lava(r[6], Vector3.new(36, 1, r[4] - ISLAND.Z - 18), CFrame.new(ISLAND.X, y - 3, (r[4] + ISLAND.Z + 18) / 2))
	end
	-- Rocks never go in or round the lava.
	part(volumes, "NoRock", Vector3.new(r[2] - r[1] + 2, 16, r[4] - r[3] + 2), CFrame.new((r[1] + r[2]) / 2, y - 6, (r[3] + r[4]) / 2), Color3.new(1, 1, 1), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
end
local vent = lava("CoreVent", Vector3.new(1, 13, 13), CFrame.new(VENT.X, W[5] - 3, VENT.Z) * CFrame.Angles(0, 0, math.rad(90)))
vent.Shape = Enum.PartType.Cylinder
lava("HopLava", Vector3.new(HOP[2] - HOP[1], 1, HOP[4] - HOP[3]), CFrame.new((HOP[1] + HOP[2]) / 2, W[2] - 7.5, (HOP[3] + HOP[4]) / 2))
for _, b in { { HOP[1], HOP[2], HOP[3], HOP[4], 2 }, { VENT.X - 8, VENT.X + 8, VENT.Z - 8, VENT.Z + 8, 5 } } do
	part(volumes, "NoRock", Vector3.new(b[2] - b[1] + 2, 14, b[4] - b[3] + 2), CFrame.new((b[1] + b[2]) / 2, W[b[5]] - 5, (b[3] + b[4]) / 2), Color3.new(1, 1, 1), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
end

-- Lava falls: each vein pours over the cliff at the end of its stage; the Mother Vein falls
-- from the notch over the dam; the West and East veins spring from the L1/L2 cliff.
local function fall(name, x0, x1, z, top, bottom)
	local h = top - bottom
	lava(name, Vector3.new(x1 - x0 - 1, h, 1.2), CFrame.new((x0 + x1) / 2, (top + bottom) / 2, z))
	lava(name, Vector3.new(x1 - x0 - 4, h + 1, 0.6), CFrame.new((x0 + x1) / 2, (top + bottom) / 2 - 0.5, z + 1.4)).Transparency = 0.35
end
fall("LavaFalls", 0, 14, B[1] + 0.6, -197, W[1] - 3)
for k = 1, 4 do
	local z = B[k + 1] + 0.6
	if k == 1 then
		fall("VeinFall", VEIN.M[1], VEIN.M[2], z, W[1] - 3, W[2] - 3)
		fall("VeinSpring", VEIN.W[1], VEIN.W[2], z, W[2] + 9, W[2] - 3)
		fall("VeinSpring", VEIN.E[1], VEIN.E[2], z, W[2] + 9, W[2] - 3)
	else
		for _, v in { VEIN.W, VEIN.M, VEIN.E } do
			fall("VeinFall", v[1], v[2], z, W[k] - 3, W[k + 1] - 3)
		end
	end
end
task.wait()

---------------------------------------------------------------- structure: curbs and walls

-- A curb from a to b (points on the walking surface, along any slope): a low basalt kerb with
-- a glowing top, and an invisible wall 20 tall.
local function edge(a, b)
	local d = b - a
	local len = d.Magnitude
	if len < 0.3 then
		return
	end
	local cf = CFrame.lookAt((a + b) / 2, b)
	part(railings, "Curb", Vector3.new(1.2, 2.5, len + 1.2), cf * CFrame.new(0, 1.25, 0), CURB, M.Basalt, { CastShadow = false })
	part(railings, "CurbGlow", Vector3.new(0.4, 0.2, len + 1.2), cf * CFrame.new(0, 2.55, 0), GLOW, M.Neon, SOFT)
	-- The wall reaches 4 under the surface too: smooth terrain rounds a cliff's edge down, and
	-- nothing may slip under a wall's end there.
	part(railings, "EdgeWall", Vector3.new(1, WALL_H + 4, len + 1), cf * CFrame.new(0, WALL_H / 2 - 2, 0), CURB, M.SmoothPlastic, {
		Transparency = 1,
		CastShadow = false,
	})
end

-- Runs along a line from s0 to s1, leaving the gaps { { g0, g1 }, ... } open.
local function runs(s0, s1, gaps)
	local out, at = {}, s0
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	for _, g in gaps do
		if g[1] > at then
			table.insert(out, { at, math.min(g[1], s1) })
		end
		at = math.max(at, g[2])
	end
	if at < s1 then
		table.insert(out, { at, s1 })
	end
	return out
end
-- A curb along x = const (z from z0 to z1) or z = const (x from x0 to x1), with gaps.
local function edgeX(x, z0, z1, y, gaps)
	for _, r in runs(z0, z1, gaps or {}) do
		edge(Vector3.new(x, y, r[1]), Vector3.new(x, y, r[2]))
	end
end
local function edgeZ(z, x0, x1, y, gaps)
	for _, r in runs(x0, x1, gaps or {}) do
		edge(Vector3.new(r[1], y, z), Vector3.new(r[2], y, z))
	end
end

-- Bridges (z ranges) over each vein, per stage. 14 wide: 11.6 clear between the curbs.
local BRIDGES = {
	[2] = { W = { 1062, 1076 }, M = { 1080, 1094 }, E = { 1062, 1076 } },
	[3] = { W = { 1130, 1144 }, M = { 1150, 1164 }, E = { 1130, 1144 } },
	[4] = { W = { 1222, 1236 }, E = { 1222, 1236 } },
}
local CAUSEWAY1 = { 983, 997 } -- the rail causeway, L1
local CAUSEWAY4 = { 1199, 1213 } -- the Magma Deep causeway, L4

-- L1: the Mother Vein, the Altar Pool, the island.
edgeX(VEIN.M[1], B[1] - 1, B[2] + 1.5, W[1], { CAUSEWAY1 })
edgeX(VEIN.M[2], B[1] - 1, B[2] + 1.5, W[1], { CAUSEWAY1 })
edgeX(40, 962, 1018, W[1], { CAUSEWAY1 })
edgeZ(962, 40, X1 + 6, W[1])
edgeZ(1018, 40, X1 + 6, W[1])
do
	local step = 10
	for a = 200, 510, step do
		local function at(deg)
			local t = math.rad(deg)
			return Vector3.new(ISLAND.X + 18 * math.cos(t), W[1], ISLAND.Z + 18 * math.sin(t))
		end
		edge(at(a), at(math.min(a + step, 520)))
	end
end
-- L2 to L4: the three veins (L4's middle one is the lake), with gaps for the bridges.
for k = 2, 4 do
	for key, v in VEIN do
		if k == 4 and key == "M" then
			continue
		end
		local gap = BRIDGES[k][key]
		edgeX(v[1], B[k], B[k + 1] + 1.5, W[k], { gap })
		edgeX(v[2], B[k], B[k + 1] + 1.5, W[k], { gap })
	end
	task.wait()
end
-- L2: the egg puddle against the cliff.
edgeX(-30, B[2], 1040, W[2])
edgeX(-18, B[2], 1040, W[2])
edgeZ(1040, -30, -18, W[2])
-- L4: the lake, its inlet and outlet.
edgeX(VEIN.M[1], B[4], 1182, W[4])
edgeX(VEIN.M[2], B[4], 1182, W[4])
edgeX(VEIN.M[1], 1232, B[5] + 1.5, W[4])
edgeX(VEIN.M[2], 1232, B[5] + 1.5, W[4])
edgeX(-36, 1182, 1232, W[4], { CAUSEWAY4 })
edgeX(40, 1182, 1232, W[4], { CAUSEWAY4 })
edgeZ(1182, -36, VEIN.M[1], W[4])
edgeZ(1182, VEIN.M[2], 40, W[4])
edgeZ(1232, -36, VEIN.M[1], W[4])
edgeZ(1232, VEIN.M[2], 40, W[4])
-- L5: the basin's edge (the stair crosses over it; a pier closes the gap under the stair),
-- and the Core Vent's ring.
edgeZ(1270.6, XA, XB, W[5], { STAIR[4] })
-- Where the side walls' bays open beside lava that runs to the wall (the Altar Pool, the basin).
edgeX(X1, 962, 1018, W[1])
edgeX(X0, B[5], 1270.6, W[5])
edgeX(X1, B[5], 1270.6, W[5])
do
	local n = 14
	for i = 0, n - 1 do
		local function at(j)
			local t = j / n * math.pi * 2
			return Vector3.new(VENT.X + 7.6 * math.cos(t), W[5], VENT.Z + 7.6 * math.sin(t))
		end
		edge(at(i), at(i + 1))
	end
end
-- Cliffs: along the end of each stage, except where a vein pours over and the stair goes down.
for k = 1, 4 do
	local z = B[k + 1] - 0.5 -- flush with the cliff line
	local gaps = { STAIR[k], VEIN.M }
	if k > 1 then
		table.insert(gaps, VEIN.W)
		table.insert(gaps, VEIN.E)
	end
	edgeZ(z, XA, XB, W[k], gaps)
end
task.wait()

---------------------------------------------------------------- structure: bridges, causeways, stairs

local function deck(name, x0, x1, z0, z1, top, color, material)
	return part(floors, name, Vector3.new(x1 - x0, 2, z1 - z0), CFrame.new((x0 + x1) / 2, top - 1 + 0.05, (z0 + z1) / 2), color, material)
end

-- Vein bridges: iron decks with curbs on both sides, reaching 4 studs onto each bank.
for k, set in BRIDGES do
	for key, g in set do
		local v = VEIN[key]
		local x0, x1 = v[1] - 4, v[2] + 4
		deck(`Bridge{key}`, x0, x1, g[1], g[2], W[k], IRON, M.DiamondPlate)
		edgeZ(g[1] + 0.6, x0, x1, W[k])
		edgeZ(g[2] - 0.6, x0, x1, W[k])
		for _, x in { x0 + 3, x1 - 3 } do
			part(floors, "BridgeBeam", Vector3.new(1.5, 5, g[2] - g[1]), CFrame.new(x, W[k] - 3.5, (g[1] + g[2]) / 2), IRON, M.Metal, SOFT)
		end
	end
end
-- L1's rail causeway: from the Forge Ruins over the Mother Vein, across the east bank (open to
-- it) and the Altar Pool to the island.
do
	local g = CAUSEWAY1
	deck("RailCauseway", VEIN.M[1] - 6, ISLAND.X - 12, g[1], g[2], W[1], IRON, M.DiamondPlate)
	for _, z in { g[1] + 0.6, g[2] - 0.6 } do
		edgeZ(z, VEIN.M[1] - 6, 22, W[1])
		edgeZ(z, 34, ISLAND.X - 13, W[1])
	end
end
-- L4's iron causeway over the Magma Deep lake.
do
	local g = CAUSEWAY4
	deck("DeepCauseway", -42, 46, g[1], g[2], W[4], IRON, M.DiamondPlate)
	edgeZ(g[1] + 0.6, -40, 44, W[4])
	edgeZ(g[2] - 0.6, -40, 44, W[4])
	for x = -30, 34, 16 do
		part(floors, "CausewayPier", Vector3.new(3, 8, 3), CFrame.new(x, W[4] - 5, (g[1] + g[2]) / 2), IRON, M.Metal, SOFT)
	end
end
-- The stairs: a head plate on the upper stage, then a slope 44 long down to the next floor,
-- curbs and walls on both sides all the way.
for k, s in ipairs(STAIR) do
	local xc = (s[1] + s[2]) / 2
	local head = Vector3.new(xc, W[k], B[k + 1])
	local foot = Vector3.new(xc, W[k + 1], B[k + 1] + RUN)
	deck(`StairHead{k}`, s[1], s[2], B[k + 1] - 5, B[k + 1] + 1, W[k], Color3.fromRGB(58, 50, 46), M.Basalt)
	local cf = CFrame.lookAt((head + foot) / 2, foot)
	local len = (foot - head).Magnitude
	part(floors, `Stair{k}`, Vector3.new(s[2] - s[1], 2, len + 2), cf * CFrame.new(0, -1, -1), Color3.fromRGB(58, 50, 46), M.Basalt)
	for _, x in { s[1] + 0.6, s[2] - 0.6 } do
		edge(Vector3.new(x, W[k], B[k + 1] - 0.6), Vector3.new(x, W[k + 1], B[k + 1] + RUN))
	end
	-- Iron posts under the slope.
	for f = 0.25, 0.75, 0.25 do
		local p = head:Lerp(foot, f)
		local h = p.Y - W[k + 1]
		for _, x in { s[1] + 2, s[2] - 2 } do
			part(floors, "StairPost", Vector3.new(1.5, h, 1.5), CFrame.new(x, W[k + 1] + h / 2 - 1, p.Z), IRON, M.Metal, SOFT)
		end
	end
	-- No rocks on the stair's sides or under it.
	part(volumes, "NoRock", Vector3.new(s[2] - s[1] + 4, W[k] - W[k + 1] + 8, RUN + 2), CFrame.new(xc, (W[k] + W[k + 1]) / 2 + 2, B[k + 1] + RUN / 2), Color3.new(1, 1, 1), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	mark("StairTop", Vector3.new(xc, W[k], B[k + 1] - 2), { Flight = k })
	mark("StairFoot", Vector3.new(xc, W[k + 1], B[k + 1] + RUN + 4), { Flight = k })
end
-- Under stair 4, where it crosses the edge of the L5 basin: a pier from the floor to the slope.
do
	local s = STAIR[4]
	local z = 1270.6
	local top = W[4] - (W[4] - W[5]) * (z - B[5]) / RUN - 2.4
	part(floors, "StairPier", Vector3.new(s[2] - s[1], top - W[5], 4), CFrame.new((s[1] + s[2]) / 2, (top + W[5]) / 2, z), CURB, M.Basalt)
end
-- Basalt Teeth's catch grating (touching it ends a hopping run: ChallengeFail) and the ramp
-- back up to the start.
do
	local g = part(floors, "ChallengeFail", Vector3.new(HOP[2] - HOP[1], 0.6, HOP[4] - HOP[3]), CFrame.new((HOP[1] + HOP[2]) / 2, W[2] - 4.3, (HOP[3] + HOP[4]) / 2), Color3.fromRGB(60, 52, 48), M.DiamondPlate, {
		Transparency = 0.35,
	})
	g:SetAttribute("Discovery", "4.challenge")
	local a = Vector3.new(HOP[1] + 9, W[2] - 4, 1077)
	local b = Vector3.new(HOP[1] - 1, W[2], 1077)
	part(floors, "CatchRamp", Vector3.new(14, 1, (b - a).Magnitude + 1), CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.5, 0), Color3.fromRGB(70, 60, 54), M.Basalt)
end
-- The tube's floor and the ramp up through the dam doorway to the cavern's surface.
part(floors, "TubeFloor", Vector3.new(20, 2, B[1] - 6 - 874), CFrame.new(-14, TUBE - 1, (874 + B[1] - 6) / 2), Color3.fromRGB(44, 38, 36), M.Basalt)
do
	local a, b = Vector3.new(-14, TUBE, B[1] - 6), Vector3.new(-14, W[1], B[1] + 12)
	-- 22 wide: from the tube's west wall to the Mother Vein's curb.
	part(floors, "TubeRamp", Vector3.new(22, 2, (b - a).Magnitude + 0.6), CFrame.lookAt((a + b) / 2, b) * CFrame.new(-1, -1, 0), Color3.fromRGB(44, 38, 36), M.Basalt)
	part(floors, "TubeRampEnd", Vector3.new(22, 2, 8), CFrame.new(-13, W[1] - 1, B[1] + 16), Color3.fromRGB(44, 38, 36), M.Basalt)
end
-- The dam grating over the Mother Vein's head, where the surge comes through.
for x = -1, 15, 2 do
	part(floors, "SurgeGrate", Vector3.new(0.5, 9, 0.5), CFrame.new(x, W[1] + 2.5, B[1] - 0.5), IRON, M.Metal, { CanQuery = false })
end
part(floors, "SurgeGrate", Vector3.new(18, 0.6, 0.6), CFrame.new(7, W[1] + 7, B[1] - 0.5), IRON, M.Metal, { CanQuery = false })
task.wait()

---------------------------------------------------------------- marks

mark("Sluice", Vector3.new(-14, W[1], 941))
mark("Camp", Vector3.new(-50, W[1], 966))
mark("ForgeRuins", Vector3.new(-96, W[1], 1008), { Size = Vector3.new(70, 16, 40) })
mark("Altar", Vector3.new(ISLAND.X, W[1], ISLAND.Z), { Size = Vector3.new(13, 10, 13) })
mark("HopStart", Vector3.new(HOP[1] - 5, W[2], 1062))
mark("HopFinish", Vector3.new(HOP[2] + 6, W[2], 1064))
mark("Crucible", Vector3.new(CRUCIBLE.X, W[5], CRUCIBLE.Z), { Radius = 40 })
mark("CoreVent", Vector3.new(VENT.X, W[5], VENT.Z))
mark("ExitStart", Vector3.new(8, W[5], B[6] + 2))
mark("ExitEnd", Vector3.new(8, W[5], 1388))
mark("EasterEggSpot", Vector3.new(-24, W[2], 1043), {
	EasterEggSpot = true,
	Cave = 4,
	Layer = 2,
	Note = "The marshmallow stick: a ledge by the little lava pool off Cinder Hall, against the cliff",
})
for _, p in POCKETS do
	local k, side, z, depth = p[1], p[2], p[3], p[4]
	local wallX = if side < 0 then X0 else X1
	local entry = Vector3.new(wallX + side * 4, W[k], z)
	local m = mark("PocketRoom", Vector3.new(wallX + side * (8 + depth / 2), W[k], z), {
		Layer = k,
		Index = 1,
		Entry = entry,
		EntrySize = Vector3.new(12, 14, 0),
		Dir = Vector3.new(side, 0, 0),
		Room = p[6],
		Size = Vector3.new(depth, 14, p[5]),
	})
	if p[6] == "SealedForge" then
		mark("SealedForge", m.Position, { Size = Vector3.new(depth, 14, p[5]) })
	end
end
-- Cooling pool spots (build_exploration puts a CoolPool on each): the camp, then two or more
-- per stage in open mining ground. None is more than about 150 studs from any walkable point.
local POOLS = {
	{ 1, -58, 984 },
	{ 1, 28, 953 },
	{ 1, -140, 1012 },
	{ 2, -140, 1090 },
	{ 2, -25, 1066 },
	{ 2, 40, 1052 },
	{ 2, 124, 1094 },
	{ 3, -135, 1135 },
	{ 3, -30, 1126 },
	{ 3, 32, 1124 },
	{ 3, 150, 1112 },
	{ 4, -135, 1205 },
	{ 4, -66, 1232 },
	{ 4, 72, 1186 },
	{ 4, 150, 1208 },
	{ 5, -110, 1300 },
	{ 5, 8, 1284 },
	{ 5, 150, 1290 },
}
for _, p in POOLS do
	mark("PoolSpot", Vector3.new(p[2], W[p[1]], p[3]), { Layer = p[1] })
end
-- The whole cave, for the client's mood (dim warm light inside it).
cave4:SetAttribute("MoodMin", Vector3.new(XA, -372, 872))
cave4:SetAttribute("MoodMax", Vector3.new(XB, -164, 1392))

local n = 0
for _, d in structure:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return `cave 4 veins written: {n} structure parts`
