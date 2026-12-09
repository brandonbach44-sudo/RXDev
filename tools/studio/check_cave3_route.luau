--!nocheck
-- Self-check for Cave 3, the crystal cathedral (docs/caves/README.md, How a cave is built;
-- docs/caves/cave03-crystal-caverns.md, Build order). Run in Studio's Edit data model (Studio
-- MCP execute_luau) after build_cave3_world.luau, build_exploration.luau and place_nodes.luau.
-- It changes nothing (gates and pocket walls are put back as they were).
--
--   1. Main route, every gate open: PathfindingService (agent radius 2, height 5, jumping
--      allowed) leg by leg from Cave 2's exit ledge across the Chime Gate bridge, round Echo
--      Hall to the stair, down every flight and layer to the Hum Chamber, out to Cave 4's gate
--      and into Cave 4. Along the main legs: passage width (rays to both sides at 2.5 and 6
--      studs up; the invisible edge walls count) and height against 10 x 14, ground under
--      every waypoint.
--   2. Closed gates: with one gate shut (the others open) no path may reach the far side:
--      the Chime Gate (ledge -> landing) and each layer blocker (layer k -> layer k + 1). A
--      path there would mean a fall, a bridge or a gap round the blocker.
--   3. Curbs: every Railings wall is at least 10 tall; rays out from every deck's inner edge
--      (every 2 degrees, at 1 to 19 studs up) must hit a curb wall, unless a walkway carries
--      on there (a floor under the point 4 studs out).
--   4. The King: nothing in KingStatue collides, is queryable or touchable, and every
--      walkable floor point (Structure.Floors, sampled every 2 studs; the throne floor inside
--      the fence is skipped) is at least 12 studs from every part of him.
--   5. Areas, spawn points and pockets: each layer's spawns inside that layer's Areas (or its
--      own stair flight), none in another layer's flight; one pocket per layer.
-- Returns a report.

local PathfindingService = game:GetService("PathfindingService")

local Caves = workspace.World.Caves
local cave3 = Caves.Cave3
local MIN_W, MIN_H = 10, 14
local KX, KZ = -14, 690
local Y = { -130, -152, -174, -196, -218 }
local R_IN = { 112, 96, 74, 54, 60 }
local report = {}
local function say(s)
	table.insert(report, s)
end

local function polar(r, deg, y)
	local t = math.rad(deg)
	return Vector3.new(KX + r * math.cos(t), y or 0, KZ + r * math.sin(t))
end

-- Gates: every Gate part in Cave 3 and Cave 4, by key ("3:1" for the Chime Gate).
local gates = {}
for _, caveFolder in { Caves.Cave3, Caves.Cave4 } do
	local cave = tonumber(string.match(caveFolder.Name, "%d+"))
	for _, d in caveFolder:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Gate" then
			local layer = tonumber(string.match(d.Parent.Name, "^Layer(%d+)$")) or 1
			gates[`{cave}:{layer}`] = d
			d:SetAttribute("_CanCollide", d.CanCollide)
		end
	end
end
local pocketWalls = {}
for _, d in cave3:GetDescendants() do
	if d:IsA("BasePart") and d.Name == "Wall" and d:GetAttribute("Pocket") then
		table.insert(pocketWalls, d)
		d:SetAttribute("_CanCollide", d.CanCollide)
		d.CanCollide = false
	end
end
local function openAll(except)
	for key, g in gates do
		g.CanCollide = key == except
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local excluded = {}
for _, d in workspace.World:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency >= 1 and d.Name ~= "EdgeWall" and d.Name ~= "ChimeBridgeDeck" or d.Name == "Gate" or d.Name == "Piece") then
		table.insert(excluded, d)
	end
end
params.FilterDescendantsInstances = excluded
params.IgnoreWater = true

local function ground(p)
	local r = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), params)
	return r and r.Position
end

local function width(at, dir)
	local right = dir:Cross(Vector3.yAxis)
	if right.Magnitude < 0.1 then
		return math.huge
	end
	right = right.Unit
	local best = math.huge
	for _, h in { 2.5, 6 } do
		local o = at + Vector3.new(0, h, 0)
		local a = workspace:Raycast(o, right * 40, params)
		local b = workspace:Raycast(o, -right * 40, params)
		best = math.min(best, (if a then (a.Position - o).Magnitude else 40) + (if b then (b.Position - o).Magnitude else 40))
	end
	return best
end

local function height(at)
	local r = workspace:Raycast(at + Vector3.new(0, 0.5, 0), Vector3.new(0, 60, 0), params)
	return if r then r.Position.Y - at.Y else 60
end

local narrow = {}
local function path(from, to)
	local p = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4 })
	local ok = pcall(function()
		p:ComputeAsync(from + Vector3.new(0, 2.5, 0), to + Vector3.new(0, 2.5, 0))
	end)
	return ok and p.Status == Enum.PathStatus.Success, p
