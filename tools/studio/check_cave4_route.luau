--!nocheck
-- Self-check for Cave 4, the molten delta (docs/caves/README.md, How a cave is built;
-- docs/caves/cave04-magma-veins.md, Build order). Run in Studio's Edit data model (Studio MCP
-- execute_luau) after build_cave4_world.luau, build_exploration.luau and place_nodes.luau.
-- It changes nothing (gates and pocket walls are put back as they were).
--
--   1. Main route, every gate open: PathfindingService (agent radius 2, height 5, jumping
--      allowed) leg by leg from Cave 3's exit tunnel through the Slag Sluice, down the Ridge Road
--      through every stage to the Crucible, the exit tunnel and through Cave 5's gate; along the
--      main legs passage width (rays to both sides at 2.5 and 6 up; invisible walls count) and
--      height against 10 x 14. Then every side trip (the altar causeway and chamber, the ridges,
--      the hopping course, the egg spot, every pocket room).
--   2. Closed gates: with one gate shut (the others open), no path from its near side to any
--      point past it (stage k to three points on stage k + 1, the tube to the camp).
--   3. Lava: no path reaches any lava (a point on each lava bed, the hop pit's and the vent's);
--      rays across every lava edge from walkable ground, 1 to 19 studs up, must hit a curb wall
--      or rock unless a bridge or causeway carries on there; the same across every cliff edge.
--   4. Heat: every walkable point (a 6-stud grid on every stage, the stairs and the pocket rooms)
--      is within 150 studs of a CoolPool, measured to the pool's edge; and a character standing
--      in each pool is inside it as MechanicService tests (bounds + 3).
--   5. Areas, spawn points, pockets: each layer's spawns inside its own Areas and in no other
--      layer's, none in a NoRock box; one pocket per layer.
-- Returns a report.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")

local Caves = workspace.World.Caves
local cave4 = Caves.Cave4
local MIN_W, MIN_H = 10, 14
local Y = { -254, -274, -294, -314, -334 } -- walking surfaces (build_cave4_veins W)
local TUBE = -256
local B = { 944, 1032, 1100, 1172, 1244, 1352 }
local X0, X1 = -168, 184
local POOL_REACH = 3
local HEAT_RANGE = 150
local report = {}
local function say(s)
	table.insert(report, s)
end

-- Gates by key ("4:1" the sluice, "4:2".."4:5" the blockers, "5:1" Cave 5's gate).
local gates = {}
for _, caveFolder in { Caves.Cave4, Caves.Cave5 } do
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
for _, d in cave4:GetDescendants() do
	if d:IsA("BasePart") and d.Name == "Wall" and d:GetAttribute("Pocket") then
		table.insert(pocketWalls, d)
		d:SetAttribute("_CanCollide", d.CanCollide)
	end
end
local function openAll(except)
	for key, g in gates do
		g.CanCollide = key == except
	end
end
local function pocketsOpen(open)
	for _, w in pocketWalls do
		w.CanCollide = not open
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local excluded = {}
for _, d in workspace.World:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency >= 1 and d.Name ~= "EdgeWall" or d.Name == "Gate" or d.Name == "Piece" or not d.CanCollide) then
		table.insert(excluded, d)
	end
end
params.FilterDescendantsInstances = excluded
params.IgnoreWater = true

local function ground(p, depth)
	local r = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -(depth or 40), 0), params)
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

local fails = 0
local function leg(name, from, to, main)
	local ok, p = path(from, to)
	if not ok then
		fails += 1
		say(`FAIL {name}: {p.Status.Name}`)
		return false
	end
	local wps = p:GetWaypoints()
	local length, jumps, minW, minH = 0, 0, math.huge, math.huge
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
			local g = ground(wp.Position, 8)
			if g and dir.Magnitude > 0.1 then
				local w, h = width(g, dir.Unit), height(g)
				minW, minH = math.min(minW, w), math.min(minH, h)
				if w < MIN_W or h < MIN_H then
					table.insert(narrow, string.format("%s: %.1f wide, %.1f high at %d,%d,%d", name, w, h, g.X, g.Y, g.Z))
				end
			end
		end
	end
	say(string.format("ok   %s: %d waypoints, %d studs, %d jumps%s", name, #wps, length, jumps, if main
		then string.format(", min width %.1f, min height %.1f", minW, minH)
		else ""))
	return true
