--!nocheck
-- Cave 1 rebuild, step 1: the terrain blockout of "Sunlit Quarry - the open pit"
-- (docs/gdd/08-caves.md, Cave rework). Run in Studio's Edit data model (Studio MCP
-- execute_luau). Shape only: terrain, the haul road, galleries, the hidden room, the floor
-- tunnel and the ramp up to Cave 2. Props, gates, Area boxes and lighting come after.
--
-- The pit sits between Gem Plaza (z <= 76) and Cave 2's hall (south face z = 333), on the
-- straight line of caves (x = 0 at the plaza's mine entrance):
--
--   level          floor y   inner edge (rounded box, half-size x by z, centre z = 185)
--   1 rim              0      140 x 85    (the excavation's outer cliff: 165 x 106, top +24)
--   2 terrace 2      -18      108 x 69
--   3 terrace 3      -36       76 x 53
--   4 terrace 4      -54       44 x 37
--   5 Quarry Floor   -72      (inside terrace 4's edge)
--
-- The haul road is a spiral of four 14-stud ramps, each falling 18 studs over 70 (about 14
-- degrees), clockwise from the rim: A (south side, heading east) rim -> 2, B (east, heading
-- north) 2 -> 3, C (north, heading west) 3 -> 4, D (west, heading south) 4 -> floor.
-- South of the floor a sheer notch runs from the floor up to the rim (|x| < 18): the
-- waterfall pours down it into the pool, and a 3-stud wet ledge at terrace 3's height runs
-- along its west and south walls to the hidden room behind the falls.
-- Two blasting galleries per terrace (2-4): an L-shaped tunnel into the back wall ending in a
-- room. The floor tunnel leaves the floor's north edge, runs level to z = 258 (Cave 2's
-- gate), then climbs to Cave 2's hall door (y -38, z 333).
--
-- Running it again rebuilds the terrain the same way (seeded noise). Old Cave 1 geometry and
-- Cave 2's old entry ramp are removed the first time.

local CollectionService = game:GetService("CollectionService")

local TAG = "Cave1Quarry"
local Terrain = workspace.Terrain
local Caves = workspace.World.Caves
local cave1 = Caves.Cave1
local cave2 = Caves.Cave2

local RES = 4
local LO = Vector3.new(-180, -100, 76) -- the rock mass (multiples of RES)
local HI = Vector3.new(180, 24, 336) -- Cave 2's hall wall starts at z = 337
local CLIFF_TOP = 24
local CZ = 185 -- the pit's centre line across z
local LEVEL_Y = { 0, -18, -36, -54, -72 }
local EDGE = { -- inner edge of each level: half-size x, half-size z
	{ 140, 85 },
	{ 108, 69 },
	{ 76, 53 },
	{ 44, 37 },
}
local OUTER = { 165, 106 } -- the excavation's outer cliff
local RAMP_W = 14

local seed = 1.37
local function noise(a, b)
	return math.noise(a, b, seed)
end

-- "Inside" test of a rounded box (superellipse, power 8), its edge pushed in and out by
-- noise: `wobble` is the fraction of the half-size it can move (about +-wobble at the peaks).
local function inside(x, z, hx, hz, wobble, k)
	local u, v = math.abs(x / hx), math.abs((z - CZ) / hz)
	local r = (u ^ 8 + v ^ 8) ^ 0.125
	if wobble == 0 then
		return r < 1
	end
	local angle = math.atan2((z - CZ) / hz, x / hx)
	local c, s = math.cos(angle), math.sin(angle)
	local n = noise(c * 2.3 + k * 7.1, s * 2.3 + k * 3.7) + 0.5 * noise(c * 7 + k * 1.9, s * 7 - k * 2.3)
	return r < 1 + n * 1.3 * wobble
end

---------------------------------------------------------------- the haul road

-- Each ramp: a band `RAMP_W` wide against the wall of the level above, running from `from`
-- (top, at the level above) to `to` (bottom). Axis-aligned.
local RAMPS = {
	{ name = "A", axis = "x", from = 40, to = 110, band = { 101, 115 }, top = 0, bottom = -18 }, -- south, heading east
	{ name = "B", axis = "z", from = 150, to = 220, band = { 94, 108 }, top = -18, bottom = -36 }, -- east, heading north
	{ name = "C", axis = "x", from = 50, to = -20, band = { 224, 238 }, top = -36, bottom = -54 }, -- north, heading west
	{ name = "D", axis = "z", from = 214, to = 154, band = { -44, -30 }, top = -54, bottom = -72 }, -- west, heading south
}

local function rampAt(x, z)
	for _, r in RAMPS do
		local along, across = if r.axis == "x" then x else z, if r.axis == "x" then z else x
		local lo, hi = math.min(r.from, r.to), math.max(r.from, r.to)
		-- An 8-stud landing at each end.
		if across >= r.band[1] and across <= r.band[2] and along >= lo - 8 and along <= hi + 8 then
			local t = math.clamp((along - r.from) / (r.to - r.from), 0, 1)
			return r.top + (r.bottom - r.top) * t
		end
	end
	return nil
end

-- The road's footprint: the four ramps with their landings, plus the flat stretches that
-- join them (across terraces) and the rim walk from the plaza to ramp A. Rects {x0, x1, z0, z1}.
-- The fifth value is the level the stretch is on: the ground there is never lower, so the next
-- level's outline can't cut a hole beside the road.
local ROAD_RECTS = {
	{ -14, 40, 79, 101 }, -- rim walk: mine entrance -> ramp A (no level: it borders the waterfall notch)
	{ 108, 124, 101, 150, 2 }, -- terrace 2: ramp A -> ramp B
	{ 58, 108, 220, 246, 3 }, -- terrace 3: ramp B -> ramp C
	{ -44, -20, 214, 238, 4 }, -- terrace 4: ramp C -> ramp D
	{ -44, -20, 140, 160, 5 }, -- the floor at ramp D's foot
}
for _, r in RAMPS do
	local lo, hi = math.min(r.from, r.to) - 8, math.max(r.from, r.to) + 8
	if r.axis == "x" then
		table.insert(ROAD_RECTS, { lo, hi, r.band[1], r.band[2] })
	else
		table.insert(ROAD_RECTS, { r.band[1], r.band[2], lo, hi })
	end
end

local function rectDist(x, z, r)
	local dx = math.max(r[1] - x, 0, x - r[2])
	local dz = math.max(r[3] - z, 0, z - r[4])
	return math.sqrt(dx * dx + dz * dz)
end

local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Places whose shape must stay exact (filled in below, once the features are defined).
local PROTECT_RECTS = {}
local PROTECT_DISCS = {}

-- 0 on and within 4 studs of the road and protected places, rising to 1 over the next 8.
local function calm(x, z)
	local d = math.huge
	for _, r in ROAD_RECTS do
		d = math.min(d, rectDist(x, z, r))
	end
	for _, r in PROTECT_RECTS do
		d = math.min(d, rectDist(x, z, r))
	end
	for _, c in PROTECT_DISCS do
		d = math.min(d, math.max(0, (Vector2.new(x, z) - c[1]).Magnitude - c[2]))
	end
	return smooth((d - 4) / 8)
end

---------------------------------------------------------------- features

local NOTCH_X = 18 -- the sheer waterfall notch: |x| < NOTCH_X, from the rim edge to the floor
local LEDGE = { -- terrace 3's wet ledge, 3 studs wide, along the notch's west and south walls
	{ x = { -18, -15 }, z = { 100, 134 } },
	{ x = { -18, -2 }, z = { 100, 103 } },
}
local POOL = { x = { -16, 16 }, z = { 100, 134 }, depth = 5 }

-- Rockfall heaps: centre, radius, height (on terraces, clear of the road).
local HEAPS = {
	{ Vector3.new(-134, 0, 175), 6, 5 }, -- terrace 2 west, under the easter-egg niche
	{ Vector3.new(-92, 0, 236), 6, 4 }, -- terrace 3 north-west
	{ Vector3.new(60, 0, 150), 6, 4 }, -- terrace 4 south-east
	{ Vector3.new(30, 0, 212), 7, 4 }, -- the floor, north-east corner
	{ Vector3.new(124, 0, 245), 6, 5 }, -- terrace 2 north-east
	{ Vector3.new(-150, 0, 255), 6, 5 }, -- the rim, north-west
}

-- Rock spurs jutting from a back wall: root (in the rock, behind the wall), direction into
-- the pit, length, width, top height at the root and how far it falls to the tip.
local SPURS = {
	{ root = Vector2.new(-150, 215), dir = Vector2.new(1, 0), length = 22, width = 7, top = 0, drop = 8 }, -- terrace 2 west
	{ root = Vector2.new(-118, 222), dir = Vector2.new(1, 0), length = 21, width = 6, top = -18, drop = 6 }, -- terrace 3 west
	{ root = Vector2.new(54, 180), dir = Vector2.new(-1, 0), length = 20, width = 6, top = -54, drop = 6 }, -- the floor, east
}

local function spurAt(x, z)
	local best
	for _, s in SPURS do
		local rel = Vector2.new(x, z) - s.root
		local along = rel:Dot(s.dir)
		local across = math.abs(rel.X * s.dir.Y - rel.Y * s.dir.X)
		local half = s.width / 2 * (1 - 0.35 * math.clamp(along / s.length, 0, 1)) -- tapers
		if along >= 0 and along <= s.length and across <= half then
			local y = s.top - s.drop * (along / s.length) + noise(x / 6, z / 6) * 1.5
			best = math.max(best or -math.huge, y)
		end
	end
	return best
end

-- The collapse: a stretch of terrace 3's west side that slumped toward terrace 4, leaving a
-- gap in terrace 3 to bridge with planks.
local COLLAPSE = { -112, -72, 126, 150 }
local COLLAPSE_Y = -47

-- Galleries (see "carve" below) are listed here so their mouths keep the exact wall lines.
local GALLERY_W, GALLERY_H = 8, 9
local GALLERIES = {
	{ layer = 2, wall = -140, z = 140, out = -1, bend = 1 },
	{ layer = 2, wall = 140, z = 222, out = 1, bend = -1 },
	{ layer = 3, wall = -108, z = 196, out = -1, bend = -1 },
	{ layer = 3, wall = 108, z = 234, out = 1, bend = -1 },
	{ layer = 4, wall = -76, z = 168, out = -1, bend = 1 },
	{ layer = 4, wall = 76, z = 196, out = 1, bend = -1 },
}
local HIDDEN_ROOM = Vector3.new(-6, LEVEL_Y[3] + 4.5, 92)
local NICHE = Vector3.new(-143, LEVEL_Y[2] + 9, 175)
local OVERHANGS = { -- rock slabs at the rim sticking out over terrace 2: centre x/z, size x/z
	{ Vector2.new(136, 176), Vector2.new(16, 18) },
	{ Vector2.new(-60, 267), Vector2.new(20, 14) },
}

table.insert(PROTECT_RECTS, { -26, 26, 84, 138 }) -- the waterfall notch, wet ledge and hidden room
table.insert(PROTECT_RECTS, { -24, -4, 206, 230 }) -- the floor tunnel's mouth
for _, g in GALLERIES do
	local x1 = g.wall + g.out * 26
	table.insert(PROTECT_RECTS, {
		math.min(g.wall, x1) - 6,
		math.max(g.wall, x1) + 6,
		math.min(g.z, g.z + g.bend * 32) - 8,
		math.max(g.z, g.z + g.bend * 32) + 8,
	})
end
table.insert(PROTECT_DISCS, { Vector2.new(NICHE.X, NICHE.Z), 10 })
for _, o in OVERHANGS do
	table.insert(PROTECT_DISCS, { o[1], 12 })
end

local function heapAt(x, z)
	local add = 0
	for _, h in HEAPS do
		local d = (Vector3.new(x, 0, z) - h[1]).Magnitude
		if d < h[2] then
			add = math.max(add, h[3] * (1 - (d / h[2]) ^ 2))
		end
	end
	return add
end

-- The ground height at (x, z), and the surface kind ("rim", "terrace", "floor", "road").
local function heightAt(x, z)
	if not inside(x, z, OUTER[1], OUTER[2], 0.025, 0) then
		-- Outside the excavation: the cliff top, with the mine entrance cut through it.
		if math.abs(x) < 12 and z < 96 then
			return 0, "rim"
		end
		return CLIFF_TOP + noise(x / 30, z / 30) * 3, "cliff"
	end
	local ramp = rampAt(x, z)
	if ramp then
		return ramp, "road"
	end
	for _, l in LEDGE do
		if x >= l.x[1] and x <= l.x[2] and z >= l.z[1] and z <= l.z[2] then
			return LEVEL_Y[3], "ledge"
		end
	end
	local level = 1
	local still = calm(x, z)
	local wobble = 0.15 * still
	for k = 1, 4 do
		if inside(x, z, EDGE[k][1], EDGE[k][2], wobble, k) then
			level = k + 1
		end
	end
	-- The waterfall notch: the floor reaches south to the rim edge.
	if math.abs(x) < NOTCH_X and z < CZ and inside(x, z, EDGE[1][1], EDGE[1][2], 0, 1) then
		level = 5
	end
	for _, r in ROAD_RECTS do
		if r[5] and x >= r[1] and x <= r[2] and z >= r[3] and z <= r[4] then
			level = math.min(level, r[5])
		end
	end
	local y = LEVEL_Y[level]
	-- Each level rises and falls a few studs, so every back wall changes height along its run.
	local swell = noise(x / 45 + level * 11, z / 45 - level * 5) * 6 * still
	if level > 1 then
		y += noise(x / 18, z / 18) * 1.2 + heapAt(x, z) + swell
	else
		y += noise(x / 24, z / 24) * 1.5 + heapAt(x, z) + swell
	end
	if level == 3 and x >= COLLAPSE[1] and x <= COLLAPSE[2] and z >= COLLAPSE[3] and z <= COLLAPSE[4] then
		y = COLLAPSE_Y + noise(x / 5, z / 5) * 2.5
		level = 4
	end
	local spur = spurAt(x, z)
	if spur and spur > y then
		return spur, "spur"
	end
	if level == 5 and x >= POOL.x[1] and x <= POOL.x[2] and z >= POOL.z[1] and z <= POOL.z[2] then
		return y - POOL.depth, "pool"
	end
	return y, if level == 1 then "rim" elseif level == 5 then "floor" else "terrace"
end

-- Rock below the surface in uneven layered bands: slate and rock with sandstone stripes.
local function bandMaterial(x, y, z)
	local w = y + noise(x / 40, z / 40) * 3
	local b = math.floor(w / 5) % 6
	if b == 1 or b == 4 then
		return Enum.Material.Sandstone
	elseif b == 2 then
		return Enum.Material.Rock
	end
	return Enum.Material.Slate
end

local SURFACE = {
	rim = Enum.Material.Grass,
	cliff = Enum.Material.Grass,
	terrace = Enum.Material.Ground,
	floor = Enum.Material.Ground,
	road = Enum.Material.Mud,
	ledge = Enum.Material.Slate,
	pool = Enum.Material.Pebble,
	spur = Enum.Material.Slate,
}

---------------------------------------------------------------- clear the old quarry

for _, old in CollectionService:GetTagged(TAG) do
	old:Destroy()
end
for _, name in { "Floors", "Dressing", "DeepGeometry", "Ramp" } do
	local old = cave1:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
for _, c in cave1:GetChildren() do
	if c:IsA("BasePart") and (c.Name == "Pillar" or c.Name == "Area") then
		c:Destroy()
	end
end
for l = 2, 5 do
	local f = cave1:FindFirstChild(`Layer{l}`)
	if f then
		for _, c in f:GetChildren() do
			if c.Name == "Gate" or c.Name == "Area" or c.Name == "Exploration" or c.Name == "Pockets" then
				c:Destroy()
			end
		end
	end
end
-- Cave 2's old entry ramp (it came down from the old junction behind the quarry).
for _, d in cave2:GetDescendants() do
	if d:IsA("BasePart") and d.Position.Z < 334 and d.Parent and d.Parent.Name == "Geometry" then
		d:Destroy()
	end
end
for _, c in cave2:GetChildren() do
	if c:IsA("BasePart") and (c.Name == "Gate" or (c.Name == "Area" and c.Position.Z < 334)) then
		c:Destroy()
	end
end
task.wait()

---------------------------------------------------------------- write the terrain

local nx = (HI.X - LO.X) / RES
local ny = (HI.Y - LO.Y) / RES
local SLAB = 8 -- columns of x per write
for x0 = 0, nx - 1, SLAB do
	local cols = math.min(SLAB, nx - x0)
	local nz = (HI.Z - LO.Z) / RES
	local mats, occs = {}, {}
	for i = 1, cols do
		mats[i], occs[i] = {}, {}
		for j = 1, ny do
			mats[i][j], occs[i][j] = {}, {}
		end
	end
	for i = 1, cols do
		local x = LO.X + (x0 + i - 0.5) * RES
		for k = 1, nz do
			local z = LO.Z + (k - 0.5) * RES
			local h, kind = heightAt(x, z)
			for j = 1, ny do
				local yb = LO.Y + (j - 1) * RES
				local fill = math.clamp((h - yb) / RES, 0, 1)
				if fill <= 0 then
					mats[i][j][k], occs[i][j][k] = Enum.Material.Air, 0
				else
					local top = h - yb < RES * 1.5
					mats[i][j][k] = if top then SURFACE[kind] else bandMaterial(x, yb, z)
					occs[i][j][k] = fill
				end
			end
		end
	end
	local region =
		Region3.new(Vector3.new(LO.X + x0 * RES, LO.Y, LO.Z), Vector3.new(LO.X + (x0 + cols) * RES, HI.Y, HI.Z))
	Terrain:WriteVoxels(region, RES, mats, occs)
	task.wait()
end

---------------------------------------------------------------- carve

local function carve(cf, size)
	Terrain:FillBlock(cf, size, Enum.Material.Air)
end

-- The pool: water in the notch's basin.
Terrain:FillBlock(
	CFrame.new((POOL.x[1] + POOL.x[2]) / 2, LEVEL_Y[5] - POOL.depth / 2 - 0.5, (POOL.z[1] + POOL.z[2]) / 2),
	Vector3.new(POOL.x[2] - POOL.x[1], POOL.depth - 1, POOL.z[2] - POOL.z[1]),
	Enum.Material.Water
)

-- Overhangs: slabs of rock at the rim, jutting out over terrace 2.
for _, o in OVERHANGS do
	Terrain:FillBlock(CFrame.new(o[1].X, -2.5, o[1].Y), Vector3.new(o[2].X, 5, o[2].Y), Enum.Material.Slate)
	Terrain:FillBlock(CFrame.new(o[1].X, 0.5, o[1].Y), Vector3.new(o[2].X, 1.5, o[2].Y), Enum.Material.Grass)
end

-- Boulders and a rock pillar on the Quarry Floor (clear of ramp D's foot and the tunnel).
local BOULDERS = {
	{ Vector3.new(18, -70, 166), 5 },
	{ Vector3.new(32, -70, 192), 4.5 },
	{ Vector3.new(-20, -71, 176), 3.5 },
	{ Vector3.new(4, -71, 208), 3 },
}
for _, b in BOULDERS do
	Terrain:FillBall(b[1], b[2], Enum.Material.Rock)
end
Terrain:FillCylinder(CFrame.new(10, -57, 188), 30, 5, Enum.Material.Slate)
Terrain:FillBall(Vector3.new(10, -42, 188), 5.5, Enum.Material.Sandstone)
task.wait()

-- Blasting galleries: an L-shaped tunnel (8 wide, 9 high) into the back wall, then a room.
-- wall = the back wall's x; out = +1/-1 (into the rock); bend = +1/-1 along z.
local galleryRooms = {}
for _, g in GALLERIES do
	local y = LEVEL_Y[g.layer]
	local leg1 = 22
	local start = g.wall - g.out * 6 -- start inside the terrace so the mouth is open
	local x1 = g.wall + g.out * leg1
	carve(CFrame.new((start + x1) / 2, y + GALLERY_H / 2, g.z), Vector3.new(math.abs(x1 - start), GALLERY_H, GALLERY_W))
	local leg2 = 16
	local z2 = g.z + g.bend * leg2
	carve(CFrame.new(x1, y + GALLERY_H / 2, (g.z + z2) / 2), Vector3.new(GALLERY_W, GALLERY_H, leg2 + GALLERY_W))
	local room = Vector3.new(x1 + g.out * 4, y + 5, z2 + g.bend * 8)
	carve(CFrame.new(room), Vector3.new(16, 10, 16))
	table.insert(galleryRooms, { layer = g.layer, centre = room })
	task.wait()
end

-- The hidden room behind the falls, off the wet ledge at terrace 3's height.
local hiddenRoom = HIDDEN_ROOM
carve(CFrame.new(-5, LEVEL_Y[3] + 3.5, 99), Vector3.new(6, 7, 6)) -- the way in from the ledge
carve(CFrame.new(hiddenRoom), Vector3.new(14, 9, 12))

-- The easter-egg niche: high on terrace 2's west wall, reached by jumping from the heap.
local niche = NICHE
carve(CFrame.new(niche), Vector3.new(6, 4, 4))

-- Hidden pocket rooms for the rim (layer 1, into the north cliff) and the Quarry Floor
-- (layer 5, into the floor's east wall). Terraces 2-4 use their east galleries' end rooms.
-- Each: an entry tunnel (a cracked wall goes in it) and a small room.
local POCKETS = {
	{
		entry = CFrame.new(60, 4.5, 294),
		entrySize = Vector3.new(8, 9, 10),
		room = Vector3.new(60, 5, 305),
		roomSize = Vector3.new(14, 10, 12),
	},
	{
		entry = CFrame.new(50, LEVEL_Y[5] + 4.5, 205),
		entrySize = Vector3.new(12, 9, 8),
		room = Vector3.new(62, LEVEL_Y[5] + 5, 205),
		roomSize = Vector3.new(12, 10, 14),
	},
}
for _, p in POCKETS do
	carve(p.entry, p.entrySize)
	carve(CFrame.new(p.room), p.roomSize)
end

-- The floor tunnel north to Cave 2's gate, then the climb to Cave 2's hall door.
local TUNNEL_W, TUNNEL_H = 14, 14
local mouthZ, gateZ = 214, 258
carve(CFrame.new(-14, LEVEL_Y[5] + TUNNEL_H / 2, (mouthZ + gateZ) / 2), Vector3.new(TUNNEL_W, TUNNEL_H, gateZ - mouthZ))
local a, b = Vector3.new(-14, LEVEL_Y[5], gateZ - 2), Vector3.new(-14, -38, 338)
local mid = (a + b) / 2
local cf = CFrame.lookAt(mid, b) * CFrame.new(0, TUNNEL_H / 2, 0)
carve(cf, Vector3.new(TUNNEL_W, TUNNEL_H, (b - a).Magnitude + 2))
task.wait()

---------------------------------------------------------------- markers for later steps

local marks = cave1:FindFirstChild("QuarryMarks") or Instance.new("Folder")
marks.Name = "QuarryMarks"
marks.Parent = cave1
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
mark("EasterEggSpot", niche, { EasterEggSpot = true, Cave = 1, Note = "reserved easter-egg hiding spot (empty)" })
mark("HiddenRoom", hiddenRoom, { Cave = 1, Layer = 3 })
for i, g in galleryRooms do
	mark("GalleryRoom", g.centre, { Cave = 1, Layer = g.layer, Index = i })
end
for i, p in POCKETS do
	mark("PocketRoom", p.room, { Cave = 1, Layer = if i == 1 then 1 else 5 })
end
mark("TunnelMouth", Vector3.new(-14, LEVEL_Y[5], mouthZ), { Cave = 1, Layer = 5 })
mark("Cave2Gate", Vector3.new(-14, LEVEL_Y[5], gateZ), { Cave = 2 })
for _, r in RAMPS do
	local along = (r.band[1] + r.band[2]) / 2
	local top = if r.axis == "x" then Vector3.new(r.from, r.top, along) else Vector3.new(along, r.top, r.from)
	mark("RampTop" .. r.name, top, { Layer = table.find(LEVEL_Y, r.bottom) })
end

return "quarry blockout written"
