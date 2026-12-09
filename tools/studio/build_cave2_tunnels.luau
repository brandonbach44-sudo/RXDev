--!nocheck
-- Cave 2 rebuild, step 1: the terrain of "Mossy Tunnels, the root maze"
-- (docs/caves/cave02-mossy-tunnels.md). Run in Studio's Edit data model (Studio MCP
-- execute_luau) after move_caves_3_12.luau and after build_cave1_quarry.luau (whose rock
-- mass reaches z 336, over this cave's south end). Shape only: the rock mass, the Root Gate
-- vestibule, the hollow root, every hall, lane and tunnel, the stream, the pockets, the hidden
-- rooms and the exit to Cave 3, plus marker parts in Cave2.CaveMarks. Props, gates, Areas and
-- lights come from build_cave2_world.luau.
--
-- Plan view (x east, z north; Cave 1's floor tunnel ends at Cave 2's gate, (-14, -72, 259)):
--
--   z 496-512  exit tunnel along the north, from the Old Well east to Cave 3's ramp top (-14, -132, 511)
--   z 408-494  L5 Old Well (west)  |  L4 Rootknot Deep (middle)  |  L3 Moss Stair (east)
--   z 338-408  L2: Fern Hollow (west), Puddle Walk, Lichen Wall (east), hidden room east of it
--   z 259-338  L1: Root Maze (west)  |  hollow root, camp  |  Dripping Hall, Glowworm Grotto (east)
--
-- Layer floors: L1 -84, L2 -96, L3 -96 stepping down to -112 (the Moss Stair), L4 -120, L5 -132.
-- Layers sit side by side, never over each other, with at least 7 studs of rock between any two
-- (more between layers that are not joined), so no layer can be reached around its gate.
-- The stream rises at the camp's spring, runs west along the camp into the maze, snakes through
-- it, drops to Fern Hollow, runs east along L2's south side, north down the Moss Stair, past the
-- Spring Pool, west through Tangle Bend, Rootknot Deep and Still Water, and down into the Old
-- Well. The walking route keeps to one bank (both on the Moss Stair); banks are 10+ wide.
--
-- Smooth terrain draws every surface about 2 studs into the open space next to it, so a hall
-- carved from `floor` shows its floor near floor + 2 and its walls about 2 studs in from the
-- carve: hall() carves 4 studs higher than the height it is given, lanes are carved 4 studs
-- wider than they show, and water sits in whole carved voxels (multiples of 4).
--
-- Running it again rebuilds the same terrain (fixed seed) and clears Cave 2's folder, so run
-- build_cave2_world.luau, build_exploration.luau and place_nodes.luau after it. The old
-- part-built Cave 2 was removed the first time; its camp is parked in
-- ServerStorage.Cave2Parked for build_cave2_world.luau.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local TAG = "Cave2Tunnels"
local Terrain = workspace.Terrain
local Caves = workspace.World.Caves
local cave2 = Caves.Cave2
local M = Enum.Material
local AIR = M.Air
local rng = Random.new(22)

local F1, F2, F4, F5 = -84, -96, -120, -132
local MASS_LO = Vector3.new(-184, -164, 259)
local MASS_HI = Vector3.new(140, -40, 516)

---------------------------------------------------------------- helpers

local function box(x0, x1, y0, y1, z0, z1, mat)
	Terrain:FillBlock(
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)),
		mat
	)
end

-- Paints solid voxels in a box from one material (or several) to another.
local function paint(x0, x1, y0, y1, z0, z1, from, to)
	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)):ExpandToGrid(4)
	for _, f in (if typeof(from) == "table" then from else { from }) do
		Terrain:ReplaceMaterial(region, 4, f, to)
	end
end

