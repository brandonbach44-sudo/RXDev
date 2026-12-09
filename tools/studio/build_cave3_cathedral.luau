--!nocheck
-- Cave 3 rebuild, step 1: the terrain and walkable structure of "Crystal Caverns, the Sleeping
-- King" (docs/caves/cave03-crystal-caverns.md). Run in Studio's Edit data model (Studio MCP
-- execute_luau) after move_caves_4_12.luau. Shape only: the rock mass, the dome, the five ring
-- galleries, the spiral stair, bridges, landings, curbs, the rooms cut into the dome wall, the
-- Hum Chamber and the exit to Cave 4, plus marker parts in Cave3.CaveMarks. The King, props,
-- gates, Areas and lights come from build_cave3_world.luau.
--
-- Plan (x east, z north; the dome's axis K = (-14, 690); angles from +x toward +z, so 270 is
-- south, toward Cave 2's exit ledge at z 550, and 90 is north, behind the King's throne):
--
--   * Rock mass: a cylinder r 214 from y -280 to -60, cut off at z 516 (Cave 2's terrain ends
--     there) and z 876 (Cave 4's ramp starts at z 872). The dome inside: r 140 from -222 up to
--     -116, then a cap to about -88. Its wall is lined by layer: Glacier (L1), Salt (L2),
--     Glacier (L3), Basalt (L4), CrackedLava (L5).
--   * Every walking surface is a part (Structure): ring decks 4 thick with tops at L1 -130,
--     L2 -152, L3 -174, L4 -196 and L5's floor at -218, from the wall (r 143) in to r 112, 96,
--     74 and 54 (L5 stops at the fence round the throne, r 60). Each deck is 18 studs under the
--     one above, so every gallery is a ring cut into the wall with the void open in front of it.
--     L1 is a horseshoe open to the south (248..292 degrees), where the entrance ledge, the
--     Chime Gate bridge and Echo Hall's landing are.
--   * Never fall past a layer: every open edge has a low glass curb and an invisible wall 20
--     studs tall behind it (Structure.Railings; a jump is about 7), bridges have both. Openings
--     are cut only where a bridge or platform joins.
--   * The main route: a spiral stair tunnel in the wall behind the galleries (r 150..166,
--     centre r 158), one flight per layer, each 70 degrees long, its top mouth on the layer
--     above (where that layer's blocker stands) and its bottom mouth on the layer below:
--     T1 330 -> 40 (L1 -> L2), T2 60 -> 130, T3 150 -> 220, T4 240 -> 310 (L4 -> L5). L5's
--     Hum access runs on from 335 to 35, down to -248, then in under the floor to the Hum
--     Chamber (under the throne, floor -256, 64 across); the exit tunnel goes north from it to
--     Cave 4's ramp top (-14, -256, 872).
--   * Rooms cut into the wall: the Prism Chamber (L1, 135) with the vault behind it, Violet
--     Hollow (L2, 225) with the geode heart behind it, the Halo Cave (L4, 0, round a rock
--     pillar), the Crystal Throat (L4, 45, narrowing), and pockets on L1 (200), L3 (300), L4
--     (60) and L5 (180). Platforms: Echo Hall's landing (in front of the King's face), the
--     Shard Bridge's shoulder platform (west), the Singing Ledge balcony (L3, east) and the
--     Mirror Pool's basin terrace (L3, in front of his lap).
--
-- Smooth terrain draws a surface about 2 studs into the open space next to it, so floors are
-- carved 2 studs under the part that is walked on and walls stand 2 studs inside the carve.
-- Running it again rebuilds the same terrain and replaces what it built (tag Cave3Cathedral);
-- then run build_cave3_world.luau, build_exploration.luau and place_nodes.luau.

local CollectionService = game:GetService("CollectionService")

local TAG = "Cave3Cathedral"
local Terrain = workspace.Terrain
local cave3 = workspace.World.Caves.Cave3
local M = Enum.Material
local AIR = M.Air

local KX, KZ = -14, 690
local Y = { -130, -152, -174, -196, -218 }
local HUM_Y = -256
local R_DOME, R_OUT = 140, 143
local R_IN = { 112, 96, 74, 54, 60 }
local TUN_R = 158
local TUNNELS = { { 330, 400 }, { 60, 130 }, { 150, 220 }, { 240, 310 } } -- Tk: layer k -> k + 1
local HUM_ACCESS = { 335, 395 }
local HC = Vector3.new(-14, HUM_Y, 700) -- the Hum Chamber's floor centre
local WALL_H = 20 -- invisible walls behind every curb

local DECK = {
	Color3.fromRGB(150, 160, 196),
	Color3.fromRGB(112, 100, 168),
	Color3.fromRGB(70, 88, 162),
	Color3.fromRGB(58, 70, 124),
	Color3.fromRGB(88, 60, 66),
}
local GLASS = {
	Color3.fromRGB(220, 235, 255),
	Color3.fromRGB(196, 176, 255),
	Color3.fromRGB(130, 168, 255),
	Color3.fromRGB(120, 206, 255),
	Color3.fromRGB(255, 130, 110),
}

---------------------------------------------------------------- helpers

local function polar(r, deg, y)
	local t = math.rad(deg)
	return Vector3.new(KX + r * math.cos(t), y or 0, KZ + r * math.sin(t))
end

-- X along the radius (outward), Z along the ring (toward larger angles), Y up.
local function frame(r, deg, y)
	local t = math.rad(deg)
	local radial = Vector3.new(math.cos(t), 0, math.sin(t))
	return CFrame.fromMatrix(polar(r, deg, y), radial, Vector3.yAxis)
end

local function box(x0, x1, y0, y1, z0, z1, mat)
	Terrain:FillBlock(
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)),
		mat
	)