end

local function markAt(name, filter)
	for _, m in cave4.MagmaMarks:GetChildren() do
		if m.Name == name and (not filter or filter(m)) then
			return m.Position
		end
	end
	error(`MagmaMarks.{name} missing`)
end
local function stair(name, k)
	return markAt(name, function(m)
		return m:GetAttribute("Flight") == k
	end)
end

---------------------------------------------------------------- 1. routes

local g5 = gates["5:1"]
local beforeGate5 = g5 and g5.Position - g5.CFrame.LookVector * 6 - Vector3.new(0, g5.Size.Y / 2 - 1, 0)
local afterGate5 = g5 and g5.Position + g5.CFrame.LookVector * 8 - Vector3.new(0, g5.Size.Y / 2 - 1, 0)
local P = {
	cave3Exit = Vector3.new(-14, TUBE, 860),
	beforeSluice = Vector3.new(-14, TUBE, 934),
	afterSluice = Vector3.new(-14, Y[1], 952),
	camp = Vector3.new(-36, Y[1], 978),
	forge = Vector3.new(-96, Y[1], 1008),
	crucible = Vector3.new(8, Y[5], 1328),
	exitStart = markAt("ExitStart"),
	exitEnd = markAt("ExitEnd"),
}
for k = 1, 4 do
	P[`top{k}`] = stair("StairTop", k)
	P[`foot{k}`] = stair("StairFoot", k)
end
openAll(nil)
pocketsOpen(false)
say("1. Main route, every gate open")
local main = {
	{ "Cave 3 exit -> tube -> Slag Sluice", P.cave3Exit, P.beforeSluice },
	{ "through the Slag Sluice", P.beforeSluice, P.afterSluice },
	{ "dam -> camp", P.afterSluice, P.camp },
	{ "camp -> Forge Ruins", P.camp, P.forge },
	{ "Forge Ruins -> stair 1 top", P.forge, P.top1 },
	{ "stair 1 -> L2", P.top1, P.foot1 },
	{ "L2 -> middle bridge -> stair 2 top", P.foot1, P.top2 },
	{ "stair 2 -> L3", P.top2, P.foot2 },
	{ "L3 -> middle bridge -> stair 3 top", P.foot2, P.top3 },
	{ "stair 3 -> L4", P.top3, P.foot3 },
	{ "L4 -> Magma Deep causeway -> stair 4 top", P.foot3, P.top4 },
	{ "stair 4 over the basin -> L5", P.top4, P.foot4 },
	{ "L5 -> the Crucible", P.foot4, P.crucible },
	{ "Crucible -> exit tunnel", P.crucible, P.exitStart },
	{ "exit tunnel -> its end", P.exitStart, P.exitEnd },
}
if g5 then
	table.insert(main, { "exit -> Cave 5 gate", P.exitEnd, beforeGate5 })
	table.insert(main, { "through Cave 5's gate", beforeGate5, afterGate5 })
else
	say("FAIL Cave 5's gate not found")
end
for _, l in main do
	leg(l[1], l[2], l[3], true)
	task.wait()