-- A hall: open from `floor` with about `h` of headroom, with a floor of `floorMat`. Unless `rough` is false, its
-- walls bulge out up to 4.5 studs (never below the floor), its ceiling is domed and, in tall
-- halls (26+), rock lumps hang high on its walls (20+ studs up, clear of every doorway).
local function hall(x0, x1, z0, z1, floor, h, floorMat, rough)
	h += 4
	box(x0, x1, floor, floor + h, z0, z1, AIR)
	if rough ~= false then
		local w, d = x1 - x0, z1 - z0
		local per = (w + d) * 2
		for _ = 1, math.floor(per / 7) do
			local r = rng:NextNumber(2.5, 4.5)
			local y = floor + math.max(r, rng:NextNumber(3, h - 2))
			local side = rng:NextInteger(1, 4)
			local x, z
			if side <= 2 then
				x, z = if side == 1 then x0 else x1, rng:NextNumber(z0, z1)
			else
				x, z = rng:NextNumber(x0, x1), if side == 3 then z0 else z1
			end
			Terrain:FillBall(Vector3.new(x, y, z), r, AIR)
		end
		local cap = math.min(math.min(w, d) * 0.42, 14, (MASS_HI.Y - 6 - (floor + h)) / 0.6)
		for _ = 1, math.max(2, math.floor(w * d / 500)) do
			local r = rng:NextNumber(cap * 0.6, cap)
			Terrain:FillBall(
				Vector3.new(
					rng:NextNumber(x0 + r * 0.6, x1 - r * 0.6),
					floor + h - r * 0.4,
					rng:NextNumber(z0 + r * 0.6, z1 - r * 0.6)
				),
				r,
				AIR
			)
		end
		for _ = 1, if h >= 30 then math.floor(per / 14) else 0 do
			local side = rng:NextInteger(1, 4)
			local x, z
			if side <= 2 then
				x, z = if side == 1 then x0 else x1, rng:NextNumber(z0 + 4, z1 - 4)
			else
				x, z = rng:NextNumber(x0 + 4, x1 - 4), if side == 3 then z0 else z1
			end
			Terrain:FillBall(Vector3.new(x, rng:NextNumber(floor + 20, floor + h), z), rng:NextNumber(2, 3.5), M.Rock)
		end
	end
	if floorMat then
		box(x0, x1, floor - 4, floor, z0, z1, floorMat)
	end
end

-- The stream: one straight, axis-aligned run, 8 wide on the voxel grid, at the level of a
-- floor carved at `floor`: a mud bed, one voxel of channel, water to 0.5 under its top. It
-- shows about 1.5 deep, its surface about 2 under the banks.
local STREAM_W = 8
local function snap(v)
	return math.floor(v / 4 + 0.5) * 4
end
local function stream(a, b, floor, w)
	w = w or STREAM_W
	local x0, x1 = snap(math.min(a.X, b.X) - w / 2), snap(math.max(a.X, b.X) + w / 2)
	local z0, z1 = snap(math.min(a.Y, b.Y) - w / 2), snap(math.max(a.Y, b.Y) + w / 2)
	box(x0, x1, floor - 8, floor - 4, z0, z1, M.Mud)
	box(x0, x1, floor - 4, floor + 4, z0, z1, AIR)
	box(x0, x1, floor - 4, floor - 0.5, z0, z1, M.Water)
end

-- A round pool `depth` (a multiple of 4) deep under a floor carved at `floor`.
local function pool(x, z, r, floor, depth)
	Terrain:FillCylinder(CFrame.new(x, floor - depth - 2, z), 4, r, M.Mud)
	Terrain:FillCylinder(CFrame.new(x, floor - depth / 2 + 2, z), depth + 4, r, AIR)
	Terrain:FillCylinder(CFrame.new(x, floor - depth / 2 - 0.25, z), depth - 0.5, r, M.Water)
end

-- Steps down along `axis` from a0: each { to, floor } carves the ground at that floor (and the
-- stream across it at `c`), so the walk and the water drop together, 4 studs a step.
local function steps(axis, a0, list, b0, b1, c)
	local from = a0
	for _, st in list do
		local lo, hi = math.min(from, st[1]), math.max(from, st[1])
		if axis == "x" then
			box(lo, hi, st[2] - 8, st[2], b0, b1, M.Ground)
			box(lo, hi, st[2], st[2] + 20, b0, b1, AIR)
			if c then
				stream(Vector2.new(lo, c), Vector2.new(hi, c), st[2], 8)
			end
		else
			box(b0, b1, st[2] - 8, st[2], lo, hi, M.Ground)
			box(b0, b1, st[2], st[2] + 20, lo, hi, AIR)
			if c then
				stream(Vector2.new(c, lo), Vector2.new(c, hi), st[2], 8)
			end
		end
		from = st[1]
	end
end

---------------------------------------------------------------- clear the old Cave 2