end

-- Terrain is carved CARVE studs under every floor part's top, below the 4-thick floor parts.
-- Floor tops sit on half-voxel lines (-130, -152, ...), so the carve has to end 2 or 6 under
-- to land on a voxel boundary; at 4 the half-empty voxels left bumps that cut the
-- pathfinding mesh, and at 2 the surface was close enough under the floor to do the same.
local CARVE = 6

-- A radial room cut into the wall at `deg`: from r0 to r1, `w` wide, floor carved at
-- top - CARVE (so the floor part at `top` hides it), `h` of headroom over `top`.
local function radialCut(deg, r0, r1, w, top, h, mat)
	Terrain:FillBlock(
		frame((r0 + r1) / 2, deg, top - CARVE + (h + CARVE) / 2),
		Vector3.new(r1 - r0, h + CARVE, w),
		mat or AIR
	)
end

local function paint(x0, x1, y0, y1, z0, z1, from, to)
	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)):ExpandToGrid(4)
	for _, f in (if typeof(from) == "table" then from else { from }) do
		Terrain:ReplaceMaterial(region, 4, f, to)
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

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
local function cross(a, b)
	return a.X * b.Z - a.Z * b.X
end

---------------------------------------------------------------- clear an earlier run

for _, old in CollectionService:GetTagged(TAG) do
	if old.Parent then
		old:Destroy()
	end
end
local structure = folder(cave3, "Structure")
local railings = folder(structure, "Railings")
local floors = folder(structure, "Floors")

---------------------------------------------------------------- terrain: the rock mass and the dome

-- The mass, row by row along z so nothing south of z 516 (Cave 2) is touched.
for z = 516, 872, 4 do
	local dz = z + 2 - KZ
	local hw = math.sqrt(math.max(0, 214 * 214 - dz * dz))
	if hw > 0 then
		box(KX - hw, KX + hw, -280, -60, z, z + 4, M.Slate)
	end
	if z % 40 == 0 then
		task.wait()
	end
end
-- The lining of the wall, layer by layer (the dome is cut from inside it).
local LINING = {
	{ -134, -70, M.Glacier },
	{ -156, -134, M.Salt },
	{ -178, -156, M.Glacier },
	{ -200, -178, M.Basalt },
	{ -226, -200, M.CrackedLava },
}
for _, l in LINING do
	Terrain:FillCylinder(CFrame.new(KX, (l[1] + l[2]) / 2, KZ), l[2] - l[1], 147, l[3])
end
task.wait()
-- The dome: a cylinder to -116, then a cap.
Terrain:FillCylinder(CFrame.new(KX, (-224 + -116) / 2, KZ), 108, R_DOME, AIR)
for y = -116, -92, 4 do
	local k = (y + 2 + 116) / 30
	Terrain:FillCylinder(CFrame.new(KX, y + 2, KZ), 4, R_DOME * math.sqrt(math.max(0.02, 1 - k * k)), AIR)
end
task.wait()

---------------------------------------------------------------- terrain: the way in from Cave 2