end

local function leg(name, from, to, main)
	local ok, p = path(from, to)
	if not ok then
		say(`FAIL {name}: {p.Status.Name}`)
		return false
	end
	local wps = p:GetWaypoints()
	local length, jumps, minW, minH, floating = 0, 0, math.huge, math.huge, 0
	for i, wp in wps do
		if i > 1 then
			length += (wp.Position - wps[i - 1].Position).Magnitude
		end
		if wp.Action == Enum.PathWaypointAction.Jump then
			jumps += 1
		end
		if main and i > 1 and i < #wps then
			local dir = wps[i + 1].Position - wps[i - 1].Position
			dir = Vector3.new(dir.X, 0, dir.Z)
			local g = ground(wp.Position)
			if not g or wp.Position.Y - g.Y > 4 then
				floating += 1
			elseif dir.Magnitude > 0.1 then
				local w, h = width(g, dir.Unit), height(g)
				minW, minH = math.min(minW, w), math.min(minH, h)
				if w < MIN_W or h < MIN_H then
					table.insert(narrow, string.format("%s: %.1f wide, %.1f high at %d,%d,%d", name, w, h, g.X, g.Y, g.Z))
				end
			end
		end
	end
	say(string.format("ok   %s: %d waypoints, %d studs, %d jumps%s", name, #wps, length, jumps, if main
		then string.format(", min width %.1f, min height %.1f, floating %d", minW, minH, floating)
		else ""))
	return true
end

---------------------------------------------------------------- 1. the main route, gates open

local function stair(name, flight)
	for _, m in cave3.CaveMarks:GetChildren() do
		if m.Name == name and m:GetAttribute("Flight") == flight then
			return m.Position
		end
	end
end
local g4 = gates["4:1"]
local beforeGate4 = g4.Position - g4.CFrame.LookVector * 6 - Vector3.new(0, g4.Size.Y / 2 - 1, 0)
local afterGate4 = g4.Position + g4.CFrame.LookVector * 8 - Vector3.new(0, g4.Size.Y / 2 - 1, 0)
local P = {
	cave2Exit = Vector3.new(-23, -132, 504),
	ledge = Vector3.new(-14, Y[1], 558),
	landing = Vector3.new(-14, Y[1], 612),
	camp = polar(124, 80, Y[1]),
	t1top = polar(130, 330, Y[1]),
	l2 = polar(120, 40, Y[2]),
	t2top = polar(120, 60, Y[2]),
	l3 = polar(110, 130, Y[3]),
	t3top = polar(110, 150, Y[3]),
	l4 = polar(110, 220, Y[4]),
	t4top = polar(110, 240, Y[4]),
	l5 = polar(110, 310, Y[5]),
	humTop = polar(120, 335, Y[5]),
	hum = Vector3.new(-14, -256, 700),
	exitEnd = Vector3.new(-14, -256, 860),
}
openAll(nil)
local main = {
	{ "Cave 2 exit -> ledge", P.cave2Exit, P.ledge },
	{ "ledge -> Chime Gate bridge -> landing", P.ledge, P.landing },
	{ "landing -> east bridge -> Echo Hall camp", P.landing, P.camp },
	{ "camp -> stair 1 top", P.camp, P.t1top },
	{ "stair 1 -> layer 2", P.t1top, P.l2 },
	{ "layer 2 -> stair 2 top", P.l2, P.t2top },
	{ "stair 2 -> layer 3", P.t2top, P.l3 },
	{ "layer 3 -> stair 3 top", P.l3, P.t3top },
	{ "stair 3 -> layer 4", P.t3top, P.l4 },
	{ "layer 4 -> stair 4 top", P.l4, P.t4top },
	{ "stair 4 -> layer 5", P.t4top, P.l5 },
	{ "layer 5 -> Hum access", P.l5, P.humTop },
	{ "Hum access -> Hum Chamber", P.humTop, P.hum },
	{ "Hum Chamber -> exit tunnel", P.hum, P.exitEnd },
	{ "exit tunnel -> Cave 4 gate", P.exitEnd, beforeGate4 },
	{ "Cave 4 gate -> into Cave 4", beforeGate4, afterGate4 },
}
say("1. Main route, every gate open")
for _, l in main do
	leg(l[1], l[2], l[3], true)
	task.wait()
