--!nocheck
-- Cave 3 rework (docs/caves/cave03-crystal-caverns.md, "REWORK 2026-12-10"): the terrain and walkable
-- structure of "Crystal Caverns, the Sleeping King" as a chain of natural caverns round one Great
-- Cavern. Run in Studio's Edit data model (Studio MCP execute_luau). Shape only: the rock, every
-- cavern and passage, the two bridge decks, invisible walls along every drop, the Area boxes and
-- marker parts in Cave3.CaveMarks. The King, props, gates and lights come from
-- build_cave3_world.luau; then build_exploration.luau and place_nodes.luau (both Cave 3 only).
--
-- x runs east, z north (away from Cave 2). Route, top to bottom (walking surfaces):
--   L1 -130  Cave 2's tunnel ends on a ledge on the Great Cavern's south rim; across a crack to the
--            east (the Chime Gate's grown bridge) is the mouth of Echo Hall, a long vaulted gallery
--            running north-east and north up the cavern's east side. The Shard Bridge crosses a
--            chasm from its middle to a rock spur on the Great Cavern's lip; the Prism Chamber is a
--            grotto in its east wall with the vault behind it; the camp is at its north end.
--   L2 -132..-165  The Glass Narrows, a twisting crack west along the north, into the Chime Gallery,
--            a tall cascading cavern in the west; Violet Hollow off its south end, the geode heart
--            behind a seam beyond.
--   L3 -174  A passage east onto the Great Cavern's south shelf, level with the King's lap: the
--            Mirror Pool, the Quartz Forest, the Singing Ledge spur.
--   L4 -196  East off the shelf into Refraction Deep, a tall narrow cavern under Echo Hall; the Halo
--            Cave off it; the Crystal Throat funnels north-west back down to the Great Cavern.
--   L5 -218  The Great Cavern's floor round the throne (the King sits against the north wall); the
--            Hum Chamber is hollowed into the rock behind and under the throne; the exit tunnel
--            winds north from it, down to Cave 4's tube at (-14, -256, 876).
-- Each layer's blocker stands in the passage out of the layer above (GateN marks).
--
-- The rock is written voxel by voxel (Terrain:WriteVoxels) from a density field: caverns are
-- ellipsoids and wandering tubes with noise on the walls, floors that rise into the walls and
-- ceilings that vary; rock shelves, spurs and the throne's back are solids cut back out of them.
-- Walls of the vault, the pockets and the passages at blockers have little or no noise, so a door
-- or a gate closes them. Everything is inside x -240..240, z 516..876, y -284..-56; Cave 2's
-- tunnel walls (x -24..-4, z 516..556) are carved exactly as before so its wall rocks stay put.
-- Invisible walls: every floor cell next to a drop of 8 studs or more gets a wall in the drop,
-- 28 tall (CanCollide, invisible), so nobody falls to a lower layer or climbs to a higher one.
-- Running it again rebuilds the same terrain and replaces what it built (tag Cave3Caverns).

local CollectionService = game:GetService("CollectionService")

local TAG = "Cave3Caverns"
local Terrain = workspace.Terrain
local cave3 = workspace.World.Caves.Cave3
local M = Enum.Material
local AIR = M.Air
local noise = math.noise
local sqrt, min, max, abs = math.sqrt, math.min, math.max, math.abs

local Y = { -130, -152, -174, -196, -218 }
local KING = Vector3.new(-10, Y[5], 712) -- the throne base's centre on the floor, facing -z

---------------------------------------------------------------- the shape

-- Tube nodes: { x, z, floor, radius, height, noise factor (default 1) }.
local TUBES = {
	{
		name = "Crack",
		wall = M.Glacier,
		floor = M.Glacier,
		A = 0.2,
		nodes = { { 4, 562, -174, 9, 78 }, { 42, 562, -174, 9, 78 } },
	},
	{
		name = "EchoHall",
		wall = M.Glacier,
		floor = M.Limestone,
		A = 0.3,
		nodes = {
			{ 60, 566, -130, 14, 40, 0.5 },
			{ 82, 574, -130, 18, 46 },
			{ 118, 592, -129, 20, 50 },
			{ 142, 630, -128, 20, 52 },
			{ 150, 680, -128, 21, 54 },
			{ 150, 730, -129, 20, 52 },
			{ 146, 775, -130, 18, 46 },
			{ 138, 805, -130, 16, 40 },
		},
	},
	{
		name = "PrismChamber",
		wall = M.Glacier,
		floor = M.Limestone,
		A = 0.2,
		nodes = { { 166, 722, -130, 11, 26 }, { 186, 722, -130, 14, 30 } },
	},
	{
		name = "VaultWay",
		wall = M.Glacier,
		floor = M.Limestone,
		A = 0,
		nodes = { { 198, 722, -130, 6.5, 15 }, { 210, 722, -130, 6.5, 15 } },
	},
	{
		name = "Vault",
		wall = M.Glacier,
		floor = M.Limestone,
		A = 0,
		nodes = { { 217, 722, -130, 9, 17 }, { 222, 722, -130, 9, 17 } },
	},
	{
		name = "ShardChasm",
		wall = M.Glacier,
		floor = M.Slate,
		A = 0.4,
		nodes = { { 88, 695, -165, 9, 58 }, { 126, 695, -165, 9, 58 } },
	},
	{
		name = "Pocket1Way",
		wall = M.Glacier,
		floor = M.Limestone,
		A = 0,
		nodes = { { 160, 770, -130, 6.5, 19 }, { 176, 768, -130, 6.5, 19 } },
	},
	{
		name = "Pocket1",
		wall = M.Glacier,
		floor = M.Limestone,
		A = 0,
		nodes = { { 184, 766, -130, 9, 20 }, { 188, 766, -130, 9, 20 } },
	},
	{
		name = "Narrows",
		wall = M.Glacier,
		floor = M.Slate,
		A = 0.25,
		nodes = {
			{ 128, 812, -130, 12, 24, 0.4 },
			{ 108, 822, -131, 10.5, 22, 0.25 },
			{ 82, 828, -136, 9.5, 27 },
			{ 52, 822, -141, 9.5, 27 },
			{ 22, 832, -146, 9, 27 },
			{ -8, 826, -150, 9, 27 },
			{ -40, 834, -152, 9, 27 },
			{ -75, 826, -152, 10, 26 },
			{ -110, 818, -151, 12, 26 },
			{ -140, 812, -150, 16, 34 },
		},
	},
	{
		name = "ChimeGallery",
		wall = M.Limestone,
		floor = M.Salt,
		A = 0.32,
		nodes = {
			{ -150, 808, -150, 20, 40 },
			{ -178, 785, -152, 26, 50 },
			{ -190, 745, -155, 28, 56 },
			{ -186, 700, -158, 28, 56 },
			{ -177, 664, -162, 22, 46 },
			{ -172, 640, -164, 16, 34, 0.5 },
		},
	},
	{
		name = "VioletHollow",
		wall = M.Slate,
		floor = M.Slate,
		A = 0.3,
		nodes = { { -182, 642, -164, 11, 24 }, { -200, 615, -165, 16, 30 }, { -203, 595, -165, 14, 28 } },
	},
	{
		name = "GeodeWay",
		wall = M.Slate,
		floor = M.Slate,
		A = 0,
		nodes = { { -202, 594, -165, 7.5, 19 }, { -200, 585, -165, 7.5, 19 }, { -198, 573, -165, 7, 19 } },
	},
	{
		name = "GeodeHeart",
		wall = M.Slate,
		floor = M.Slate,
		A = 0,
		nodes = { { -196, 561, -165, 10, 22 }, { -194, 555, -165, 10, 22 } },
	},
	{
		name = "ToShelf",
		wall = M.Slate,
		floor = M.Slate,
		A = 0.2,
		nodes = {
			{ -170, 636, -164, 13, 26, 0.15 },
			{ -158, 628, -165, 12, 25, 0.1 },
			{ -145, 625, -168, 11, 24, 0.1 },
			{ -133, 629, -171, 11.5, 24, 0.2 },
			{ -122, 636, -174, 11, 26 },
		},
	},
	{
		name = "Pocket3Way",
		wall = M.Slate,
		floor = M.Glacier,
		A = 0,
		nodes = { { -80, 600, -174, 6.5, 19 }, { -82, 586, -174, 6.5, 19 } },
	},
	{
		name = "Pocket3",
		wall = M.Slate,
		floor = M.Glacier,
		A = 0,
		nodes = { { -84, 574, -174, 9, 20 }, { -85, 569, -174, 9, 20 } },
	},
	{
		name = "ToRefraction",
		wall = M.Basalt,
		floor = M.Slate,
		A = 0.2,
		nodes = {
			{ 46, 604, -174, 14, 34, 0.15 },
			{ 75, 608, -175, 13, 34, 0.15 },
			{ 100, 600, -178, 10, 24, 0.2 },
			{ 120, 590, -186, 10, 24, 0.4 },
			{ 140, 580, -194, 12, 28 },
		},
	},
	{
		name = "RefractionDeep",
		wall = M.Basalt,
		floor = M.Glacier,
		A = 0.3,
		nodes = {
			{ 165, 545, -197, 15, 44 },
			{ 158, 575, -196, 17, 46 },
			{ 150, 610, -196, 16, 44 },
			{ 140, 630, -198, 14, 38 },
		},
	},
	{
		name = "HaloCave",
		wall = M.Glacier,
		floor = M.Glacier,
		A = 0.2,
		nodes = { { 166, 615, -196, 8, 20 }, { 186, 625, -196, 13, 30 } },
	},
	{
		name = "Pocket4Way",
		wall = M.Basalt,
		floor = M.Glacier,
		A = 0,
		nodes = { { 176, 552, -197, 6.5, 19 }, { 188, 550, -197, 6.5, 19 } },
	},
	{
		name = "Pocket4",
		wall = M.Basalt,
		floor = M.Glacier,
		A = 0,
		nodes = { { 196, 548, -197, 9, 20 }, { 200, 548, -197, 9, 20 } },
	},
	{
		name = "CrystalThroat",
		wall = M.Basalt,
		floor = M.Basalt,
		A = 0.12,
		nodes = {
			{ 140, 630, -198, 13, 32 },
			{ 128, 645, -204.2, 11, 28 },
			{ 114, 655, -209.8, 10, 25, 0.2 },
			{ 104, 659, -213.3, 9.5, 24, 0.15 },
			{ 90, 662, -218, 10, 25, 0.2 },
		},
	},
	{
		name = "HumRampWest",
		wall = M.Slate,
		floor = M.Basalt,
		A = 0.2,
		nodes = { { -72, 726, -219, 16, 28 }, { -62, 768, -227, 16, 26 }, { -42, 784, -228, 14, 24 } },
	},
	{
		name = "HumRampEast",
		wall = M.Slate,
		floor = M.Basalt,
		A = 0.2,
		nodes = { { 52, 726, -219, 16, 28 }, { 42, 768, -227, 16, 26 }, { 22, 784, -228, 14, 24 } },
	},
	{
		name = "ExitTunnel",
		wall = M.Basalt,
		floor = M.CrackedLava,
		A = 0.2,
		nodes = {
			{ -10, 812, -228, 14, 26, 0.1 },
			{ -40, 830, -232, 12, 27, 0.15 },
			{ -55, 852, -240, 12, 27 },
			{ -40, 866, -249, 10, 22, 0.5 },
			{ -20, 871, -256, 10, 22, 0.2 },
			{ -14, 880, -258, 10, 22, 0 },
		},
	},
	{
		name = "Pocket5Way",
		wall = M.Slate,
		floor = M.Basalt,
		A = 0,
		nodes = { { -104, 700, -218, 6.5, 19 }, { -118, 702, -218, 6.5, 19 } },
	},
	{
		name = "Pocket5",
		wall = M.Slate,
		floor = M.Basalt,
		A = 0,
		nodes = { { -126, 704, -218, 9, 20 }, { -130, 704, -218, 9, 20 } },
	},
}

-- The Great Cavern and the Hum Chamber: ellipsoids (centre, radii), cut flat at `floor`.
local BLOBS = {
	{
		name = "Great",
		c = Vector3.new(-10, -170, 690),
		r = Vector3.new(110, 100, 75),
		floor = Y[5],
		wall = M.Slate,
		floorMat = M.Basalt,
		A = 0.2,
	},
	{
		name = "GreatWest",
		c = Vector3.new(-65, -175, 648),
		r = Vector3.new(60, 90, 55),
		floor = Y[5],
		wall = M.Slate,
		floorMat = M.Basalt,
		A = 0.2,
	},
	{
		name = "GreatEast",
		c = Vector3.new(45, -175, 660),
		r = Vector3.new(55, 90, 55),
		floor = Y[5],
		wall = M.Slate,
		floorMat = M.Basalt,
		A = 0.12,
	},
	{
		name = "GreatSouth",
		c = Vector3.new(-14, -150, 600),
		r = Vector3.new(44, 40, 32),
		floor = -190,
		wall = M.Glacier,
		floorMat = M.Slate,
		A = 0.15,
	},
	{
		name = "GreatNorthWest",
		c = Vector3.new(-80, -160, 728),
		r = Vector3.new(45, 70, 35),
		floor = Y[5],
		wall = M.Slate,
		floorMat = M.Basalt,
		A = 0.2,
	},
	{ name = "GreatVault", c = Vector3.new(-20, -110, 690), r = Vector3.new(70, 45, 55), wall = M.Glacier, A = 0.25 },
	{
		name = "Hum",
		c = Vector3.new(-10, -210, 790),
		r = Vector3.new(40, 24, 38),
		floor = -228,
		wall = M.Basalt,
		floorMat = M.CrackedLava,
		A = 0.15,
	},
}

-- Solids cut back out of the caverns: polylines { x, z, half-width }, from `bot` to `top`, with 2D
-- noise on the width only (their sides stay vertical, so nobody climbs them).
local SOLIDS = {
	-- The south shelf (L3), level with the King's lap.
	{
		name = "Shelf",
		mat = M.Glacier,
		bot = -300,
		top = Y[3],
		A = 0.06,
		nodes = {
			{ -125, 645, 22 },
			{ -100, 622, 24 },
			{ -60, 605, 30 },
			{ -10, 598, 38 },
			{ 35, 600, 34 },
			{ 70, 610, 22 },
		},
	},
	{
		name = "ShelfSouth",
		mat = M.Glacier,
		bot = -300,
		top = Y[3],
		A = 0,
		nodes = { { -40, 566, 14 }, { 66, 572, 14 } },
	},
	-- The Singing Ledge, a spur off the shelf toward the King's hands.
	{
		name = "SingingLedge",
		mat = M.Glacier,
		bot = -300,
		top = Y[3],
		A = 0.05,
		nodes = { { 46, 612, 11 }, { 54, 642, 10 } },
	},
	-- The Shard Bridge's far end: a rock spur on the Great Cavern's east lip, from the floor up.
	{ name = "ShardSpur", mat = M.Slate, bot = -300, top = Y[1], A = 0.05, nodes = { { 70, 693, 9 }, { 74, 697, 9 } } },
	-- The rock the throne is carved from, over the Hum Chamber.
	{
		name = "ThroneRock",
		mat = M.Slate,
		bot = -196,
		top = -96,
		A = 0.1,
		nodes = { { -26, 760, 20 }, { 6, 760, 20 } },
	},
	-- The King does not collide: a rock rim 14 tall all round his throne keeps everyone out of
	-- him (the Hum Chamber opens under the throne's rock behind him). Crystals dress it.
	{
		name = "ThroneRim",
		mat = M.Slate,
		bot = -232,
		top = Y[5] + 14,
		A = 0.08,
		nodes = { { -51, 751, 3.5 }, { -51, 666, 3.5 }, { 31, 666, 3.5 }, { 31, 751, 3.5 }, { -51, 751, 3.5 } },
	},
}

-- Exact boxes, applied after the field: Cave 2's tunnel as it was, the ledge, the mouth of Echo
-- Hall across the crack, and the join to Cave 4's tube.
local function box(x0, x1, y0, y1, z0, z1, mat)
	Terrain:FillBlock(
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Vector3.new(abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)),
		mat
	)
end
local function exactBoxes()
	box(-28, 0, -300, -132, 516, 578, M.Slate) -- the ledge, a column standing up from the shelf
	box(-24, -4, -132, -110, 516, 572, AIR) -- Cave 2's tunnel, on to the ledge's end
	box(-26, -2, -132, -104, 552, 578, AIR) -- the ledge
	box(46, 62, -300, -132, 548, 584, M.Slate) -- the mouth of Echo Hall
	box(-2, 50, -130, -110, 554, 570, AIR) -- clear room over the grown bridge (the crack's walls lean in)
	box(-24, -4, -260, -232, 868, 876, AIR) -- the end of the exit tunnel, Cave 4's tube's size
	box(-24, -4, -268, -260, 868, 876, M.Basalt)
end

-- The two bridge decks (their tiles and the grown bridge are props over these).
local DECKS = {
	{ name = "ChimeBridgeDeck", x0 = -2, x1 = 50, z0 = 552, z1 = 572, top = Y[1] },
	{ name = "ShardBridgeDeck", x0 = 80, x1 = 138, z0 = 689, z1 = 701, top = Y[1] },
}

-- Area boxes { holder layer, x0, x1, z0, z1, y0, y1 }: no two layers' boxes share standing room.
local AREAS = {
	{ 1, -1, 62, 548, 580, -138, -100 },
	{ 1, 30, 236, 548, 790, -138, -74 },
	{ 1, 108, 236, 790, 836, -138, -96 },
	{ 2, -150, 108, 800, 852, -160, -118 },
	{ 2, -232, -150, 650, 836, -172, -100 },
	{ 2, -232, -145, 536, 650, -172, -120 },
	{ 3, -145, 100, 548, 672, -180, -140 },
	{ 4, 100, 236, 520, 640, -216, -148 },
	{ 4, 104, 236, 640, 675, -224, -148 },
	{ 5, -142, 104, 590, 760, -236, -180 },
	{ 5, -70, 40, 740, 876, -262, -196 },
}
-- Fast Travel spots just past each blocker { layer, x, z, floor }.
local FAST = { { 2, 86, 827, -135 }, { 3, -128, 632, -173 }, { 4, 128, 586, -190 }, { 5, 82, 664, -218 } }

-- Blockers: the gate stands at node b of tube a (facing down the passage, toward node b + 1).
local GATES = {
	{ layer = 2, tube = "Narrows", node = 2 },
	{ layer = 3, tube = "ToShelf", node = 3 },
	{ layer = 4, tube = "ToRefraction", node = 3 },
	{ layer = 5, tube = "CrystalThroat", node = 4 },
}

---------------------------------------------------------------- the field

local function lerp(a, b, t)
	return a + (b - a) * t
end

-- Prepare tubes: segments with bounds.
local tubeByName = {}
for i, t in TUBES do
	t.seed = i * 7.31
	tubeByName[t.name] = t
	local lo, hi = Vector3.one * 1e9, -Vector3.one * 1e9
	for _, n in t.nodes do
		local reach = n[4] * (1 + t.A * 0.8) + 4
		lo = lo:Min(Vector3.new(n[1] - reach, n[3] - n[4] * 0.6 - 6, n[2] - reach))
		hi = hi:Max(Vector3.new(n[1] + reach, n[3] + n[5] * 1.3 + 6, n[2] + reach))
	end
	t.lo, t.hi = lo, hi
end
for _, b in BLOBS do
	local reach = b.r * (1 + b.A) + Vector3.one * 6
	b.lo, b.hi = b.c - reach, b.c + reach
	b.seed = b.c.X * 0.013
end
for _, s in SOLIDS do
	local lo, hi = Vector3.new(1e9, s.bot, 1e9), Vector3.new(-1e9, s.top + 4, -1e9)
	for _, n in s.nodes do
		lo = Vector3.new(min(lo.X, n[1] - n[3] * 1.3 - 4), s.bot, min(lo.Z, n[2] - n[3] * 1.3 - 4))
		hi = Vector3.new(max(hi.X, n[1] + n[3] * 1.3 + 4), s.top + 4, max(hi.Z, n[2] + n[3] * 1.3 + 4))
	end
	s.lo, s.hi = lo, hi
end

-- Nearest point on a polyline (x, z): distance and the interpolated node values.
local function nearest(nodes, x, z)
	local bestD, bi, bt = 1e9, 1, 0
	for i = 1, #nodes - 1 do
		local a, b = nodes[i], nodes[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len2 = dx * dx + dz * dz
		local t = if len2 > 0 then ((x - a[1]) * dx + (z - a[2]) * dz) / len2 else 0
		t = if t < 0 then 0 elseif t > 1 then 1 else t
		local px, pz = a[1] + dx * t - x, a[2] + dz * t - z
		local d = px * px + pz * pz
		if d < bestD then
			bestD, bi, bt = d, i, t
		end
	end
	return sqrt(bestD), nodes[bi], nodes[bi + 1], bt
end

local function inBox(o, x, y, z)
	return x >= o.lo.X and x <= o.hi.X and y >= o.lo.Y and y <= o.hi.Y and z >= o.lo.Z and z <= o.hi.Z
end

-- Air depth of a tube at a point (positive inside), and its nominal floor there.
local function tubeAir(t, x, y, z)
	local d, a, b, s = nearest(t.nodes, x, z)
	local f = lerp(a[3], b[3], s)
	local r = lerp(a[4], b[4], s)
	local h = lerp(a[5], b[5], s)
	local nf = lerp(a[6] or 1, b[6] or 1, s)
	local A = t.A * nf
	local rn = r * (1 + A * noise(x / 18 + t.seed, y / 14, z / 18))
	local q = min(d / rn, 1)
	local rise = if q > 0.72 then ((q - 0.72) / 0.28) ^ 2 * 0.5 * r else 0
	local fl = f + 1.1 * nf * noise(x / 26, 7.3 + t.seed, z / 26) + rise
	local cy = f + h * (sqrt(max(0, 1 - q * q)) * 0.9 + 0.1) * (1 + 0.18 * nf * noise(x / 22, 3.1 + t.seed, z / 22))
	return min(rn - d, y - fl, cy - y), f
end

local function blobAir(b, x, y, z)
	local nn = 1 + b.A * noise(x / 24 + b.seed, y / 20, z / 24)
	local cap = min(1, 30 / b.r.X) -- big blobs bulge by at most a few studs
	nn = 1 + (nn - 1) * cap
	local Rx, Ry, Rz = b.r.X * nn, b.r.Y * nn, b.r.Z * nn
	local ux, uy, uz = (x - b.c.X) / Rx, (y - b.c.Y) / Ry, (z - b.c.Z) / Rz
	local e = sqrt(ux * ux + uy * uy + uz * uz)
	local a
	if e < 1e-4 then
		a = min(Rx, Ry, Rz)
	else
		local g = sqrt((ux / Rx) ^ 2 + (uy / Ry) ^ 2 + (uz / Rz) ^ 2) / e
		a = (1 - e) / g
	end
	if b.floor then
		a = min(a, y - (b.floor + 1.1 * noise(x / 30, 11.7, z / 30)))
	end
	return a, b.floor
end

local function solidDepth(s, x, y, z)
	local d, a, b, t = nearest(s.nodes, x, z)
	local w = lerp(a[3], b[3], t) * (1 + s.A * noise(x / 16, 5.5, z / 16))
	return min(w - d, s.top - y, y - s.bot)
end

-- (air depth, material if solid) at a point.
local function field(x, y, z)
	local best, owner, ownerFloor, isBlob = -1e9, nil, nil, false
	for _, t in TUBES do
		if inBox(t, x, y, z) then
			local a, f = tubeAir(t, x, y, z)
			if a > best then
				best, owner, ownerFloor, isBlob = a, t, f, false
			end
		end
	end
	for _, b in BLOBS do
		if inBox(b, x, y, z) then
			local a, f = blobAir(b, x, y, z)
			if a > best then
				best, owner, ownerFloor, isBlob = a, b, f, true
			end
		end
	end
	local solidMat = nil
	for _, s in SOLIDS do
		if inBox(s, x, y, z) then
			local sd = solidDepth(s, x, y, z)
			if -sd < best then
				best = -sd
				solidMat = if s.top - y < 7 then s.mat else M.Slate
			end
		end
	end
	if best > 0 then
		return best, AIR
	end
	if solidMat then
		return best, solidMat
	end
	if not owner or best < -9 then
		return best, M.Slate
	end
	if ownerFloor and y < ownerFloor + 1 and y > ownerFloor - 9 then
		return best, if isBlob then owner.floorMat else owner.floor
	end
	local wall = owner.wall
	if wall == M.Slate and noise(x / 14, y / 11, z / 14) > 0.32 then
		wall = M.Glacier -- crystal veins through the dark rock
	end
	return best, wall
end

---------------------------------------------------------------- clear an earlier run (and the old cathedral)

for _, old in CollectionService:GetTagged(TAG) do
	if old.Parent then
		old:Destroy()
	end
end
-- The first build (the ring cathedral): its structure, marks and dressing go; Layer folders,
-- their NodeSpawns and Pockets stay (build_exploration and place_nodes reposition them).
for _, name in { "Structure", "CaveMarks", "Dressing", "KingStatue", "Gate", "Journal" } do
	for _, c in cave3:GetChildren() do
		if c.Name == name then
			c:Destroy()
		end
	end
end
for _, holder in
	{
		cave3,
		cave3:FindFirstChild("Layer2"),
		cave3:FindFirstChild("Layer3"),
		cave3:FindFirstChild("Layer4"),
		cave3:FindFirstChild("Layer5"),
	}
do
	for _, c in if holder then holder:GetChildren() else {} do
		if (c.Name == "Area" or c.Name == "Gate") and c:IsA("BasePart") then
			c:Destroy()
		end
	end
end
for l = 1, 5 do
	if not cave3:FindFirstChild(`Layer{l}`) then
		local f = Instance.new("Folder")
		f.Name = `Layer{l}`
		f.Parent = cave3
	end
end

local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
		CollectionService:AddTag(f, TAG)
	end
	return f
end
local function part(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.Slate
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = parent
	return p
end

---------------------------------------------------------------- write the rock

local X0, X1, Y0, Y1, Z0, Z1 = -240, 240, -284, -56, 516, 876
local NX, NY, NZ = (X1 - X0) / 4, (Y1 - Y0) / 4, (Z1 - Z0) / 4
local solid = buffer.create(NX * NY * NZ) -- 1 where the field is rock (for the edge walls)
local function idx(i, j, k)
	return ((k - 1) * NY + (j - 1)) * NX + (i - 1)
end

local CHUNK = 4
local k0 = 1
while k0 <= NZ do
	local k1 = min(NZ, k0 + CHUNK - 1)
	local mats, occs = {}, {}
	for i = 1, NX do
		local mi, oi = {}, {}
		mats[i], occs[i] = mi, oi
		local x = X0 + (i - 0.5) * 4
		for j = 1, NY do
			local mj, oj = {}, {}
			mi[j], oi[j] = mj, oj
			local y = Y0 + (j - 0.5) * 4
			for k = k0, k1 do
				local z = Z0 + (k - 0.5) * 4
				local a, mat = field(x, y, z)
				local occ = 0.5 - a / 4
				occ = if occ < 0 then 0 elseif occ > 1 then 1 else occ
				local kk = k - k0 + 1
				if occ <= 0 then
					mj[kk], oj[kk] = AIR, 0
				else
					mj[kk], oj[kk] = mat, occ
				end
				if occ >= 0.5 then
					buffer.writeu8(solid, idx(i, j, k), 1)
				end
			end
		end
	end
	local region = Region3.new(Vector3.new(X0, Y0, Z0 + (k0 - 1) * 4), Vector3.new(X1, Y1, Z0 + k1 * 4))
	Terrain:WriteVoxels(region, 4, mats, occs)
	k0 = k1 + 1
	task.wait()
end
exactBoxes()
-- Mirror the exact boxes into the solid grid (the ledge, the mouth, Cave 2's tunnel, the exit).
local function gridBox(x0, x1, y0, y1, z0, z1, v)
	for i = 1, NX do
		local x = X0 + (i - 0.5) * 4
		if x > x0 and x < x1 then
			for j = 1, NY do
				local y = Y0 + (j - 0.5) * 4
				if y > y0 and y < y1 then
					for k = 1, NZ do
						local z = Z0 + (k - 0.5) * 4
						if z > z0 and z < z1 then
							buffer.writeu8(solid, idx(i, j, k), v)
						end
					end
				end
			end
		end
	end
end
gridBox(-28, 0, -300, -132, 516, 578, 1)
gridBox(-24, -4, -132, -110, 516, 572, 0)
gridBox(-26, -2, -132, -104, 552, 578, 0)
gridBox(46, 62, -300, -132, 548, 584, 1)
gridBox(-24, -4, -260, -232, 868, 876, 0)
gridBox(-24, -4, -260, -256, 866, 876, 1) -- the exit floor part
task.wait()

---------------------------------------------------------------- structure: decks, Areas, walls

local structure = folder(cave3, "Structure")
local floors = folder(structure, "Floors")
local railings = folder(structure, "Railings")
for _, d in DECKS do
	part(
		floors,
		d.name,
		Vector3.new(d.x1 - d.x0, 1, d.z1 - d.z0),
		CFrame.new((d.x0 + d.x1) / 2, d.top - 0.5, (d.z0 + d.z1) / 2),
		Color3.fromRGB(200, 215, 255),
		M.Glass,
		{
			Transparency = 1,
			CastShadow = false,
		}
	)
	gridBox(d.x0 - 2.5, d.x1 + 2.5, d.top - 8, d.top, d.z0 + 1, d.z1 - 1, 1) -- the deck is floor for the edge scan
end
-- The join to Cave 4's tube: a floor part level with its TubeFloor.
part(floors, "ExitFloor", Vector3.new(20, 4, 10), CFrame.new(-14, -258, 871), Color3.fromRGB(96, 52, 44), M.Slate)
local holders = { cave3, cave3.Layer2, cave3.Layer3, cave3.Layer4, cave3.Layer5 }
local function ghost(parent, name, size, cf)
	local p = part(parent, name, size, cf, Color3.new(1, 1, 1), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	CollectionService:AddTag(p, TAG)
	return p
end
for _, a in AREAS do
	ghost(
		holders[a[1]],
		"Area",
		Vector3.new(a[3] - a[2], a[7] - a[6], a[5] - a[4]),
		CFrame.new((a[2] + a[3]) / 2, (a[6] + a[7]) / 2, (a[4] + a[5]) / 2)
	)
end
for _, f in FAST do
	local a = ghost(holders[f[1]], "Area", Vector3.new(12, 12, 12), CFrame.new(f[2], f[4] + 5, f[3]))
	a:SetAttribute("FastTravel", true)
end

-- Invisible walls: a floor cell (rock with two open cells above it) inside an Area (or on Cave 2's
-- ledge) whose neighbour has no rock at that height or the three cells under it (a drop of 16 or
-- more: every drop to another layer) gets a wall in the neighbour. Bridge decks get none on top.
local SCAN = {}
for _, a in AREAS do
	table.insert(SCAN, { a[2], a[3], a[4], a[5], a[6] - 6, a[7] })
end
table.insert(SCAN, { -30, 2, 540, 580, -140, -110 }) -- Cave 2's side of the Chime Gate
local function isSolid(i, j, k)
	if i < 1 or i > NX or j < 1 or j > NY or k < 1 or k > NZ then
		return true
	end
	return buffer.readu8(solid, idx(i, j, k)) == 1
end
local walls = {} -- key -> { i, k, topY }
local function inScan(x, y, z)
	for _, s in SCAN do
		if x >= s[1] and x <= s[2] and z >= s[3] and z <= s[4] and y >= s[5] and y <= s[6] then
			return true
		end
	end
	return false
end
local function layerOf(x, y, z)
	for _, ar in AREAS do
		if x >= ar[2] and x <= ar[3] and z >= ar[4] and z <= ar[5] and y >= ar[6] and y <= ar[7] then
			return ar[1]
		end
	end
	return 0
end
-- No wall stands on a bridge deck's walking room (a wall for a floor far below would reach up
-- through it); the decks' own sides get theirs from the deck's grid cells.
local function onDeck(x, z, top)
	for _, d in DECKS do
		if
			x > d.x0 - 2
			and x < d.x1 + 2
			and z > d.z0 + 1
			and z < d.z1 - 1
			and top + 22 > d.top
			and top - 6 < d.top + 8
		then
			return true
		end
	end
	return false
end
for k = 1, NZ do
	local z = Z0 + (k - 0.5) * 4
	for i = 1, NX do
		local x = X0 + (i - 0.5) * 4
		for j = 1, NY - 2 do
			if isSolid(i, j, k) and not isSolid(i, j + 1, k) and not isSolid(i, j + 2, k) then
				local top = Y0 + j * 4
				if inScan(x, top + 2, z) then
					for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						local ni, nk = i + d[1], k + d[2]
						if
							not isSolid(ni, j + 1, nk)
							and not isSolid(ni, j + 2, nk)
							and not isSolid(ni, j, nk)
							and not isSolid(ni, j - 1, nk)
							and not isSolid(ni, j - 2, nk)
							and not isSolid(ni, j - 3, nk)
						then
							local key = ni * 100000 + nk
							local w = walls[key]
							if onDeck(X0 + (ni - 0.5) * 4, Z0 + (nk - 0.5) * 4, top) then
								continue
							end
							-- A drop onto a floor of the same layer within 28 (a step off a steep wall
							-- face onto the floor below) gets no wall: the wall would hang over that
							-- floor and close it off.
							local nx, nz = X0 + (ni - 0.5) * 4, Z0 + (nk - 0.5) * 4
							local landing
							for jj = j - 4, math.max(1, j - 7), -1 do
								if isSolid(ni, jj, nk) then
									landing = Y0 + jj * 4
									break
								end
							end
							if landing and layerOf(nx, landing + 3, nz) == layerOf(x, top + 3, z) then
								continue
							end
							if not w or w[3] < top then
								walls[key] = { ni, nk, top }
							end
						end
					end
				end
			end
		end
	end
	if k % 10 == 0 then
		task.wait()
	end
end
-- Merge runs along x (same row, same top) into one part each.
local rows = {}
for _, w in walls do
	local key = `{w[2]}:{w[3]}`
	rows[key] = rows[key] or {}
	table.insert(rows[key], w[1])
end
local wallCount = 0
for key, list in rows do
	local kStr, topStr = string.match(key, "^(-?%d+):(-?[%d%.]+)$")
	local k, top = tonumber(kStr), tonumber(topStr)
	table.sort(list)
	local s = 1
	while s <= #list do
		local e = s
		while e < #list and list[e + 1] == list[e] + 1 do
			e += 1
		end
		local xa, xb = X0 + (list[s] - 1) * 4, X0 + list[e] * 4
		local z = Z0 + (k - 0.5) * 4
		local y0, y1 = top - 6, top + 22
		local p = part(
			railings,
			"EdgeWall",
			Vector3.new(xb - xa, y1 - y0, 4),
			CFrame.new((xa + xb) / 2, (y0 + y1) / 2, z),
			Color3.new(1, 1, 1),
			M.SmoothPlastic,
			{
				Transparency = 1,
				CastShadow = false,
			}
		)
		p:SetAttribute("Top", top)
		wallCount += 1
		s = e + 1
	end
end
task.wait()

---------------------------------------------------------------- marks

local marks = folder(cave3, "CaveMarks")
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { Terrain, floors }
-- The walking surface under (x, z), searching down from `y` + 12.
local function ground(x, z, y)
	local r = workspace:Raycast(Vector3.new(x, y + 12, z), Vector3.new(0, -30, 0), rayParams)
	return if r then r.Position.Y else y
end
local function mark(name, x, z, y, attrs, look)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(2, 2, 2)
	local at = Vector3.new(x, ground(x, z, y), z)
	p.CFrame = if look then CFrame.lookAt(at, at + look) else CFrame.new(at)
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

mark("King", KING.X, KING.Z, Y[5], { Note = "KingStatue pivot: centre of the throne base on the floor, facing -z" })
mark("Ledge", -14, 566, Y[1], { Layer = 1 })
mark("ChimeGate", -1, 562, Y[1], { Layer = 1 }, Vector3.xAxis)
mark("BridgeEnd", 47, 562, Y[1], { Layer = 1 })
mark("Camp", 140, 792, Y[1], { Layer = 1 })
mark("ShardStart", 136, 695, Y[1], { Layer = 1 })
mark("ShardFinish", 72, 695, Y[1], { Layer = 1 })
mark("PrismChamber", 182, 722, Y[1], { Layer = 1, Size = Vector3.new(30, 18, 26) }, Vector3.xAxis)
mark("VaultDoorway", 206, 722, Y[1], { Layer = 1 }, Vector3.xAxis)
mark("Vault", 219, 722, Y[1], { Layer = 1, Size = Vector3.new(20, 16, 16) }, Vector3.xAxis)
mark("VioletHollow", -200, 612, Y[2], { Layer = 2, Size = Vector3.new(32, 16, 40) })
mark("GeodeEntry", -199, 580, Y[2], { Layer = 2 }, Vector3.new(0.15, 0, -1))
mark("GeodeHeart", -195, 558, Y[2], { Layer = 2, Size = Vector3.new(20, 16, 22) })
mark("Workshop", -205, 735, Y[2], { Layer = 2 }, Vector3.xAxis)
mark("BasinCentre", -14, 614, Y[3], { Layer = 3 })
mark("SingingLedge", 54, 642, Y[3], { Layer = 3 })
mark("QuartzForest", -92, 620, Y[3], { Layer = 3 })
mark("HaloCave", 188, 625, Y[4], { Layer = 4, Size = Vector3.new(26, 16, 26) })
mark("CrystalThroat", 124, 647, Y[4], { Layer = 4, Size = Vector3.new(40, 16, 26) })
mark("HumChamber", -10, 790, -228, { Layer = 5 })
mark("ExitStart", -40, 830, -232, { Layer = 5 })
mark("ExitEnd", -14, 874, -256, { Layer = 5 })
mark("EasterEggSpot", -29, 606, Y[3], {
	EasterEggSpot = true,
	Cave = 3,
	Layer = 3,
	Note = "reserved easter-egg hiding spot (empty): the crown reflection, at the Mirror Pool's edge",
})
-- Blockers: position and the way down the passage.
for _, g in GATES do
	local t = tubeByName[g.tube]
	local a, b = t.nodes[g.node], t.nodes[g.node + 1]
	local dir = Vector3.new(b[1] - a[1], 0, b[2] - a[2]).Unit
	mark("Gate", a[1], a[2], a[3], { Layer = g.layer, Radius = a[4], Height = a[5] }, dir)
end
-- Pockets: the room's centre, the way in (on the floor) and the direction into the room.
local POCKETS = {
	{ 1, "Pocket1Way", "Pocket1" },
	{ 2, "GeodeWay", "GeodeHeart" },
	{ 3, "Pocket3Way", "Pocket3" },
	{ 4, "Pocket4Way", "Pocket4" },
	{ 5, "Pocket5Way", "Pocket5" },
}
for _, p in POCKETS do
	local way, room = tubeByName[p[2]], tubeByName[p[3]]
	local w0, w1 = way.nodes[1], way.nodes[2]
	local dir = Vector3.new(w1[1] - w0[1], 0, w1[2] - w0[2]).Unit
	local e = Vector3.new(lerp(w0[1], w1[1], 0.55), 0, lerp(w0[2], w1[2], 0.55))
	local c = room.nodes[1]
	local m = mark(
		"PocketRoom",
		(c[1] + room.nodes[2][1]) / 2,
		(c[2] + room.nodes[2][2]) / 2,
		c[3],
		{ Layer = p[1], Index = p[1] }
	)
	m:SetAttribute("Entry", Vector3.new(e.X, ground(e.X, e.Z, w0[3]), e.Z))
	m:SetAttribute("EntrySize", Vector3.new(w0[4] * 2 + 2, 9, 4))
	m:SetAttribute("Dir", dir)
end
-- Zones { index, x0, x1, z0, z1, floor }; the first box of each zone is its teleport shrine.
local ZONES = {
	{ 1, 128, 162, 745, 785, Y[1] },
	{ 1, 96, 140, 580, 640, Y[1] },
	{ 1, 48, 96, 552, 590, Y[1] },
	{ 2, 136, 164, 665, 735, Y[1] },
	{ 2, 64, 138, 686, 704, Y[1] },
	{ 3, 160, 202, 710, 734, Y[1] },
	{ 4, -205, -160, 690, 800, Y[2] },
	{ 4, -170, -140, 795, 825, Y[2] },
	{ 5, -40, 100, 812, 842, Y[2] },
	{ 5, -140, -40, 808, 842, Y[2] },
	{ 6, -215, -186, 590, 632, Y[2] },
	{ 6, -196, -160, 632, 690, Y[2] },
	{ 7, -40, 15, 596, 634, Y[3] },
	{ 8, -110, -40, 600, 650, Y[3] },
	{ 8, -140, -110, 622, 660, Y[3] },
	{ 9, 40, 66, 610, 650, Y[3] },
	{ 9, 15, 98, 586, 612, Y[3] },
	{ 10, 145, 172, 560, 600, Y[4] },
	{ 10, 112, 150, 575, 600, Y[4] },
	{ 10, 140, 168, 530, 560, Y[4] },
	{ 11, 175, 199, 614, 638, Y[4] },
	{ 12, 116, 140, 628, 660, Y[4] },
	{ 12, 104, 116, 648, 668, Y[4] },
	{ 13, 30, 90, 650, 685, Y[5] },
	{ 13, -100, -50, 640, 730, Y[5] },
	{ 14, -45, 25, 640, 690, Y[5] },
	{ 14, 25, 60, 690, 750, Y[5] },
	{ 14, -80, -45, 690, 750, Y[5] },
	{ 15, -30, 15, 775, 812, -228 },
	{ 15, -62, -20, 818, 872, -240 },
}
for _, z in ZONES do
	local cx, cz = (z[2] + z[3]) / 2, (z[4] + z[5]) / 2
	local m = mark("Zone", cx, cz, z[6], { Index = z[1], Size = Vector3.new(z[3] - z[2], 16, z[5] - z[4]) })
	m.Position = Vector3.new(cx, z[6], cz)
end
-- Note spots (the floor under them is found when the note is placed).
mark("NoteSpot", 162, 712, Y[1], { Index = 1 })
mark("NoteSpot", 221, 727, Y[1], { Index = 2 })
mark("NoteSpot", -196, 594, Y[2], { Index = 3 })
mark("NoteSpot", 0, 620, Y[3], { Index = 4 })
mark("NoteSpot", 6, 795, -228, { Index = 5 })
mark("DuckSpot", -112, 616, Y[3], { Layer = 3 })

local count = 0
for _, d in structure:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
return `cave 3 caverns written: {count} structure parts ({wallCount} edge walls)`