-- Cave 2's exit ledge opens north at x -22..-6 (floor -132); the tunnel runs on north to the
-- dome wall, dry and pale, then threaded with quartz, then glittering.
box(-24, -4, -132, -110, 512, 556, AIR)
paint(-32, 4, -140, -100, 512, 526, { M.Slate, M.Rock }, M.Limestone)
paint(-32, 4, -140, -100, 526, 540, { M.Slate, M.Rock, M.Limestone }, M.Salt)
paint(-32, 4, -140, -100, 540, 560, { M.Slate, M.Rock, M.Limestone, M.Salt }, M.Glacier)
task.wait()

---------------------------------------------------------------- terrain: the spiral stair and the rooms

-- A flight's floor at angle `deg`: level for 6 degrees at each end, a steady slope between.
local function flightFloor(d0, d1, y0, y1, deg)
	local a, b = d0 + 6, d1 - 6
	if deg <= a then
		return y0
	elseif deg >= b then
		return y1
	end
	return y0 + (y1 - y0) * (deg - a) / (b - a)
end

local function carveFlight(d0, d1, y0, y1)
	for deg = d0 - 3, d1 + 3, 2 do
		local f = flightFloor(d0, d1, y0, y1, deg)
		local len = TUN_R * math.rad(2) + 4
		Terrain:FillBlock(frame(TUN_R, deg, f - CARVE + 13), Vector3.new(16, 26, len), AIR)
	end
	radialCut(d0, 134, TUN_R + 6, 20, y0, 22)
	radialCut(d1, 134, TUN_R + 6, 20, y1, 22)
end

for k, t in TUNNELS do
	carveFlight(t[1], t[2], Y[k], Y[k + 1])
	task.wait()
end
-- L5's Hum access: the flight down in the wall, then in under the floor to the chamber.
do
	local d0, d1 = HUM_ACCESS[1], HUM_ACCESS[2]
	for deg = d0 - 3, d1 + 3, 2 do
		local f = flightFloor(d0, d1, Y[5], -248, deg)
		Terrain:FillBlock(frame(TUN_R, deg, f - CARVE + 13), Vector3.new(16, 26, TUN_R * math.rad(2) + 4), AIR)
	end
	radialCut(d0, 134, TUN_R + 6, 16, Y[5], 20)
	local a = polar(TUN_R, d1, -248)
	local b = HC + (flat(a - HC)).Unit * 30
	local run = flat(b - a)
	local n = math.ceil(run.Magnitude / 4)
	for i = 0, n do
		local p = a + run * (i / n)
		local f = -248 + (HUM_Y + 248) * (i / n)
		local at = Vector3.new(p.X, f - CARVE + 13, p.Z)
		Terrain:FillBlock(CFrame.lookAt(at, at + run), Vector3.new(16, 26, 8), AIR)
	end
end
-- The Hum Chamber (r 34, shows about 64 across) and the exit north to Cave 4's ramp.
Terrain:FillCylinder(CFrame.new(HC.X, HUM_Y - 4 + 14, HC.Z), 28, 34, AIR) -- HUM_Y is on a voxel line: 4 under
paint(HC.X - 40, HC.X + 40, HUM_Y - 6, HUM_Y + 30, HC.Z - 40, HC.Z + 40, { M.Slate }, M.Basalt)
box(-24, -4, HUM_Y - 4, HUM_Y + 22, HC.Z + 26, 880, AIR)
paint(-32, 4, HUM_Y - 6, HUM_Y + 28, 800, 880, { M.Slate, M.Basalt }, M.CrackedLava)
task.wait()

-- Rooms: { deg, r0, r1, w, layer, h }.
local ROOMS = {
	PrismChamber = { 135, 136, 174, 30, 1, 22 },
	VaultDoorway = { 135, 172, 180, 12, 1, 14 },
	Vault = { 135, 179, 198, 18, 1, 16 },
	VioletHollow = { 225, 136, 178, 40, 2, 18 },
	GeodeEntry = { 225, 176, 186, 12, 2, 14 },
	GeodeHeart = { 225, 185, 203, 20, 2, 16 },
	HaloCave = { 0, 136, 176, 34, 4, 18 },
	Pocket1Entry = { 200, 136, 152, 12, 1, 14 },
	Pocket1 = { 200, 151, 167, 16, 1, 14 },
	Pocket3Entry = { 300, 136, 152, 12, 3, 14 },
	Pocket3 = { 300, 151, 167, 16, 3, 14 },
	Pocket4Entry = { 60, 136, 152, 12, 4, 14 },
	Pocket4 = { 60, 151, 167, 16, 4, 14 },
	Pocket5Entry = { 180, 136, 152, 12, 5, 14 },
	Pocket5 = { 180, 151, 167, 16, 5, 14 },
}
for _, r in ROOMS do
	radialCut(r[1], r[2], r[3], r[4], Y[r[5]], r[6])
