--!nocheck
-- Self-check for Cave 2's route (docs/caves/README.md, How a cave is built). Run in Studio's
-- Edit data model (Studio MCP execute_luau) after build_cave2_tunnels.luau (and again after
-- build_cave2_world.luau: every gate is treated as open, props count as obstacles).
--
--   * PathfindingService (agent radius 2, height 5, jumping allowed) along the route, leg by
--     leg: Cave 1's floor tunnel -> the Root Gate -> the camp -> the maze exit -> Fern Hollow ->
--     the Lichen Wall -> the Moss Stair -> Tangle Bend -> Rootknot Deep -> Still Water -> Green
--     Bedrock -> the Old Well -> the exit ledge -> Cave 3's gate, plus side legs to every hall,
--     hidden room and pocket (pocket walls are skipped: they open when mined).
--   * Along every main-route path: the passage's width (rays to both sides at 2.5 and 6 studs
--     up) and height (a ray up), against the 10 x 14 stud minimum; the ground right under
--     each waypoint (nothing floating), and the ground 7 studs to each side (no hole beside the
--     route: a drop of more than 6 studs is reported).
-- Returns a report, one line per leg and a list of spots under the minimums.

local PathfindingService = game:GetService("PathfindingService")

local Caves = workspace.World.Caves
local MIN_W, MIN_H = 10, 14

-- Gates and their blocker pieces count as open; invisible markers are ignored.
local ignore = {}
for _, d in Caves:GetDescendants() do
	if
		d:IsA("BasePart") and (d.Name == "Gate" or d.Name == "Piece" or d.Name == "Wall" and d:GetAttribute("Pocket"))
	then
		table.insert(ignore, d)
		d:SetAttribute("_CanCollide", d.CanCollide)
		d.CanCollide = false
	end
end
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local excluded = { table.unpack(ignore) }
for _, d in Caves:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency >= 1 then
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
		local w = (if a then (a.Position - o).Magnitude else 40) + (if b then (b.Position - o).Magnitude else 40)
		best = math.min(best, w)
	end
	return best, right
end

local function height(at)
	local r = workspace:Raycast(at + Vector3.new(0, 0.5, 0), Vector3.new(0, 60, 0), params)
	return if r then r.Position.Y - at.Y else 60
end