end
local side = {
	{ "camp -> rail causeway -> altar island", P.camp, Vector3.new(96, Y[1], 990) },
	{ "island -> obsidian altar chamber", Vector3.new(96, Y[1], 990), markAt("Altar") + Vector3.new(0, 0, 2) },
	{ "camp -> east strip", P.camp, Vector3.new(28, Y[1], 953) },
	{ "causeway -> east land past the pool", Vector3.new(28, Y[1], 953), Vector3.new(150, Y[1], 952) },
	{ "camp -> west ledge under the lava curtain", P.camp, Vector3.new(-120, Y[1], 956) },
	{ "L2 -> west bridge -> Ash Run", P.foot1, Vector3.new(-135, Y[2], 1066) },
	{ "L2 -> east bridge -> Basalt Teeth", P.top2, Vector3.new(120, Y[2], 1070) },
	{ "Basalt Teeth -> hop start", Vector3.new(120, Y[2], 1070), markAt("HopStart") },
	{ "hop start -> across the columns -> finish", markAt("HopStart"), markAt("HopFinish") },
	{ "L2 -> marshmallow ledge", P.foot1, markAt("EasterEggSpot") },
	{ "L3 -> west bridge -> Ember Tunnels", P.foot2, Vector3.new(-140, Y[3], 1140) },
	{ "L3 -> east bridge -> Smoke Gallery", P.foot2, Vector3.new(150, Y[3], 1112) },
	{ "L4 -> Glass Shore", P.foot3, Vector3.new(-50, Y[4], 1190) },
	{ "L4 -> west bridge -> west ridge", P.foot3, Vector3.new(-135, Y[4], 1205) },
	{ "L4 -> Brimstone Hall", P.top4, Vector3.new(75, Y[4], 1186) },
	{ "L4 -> east bridge -> east ridge", P.top4, Vector3.new(150, Y[4], 1208) },
	{ "L5 -> Burning Bedrock west", P.foot4, Vector3.new(-120, Y[5], 1320) },
	{ "L5 -> Core Vent", P.foot4, markAt("CoreVent") + Vector3.new(-14, 0, 0) },
	{ "L5 -> east end", P.foot4, Vector3.new(172, Y[5], 1340) },
}
local fromLayer = { P.forge, P.foot1, P.foot2, P.foot3, P.foot4 }
for _, m in cave4.MagmaMarks:GetChildren() do
	if m.Name == "PocketRoom" then
		local l = m:GetAttribute("Layer")
		table.insert(side, { `L{l} -> pocket room {m:GetAttribute("Room")} (wall broken)`, fromLayer[l], m.Position, true })
	end
end
for _, l in side do
	pocketsOpen(l[4] == true)
	leg(l[1], l[2], l[3], false)
	task.wait()