end
-- Domed roofs over the chamber, the vault and the geode heart.
Terrain:FillBall(polar(155, 135, Y[1] + 16), 15, AIR)
Terrain:FillBall(polar(189, 135, Y[1] + 10), 10, AIR)
Terrain:FillBall(polar(194, 225, Y[2] + 8), 11, AIR)
-- The Halo Cave's pillar, so its floor is a ring round it.
Terrain:FillCylinder(frame(158, 0, Y[4] + 9), 24, 3, M.Glacier)
-- The Crystal Throat: a funnel narrowing from 26 to 14 wide as it runs out to r 201 (north-
-- east, where the rock is deep: north of z 876 there is none).
local THROAT = 45
for i = 0, 7 do
	local r0 = 136 + i * 8
	local w = 26 - i * 1.6
	radialCut(THROAT, r0, r0 + 9, w, Y[4], 18 - i * 0.25)
end
-- Rooms take their layer's lining.
paint(KX - 214, KX + 214, Y[1] - 4, Y[1] + 30, 516, KZ + 214, { M.Slate }, M.Glacier)
paint(KX - 214, KX + 214, Y[2] - 4, Y[2] + 20, 516, KZ + 214, { M.Slate }, M.Salt)
task.wait()

---------------------------------------------------------------- structure: curbs

-- Openings: walkways { from, to, width } crossing a curb line; a curb leaves a gap there.
local OPEN = { {}, {}, {}, {}, {} }

-- A curb along a -> b (points at any height; `top` is the walking surface): a low glass rail
-- and an invisible wall WALL_H tall, with gaps where a walkway of this layer crosses.
local function edge(layer, a, b, top)
	local d = flat(b - a)
	local len = d.Magnitude
	if len < 0.2 then
		return
	end
	local t = d.Unit
	local cuts = {}
	for _, o in OPEN[layer] do
		local u = flat(o[2] - o[1])
		local plen = u.Magnitude
		u = u.Unit
		local denom = cross(t, u)
		if math.abs(denom) > 0.2 then
			local w = flat(o[1] - a)
			local s = cross(w, u) / denom
			local k = cross(w, t) / denom
			local half = (o[3] / 2) / math.abs(denom)
			if k > -3 and k < plen + 3 and s > -half and s < len + half then
				table.insert(cuts, { s - half, s + half })
			end
		end
	end
	table.sort(cuts, function(x, y)
		return x[1] < y[1]
	end)
	local runs, at = {}, 0
	for _, c in cuts do
		if c[1] > at then
			table.insert(runs, { at, math.min(c[1], len) })
		end
		at = math.max(at, c[2])
	end
	if at < len then
		table.insert(runs, { at, len })
	end
	local base = Vector3.new(a.X, top, a.Z)
	for _, run in runs do
		local l = run[2] - run[1]
		if l > 0.3 then
			local mid = base + t * ((run[1] + run[2]) / 2)
			local cf = CFrame.lookAt(mid, mid + t)
			part(railings, "Curb", Vector3.new(0.8, 2.5, l), cf + Vector3.new(0, 1.25, 0), GLASS[layer], M.Glass, {
				Transparency = 0.35,
				CastShadow = false,
			})
			part(railings, "EdgeWall", Vector3.new(1, WALL_H, l), cf + Vector3.new(0, WALL_H / 2, 0), GLASS[layer], M.SmoothPlastic, {
				Transparency = 1,
				CastShadow = false,
			})
		end
	end
end

-- A flat platform x0..x1, z0..z1 with its top at `top`; curbs on the listed sides
-- ("n", "s", "e", "w"), each run from c0 to c1 along it (defaults: the whole side).
local function platform(layer, name, x0, x1, z0, z1, top, color, material, sides)
	local p = part(
		floors,
		name,
		Vector3.new(x1 - x0, 4, z1 - z0),
		CFrame.new((x0 + x1) / 2, top - 2, (z0 + z1) / 2),
		color,
		material
	)
	for side, span in sides or {} do
		local c0, c1 = span[1], span[2]
		if side == "n" then
			edge(layer, Vector3.new(c0 or x0, 0, z1 - 0.5), Vector3.new(c1 or x1, 0, z1 - 0.5), top)
		elseif side == "s" then
			edge(layer, Vector3.new(c0 or x0, 0, z0 + 0.5), Vector3.new(c1 or x1, 0, z0 + 0.5), top)
		elseif side == "e" then
			edge(layer, Vector3.new(x1 - 0.5, 0, c0 or z0), Vector3.new(x1 - 0.5, 0, c1 or z1), top)
		elseif side == "w" then
			edge(layer, Vector3.new(x0 + 0.5, 0, c0 or z0), Vector3.new(x0 + 0.5, 0, c1 or z1), top)
		end
	end
	return p