end
local side = {
	{ "landing -> west bridge -> Shard Bridge start", P.landing, polar(124, 180, Y[1]) },
	{ "Shard Bridge -> shoulder platform", polar(124, 180, Y[1]), Vector3.new(-70, Y[1], 690) },
	{ "Echo Hall -> Prism Chamber", P.camp, polar(150, 135, Y[1]) },
	{ "layer 2 -> Glass Narrows -> Violet Hollow", P.l2, polar(160, 225, Y[2]) },
	{ "layer 2 -> workshop", P.l2, polar(126, 100, Y[2]) },
	{ "layer 3 -> basin terrace", P.l3, Vector3.new(-14, Y[3], 640) },
	{ "layer 3 -> Singing Ledge", P.l3, Vector3.new(50, Y[3], 690) },
	{ "layer 3 -> Quartz Forest", P.l3, polar(110, 200, Y[3]) },
	{ "layer 4 -> Halo Cave", P.l4, polar(150, 10, Y[4]) },
	{ "layer 4 -> Crystal Throat end", P.l4, polar(192, 45, Y[4]) },
	{ "layer 5 -> Glass Root", P.l5, polar(100, 150, Y[5]) },
}
for _, m in cave3.CaveMarks:GetChildren() do
	if m.Name == "PocketRoom" then
		local l = m:GetAttribute("Layer")
		local from = ({ P.camp, P.l2, P.l3, P.l4, P.l5 })[l]
		table.insert(side, { `layer {l} -> pocket room`, from, m.Position })
	end
end
for _, l in side do
	leg(l[1], l[2], l[3], false)
	task.wait()
