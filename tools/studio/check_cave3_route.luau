--!nocheck
-- Self-check for Cave 3's caverns (docs/caves/cave03-crystal-caverns.md, "REWORK 2026-12-10",
-- Self-check). Run in Studio's Edit data model after build_cave3_caverns.luau,
-- build_cave3_world.luau, build_exploration.luau and place_nodes.luau. Changes nothing for good:
-- gates and the vault door are opened and closed for the paths, then put back.
--
--   1. Main route, every blocker open: PathfindingService (radius 2, height 5, jumping on) from
--      Cave 2's tunnel over the grown bridge through all five layers to the Hum Chamber and on
--      into Cave 4's tube; then the side trips (Shard Bridge, Prism Chamber and vault, pockets,
--      Violet Hollow, Singing Ledge, Halo Cave, the far ends).
--   2. Passage size on the main route: width (rays left and right at 2.5 up, terrain and walls)
--      at every waypoint, and headroom there (the better of the waypoint and the passage's
--      centre: the path hugs inside corners under the ceiling's curve), against 10 x 14.
--   3. Slopes on the main route: the rise of the floor 4 studs behind to 4 ahead along the
--      path, at the passage's centre by every waypoint (max 25 degrees).
--   4. One blocker closed (the Chime Gate or a layer blocker): no path from the layer above
--      reaches any point on its layer or below. The vault door closed: no path into the vault.
--   5. Holes: from every walkable sample (a 4-stud grid over each layer's Areas), 8 directions:
--      where nothing stands within 5 studs and the floor under that point is more than 8 lower
--      and on another layer, it is a hole (no floor at all under it means it is in rock).
--   6. The King: none of his parts collide, take queries or touch; no path from the cavern's
--      floor reaches any floor point within 1.5 studs of his body (the fence stands 2 out).
--   7. Areas and rocks: every spawn point in its own layer's Area and in no other; each layer's
--      pocket has 12; the vault holds rocks (the Echo Crystal's place).
-- Returns a report with a SUMMARY line.

local PathfindingService = game:GetService("PathfindingService")

local cave3 = workspace.World.Caves.Cave3
local marks = cave3.CaveMarks
local out = {}
local function say(s)
	table.insert(out, s)
end

local geo = RaycastParams.new()
geo.FilterType = Enum.RaycastFilterType.Include
geo.FilterDescendantsInstances =
	{ workspace.Terrain, cave3.Structure.Floors, workspace.World.Caves.Cave4.Structure.Floors }
local solid = RaycastParams.new() -- terrain, floors, invisible walls, closed gates and doors
solid.FilterType = Enum.RaycastFilterType.Include

local function mark(name, layer)
	for _, m in marks:GetChildren() do
		if m.Name == name and (not layer or m:GetAttribute("Layer") == layer) then
			return m
		end
	end
	error("no mark " .. name)
end
local function ground(x, z, y)
	local r = workspace:Raycast(Vector3.new(x, y + 10, z), Vector3.new(0, -24, 0), geo)
	return if r then Vector3.new(x, r.Position.Y, z) else nil
end
local function g(x, z, y)
	return ground(x, z, y) or Vector3.new(x, y, z)
end

-- Gates: every collider, plus the vault door.
local gates = {}
for _, d in cave3:GetDescendants() do
	if d.Name == "Gate" and d:IsA("BasePart") and d.Parent ~= marks then
		local layer = tonumber(string.match(d.Parent.Name, "^Layer(%d)$")) or 1
		gates[layer] = d
	end
end
local vaultDoor = cave3.Dressing.Layer1:FindFirstChild("VaultDoor")
local function setGates(closedLayer)
	for layer, gp in gates do
		gp.CanCollide = layer == closedLayer
	end
end
local function refreshSolid()
	local list = { workspace.Terrain, cave3.Structure, workspace.World.Caves.Cave4.Structure.Floors }
	if vaultDoor.CanCollide then
		table.insert(list, vaultDoor)
	end
	for _, gp in gates do
		if gp.CanCollide then
			table.insert(list, gp)
		end
	end
	for _, d in cave3.Dressing.Layer1:GetChildren() do
		if d.Name == "ShardTile" or d.Name == "ChallengeFail" then
			table.insert(list, d)
		end
	end
	solid.FilterDescendantsInstances = list
end

local AGENT = { AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, AgentCanClimb = false, WaypointSpacing = 4 }
local function path(a, b)
	local p = PathfindingService:CreatePath(AGENT)
	local ok = pcall(function()
		p:ComputeAsync(a + Vector3.new(0, 3, 0), b + Vector3.new(0, 3, 0))
	end)
	if not ok then
		return "Error", {}
	end
	local status = p.Status.Name
	local wps = if status == "Success" then p:GetWaypoints() else {}
	if status == "Success" and #wps > 0 and (wps[#wps].Position - (b + Vector3.new(0, 3, 0))).Magnitude > 8 then
		status = "Short"
	end
	return status, wps
end

---------------------------------------------------------------- the route points

local GATE = {}
for l = 2, 5 do
	GATE[l] = mark("Gate", l)
end
local function before(l, d)
	local m = GATE[l]
	local p = m.Position - m.CFrame.LookVector * (d or 12)
	return g(p.X, p.Z, m.Position.Y)
end
local function after(l, d)
	local m = GATE[l]
	local p = m.Position + m.CFrame.LookVector * (d or 12)
	return g(p.X, p.Z, m.Position.Y)
end

local MAIN = {
	{ "Cave 2's tunnel", g(-14, 524, -130) },
	{ "the ledge", g(-14, 566, -130) },
	{ "over the grown bridge", g(54, 566, -130) },
	{ "Echo Hall south", g(118, 592, -129) },
	{ "Echo Hall middle", g(150, 690, -128) },
	{ "the camp", mark("Camp").Position + Vector3.new(0, 0, -6) },
	{ "before blocker 2", before(2) },
	{ "the Glass Narrows", after(2) },
	{ "the Narrows' west end", g(-75, 826, -152) },
	{ "the Chime Gallery", g(-190, 745, -155) },
	{ "the gallery's south end", g(-177, 664, -162) },
	{ "before blocker 3", before(3) },
	{ "the shelf's west end", after(3, 16) },
	{ "the Mirror Pool", g(-14, 600, -174) },
	{ "the shelf's east end", g(60, 606, -174) },
	{ "before blocker 4", before(4) },
	{ "into Refraction Deep", after(4, 30) },
	{ "Refraction Deep", g(158, 575, -196) },
	{ "the Crystal Throat", g(128, 645, -203) },
	{ "before blocker 5", before(5) },
	{ "the Great Cavern's floor", after(5, 16) },
	{ "in front of the throne", g(-10, 655, -218) },
	{ "round the throne (east)", g(50, 726, -219) },
	{ "the Hum Chamber", mark("HumChamber").Position },
	{ "the exit tunnel", g(-55, 852, -240) },
	{ "Cave 4's tube", g(-14, 874, -256) },
	{ "into Cave 4", g(-14, 900, -256) },
}
local SIDE = {
	{ "Echo Hall middle", "the Shard Bridge's far end", g(150, 690, -128), mark("ShardFinish").Position },
	{ "Echo Hall middle", "the Prism Chamber", g(150, 722, -128), mark("PrismChamber").Position },
	{ "the Prism Chamber", "the vault (door open)", mark("PrismChamber").Position, mark("Vault").Position, "vault" },
	{ "the camp", "Echo Hall's north-west end", mark("Camp").Position, g(122, 810, -130) },
	{ "the Chime Gallery", "the workshop", g(-190, 745, -155), mark("Workshop").Position },
	{ "the Chime Gallery", "the gallery's north end", g(-190, 745, -155), g(-160, 805, -150) },
	{ "the gallery's south end", "Violet Hollow", g(-177, 664, -162), mark("VioletHollow").Position },
	{ "the Mirror Pool", "the Quartz Forest", g(-14, 600, -174), mark("QuartzForest").Position },
	{ "the Mirror Pool", "the Singing Ledge", g(-14, 600, -174), mark("SingingLedge").Position },
	{ "Refraction Deep", "the Halo Cave", g(158, 575, -196), mark("HaloCave").Position },
	{ "Refraction Deep", "its south end", g(158, 575, -196), g(165, 540, -197) },
	{ "the Great Cavern's floor", "its west side", g(60, 680, -218), g(-90, 690, -218) },
	{ "the Great Cavern's floor", "round the throne (west)", g(-10, 655, -218), g(-70, 726, -219) },
	{ "the Hum Chamber", "its west side", mark("HumChamber").Position, g(-36, 790, -228) },
	{ "the Hum Chamber", "the west ramp", mark("HumChamber").Position, g(-70, 726, -219) },
}
-- Pocket rooms (their cracked walls are lifted for the path).
for _, m in marks:GetChildren() do
	if m.Name == "PocketRoom" then
		local e = m:GetAttribute("Entry")
		local d = m:GetAttribute("Dir")
		table.insert(SIDE, {
			`layer {m:GetAttribute("Layer")}`,
			`pocket {m:GetAttribute("Layer")}`,
			g(e.X - d.X * 12, e.Z - d.Z * 12, e.Y),
			m.Position,
			"pocket",
		})
	end
end
local pocketWalls = {}
for l = 1, 5 do
	local pf = cave3[`Layer{l}`]:FindFirstChild("Pockets")
	for _, d in if pf then pf:GetDescendants() else {} do
		if d:IsA("BasePart") and d.CanCollide then
			table.insert(pocketWalls, d)
		end
	end
end

---------------------------------------------------------------- 1-3. the main route, sizes, slopes

setGates(nil)
vaultDoor.CanCollide = true
refreshSolid()
local fails, minW, minWAt, minH, minHAt, maxSlope, maxSlopeAt = 0, 1e9, "", 1e9, "", 0, ""
for i = 1, #MAIN - 1 do
	local a, b = MAIN[i], MAIN[i + 1]
	local status, wps = path(a[2], b[2])
	local nj = 0
	for k, w in wps do
		if w.Action == Enum.PathWaypointAction.Jump then
			nj += 1
		end
		local p = w.Position
		local dn = workspace:Raycast(p + Vector3.new(0, 2, 0), Vector3.new(0, -8, 0), solid)
		if dn then
			local fy = dn.Position.Y
			local nxt = wps[math.min(k + 1, #wps)].Position - wps[math.max(k - 1, 1)].Position
			nxt = Vector3.new(nxt.X, 0, nxt.Z)
			if nxt.Magnitude > 0.5 then
				-- The passage across the waypoint: walls left and right at 2.5 up. Its height and
				-- slope are read at its centre (the path hugs inside corners, under the ceiling's curve).
				local u = nxt.Unit
				local side = u:Cross(Vector3.yAxis)
				local at = Vector3.new(p.X, fy + 2.5, p.Z)
				local l = workspace:Raycast(at, side * 60, solid)
				local r = workspace:Raycast(at, -side * 60, solid)
				local ld, rd = l and l.Distance or 60, r and r.Distance or 60
				local width = ld + rd
				local here = `{a[1]} -> {b[1]} at {math.floor(p.X)}, {math.floor(fy)}, {math.floor(p.Z)}`
				if width < minW then
					minW, minWAt = width, here
				end
				local c = if l and r then at + side * (ld - rd) / 2 else at
				local cf = workspace:Raycast(c + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), geo)
				if cf then
					local cy = cf.Position.Y
					local up = workspace:Raycast(Vector3.new(c.X, cy + 0.5, c.Z), Vector3.new(0, 80, 0), solid)
					local upHere = workspace:Raycast(Vector3.new(p.X, fy + 0.5, p.Z), Vector3.new(0, 80, 0), solid)
					local h =
						math.max(if up then up.Distance + 0.5 else 80, if upHere then upHere.Distance + 0.5 else 80)
					if h < minH then
						minH, minHAt = h, here
					end
					-- The slope: floor 4 studs behind and 4 ahead along the path (two 4-stud voxels;
					-- shorter spans read single voxel steps), at the centre.
					local r1 = workspace:Raycast(Vector3.new(c.X, cy + 5, c.Z) - u * 4, Vector3.new(0, -12, 0), geo)
					local r2 = workspace:Raycast(Vector3.new(c.X, cy + 5, c.Z) + u * 4, Vector3.new(0, -12, 0), geo)
					if r1 and r2 and w.Action ~= Enum.PathWaypointAction.Jump then
						local ang = math.deg(math.atan(math.abs(r2.Position.Y - r1.Position.Y) / 8))
						if ang > maxSlope then
							maxSlope, maxSlopeAt = ang, here
						end
					end
				end
			end
		end
	end
	if status ~= "Success" then
		fails += 1
	end
	say(`route  {a[1]} -> {b[1]}: {status} ({#wps} waypoints{if nj > 0 then `, {nj} jumps` else ""})`)
	task.wait()
end
say(string.format("size   narrowest %.1f (%s); lowest headroom %.1f (%s)", minW, minWAt, minH, minHAt))
say(string.format("slope  steepest ground under the route %.1f degrees (%s)", maxSlope, maxSlopeAt))

local sideFails = 0
for _, s in SIDE do
	if s[5] == "vault" then
		vaultDoor.CanCollide = false
	elseif s[5] == "pocket" then
		for _, w in pocketWalls do
			w.CanCollide = false
		end
	end
	local status, wps = path(s[3], s[4])
	vaultDoor.CanCollide = true
	for _, w in pocketWalls do
		w.CanCollide = true
	end
	if status ~= "Success" then
		sideFails += 1
	end
	say(`side   {s[1]} -> {s[2]}: {status} ({#wps} waypoints)`)
	task.wait()
end

---------------------------------------------------------------- 4. one blocker closed

-- From the layer above each gate to points on its layer and every layer below.
local BELOW = {
	[1] = { MAIN[3][2], MAIN[5][2], MAIN[10][2], MAIN[14][2], MAIN[18][2], MAIN[22][2] },
	[2] = { MAIN[8][2], MAIN[10][2], MAIN[14][2], MAIN[18][2], MAIN[22][2] },
	[3] = { MAIN[13][2], MAIN[14][2], MAIN[18][2], MAIN[22][2] },
	[4] = { MAIN[17][2], MAIN[18][2], MAIN[22][2] },
	[5] = { MAIN[21][2], MAIN[22][2], MAIN[24][2] },
}
local FROM = { [1] = MAIN[2][2], [2] = MAIN[6][2], [3] = MAIN[11][2], [4] = MAIN[15][2], [5] = MAIN[19][2] }
local leaks = 0
for l = 1, 5 do
	setGates(l)
	refreshSolid()
	local res = {}
	for _, p in BELOW[l] do
		local status = path(FROM[l], p)
		if status == "Success" then
			leaks += 1
		end
		table.insert(res, status)
		task.wait()
	end
	say(`closed {if l == 1 then "the Chime Gate" else `blocker {l}`}: {table.concat(res, ", ")}`)
end
setGates(nil)
vaultDoor.CanCollide = true
refreshSolid()
do
	local status = path(mark("PrismChamber").Position, mark("Vault").Position)
	if status == "Success" then
		leaks += 1
	end
	say(`closed the vault door: {status}`)
end

---------------------------------------------------------------- 5. holes and layers

local AREAS = {}
for l = 1, 5 do
	AREAS[l] = {}
	for _, a in (if l == 1 then cave3 else cave3[`Layer{l}`]):GetChildren() do
		if a.Name == "Area" and a:IsA("BasePart") and not a:GetAttribute("FastTravel") then
			table.insert(AREAS[l], a)
		end
	end
end
local function inside(box, p, margin)
	local q = box.CFrame:PointToObjectSpace(p)
	local s = box.Size / 2 + Vector3.one * (margin or 0)
	return math.abs(q.X) <= s.X and math.abs(q.Y) <= s.Y and math.abs(q.Z) <= s.Z
end
local function layerAt(p)
	for l = 1, 5 do
		for _, a in AREAS[l] do
			if inside(a, p) then
				return l
			end
		end
	end
	return nil
end
-- A ray that starts inside terrain does not see it: read the voxel instead.
local function inRock(p)
	local c = Vector3.new(math.floor(p.X / 4) * 4, math.floor(p.Y / 4) * 4, math.floor(p.Z / 4) * 4)
	local _, occ = workspace.Terrain:ReadVoxels(Region3.new(c, c + Vector3.new(4, 4, 4)), 4)
	return occ[1][1][1] > 0.5
end
-- A sample standing inside an invisible wall (walls overlap a floor's edge by a stud or two).
local function inWall(p)
	for _, w in cave3.Structure.Railings:GetChildren() do
		local o = w.CFrame:PointToObjectSpace(p)
		if math.abs(o.X) <= w.Size.X / 2 and math.abs(o.Y) <= w.Size.Y / 2 and math.abs(o.Z) <= w.Size.Z / 2 then
			return true
		end
	end
	return false
end
local holes, samples, holeAt, wrongLayer, wrongAt = 0, 0, {}, 0, {}
local DIRS = {}
for k = 0, 7 do
	local a = k * math.pi / 4
	table.insert(DIRS, Vector3.new(math.cos(a), 0, math.sin(a)))
end
local walkable = {}
for l = 1, 5 do
	for _, a in AREAS[l] do
		local lo, hi = a.Position - a.Size / 2, a.Position + a.Size / 2
		for x = lo.X + 2, hi.X - 2, 4 do
			for z = lo.Z + 2, hi.Z - 2, 4 do
				local y = hi.Y
				while y > lo.Y do
					local r = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, -(y - lo.Y), 0), geo)
					if not r then
						break
					end
					local f = r.Position
					local open = not workspace:Raycast(f + Vector3.new(0, 0.3, 0), Vector3.new(0, 5, 0), solid)
					if open and r.Normal.Y > 0.6 and inside(a, f + Vector3.new(0, 2, 0)) then
						samples += 1
						table.insert(walkable, f)
						local at = layerAt(f + Vector3.new(0, 3, 0))
						if at ~= l then
							wrongLayer += 1
							if #wrongAt < 6 then
								table.insert(
									wrongAt,
									`{math.floor(f.X)}, {math.floor(f.Y)}, {math.floor(f.Z)} (L{l} in {at or "none"})`
								)
							end
						end
						for _, d in DIRS do
							local q = f + Vector3.new(0, 2, 0)
							if not workspace:Raycast(q, d * 5, solid) then
								local land = workspace:Raycast(q + d * 5, Vector3.new(0, -300, 0), solid)
								local drop = if land then f.Y - land.Position.Y else 1e9
								-- No floor at all under a point in the cave means the point is in rock.
								if
									land
									and drop > 8
									and not inRock(q + d * 5)
									and not inWall(q)
									and layerAt(land.Position + Vector3.new(0, 3, 0)) ~= l
								then
									holes += 1
									if #holeAt < 8 then
										table.insert(
											holeAt,
											`{math.floor(f.X)}, {math.floor(f.Y)}, {math.floor(f.Z)} toward {math.floor(
												d.X * 10
											) / 10}, {math.floor(d.Z * 10) / 10}`
										)
									end
									break
								end
							end
						end
					end
					y = f.Y - 6
				end
			end
			task.wait()
		end
	end
end
say(
	`holes  {samples} walkable samples, {holes} beside a drop to another layer with no wall{if #holeAt > 0
		then ": " .. table.concat(holeAt, "; ")
		else ""}`
)
say(
	`layers {wrongLayer} walkable samples outside their own layer's Area{if #wrongAt > 0
		then ": " .. table.concat(wrongAt, "; ")
		else ""}`
)

---------------------------------------------------------------- 6. the King

local kingReach = 0
do
	local king = cave3.KingStatue
	local bad = 0
	for _, p in king:GetDescendants() do
		if p:IsA("BasePart") and (p.CanCollide or p.CanQuery or p.CanTouch) then
			bad += 1
		end
	end
	-- Floor points within 4 studs of his body: can anyone walk there from the cavern's floor?
	local near = {}
	for _, f in walkable do
		local q = f + Vector3.new(0, 2.5, 0)
		for _, p in king:GetDescendants() do
			if p:IsA("BasePart") then
				local o = p.CFrame:PointToObjectSpace(q)
				if (o - o:Max(-p.Size / 2):Min(p.Size / 2)).Magnitude < 1.5 then
					table.insert(near, f)
					break
				end
			end
		end
	end
	local reach, tried = 0, 0
	local step = math.max(1, math.floor(#near / 24))
	for n = 1, #near, step do
		tried += 1
		if path(MAIN[21][2], near[n]) == "Success" then
			reach += 1
		end
		task.wait()
	end
	kingReach = reach
	say(
		`king   {bad} parts collide, query or touch; {#near} floor points within 1.5 of his body, {tried} tried, {reach} reachable from the cavern floor`
	)
end

---------------------------------------------------------------- 7. Areas and rocks

local spawnBad, spawnOther, counts = 0, 0, {}
local vaultBox
for _, h in cave3.Journal:GetChildren() do
	if h.Name == "Hidden" and h:GetAttribute("Discovery") == "3.hidden.1" then
		vaultBox = h
	end
end
local inVault = 0
for l = 1, 5 do
	local spawns = cave3[`Layer{l}`].NodeSpawns:GetChildren()
	counts[l] = #spawns
	for _, s in spawns do
		local own = false
		for _, a in AREAS[l] do
			if inside(a, s.Position, 1) then
				own = true
			end
		end
		if vaultBox and inside(vaultBox, s.Position) then
			own = true
			inVault += 1
		end
		if not own then
			spawnBad += 1
		end
		for m = 1, 5 do
			if m ~= l then
				for _, a in AREAS[m] do
					if inside(a, s.Position) then
						spawnOther += 1
					end
				end
			end
		end
	end
end
local pocketCounts = {}
for l = 1, 5 do
	local n = 0
	local pf = cave3[`Layer{l}`]:FindFirstChild("Pockets")
	for _, d in if pf then pf:GetDescendants() else {} do
		if d.Parent and d.Parent.Name == "NodeSpawns" then
			n += 1
		end
	end
	table.insert(pocketCounts, `L{l} {n}`)
end
say(
	`spawns per layer {table.concat(counts, " / ")}; {spawnBad} outside their own layer's Area, {spawnOther} in another layer's; {inVault} in the vault`
)
say(`pockets {table.concat(pocketCounts, ", ")}`)

for _, gp in gates do
	gp.CanCollide = true
end
vaultDoor.CanCollide = true

say(
	string.format(
		"SUMMARY main-route failures %d, side-trip failures %d, gate/door leaks %d, king reachable %d, holes %d, samples in the wrong layer %d, spawns misplaced %d/%d, narrowest %.1f, lowest %.1f, steepest %.1f",
		fails,
		sideFails,
		leaks,
		kingReach,
		holes,
		wrongLayer,
		spawnBad,
		spawnOther,
		minW,
		minH,
		maxSlope
	)
)
return table.concat(out, "\n")