end

-- A straight bridge from a to b (its top at `top`), `w` wide, with side curbs; the ends run
-- `over` studs onto what they join. Returns the deck part (or nil when tiles is set).
local function bridge(layer, name, a, b, w, top, color, material, opts)
	opts = opts or {}
	local d = flat(b - a)
	local u = d.Unit
	local len = d.Magnitude
	table.insert(OPEN[layer], { a - u * 4, b + u * 4, w })
	local right = u:Cross(Vector3.yAxis)
	local deck
	local mid = Vector3.new((a.X + b.X) / 2, top - 2, (a.Z + b.Z) / 2)
	local cf = CFrame.lookAt(mid, mid + u)
	if not opts.noDeck then
		deck = part(floors, name, Vector3.new(w, 4, len + 2 * (opts.over or 3)), cf, color, material, opts.props)
	end
	for _, s in { 1, -1 } do
		local off = right * s * (w / 2 - 0.4)
		local s0, s1 = opts.sideFrom or -(opts.over or 3), len + (opts.sideTo or (opts.over or 3))
		-- A side that runs into a ring's inner edge at a slant goes on until it meets that
		-- ring's curb (and 1.5 past it), so no gap is left in the corner.
		for _, ring in opts.rings or {} do
			local o = flat(a + off - Vector3.new(KX, 0, KZ))
			local bq = 2 * o:Dot(u)
			local cq = o:Dot(o) - (ring.r + 0.5) ^ 2
			local disc = bq * bq - 4 * cq
			if disc >= 0 then
				if ring.at == "b" then -- leaving the circle: the far crossing
					s1 = math.max(s1, (-bq + math.sqrt(disc)) / 2 + 1.5)
				else -- coming in from the ring: the near crossing
					s0 = math.min(s0, (-bq - math.sqrt(disc)) / 2 - 1.5)
				end
			end
		end
		edge(layer, a + u * s0 + off, a + u * s1 + off, top)
	end
	return deck
end

---------------------------------------------------------------- structure: ring decks

local function ringDeck(layer, a0, a1)
	local rin = R_IN[layer]
	local top = Y[layer]
	local span = a1 - a0
	local n = math.ceil(span / 10)
	local step = span / n
	local width = R_OUT - rin
	local len = 2 * R_OUT * math.tan(math.rad(step / 2)) + 1
	local segs = {}
	for i = 0, n - 1 do
		local mid = a0 + (i + 0.5) * step
		local cf = frame((rin + R_OUT) / 2, mid, top - 2)
		part(floors, `Deck{layer}`, Vector3.new(width, 4, len), cf, DECK[layer], M.Slate)
		table.insert(segs, { mid = mid, cf = cf })
	end
	return segs, len, width
end

-- Inner-edge curbs of a ring's segments (after its bridges are registered).
local function ringCurbs(layer, segs, len)
	local rin = R_IN[layer]
	for _, s in segs do
		local t = math.rad(s.mid)
		local tangent = Vector3.new(-math.sin(t), 0, math.cos(t))
		local c = polar(rin + 0.5, s.mid)
		edge(layer, c - tangent * len / 2, c + tangent * len / 2, Y[layer])
	end
end

---------------------------------------------------------------- L1: the horseshoe, the ledge, the landing, the bridges

local L1A, L1B = 292, 608 -- the horseshoe, the long way round from south-east to south-west
local segs1, len1, width1 = ringDeck(1, L1A, L1B)