end
pocketsOpen(false)
say(`{#narrow} spots under 10 x 14 on the main route:`)
for i = 1, math.min(#narrow, 25) do
	say("  " .. narrow[i])
end

---------------------------------------------------------------- 2. each gate closed

say("2. One gate closed: no way past it")
local leaks = 0
local beyond = {
	[1] = { P.camp, Vector3.new(-140, Y[1], 1012), Vector3.new(150, Y[1], 952) },
}
for k = 2, 5 do
	beyond[k] = { if k == 5 then P.crucible else P[`foot{k - 1}`], Vector3.new(-140, Y[k], (B[k] + B[k + 1]) / 2 + 10), Vector3.new(150, Y[k], (B[k] + B[k + 1]) / 2 + 20) }
end
for k = 1, 5 do
	openAll(`4:{k}`)
	local from = if k == 1 then P.beforeSluice else P[`top{k - 1}`] - Vector3.new(0, 0, 6)
	for i, to in beyond[k] do
		local ok, p = path(from, to)
		local name = if k == 1 then "Slag Sluice" else `layer {k} blocker`
		if ok then
			leaks += 1
			say(`LEAK {name}: a path to point {i} ({#p:GetWaypoints()} waypoints)`)
		else
			say(`ok   {name} -> point {i}: no path ({p.Status.Name})`)
		end
		task.wait()
	end
end
openAll(nil)

---------------------------------------------------------------- 3. lava

say("3. Lava: unreachable, every edge walled")
local lavaFolder = cave4.Structure.Lava
-- A path "reaches" lava if any waypoint stands inside a lava pool's footprint lower than the
-- stage's surface by more than a stud and a half (down in the trench, on the bed), or if the
-- path ends there. A path that only crosses a deck over the lava stays at the surface.
local reached = 0
local tried = 0
local lavaPools = {}
for _, lp in lavaFolder:GetChildren() do
	if lp.Size.Y <= 2 then
		table.insert(lavaPools, lp)
	end
end
local function stageOf(lp)
	local best, d = 1, math.huge
	for k = 1, 5 do
		local dd = math.abs(lp.Position.Y - (Y[k] - 3))
		if dd < d then
			best, d = k, dd
		end
	end
	return best
end
local function inLava(pos)
	for _, lp in lavaPools do
		local l = lp.CFrame:PointToObjectSpace(pos)
		local h = lp.Size / 2
		local surface = Y[stageOf(lp)]
		if lp.Name == "HopLava" then
			surface = Y[2] - 4 -- the catch grating is walked on by design
		end
		if math.abs(l.X) <= h.X - 0.5 and math.abs(l.Z) <= h.Z - 0.5 and pos.Y < surface - 1.5 then
			return lp
		end
	end
	return nil
end
for _, lp in lavaPools do
	local stage = stageOf(lp)
	local bed = lp.Position + Vector3.new(0, 0.6, 0)
	local from = ({ P.camp, P.foot1, P.foot2, P.foot3, P.foot4 })[stage]
	tried += 1
	local ok, p = path(from, bed)
	if ok then
		local wps = p:GetWaypoints()
		for i, wp in wps do
			local hit = inLava(wp.Position)
			if hit then
				reached += 1
				local trail = {}
				for j = math.max(1, i - 4), i do
					local q = wps[j].Position
					table.insert(trail, string.format("%d,%.1f,%d", q.X, q.Y, q.Z))
				end
				say(`LAVA REACHED: {hit.Name}, way in: {table.concat(trail, " > ")}`)
				break
			end
		end
	end
	task.wait()
end
say(`paths into lava: {reached} of {tried} lava pools reachable`)

local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances = { cave4.Structure.Railings, workspace.Terrain }
local floorsOnly = RaycastParams.new()
floorsOnly.FilterType = Enum.RaycastFilterType.Include
floorsOnly.FilterDescendantsInstances = { cave4.Structure.Floors, workspace.Terrain }

-- Walkable at p (a stage floor point): ground within half a stud of p, and air above it.
local function walkable(p)
	local g = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -4, 0), floorsOnly)
	if not g or math.abs(g.Position.Y - p.Y) > 0.8 then
		return false
	end
	return workspace:Raycast(p + Vector3.new(0, 0.5, 0), Vector3.new(0, 6, 0), floorsOnly) == nil
end
-- From walkable p, toward `dir` (unit, horizontal), the edge `dist` away must be walled at
-- every height, unless a floor carries on past it.
local function edgeCheck(p, dir, dist)
	if not walkable(p) then
		return "skip"
	end
	local closed = true
	for h = 1, 19, 3 do
		if not workspace:Raycast(p + Vector3.new(0, h, 0), dir * (dist + 3), walls) then
			closed = false
			break
		end
	end
	if closed then
		return "walled"
	end
	local past = p + dir * (dist + 3)
	if walkable(past) or walkable(past + Vector3.new(0, -1.5, 0)) or walkable(past + Vector3.new(0, 0.05, 0)) then
		return "carries on"
	end
	local deck = workspace:Raycast(past + Vector3.new(0, 2, 0), Vector3.new(0, -4, 0), floorsOnly)
	if deck and deck.Instance ~= workspace.Terrain then
		return "carries on"
	end
	return "gap"
end
local gaps, walled, carries = {}, 0, 0
local function tally(r, where)
	if r == "walled" then
		walled += 1
	elseif r == "carries on" then
		carries += 1
	elseif r == "gap" then
		table.insert(gaps, where)
	end