do
	local parked = ServerStorage:FindFirstChild("Cave2Parked")
	if not parked then
		parked = Instance.new("Folder")
		parked.Name = "Cave2Parked"
		parked.Parent = ServerStorage
	end
	local camp = cave2:FindFirstChild("Camp")
	if camp and not parked:FindFirstChild("Camp") then
		camp.Parent = parked
	end
	for _, c in cave2:GetChildren() do
		c:Destroy()
	end
	for _, old in CollectionService:GetTagged(TAG) do
		old:Destroy()
	end
end
task.wait()

---------------------------------------------------------------- the rock mass

for x = MASS_LO.X, MASS_HI.X - 1, 54 do
	box(x, math.min(x + 54, MASS_HI.X), MASS_LO.Y, MASS_HI.Y, MASS_LO.Z, MASS_HI.Z, M.Rock)
	task.wait()
end
-- Stone bands in the walls: slate, and dark mud seams.
for _, band in
	{
		{ -146, 3, M.Slate },
		{ -127, 2, M.Mud },
		{ -114, 3, M.Slate },
		{ -101, 2, M.Slate },
		{ -90, 2, M.Mud },
		{ -74, 3, M.Slate },
		{ -60, 2, M.Slate },
	}
do
	box(MASS_LO.X, MASS_HI.X, band[1], band[1] + band[2], MASS_LO.Z, MASS_HI.Z, band[3])
end
task.wait()

---------------------------------------------------------------- L1: the Root Gate and the hollow root

-- The end of Cave 1's floor tunnel and the vestibule behind the door (floor -72).
hall(-21, -7, 252, 272, -72, 14, M.Ground, false)
box(-21, -7, -62, -52, 214, 258, AIR) -- Cave 1's floor tunnel gets 16 studs of headroom
paint(-25, -3, -73, -56, 236, 259, { M.Rock, M.Slate }, M.Mud) -- moss creeps into the tunnel's end
paint(-25, -3, -73, -69, 244, 259, { M.Ground, M.Rock, M.Slate, M.Mud }, M.LeafyGrass)

-- The hollow root: a bark ring (r 19-23) from -90 to -46, a shaft inside, a core (r 3) in the
-- middle; the spiral runs between them.
local RC = Vector3.new(-14, 0, 282)
Terrain:FillCylinder(CFrame.new(RC.X, -68, RC.Z), 44, 23, M.Wood)
Terrain:FillCylinder(CFrame.new(RC.X, -66, RC.Z), 36, 19, AIR)
Terrain:FillBall(Vector3.new(RC.X, -54, RC.Z), 12, AIR)
Terrain:FillCylinder(CFrame.new(RC.X, -66, RC.Z), 40, 3, M.Wood) -- the core
box(RC.X - 19, RC.X + 19, F1 - 4, F1, RC.Z - 19, RC.Z + 19, M.Mud)
box(-21, -7, -72, -54, 258, 272, AIR) -- the doorway through the bark (south)
-- Angle a (degrees) runs from +x toward +z: south is -90, west 180, north 90.
local function around(a, r)
	local t = math.rad(a)
	return CFrame.new(RC.X + math.cos(t) * r, 0, RC.Z + math.sin(t) * r) * CFrame.Angles(0, -t, 0)
end
-- The landing: the east half stands at -72, where the vestibule comes in.
for a = -90, 90, 6 do
	local cf = around(a, 11)
	Terrain:FillBlock(cf + Vector3.new(0, (F1 - 2 - 72) / 2, 0), Vector3.new(16, -72 - F1 + 2, 3.6), M.Wood)
end
-- The spiral: from the south clockwise round the west to the north-west (115 deg), falling 12.
local SPIRAL = 155
for i = 0, SPIRAL, 3 do
	local y = -72 - 12 * (i / SPIRAL)
	local cf = around(-90 - i, 11)
	Terrain:FillBlock(cf + Vector3.new(0, (F1 - 2 + y) / 2, 0), Vector3.new(16, y - F1 + 2, 2.4), M.Wood)
end
task.wait()
-- The way out at the spiral's foot, north-west, into the camp.
box(-32, -14, F1, F1 + 18, 292, 310, AIR)

---------------------------------------------------------------- L1: the camp and the east halls