-- The entrance ledge from Cave 2's tunnel, and the Chime Gate bridge's invisible deck (its
-- crystal tiles grow from the gate's pieces; build_cave3_world.luau).
local LEDGE = { x0 = -26, x1 = -2, z0 = 544, z1 = 568 }
local LANDING = { x0 = -36, x1 = 8, z0 = 598, z1 = 626 }
local chimeA, chimeB = Vector3.new(-14, 0, LEDGE.z1), Vector3.new(-14, 0, LANDING.z0)
bridge(1, "ChimeBridgeDeck", chimeA, chimeB, 12, Y[1], GLASS[1], M.Glass, {
	over = 1,
	props = { Transparency = 1 },
})
local eastA, eastB = Vector3.new(LANDING.x1, 0, 612), Vector3.new(73, 0, 612)
local westA, westB = Vector3.new(LANDING.x0, 0, 612), Vector3.new(-101, 0, 612)
bridge(1, "EchoBridgeEast", eastA, eastB, 12, Y[1], Color3.fromRGB(226, 232, 240), M.Glass, {
	sideTo = -4,
	rings = { { at = "b", r = R_IN[1] } },
	props = { Transparency = 0.1, Reflectance = 0.15 },
})
bridge(1, "EchoBridgeWest", westA, westB, 12, Y[1], Color3.fromRGB(226, 232, 240), M.Glass, {
	sideTo = -4,
	rings = { { at = "b", r = R_IN[1] } },
	props = { Transparency = 0.1, Reflectance = 0.15 },
})
-- The Shard Bridge: glass tiles 4 x 4 from the west gallery (x -126) to the shoulder
-- platform (x -78); the glowing ones crack and flash when touched (CrystalCaveController)
-- and end a run of the challenge (JournalService, ChallengeFail).
local SHARD = { x0 = -78, x1 = -62, z0 = 680, z1 = 700 }
local shardA, shardB = Vector3.new(-127, 0, 690), Vector3.new(SHARD.x0, 0, 690)
bridge(1, "ShardBridge", shardA, shardB, 12, Y[1], GLASS[1], M.Glass, { noDeck = true, over = 0, sideFrom = -1.5, sideTo = 1.5, rings = { { at = "a", r = R_IN[1] } } })
local GLOW = { -- per row (west to east): which of the three tiles (south to north) glow
	{},
	{ 1 },
	{ 3 },
	{ 1, 2 },
	{ 3 },
	{ 2, 3 },
	{ 1 },
	{ 1, 3 },
	{ 2 },
	{ 2, 3 },
	{ 1 },
	{},
}
for row = 1, 12 do
	local x = -126 + (row - 0.5) * 4
	for col = 1, 3 do
		local z = 690 + (col - 2) * 4
		local glow = table.find(GLOW[row], col) ~= nil
		local tile = part(
			floors,
			if glow then "ChallengeFail" else "ShardTile",
			Vector3.new(3.9, 1, 3.9),
			CFrame.new(x, Y[1] - 0.5, z),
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
-- A thin frame under the tiles, so the bridge reads as one span.
for _, s in { 1, -1 } do
	part(floors, "ShardRail", Vector3.new(48, 1, 0.6), CFrame.new(-102, Y[1] - 1.5, 690 + s * 6), GLASS[1], M.Glass, {
		Transparency = 0.2,
		CastShadow = false,
	})
end

-- Edges of the ledge, the landing and the shoulder platform (after the bridges, so the
-- curbs know their openings).
platform(1, "Ledge", LEDGE.x0, LEDGE.x1, LEDGE.z0, LEDGE.z1, Y[1], Color3.fromRGB(176, 182, 206), M.Slate, {
	e = { 548, LEDGE.z1 },
	w = { 548, LEDGE.z1 },
	n = {},
})
platform(1, "Landing", LANDING.x0, LANDING.x1, LANDING.z0, LANDING.z1, Y[1], Color3.fromRGB(206, 214, 236), M.Marble, {
	n = {},
	s = {},
	e = {},
	w = {},
})
platform(1, "ShoulderPlatform", SHARD.x0, SHARD.x1, SHARD.z0, SHARD.z1, Y[1], Color3.fromRGB(206, 214, 236), M.Marble, {
	n = {},
	s = {},
	e = {},
	w = {},
})
ringCurbs(1, segs1, len1)
-- The horseshoe's two ends.
for _, e in { { segs1[1], -1 }, { segs1[#segs1], 1 } } do
	local cf = e[1].cf
	local endC = cf.Position + cf.LookVector * 0 + cf.ZVector * (e[2] * (len1 / 2 - 0.5))
	edge(1, endC - cf.XVector * (width1 / 2 + 1), endC + cf.XVector * (width1 / 2 + 2), Y[1])
end
task.wait()

---------------------------------------------------------------- L2 to L4: full rings, the balcony and the basin

local segs2, len2 = ringDeck(2, 0, 360)
ringCurbs(2, segs2, len2)
task.wait()

local segs3, len3 = ringDeck(3, 0, 360)
-- The Singing Ledge: a balcony east toward his hands.
local BALCONY = { x0 = 42, x1 = 64, z0 = 680, z1 = 700 }
table.insert(OPEN[3], { Vector3.new(50, 0, 690), Vector3.new(70, 0, 690), 20 })
platform(3, "SingingLedge", BALCONY.x0, BALCONY.x1, BALCONY.z0, BALCONY.z1, Y[3], DECK[3], M.Slate, {
	w = {},
	n = { nil, 62 },
	s = { nil, 62 },
})
-- The Mirror Pool's basin terrace in front of his lap, and the bridge out to it.
local BASIN = { x0 = -34, x1 = 6, z0 = 630, z1 = 650 }
bridge(3, "BasinBridge", Vector3.new(-14, 0, 612), Vector3.new(-14, 0, BASIN.z0), 12, Y[3], DECK[3], M.Slate, {
	sideFrom = 2,
	over = 1,
	rings = { { at = "a", r = R_IN[3] } },
})
platform(3, "BasinTerrace", BASIN.x0, BASIN.x1, BASIN.z0, BASIN.z1, Y[3], Color3.fromRGB(92, 110, 186), M.Marble, {
	n = {},
	s = {},
	e = {},
	w = {},
})
ringCurbs(3, segs3, len3)
task.wait()

local segs4, len4 = ringDeck(4, 0, 360)
ringCurbs(4, segs4, len4)
task.wait()

---------------------------------------------------------------- L5: the floor, the fence round the throne

local segs5, len5 = ringDeck(5, 0, 360)
part(
	floors,
	"ThroneFloor",
	Vector3.new(4, 2 * R_IN[5] + 4, 2 * R_IN[5] + 4),
	CFrame.new(KX, Y[5] - 2, KZ) * CFrame.Angles(0, 0, math.rad(90)),
	DECK[5],
	M.Slate,
	{ Shape = Enum.PartType.Cylinder }
)
ringCurbs(5, segs5, len5)
task.wait()

---------------------------------------------------------------- the stair: mouths and flights (parts)

local function mouthFloor(deg, top, layer)
	part(floors, "Mouth", Vector3.new(TUN_R + 4 - 136, 4, 16), frame((136 + TUN_R + 4) / 2, deg, top - 2), DECK[layer], M.Slate)
end

-- Ramp parts along the centre radius, 3 degrees each.
local function flightParts(d0, d1, y0, y1, layer, name)
	local deg = d0 - 3
	while deg < d1 + 3 do
		local nextDeg = math.min(deg + 3, d1 + 3)
		local a = polar(TUN_R, deg, flightFloor(d0, d1, y0, y1, deg))
		local b = polar(TUN_R, nextDeg, flightFloor(d0, d1, y0, y1, nextDeg))
		local cf = CFrame.lookAt((a + b) / 2, b)
		part(floors, name, Vector3.new(14, 2, (b - a).Magnitude + 1.2), cf * CFrame.new(0, -1, 0), DECK[layer], M.Slate)
		deg = nextDeg
	end
end

for k, t in TUNNELS do
	mouthFloor(t[1], Y[k], k)
	mouthFloor(t[2], Y[k + 1], k + 1)
	flightParts(t[1], t[2], Y[k], Y[k + 1], k + 1, `Stair{k}`)
	task.wait()
end
do
	local d0, d1 = HUM_ACCESS[1], HUM_ACCESS[2]
	mouthFloor(d0, Y[5], 5)
	flightParts(d0, d1, Y[5], -248, 5, "HumStair")
	local a = polar(TUN_R, d1, -248)
	local b = HC + (flat(a - HC)).Unit * 30
	local b2 = Vector3.new(b.X, HUM_Y, b.Z)
	local cf = CFrame.lookAt((a + b2) / 2, b2)
	part(floors, "HumStair", Vector3.new(14, 2, (b2 - a).Magnitude + 8), cf * CFrame.new(0, -1, 0), DECK[5], M.Slate)
end

-- Each flight belongs to the layer below it (it is behind that layer's blocker, at its top),
-- though its upper part lies in the upper layer's height band: LayerVolume boxes tell
-- place_nodes not to put the upper layer's rocks there.
local volumes = folder(structure, "Volumes")
for k, t in TUNNELS do
	for deg = t[1] - 3, t[2] + 3, 6 do
		local f = flightFloor(t[1], t[2], Y[k], Y[k + 1], deg + 3)
		local v = part(volumes, "LayerVolume", Vector3.new(20, 26, TUN_R * math.rad(6) + 1), frame(TUN_R + 1, deg + 3, f + 10), Color3.new(1, 1, 1), M.SmoothPlastic, {
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
		v:SetAttribute("Layer", k + 1)
	end
end

---------------------------------------------------------------- room floors, the Hum Chamber, the exit

for name, r in ROOMS do
	part(
		floors,
		name,
		Vector3.new(r[3] - r[2] + 2, 4, r[4] + 2),
		frame((r[2] + r[3]) / 2, r[1], Y[r[5]] - 2),
		DECK[r[5]],
		M.Slate
	)
end
for i = 0, 7 do
	local r0 = 136 + i * 8
	part(floors, "CrystalThroat", Vector3.new(10, 4, 28 - i * 1.6), frame(r0 + 4.5, THROAT, Y[4] - 2), DECK[4], M.Slate)
end
part(
	floors,
	"HumFloor",
	Vector3.new(4, 72, 72),
	CFrame.new(HC.X, HUM_Y - 2, HC.Z) * CFrame.Angles(0, 0, math.rad(90)),
	Color3.fromRGB(70, 46, 50),
	M.Slate,
	{ Shape = Enum.PartType.Cylinder }
)
part(floors, "ExitFloor", Vector3.new(20, 4, 874 - (HC.Z + 26)), CFrame.new(-14, HUM_Y - 2, (874 + HC.Z + 26) / 2), Color3.fromRGB(96, 52, 44), M.Slate)
task.wait()

---------------------------------------------------------------- markers for later steps

local marks = folder(cave3, "CaveMarks")
local function mark(name, pos, attrs)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(2, 2, 2)
	p.CFrame = if typeof(pos) == "CFrame" then pos else CFrame.new(pos)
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
mark("King", Vector3.new(KX, Y[5], KZ), { Note = "KingStatue pivot: centre of the throne base on the floor, facing -z" })
mark("Ledge", Vector3.new(-14, Y[1], 556), { Layer = 1 })
mark("ChimeGate", Vector3.new(-14, Y[1], LEDGE.z1 + 1), { Layer = 1 })
mark("Landing", Vector3.new(-14, Y[1], 612), { Layer = 1 })
mark("Camp", polar(127, 90, Y[1]), { Layer = 1 })
mark("ShardStart", Vector3.new(-133, Y[1], 690), { Layer = 1 })
mark("ShardFinish", Vector3.new(-70, Y[1], 690), { Layer = 1 })
mark("BasinCentre", Vector3.new(-14, Y[3], 640), { Layer = 3 })
mark("SingingLedge", Vector3.new(53, Y[3], 690), { Layer = 3 })
mark("HumChamber", HC, { Layer = 5 })
mark("ExitEnd", Vector3.new(-14, HUM_Y, 872), { Layer = 5 })
for name, r in ROOMS do
	mark(name, frame((r[2] + r[3]) / 2, r[1], Y[r[5]]), {
		Layer = r[5],
		Deg = r[1],
		R0 = r[2],
		R1 = r[3],
		Width = r[4],
		Size = Vector3.new(r[3] - r[2], r[6], r[4]),
	})
end
for k, t in TUNNELS do
	mark("StairTop", frame(150, t[1], Y[k]), { Layer = k, Flight = k, Deg = t[1] })
	mark("StairFoot", frame(146, t[2], Y[k + 1]), { Layer = k + 1, Flight = k, Deg = t[2] })
end
mark("HumAccessTop", frame(146, HUM_ACCESS[1], Y[5]), { Layer = 5, Deg = HUM_ACCESS[1] })
mark("CrystalThroat", frame(168, THROAT, Y[4]), { Layer = 4, Deg = THROAT, Size = Vector3.new(64, 18, 24) })
mark("EasterEggSpot", Vector3.new(-31, Y[3], 647), {
	EasterEggSpot = true,
	Cave = 3,
	Layer = 3,
	Note = "reserved easter-egg hiding spot (empty): the crown reflection, at the basin's edge",
})
for i, key in { "Pocket1", "GeodeHeart", "Pocket3", "Pocket4", "Pocket5" } do
	local r = ROOMS[key]
	local e = ROOMS[if key == "GeodeHeart" then "GeodeEntry" else key .. "Entry"]
	local t = math.rad(r[1])
	local radial = Vector3.new(math.cos(t), 0, math.sin(t))
	local y = Y[r[5]]
	mark("PocketRoom", polar((r[2] + r[3]) / 2, r[1], y), {
		Layer = r[5],
		Index = i,
		Entry = polar((e[2] + e[3]) / 2, e[1], y),
		EntrySize = Vector3.new(e[4], 9, e[3] - e[2]),
		Dir = radial,
	})
end

local count = 0
for _, d in structure:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
return `cave 3 cathedral written: {count} structure parts`