end
for _, lp in lavaFolder:GetChildren() do
	if lp.Size.Y > 2 or lp.Name == "HopLava" or lp.Name == "CoreVent" then
		continue
	end
	local y = lp.Position.Y + 3
	local hx, hz = lp.Size.X / 2, lp.Size.Z / 2
	local c = lp.Position
	for x = -hx + 1, hx - 1, 2 do
		for _, s in { -1, 1 } do
			local p = Vector3.new(c.X + x, y, c.Z + s * (hz + 3))
			tally(edgeCheck(p, Vector3.new(0, 0, -s), 3), `{lp.Name} z-edge at {math.floor(p.X)},{math.floor(p.Z)}`)
		end
	end
	for z = -hz + 1, hz - 1, 2 do
		for _, s in { -1, 1 } do
			local p = Vector3.new(c.X + s * (hx + 3), y, c.Z + z)
			tally(edgeCheck(p, Vector3.new(-s, 0, 0), 3), `{lp.Name} x-edge at {math.floor(p.X)},{math.floor(p.Z)}`)
		end
	end
	task.wait()
end
-- The vent's ring.
do
	local v = markAt("CoreVent")
	for deg = 0, 359, 10 do
		local t = math.rad(deg)
		local dir = Vector3.new(math.cos(t), 0, math.sin(t))
		tally(edgeCheck(v + dir * 11, -dir, 4), `Core Vent ring at {deg}`)
	end
end
-- Cliffs: from each stage's last row toward the drop.
for k = 1, 4 do
	for x = X0 + 1, X1 - 1, 2 do
		tally(edgeCheck(Vector3.new(x, Y[k], B[k + 1] - 3), Vector3.zAxis, 3), `cliff {k}/{k + 1} at x {x}`)
	end
	task.wait()
end
-- The basin's edge in L5.
for x = X0 + 1, X1 - 1, 2 do
	tally(edgeCheck(Vector3.new(x, Y[5], 1274), -Vector3.zAxis, 3.4), `L5 basin edge at x {x}`)
end
local short = 0
for _, w in cave4.Structure.Railings:GetChildren() do
	if w.Name == "EdgeWall" and w.Size.Y < 10 then
		short += 1
	end