hall(-40, 14, 306, 334, F1, 22, M.LeafyGrass) -- the camp cradle (the stream along its north side)
hall(14, 30, 308, 326, F1, 16, M.Ground, false) -- the tunnel east to the Dripping Hall
hall(30, 84, 272, 336, F1, 30, M.Ground) -- Dripping Hall
hall(84, 92, 296, 314, F1, 16, M.Ground, false)
hall(92, 122, 282, 330, F1, 16, M.Mud) -- Glowworm Grotto (low)
task.wait()

---------------------------------------------------------------- L1: the Root Maze

-- Node centres; lanes carved 16 wide (12 show), the stream's lanes 24 (20 show); 16 high.
local MX = { -68, -92, -116, -140 }
local MZ = { 278, 302, 326 }
local LANES = {
	-- the stream's way: in from the camp at (1, 3), out north at (4, 3)
	{ 1, 3, 2, 3, true },
	{ 2, 3, 2, 2, true },
	{ 2, 2, 2, 1, true },
	{ 2, 1, 3, 1, true },
	{ 3, 1, 4, 1, true },
	{ 4, 1, 4, 2, true },
	{ 4, 2, 4, 3, true },
	-- forks, loops and dead ends (every dead end gets rocks)
	{ 1, 3, 1, 2 },
	{ 1, 2, 1, 1 },
	{ 1, 2, 2, 2 },
	{ 2, 2, 3, 2 },
	{ 3, 2, 3, 3 },
	{ 3, 2, 4, 2 },
}
for _, l in LANES do
	local ax, az, bx, bz = MX[l[1]], MZ[l[2]], MX[l[3]], MZ[l[4]]
	local w = if l[5] then 24 else 16
	hall(
		math.min(ax, bx) - w / 2,
		math.max(ax, bx) + w / 2,
		math.min(az, bz) - w / 2,
		math.max(az, bz) + w / 2,
		F1,
		16,
		M.Ground,
		false
	)
end
-- The way in from the camp: a wide mouth that forks into the stream's lane and the side lane.
hall(-62, -40, 306, 338, F1, 16, M.Ground, false)
-- Root walls: the rock between the lanes turns to root wood.
paint(-154, -54, F1, F1 + 18, 264, 338, { M.Rock, M.Slate, M.Mud }, M.Wood)
task.wait()

---------------------------------------------------------------- L1 -> L2: down to Fern Hollow

-- Level with the maze to L2's gate (z 340); the steps down are cut after Fern Hollow (below).
hall(-152, -128, 322, 344, F1, 16, M.Ground, false)
task.wait()

---------------------------------------------------------------- L2: Fern Hollow, Puddle Walk, Lichen Wall