local report, narrow = {}, {}
local function leg(name, from, to, main)
	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true,
		WaypointSpacing = 4,
		Costs = { Water = 2 },
	})
	local ok, err = pcall(function()
		path:ComputeAsync(from + Vector3.new(0, 2.5, 0), to + Vector3.new(0, 2.5, 0))
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		table.insert(report, `FAIL {name}: {if ok then path.Status.Name else err}`)
		return false
	end
	local wps = path:GetWaypoints()
	local length, jumps = 0, 0
	local minW, minH, floating, holes = math.huge, math.huge, 0, 0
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
				table.insert(
					narrow,
					`{name}: no ground under {math.floor(wp.Position.X)},{math.floor(wp.Position.Y)},{math.floor(
						wp.Position.Z
					)}`
				)
			elseif dir.Magnitude > 0.1 then
				local w, right = width(g, dir.Unit)
				local h = height(g)
				minW, minH = math.min(minW, w), math.min(minH, h)
				if w < MIN_W or h < MIN_H then
					table.insert(
						narrow,
						`{name}: {string.format("%.1f", w)} wide, {string.format("%.1f", h)} high at {math.floor(g.X)},{math.floor(
							g.Y
						)},{math.floor(g.Z)}`
					)
				end
				for _, s in { 1, -1 } do
					local side = ground(g + right * s * 7)
					if side and g.Y - side.Y > 6 then
						holes += 1
						table.insert(
							narrow,
							`{name}: drop of {math.floor(g.Y - side.Y)} beside {math.floor(g.X)},{math.floor(g.Y)},{math.floor(
								g.Z
							)}`
						)
					end
				end
			end
		end
	end
	local extra = if main
		then ` min width {string.format("%.1f", minW)}, min height {string.format("%.1f", minH)}, floating {floating}, holes beside {holes}`
		else ""
	table.insert(report, `ok   {name}: {#wps} waypoints, {math.floor(length)} studs, {jumps} jumps` .. extra)
	return true
end

local F1, F2, F4, F5 = -84, -96, -120, -132
local P = {
	tunnel = Vector3.new(-14, -72, 236),
	vestibule = Vector3.new(-14, -72, 264),
	camp = Vector3.new(-14, F1, 316),
	mazeExit = Vector3.new(-136, F1, 334),
	fern = Vector3.new(-118, F2, 382),
	puddle = Vector3.new(-26, F2, 384),
	lichen = Vector3.new(64, F2, 384),
	stairTop = Vector3.new(66, F2, 418),
	stairFoot = Vector3.new(64, -112, 452),
	tangle = Vector3.new(60, -112, 462),
	rootknot = Vector3.new(7, F4, 440),
	stillWater = Vector3.new(-32, F4, 448),
	bedrock = Vector3.new(-84, F5, 422),
	well = Vector3.new(-118, F5, 434),
	ledge = Vector3.new(-23, F5, 504),
}
local cave3Gate = Caves.Cave3:FindFirstChild("Gate")
local beforeGate3 = cave3Gate
	and (cave3Gate.Position - cave3Gate.CFrame.LookVector * 6 - Vector3.new(0, cave3Gate.Size.Y / 2 - 1, 0))

local main = {
	{ "Cave 1 tunnel -> Root Gate", P.tunnel, P.vestibule },
	{ "Root Gate -> spiral -> camp", P.vestibule, P.camp },
	{ "camp -> maze exit", P.camp, P.mazeExit },
	{ "maze exit -> Fern Hollow", P.mazeExit, P.fern },
	{ "Fern Hollow -> Puddle Walk", P.fern, P.puddle },
	{ "Puddle Walk -> Lichen Wall", P.puddle, P.lichen },
	{ "Lichen Wall -> Moss Stair top", P.lichen, P.stairTop },
	{ "Moss Stair -> foot", P.stairTop, P.stairFoot },
	{ "stair foot -> Tangle Bend", P.stairFoot, P.tangle },
	{ "Tangle Bend -> Rootknot Deep", P.tangle, P.rootknot },
	{ "Rootknot Deep -> Still Water", P.rootknot, P.stillWater },
	{ "Still Water -> Green Bedrock", P.stillWater, P.bedrock },
	{ "Green Bedrock -> Old Well", P.bedrock, P.well },
	{ "Old Well -> exit ledge", P.well, P.ledge },
}
if beforeGate3 then
	table.insert(main, { "exit ledge -> Cave 3 gate", P.ledge, beforeGate3 })
else
	table.insert(report, "FAIL Cave3.Gate not found")
end
local side = {
	{ "camp -> Dripping Hall", P.camp, Vector3.new(57, F1, 300) },
	{ "camp -> Glowworm Grotto", P.camp, Vector3.new(107, F1, 306) },
	{ "camp -> maze dead end (1,1)", P.camp, Vector3.new(-68, F1, 278) },
	{ "Fern Hollow -> mushroom nook", P.fern, Vector3.new(-164, F2, 390) },
	{ "Lichen Wall -> hidden room 1", P.lichen, Vector3.new(119, F2, 373) },
	{ "stair -> Spring Pool", P.stairFoot, Vector3.new(92, -112, 488) },
	{ "Still Water -> egg alcove", P.stillWater, Vector3.new(-6, F4, 418) },
	{ "Still Water -> Fungus Bank", P.stillWater, Vector3.new(-25, F4, 476) },
	{ "Old Well -> Dark Loam", P.well, Vector3.new(-121, F5, 420) },
	{ "Old Well -> cellar", Vector3.new(-140, F5, 460), Vector3.new(-165, F5, 460) },
}
for _, m in Caves.Cave2.CaveMarks:GetChildren() do
	if m.Name == "PocketRoom" then
		local e = m:GetAttribute("Entry")
		table.insert(side, { `pocket {m:GetAttribute("Index")}`, e, m.Position })
	end
end

for _, l in main do
	leg(l[1], l[2], l[3], true)
	task.wait()
end
for _, l in side do
	leg(l[1], l[2], l[3], false)
	task.wait()
end

for _, d in ignore do
	d.CanCollide = d:GetAttribute("_CanCollide")
	d:SetAttribute("_CanCollide", nil)
end

table.insert(report, `{#narrow} spots to look at:`)
for i = 1, math.min(#narrow, 40) do
	table.insert(report, "  " .. narrow[i])
end
return table.concat(report, "\n")