end
say(`edge samples: {walled} walled, {carries} where a bridge, causeway or stair carries on, {#gaps} gaps; edge walls under 10 tall: {short}`)
for i = 1, math.min(#gaps, 25) do
	say("  gap: " .. gaps[i])
end

---------------------------------------------------------------- 4. heat

say("4. Heat: every walkable point within 150 studs of a cooling pool")
local pools = {}
for _, p in CollectionService:GetTagged("CoolPool") do
	if p:IsA("BasePart") and p:IsDescendantOf(cave4) then
		table.insert(pools, p)
	end
end
local function inside(part, position, margin)
	local localPos = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2 + Vector3.one * margin
	return math.abs(localPos.X) <= half.X and math.abs(localPos.Y) <= half.Y and math.abs(localPos.Z) <= half.Z
end
local accepted = 0
for _, p in pools do
	-- A character's root stands 3 above the real ground in the middle of the pool.
	local g = ground(Vector3.new(p.Position.X, p.Position.Y + 6, p.Position.Z), 20)
	if g and inside(p, g + Vector3.new(0, 3, 0), POOL_REACH) and inside(p, g + Vector3.new(0, 4.5, 0), POOL_REACH) then
		accepted += 1
	end
end
say(`{#pools} CoolPools in Cave 4; MechanicService accepts a player standing in {accepted} of them`)
local function poolDistance(at)
	local best = math.huge
	for _, p in pools do
		local lp = p.CFrame:PointToObjectSpace(at)
		local h = p.Size / 2
		local d = Vector3.new(math.max(math.abs(lp.X) - h.X, 0), math.max(math.abs(lp.Y) - h.Y - 3, 0), math.max(math.abs(lp.Z) - h.Z, 0))
		best = math.min(best, d.Magnitude)
	end
	return best
end
local worst, worstAt, cells, far = 0, nil, 0, 0
local function sample(at)
	cells += 1
	local d = poolDistance(at)
	if d > worst then
		worst, worstAt = d, at
	end
	if d > HEAT_RANGE then
		far += 1
	end
end
for k = 1, 5 do
	local z0, z1 = if k == 1 then 942 else B[k], if k == 5 then 1388 else B[k + 1]
	for x = X0 - 40, X1 + 40, 6 do
		for z = z0 + 1, z1 - 1, 6 do
			local p = Vector3.new(x, Y[k], z)
			if walkable(p) then
				sample(p)
			end
		end
	end
	task.wait()
end
for k = 1, 4 do
	for f = 0, 1, 0.25 do
		sample(P[`top{k}`]:Lerp(P[`foot{k}`], f))
	end
end
say(string.format("%d walkable sample points; farthest from a pool %.0f studs at %d,%d,%d; %d beyond %d", cells, worst, worstAt and worstAt.X or 0, worstAt and worstAt.Y or 0, worstAt and worstAt.Z or 0, far, HEAT_RANGE))

---------------------------------------------------------------- 5. Areas, spawns, pockets

say("5. Areas, spawn points, pockets")
local noRock = {}
for _, v in cave4.Structure.Volumes:GetChildren() do
	if v.Name == "NoRock" then
		table.insert(noRock, v)
	end
end
local layerAreas = {}
for l = 1, 5 do
	local holder = if l == 1 then cave4 else cave4[`Layer{l}`]
	layerAreas[l] = {}
	for _, a in holder:GetChildren() do
		if a.Name == "Area" and a:IsA("BasePart") then
			table.insert(layerAreas[l], a)
		end
	end
end
for l = 1, 5 do
	local fast = 0
	for _, a in layerAreas[l] do
		if a:GetAttribute("FastTravel") then
			fast += 1
		end
	end
	local spawns = cave4[`Layer{l}`].NodeSpawns:GetChildren()
	local stray, foreign, inLava = 0, 0, 0
	for _, s in spawns do
		local ok = false
		for _, a in layerAreas[l] do
			if inside(a, s.Position, 2) then
				ok = true
			end
		end
		for m = 1, 5 do
			if m ~= l then
				for _, a in layerAreas[m] do
					if inside(a, s.Position, 0) then
						foreign += 1
					end
				end
			end
		end
		for _, v in noRock do
			if inside(v, s.Position, 0) then
				inLava += 1
			end
		end
		if not ok then
			stray += 1
		end
	end
	local pockets = cave4[`Layer{l}`]:FindFirstChild("Pockets")
	local pocketSpawns, pocketStray = 0, 0
	for _, p in pockets and pockets:GetChildren() or {} do
		for _, s in p.NodeSpawns:GetChildren() do
			pocketSpawns += 1
			local ok = false
			for _, a in layerAreas[l] do
				if inside(a, s.Position, 2) then
					ok = true
				end
			end
			if not ok then
				pocketStray += 1
			end
		end
	end
	say(`L{l}: {#layerAreas[l]} Areas ({fast} Fast Travel), {#spawns} spawn points, {stray} outside the layer, {foreign} in another layer's Area, {inLava} in a NoRock box; {pockets and #pockets:GetChildren() or 0} pocket ({pocketSpawns} spawns, {pocketStray} outside the layer)`)
end

for _, g in gates do
	g.CanCollide = g:GetAttribute("_CanCollide")
	g:SetAttribute("_CanCollide", nil)
end
for _, w in pocketWalls do
	w.CanCollide = w:GetAttribute("_CanCollide")
	w:SetAttribute("_CanCollide", nil)
end
table.insert(report, 1, `SUMMARY: {fails} failed legs, {leaks} gate leaks, {reached} lava reachable, {#gaps} edge gaps, {far} points beyond {HEAT_RANGE} of a pool`)
return table.concat(report, "\n")