end
say(`{#narrow} spots under 10 x 14:`)
for i = 1, math.min(#narrow, 25) do
	say("  " .. narrow[i])
end

---------------------------------------------------------------- 2. each gate closed

say("2. One gate closed: no way past it")
local closed = {
	{ "3:1", "Chime Gate: ledge -> landing", P.ledge, P.landing },
	{ "3:2", "layer 2 blocker: Echo Hall -> layer 2", P.camp, P.l2 },
	{ "3:3", "layer 3 blocker: layer 2 -> layer 3", P.l2, P.l3 },
	{ "3:4", "layer 4 blocker: layer 3 -> layer 4", P.l3, P.l4 },
	{ "3:5", "layer 5 blocker: layer 4 -> layer 5", P.l4, P.l5 },
}
for _, c in closed do
	openAll(c[1])
	local ok, p = path(c[3], c[4])
	if ok then
		local wps = p:GetWaypoints()
		local lowest = math.huge
		for _, wp in wps do
			lowest = math.min(lowest, wp.Position.Y)
		end
		say(`LEAK {c[2]}: a path of {#wps} waypoints (lowest y {math.floor(lowest)})`)
	else
		say(`ok   {c[2]}: no path ({p.Status.Name})`)
	end
	-- And no lower point of any kind: from the upper side to every deck below.
	task.wait()
end
openAll(nil)

---------------------------------------------------------------- 3. curbs

say("3. Curbs and edge walls")
local railings = cave3.Structure.Railings
local short = 0
for _, w in railings:GetChildren() do
	if w.Name == "EdgeWall" and w.Size.Y < 10 then
		short += 1
	end
end
say(`edge walls under 10 studs tall: {short} (of {#railings:GetChildren() // 2})`)
local wallOnly = RaycastParams.new()
wallOnly.FilterType = Enum.RaycastFilterType.Include
wallOnly.FilterDescendantsInstances = { railings }
local floorOnly = RaycastParams.new()
floorOnly.FilterType = Enum.RaycastFilterType.Include
floorOnly.FilterDescendantsInstances = { cave3.Structure.Floors, cave3.Structure.Railings }
local gaps, openings = {}, 0
for l = 1, 5 do
	for deg = 0, 359, 2 do
		if l == 1 and deg > 246 and deg < 294 then
			continue -- the horseshoe's open south
		end
		local inward = (Vector3.new(KX, 0, KZ) - polar(1, deg)).Unit
		local from = polar(R_IN[l] + 4, deg, Y[l])
		local below = workspace:Raycast(from + Vector3.new(0, 1, 0), Vector3.new(0, -3, 0), floorOnly)
		if not below then
			continue -- no deck here (should not happen)
		end
		local allHit = true
		for h = 1, 19, 3 do
			local r = workspace:Raycast(from + Vector3.new(0, h, 0), inward * 8, wallOnly)
			if not r then
				allHit = false
			end
		end
		if not allHit then
			-- A walkway carries on? Then there must be floor 4 studs past the edge.
			local f
			for _, back in { 3, 4.5, 6 } do
				local beyond = polar(R_IN[l] - back, deg, Y[l])
				f = f or workspace:Raycast(beyond + Vector3.new(0, 1, 0), Vector3.new(0, -3, 0), floorOnly)
			end
			if f then
				openings += 1
			else
				table.insert(gaps, `L{l} at {deg} deg`)
			end
		end
	end
end
-- The horseshoe's two ends.
for _, deg in { 292, 248 } do
	local along = if deg == 292 then -1 else 1
	for r = R_IN[1] + 2, 140, 4 do
		local at = polar(r, deg + along * -2, Y[1])
		local t = math.rad(deg)
		local tangent = Vector3.new(-math.sin(t), 0, math.cos(t)) * along
		for h = 1, 19, 6 do
			if not workspace:Raycast(at + Vector3.new(0, h, 0), tangent * 10, wallOnly) then
				table.insert(gaps, `L1 horseshoe end {deg} at r {r} h {h}`)
			end
		end
	end
end
say(`ring edges: {openings} sample points where a bridge or platform carries on, {#gaps} gaps`)
for i = 1, math.min(#gaps, 20) do
	say("  gap: " .. gaps[i])
end

---------------------------------------------------------------- 4. the King

say("4. The King")
local king = cave3:FindFirstChild("KingStatue")
local solid = 0
local kingParts = {}
for _, p in king:GetDescendants() do
	if p:IsA("BasePart") then
		table.insert(kingParts, p)
		if p.CanCollide or p.CanQuery or p.CanTouch then
			solid += 1
		end
	end
end
say(`KingStatue: {#kingParts} parts, {solid} collide/query/touch, pivot {tostring(king:GetPivot().Position)}, size {tostring(king:GetExtentsSize())}`)
local function distToPart(p, at)
	local lp = p.CFrame:PointToObjectSpace(at)
	local h = p.Size / 2
	local d = Vector3.new(math.max(math.abs(lp.X) - h.X, 0), math.max(math.abs(lp.Y) - h.Y, 0), math.max(math.abs(lp.Z) - h.Z, 0))
	return d.Magnitude
end
local nearest, nearestAt, nearestPart = math.huge, nil, nil
local kingCentre = king:GetPivot().Position
for _, f in cave3.Structure.Floors:GetChildren() do
	if f.Name == "ThroneFloor" or (f.Position - kingCentre).Magnitude > 160 then
		continue
	end
	local top = f.CFrame * CFrame.new(0, f.Size.Y / 2, 0)
	for x = -f.Size.X / 2, f.Size.X / 2, 2 do
		for z = -f.Size.Z / 2, f.Size.Z / 2, 2 do
			local at = (top * CFrame.new(x, 0, z)).Position
			if Vector3.new(at.X - KX, 0, at.Z - KZ).Magnitude > 75 then
				continue -- far out on the rings
			end
			for _, kp in kingParts do
				local d = distToPart(kp, at)
				if d < nearest then
					nearest, nearestAt, nearestPart = d, at, kp.Name
				end
			end
		end
	end
	task.wait()
end
say(string.format("nearest walkable point to the King: %.1f studs (%s, at %d,%d,%d)", nearest, nearestPart or "?", nearestAt and nearestAt.X or 0, nearestAt and nearestAt.Y or 0, nearestAt and nearestAt.Z or 0))

---------------------------------------------------------------- 5. Areas, spawns, pockets

say("5. Areas, spawn points, pockets")
local function inside(a, p, m)
	local lp = a.CFrame:PointToObjectSpace(p)
	local h = a.Size / 2 + Vector3.one * (m or 0)
	return math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z
end
local vols = cave3.Structure.Volumes:GetChildren()
for l = 1, 5 do
	local holder = if l == 1 then cave3 else cave3[`Layer{l}`]
	local areas, fast = 0, 0
	for _, a in holder:GetChildren() do
		if a.Name == "Area" then
			areas += 1
			if a:GetAttribute("FastTravel") then
				fast += 1
			end
		end
	end
	local spawns = cave3[`Layer{l}`].NodeSpawns:GetChildren()
	local stray, foreign = 0, 0
	for _, s in spawns do
		local ok = false
		for _, a in holder:GetChildren() do
			if a.Name == "Area" and inside(a, s.Position, 2) then
				ok = true
			end
		end
		for _, v in vols do
			if inside(v, s.Position) then
				if v:GetAttribute("Layer") == l then
					ok = true
				else
					foreign += 1
				end
			end
		end
		if not ok then
			stray += 1
		end
	end
	local pockets = cave3[`Layer{l}`]:FindFirstChild("Pockets")
	local pocketSpawns = 0
	for _, p in pockets and pockets:GetChildren() or {} do
		pocketSpawns += #p.NodeSpawns:GetChildren()
	end
	say(`L{l}: {areas} Areas ({fast} Fast Travel), {#spawns} spawn points, {stray} outside the layer, {foreign} in another layer's flight, {pockets and #pockets:GetChildren() or 0} pocket ({pocketSpawns} spawns)`)
end

for _, g in gates do
	g.CanCollide = g:GetAttribute("_CanCollide")
	g:SetAttribute("_CanCollide", nil)
end
for _, w in pocketWalls do
	w.CanCollide = w:GetAttribute("_CanCollide")
	w:SetAttribute("_CanCollide", nil)
end
return table.concat(report, "\n")