hall(-156, -80, 352, 404, F2, 26, M.LeafyGrass) -- Fern Hollow
Terrain:FillCylinder(CFrame.new(-112, -62, 380), 26, 7, AIR) -- a hole up through the roots (the light shaft)
-- Mossy steps down from the maze, the stream beside them (cut after the hall, so nothing of
-- its rough wall hangs over them).
steps("z", 344, { { 348, -88 }, { 352, -92 }, { 364, F2 } }, -152, -128, -148)
hall(-80, -64, 354, 380, F2, 16, M.Grass, false)
hall(-64, 12, 352, 396, F2, 22, M.Grass) -- Puddle Walk
hall(12, 28, 354, 380, F2, 16, M.Grass, false)
hall(28, 100, 352, 404, F2, 22, M.Ground) -- Lichen Wall
paint(28, 100, F2, F2 + 22, 398, 410, { M.Rock, M.Slate, M.Mud }, M.Limestone) -- pale lichen on the north wall
-- The talking mushroom's nook, off Fern Hollow's west wall.
hall(-170, -156, 382, 398, F2, 14, M.LeafyGrass, false)
-- Hidden area 1: a passage behind hanging roots, east of the Lichen Wall, and a small room.
hall(100, 112, 364, 378, F2, 14, M.Mud, false)
hall(112, 126, 362, 384, F2, 14, M.Mud, false)
-- The narrow north to the Moss Stair (L3's gate at z 408).
hall(62, 90, 400, 416, F2, 16, M.Ground, false)
task.wait()

---------------------------------------------------------------- L3: Moss Stair, Spring Pool, Tangle Bend

local STAIR = { { 414, 422, -96 }, { 422, 430, -100 }, { 430, 438, -104 }, { 438, 446, -108 }, { 446, 458, -112 } }
for _, s in STAIR do
	hall(52, 112, s[1], s[2], s[3], -74 - s[3], M.LeafyGrass, false)
end
for _ = 1, 26 do
	local side = if rng:NextNumber() < 0.5 then 52 else 112
	Terrain:FillBall(
		Vector3.new(side, rng:NextNumber(-100, -80), rng:NextNumber(416, 456)),
		rng:NextNumber(2.5, 4),
		AIR
	)
end
hall(86, 122, 456, 492, -112, 24, M.LeafyGrass) -- Spring Pool
hall(40, 88, 458, 490, -112, 22, M.Mud) -- Tangle Bend
-- West to Rootknot Deep (L4's gate at x 38): level at -112 to x 36, then down to -120 at x 24.
hall(32, 48, 460, 486, -112, 16, M.Ground, false)
steps("x", 32, { { 28, -116 }, { 20, F4 } }, 464, 484, 480)
task.wait()

---------------------------------------------------------------- L4: Rootknot Deep, Fungus Bank, Still Water

hall(-10, 24, 428, 486, F4, 30, M.Mud) -- Rootknot Deep
hall(-42, -8, 452, 486, F4, 20, M.Mud) -- Fungus Bank
hall(-54, -8, 410, 454, F4, 22, M.Ground) -- Still Water
-- The easter-egg nook: a flooded alcove off Still Water's south-east corner.
hall(-10, 2, 408, 420, F4, 9, M.Mud, false)
-- West down to the Old Well (L5's gate at x -58): level at -120 to x -62, then down to -132.
hall(-64, -50, 420, 440, F4, 16, M.Ground, false)
steps("x", -64, { { -68, -124 }, { -72, -128 }, { -84, F5 } }, 420, 440, 436)
task.wait()

---------------------------------------------------------------- L5: Green Bedrock, Dark Loam, the Old Well

hall(-96, -72, 414, 448, F5, 24, M.Slate) -- Green Bedrock
hall(-152, -90, 410, 430, F5, 18, M.Mud)
hall(-132, -104, 424, 446, F5, 18, M.Mud, false) -- into the Old Well -- Dark Loam
-- The Old Well chamber: a round cavern 64 across, domed to about 52 high.
local WELL = Vector3.new(-118, F5, 460)
Terrain:FillCylinder(CFrame.new(WELL.X, F5 + 12, WELL.Z), 24, 32, AIR)
Terrain:FillBall(Vector3.new(WELL.X, F5 + 26, WELL.Z), 26, AIR)
box(WELL.X - 32, WELL.X + 32, F5 - 4, F5, WELL.Z - 32, WELL.Z + 32, M.Slate)
for _ = 1, 30 do
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(3, 5)
	Terrain:FillBall(WELL + Vector3.new(math.cos(a) * 32, rng:NextNumber(r + 1, 22), math.sin(a) * 32), r, AIR)
end
-- The frog's sunken cellar (hidden area 2): from the chamber's west wall, behind the Mother
-- Root's side roots, a ledge 2 up and a short tunnel into a flooded room.
box(-160, -148, F5 + 4, F5 + 20, 454, 466, AIR)
box(-160, -148, F5 - 4, F5 + 4, 454, 466, M.Slate) -- the ledge, one step up
hall(-172, -160, 450, 470, F5, 14, M.Mud, false)
box(-172, -160, F5 - 4, F5, 450, 470, AIR)
box(-172, -160, F5 - 4, F5 - 0.5, 450, 470, M.Water)
-- The exit: north from the chamber, then east along the north to Cave 3's ramp top.
hall(-126, -110, 486, 510, F5, 16, M.Slate, false)
box(-140, -108, F5, F5 + 18, 474, 496, AIR) -- a full-height mouth from the chamber into it
hall(-126, -6, 496, 512, F5, 16, M.Slate, false)
hall(-40, -6, 496, 512, F5, 18, M.Slate, false) -- the lookout ledge above Cave 3
box(-22, -6, F5, F5 + 20, 508, 516, AIR) -- open into the ramp's mouth
task.wait()

---------------------------------------------------------------- moss, lichen and loam on the walls

paint(-40, 122, F1, F1 + 3, 270, 336, { M.Rock, M.Slate }, M.LeafyGrass)
paint(-170, 100, F2, F2 + 4, 350, 406, { M.Rock, M.Slate }, M.LeafyGrass)
paint(-170, -80, F2 + 4, F2 + 9, 350, 406, { M.Rock }, M.Grass)
paint(40, 122, -112, -94, 412, 492, { M.Rock, M.Slate }, M.LeafyGrass)
paint(-60, 26, F4, F4 + 5, 408, 488, { M.Rock, M.Slate }, M.Mud)
paint(-172, -60, F5, F5 + 4, 408, 496, { M.Rock }, M.Mud)
task.wait()

---------------------------------------------------------------- the stream

local V = Vector2.new
-- L1: the spring at the camp's east end, west along its north side, into the maze.
pool(8, 330, 5, F1, 4)
stream(V(8, 332), V(-100, 332), F1)
-- Through the maze along the far side of the stream's lanes, then north to the steps.
stream(V(-100, 332), V(-100, 272), F1)
stream(V(-100, 272), V(-148, 272), F1)
stream(V(-148, 272), V(-148, 340), F1)
-- L2: east along the south side, then north through the narrow to the Moss Stair.
stream(V(-148, 356), V(84, 356), F2)
stream(V(84, 356), V(84, 414), F2)
task.wait()
-- L3: down the middle of the Moss Stair, then the Spring Pool (east) and Tangle Bend (west).
for _, s in STAIR do
	stream(V(84, s[1]), V(84, s[2]), s[3])
end
stream(V(84, 456), V(84, 480), -112)
pool(104, 474, 9, -112, 4)
stream(V(84, 480), V(96, 480), -112)
stream(V(84, 480), V(36, 480), -112)
-- L4 (the steps carried it down at z 480): west through Rootknot Deep, south into Still Water.
stream(V(20, 480), V(-4, 480), F4)
stream(V(-4, 480), V(-4, 456), F4)
stream(V(-4, 456), V(-28, 456), F4)
stream(V(-28, 456), V(-28, 444), F4)
pool(-32, 432, 9, F4, 8)
pool(-4, 414, 4, F4, 4) -- the flooded alcove
-- Out of Still Water west to L5's steps, across Green Bedrock, into the well.
stream(V(-44, 436), V(-60, 436), F4)
stream(V(-84, 436), V(-104, 436), F5)
stream(V(-104, 436), V(-104, 452), F5)
stream(V(-104, 452), V(-110, 452), F5)
-- The Old Well: a deep pool in the middle of the chamber.
pool(WELL.X, WELL.Z, 9, F5, 12)
-- Puddles along Puddle Walk.
for _, p in { { -50, 384, 3.5 }, { -30, 374, 4.5 }, { -12, 388, 3 }, { -2, 370, 4 } } do
	pool(p[1], p[2], p[3], F2, 4)
end
task.wait()

---------------------------------------------------------------- the ground on top

-- North of Cave 1's hill (its terrain ends at z 336), the rock mass is capped with earth and
-- grass up to y 0, so the hill has land behind it rather than a drop into the dark.
box(MASS_LO.X, MASS_HI.X, MASS_HI.Y, -4, 336, MASS_HI.Z, M.Rock)
box(MASS_LO.X, MASS_HI.X, -4, -2, 336, MASS_HI.Z, M.Ground)
box(MASS_LO.X, MASS_HI.X, -2, 0, 336, MASS_HI.Z, M.Grass)
task.wait()

---------------------------------------------------------------- pockets (a cracked wall goes in each way in)

-- { entry box x0, x1, z0, z1 }, { room x0, x1, z0, z1 }, floor, layer, shell limits. Each room
-- gets a 6-stud shell of solid rock first (short of the stream on the Lichen Wall side), so no
-- bulge of a hall nearby opens a second way in.
local POCKETS = {
	{ { -158, -149, 296, 308 }, { -172, -158, 295, 309 }, F1, 1 }, -- off the maze's west lane
	{ { 42, 54, 349, 353 }, { 40, 56, 338, 349 }, F2, 2, { z1 = 351 } }, -- the Lichen Wall's south side
	{ { 111, 118, 428, 440 }, { 118, 132, 427, 441 }, -104, 3 }, -- the Moss Stair's east wall
	{ { -38, -26, 404, 411 }, { -40, -24, 392, 404 }, F4, 4 }, -- Still Water's south wall
	{ { -126, -114, 404, 411 }, { -128, -112, 392, 404 }, F5, 5 }, -- Dark Loam's south wall
}
for _, p in POCKETS do
	local e, r = p[1], p[2]
	local sh = p[5] or {}
	box(r[1] - 6, r[2] + 6, p[3] - 4, p[3] + 18, r[3] - 6, sh.z1 or r[4] + 6, M.Rock)
	box(e[1], e[2], p[3], p[3] + 13, e[3], e[4], AIR) -- shows about 8 wide, 9 high
	box(e[1], e[2], p[3] - 4, p[3], e[3], e[4], M.Mud)
	hall(r[1], r[2], r[3], r[4], p[3], 10, M.Mud, false)
end
task.wait()

---------------------------------------------------------------- markers for later steps

local marks = Instance.new("Folder")
marks.Name = "CaveMarks"
marks.Parent = cave2
CollectionService:AddTag(marks, TAG)
local function mark(name, pos, attrs)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(2, 2, 2)
	p.CFrame = CFrame.new(pos)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	for k, v in attrs or {} do
		p:SetAttribute(k, v)
	end
	p.Parent = marks
	return p
end
mark("RootGate", Vector3.new(-14, -72, 259), { Cave = 2 })
mark("HollowRoot", Vector3.new(RC.X, F1, RC.Z), { Layer = 1 })
mark("Camp", Vector3.new(-14, F1, 316), { Layer = 1 })
mark("Spring", Vector3.new(8, F1, 329), { Layer = 1 })
mark("MazeStart", Vector3.new(-50, F1, 314), { Layer = 1 })
mark("MazeExit", Vector3.new(-136, F1, 336), { Layer = 1 })
mark("DrippingHall", Vector3.new(57, F1, 304), { Layer = 1 })
mark("GlowwormGrotto", Vector3.new(107, F1, 306), { Layer = 1 })
mark("FernHollow", Vector3.new(-118, F2, 380), { Layer = 2 })
mark("LightShaft", Vector3.new(-112, -49, 380), { Layer = 2 })
mark("PuddleWalk", Vector3.new(-26, F2, 380), { Layer = 2 })
mark("DuckPuddle", Vector3.new(-30, F2, 374), { Layer = 2 })
mark("LichenWall", Vector3.new(64, F2, 380), { Layer = 2 })
mark("MushroomNook", Vector3.new(-164, F2, 390), { Layer = 2 })
mark("RootCurtain", Vector3.new(101, F2, 372), { Layer = 2 })
mark("HiddenRoom1", Vector3.new(119, F2 + 6, 373), { Layer = 2, Size = Vector3.new(14, 12, 22) })
mark("MossStair", Vector3.new(82, -104, 434), { Layer = 3 })
mark("SpringPool", Vector3.new(104, -112, 474), { Layer = 3 })
mark("TangleBend", Vector3.new(62, -112, 474), { Layer = 3 })
mark("RootknotDeep", Vector3.new(7, F4, 458), { Layer = 4 })
mark("FungusBank", Vector3.new(-25, F4, 470), { Layer = 4 })
mark("StillWater", Vector3.new(-32, F4, 432), { Layer = 4 })
mark("EasterEggSpot", Vector3.new(-4, F4 + 1, 413), {
	EasterEggSpot = true,
	Cave = 2,
	Layer = 4,
	Note = "reserved easter-egg hiding spot (empty): the frog choir",
})
mark("GreenBedrock", Vector3.new(-84, F5, 431), { Layer = 5 })
mark("DarkLoam", Vector3.new(-121, F5, 420), { Layer = 5 })
mark("OldWell", WELL, { Layer = 5 })
mark("Cellar", Vector3.new(-165, F5 + 5, 460), { Layer = 5, Size = Vector3.new(14, 10, 20) })
mark("ExitLedge", Vector3.new(-23, F5, 504), { Layer = 5 })
for i, p in POCKETS do
	local e, r = p[1], p[2]
	mark("PocketRoom", Vector3.new((r[1] + r[2]) / 2, p[3], (r[3] + r[4]) / 2), {
		Layer = p[4],
		Index = i,
		Entry = Vector3.new((e[1] + e[2]) / 2, p[3], (e[3] + e[4]) / 2),
		EntrySize = Vector3.new(e[2] - e[1], 9, e[4] - e[3]),
	})
end

return "cave 2 terrain written"
