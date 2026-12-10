--!nocheck
-- Re-places every layer's node spawn markers on the cave walls (docs/gdd/04-mining-gameplay.md,
-- "Mining the cave walls"). Run in Studio's Edit data model (Studio MCP execute_luau) after
-- build_caves.luau and build_exploration.luau; running it again replaces its own markers and
-- pillars (tag "NodePlacement").
--
-- For each layer's main room (its biggest Area box) and each hidden pocket room:
--   * Wall markers (about 90%): horizontal raycasts from a grid inside the room, at 1.6, 3.4
--     and 5.2 studs above the floor, find wall faces (walls, pillars, tunnel sides and terrain;
--     props are ignored). A hit is kept when the surface is steep, the floor is 1 to 6 studs
--     below it, there is solid rock behind it (a node never pokes through to the other side),
--     open space in front of it (no prop in the way), and it is clear of the camp, doorways,
--     gates, hidden rooms, pocket walls and challenge towers. Markers are at least SPACING
--     apart. Each marker's UpVector is the surface normal, so the node bulges out of the rock.
--   * Floor markers (about 10%): only right against a wall, corners first - small clusters,
--     never in open floor space.
--   * Where a room has fewer than MIN_WALL wall markers, rock pillars are added in clear floor
--     space, then it samples
--     again.
--
-- Cave 1 (the open-pit quarry) has several Area boxes per layer, each a height band holding one
-- level of the pit: every box is sampled, the floor is found per grid column (a column whose
-- ground is not inside the box is skipped), no pillars are added, and a layer keeps at most
-- MAX_MARKERS markers (a random subsample). Cave 2 (the root maze) is sampled the same way:
-- each layer is several halls at stepped floors, one Area box per hall or group of halls.
-- Cave 3 (the crystal caverns) too: each layer is a few boxes round its caverns; columns over
-- the Great Cavern's void find a lower floor and are skipped. Curbs and their invisible walls (Railings) are
-- never rock. Parts named "LayerVolume" (attribute Layer) mark space that belongs to one layer
-- only: no other layer's markers go in them. A "Hidden" box with Rocks = true (Cave 3's vault,
-- where the Echo Crystal is mined) is not kept clear. Cave 4 (the molten delta) is sampled like
-- Cave 3, one band per stage; parts named "NoRock" (over lava, the hopping pit, the stairs) keep
-- every marker out. In Caves 3 and 4 no marker goes in another layer's Area.
-- Returns a per-layer summary: wall markers / floor markers (and pillars added).
--
-- ONLY limits the run to some caves; set _G.PLACE_NODES_LAYERS = { 2, 3 } before running to do
-- only those layers (a whole quarry can take longer than one Studio MCP call allows).

local CollectionService = game:GetService("CollectionService")

local TAG = "NodePlacement"
local HEIGHTS = { 1.6, 3.4, 5.2 }
local MIN_HEIGHT, MAX_HEIGHT = 1, 6
local SPACING = 4.5
local GRID = 6
local RAY = 60
local FLOOR_SHARE = 0.1
local MIN_WALL = 60 -- per main room: 40 rocks plus room to respawn elsewhere and for Mimics to run
local MIN_WALL_POCKET = 14 -- a pocket opens 10 rocks
local MIN_POCKET_SPAWNS = 12 -- fewer than this and a pocket keeps the markers it was built with
local FRONT_CLEAR = 2.6 -- studs in front of a wall node that must be open
local MAX_MARKERS = 360
local ONLY = { [3] = true } -- nil: every cave
local LAYERS = _G.PLACE_NODES_LAYERS or { 1, 2, 3, 4, 5 }
local PILLAR = Vector3.new(6, 14, 6)

local Caves = workspace.World.Caves
local rng = Random.new(41)

local function tag(i)
	CollectionService:AddTag(i, TAG)
	return i
end

local function surfaceFrame(pos, normal)
	local right = normal:Cross(Vector3.yAxis)
	right = if right.Magnitude < 0.1 then Vector3.xAxis else right.Unit
	return CFrame.fromMatrix(pos, right, normal)
end

local function marker(folder, pos, normal, surface)
	local m = Instance.new("Part")
	m.Name = surface
	m.Size = Vector3.new(1, 0.2, 1)
	m.CFrame = surfaceFrame(pos, normal)
	m.Anchored = true
	m.Transparency = 1
	m.CanCollide = false
	m.CanQuery = false
	m.CanTouch = false
	m:SetAttribute("Surface", surface)
	m.Parent = folder
	tag(m)
end

-- Raycast params: geometry only (walls, floors, pillars, terrain) for finding faces; and
-- everything solid for checking a node has room in front.
local PROP_FOLDERS = { "Journal", "Mechanics", "Pockets", "Camp", "NodeSpawns", "Dressing", "Railings" }
-- Parts in the Exploration folders that are not rock (the corner rooms' walls are).
local NOT_ROCK = { FalseWall = true, Chest = true, ChestLid = true }
local function excluded(includeProps)
	local list = {}
	for _, cave in Caves:GetChildren() do
		for _, d in cave:GetDescendants() do
			if d.Name == "Gate" or d.Name == "Area" or d.Name == "Zone" or d.Name == "Hidden" then
				table.insert(list, d)
			elseif not includeProps and table.find(PROP_FOLDERS, d.Name) and d:IsA("Folder") then
				table.insert(list, d)
			elseif d.Name == "NodeSpawns" or (not includeProps and NOT_ROCK[d.Name]) then
				table.insert(list, d)
			end
		end
	end
	for _, name in { "_NodePreview", "MyRocks", "MyVeins" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	return list
end

local geometryParams = RaycastParams.new()
geometryParams.FilterType = Enum.RaycastFilterType.Exclude
local solidParams = RaycastParams.new()
solidParams.FilterType = Enum.RaycastFilterType.Exclude

local function refreshParams()
	geometryParams.FilterDescendantsInstances = excluded(false)
	solidParams.FilterDescendantsInstances = excluded(true)
end

-- Something solid right behind a surface point (a part or terrain), so a node sunk into it
-- never shows through the other side.
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local function solidBehind(pos, normal)
	local at = pos - normal * 1.4
	local parts = workspace:GetPartBoundsInBox(CFrame.new(at), Vector3.one * 0.6, overlap)
	for _, p in parts do
		if p.CanCollide and p.Transparency < 1 then
			return true
		end
	end
	local region = Region3.new(at - Vector3.one * 2, at + Vector3.one * 2):ExpandToGrid(4)
	local materials = workspace.Terrain:ReadVoxels(region, 4)
	local size = materials.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if materials[x][y][z] ~= Enum.Material.Air and materials[x][y][z] ~= Enum.Material.Water then
					return true
				end
			end
		end
	end
	return false
end

local function insideBox(box, pos, margin)
	local l = box.CFrame:PointToObjectSpace(pos)
	local h = box.Size / 2 + Vector3.one * (margin or 0)
	return math.abs(l.X) <= h.X and math.abs(l.Y) <= h.Y and math.abs(l.Z) <= h.Z
end

-- Places to keep clear in a cave: the camp, doorways (gates), hidden rooms, pocket walls,
-- challenge towers.
local function keepouts(caveFolder)
	local list = {}
	for _, d in caveFolder:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Arrival" then
				table.insert(list, { pos = d.Position, r = 14 })
			elseif d.Name == "SellCart" or d.Name == "LiftRope" or d.Name == "DroneBay" or d.Name == "CaveSign" then
				table.insert(list, { pos = d.Position, r = 6 })
			elseif d.Name == "Gate" then
				table.insert(list, { pos = d.Position, r = 10 })
			elseif d.Name == "Hidden" and not d:GetAttribute("Rocks") then
				table.insert(list, { box = d, margin = 2 })
			elseif d.Name == "Wall" and d:GetAttribute("Pocket") then
				table.insert(list, { pos = d.Position, r = 9 })
			elseif d.Name == "ChallengeStart" or d.Name == "FinishPlatform" or d.Name == "Step" then
				table.insert(list, { pos = d.Position, r = 6 })
			elseif d.Name == "NoRock" then
				table.insert(list, { box = d, margin = 0 }) -- Cave 4: over lava, the hop pit, the stairs
			elseif d.Name == "FalseWall" then
				table.insert(list, { pos = d.Position, r = 9 })
			elseif d.Name == "JournalItem" or d.Name == "Chest" then
				table.insert(list, { pos = d.Position, r = 3.5 })
			end
		elseif d.Name == "NodeSpawns" and d.Parent and d.Parent.Parent and d.Parent.Parent.Name == "Pockets" then
			-- A pocket room's own spawns: the layer's markers stay out of it.
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, m in d:GetChildren() do
				lo = lo:Min(m.Position)
				hi = hi:Max(m.Position)
			end
			if lo.X < math.huge then
				local box = { CFrame = CFrame.new((lo + hi) / 2), Size = (hi - lo) + Vector3.new(6, 10, 6) }
				table.insert(list, { box = box, margin = 1 })
			end
		end
	end
	return list
end

local function blocked(list, pos)
	for _, k in list do
		if k.box then
			if insideBox(k.box, pos, k.margin) then
				return true
			end
		elseif
			(Vector3.new(pos.X, 0, pos.Z) - Vector3.new(k.pos.X, 0, k.pos.Z)).Magnitude < k.r
			and math.abs(pos.Y - k.pos.Y) < 12
		then
			return true
		end
	end
	return false
end

local DIRS = {}
for i = 0, 15 do
	local a = i / 16 * math.pi * 2
	table.insert(DIRS, Vector3.new(math.cos(a), 0, math.sin(a)))
end

-- Wall hits inside `box` (the room), with their floor below. Returns { pos, normal, floorY }.
-- `floorY` nil: find the floor under each grid column inside the box.
local function wallHits(box, floorY, avoid)
	local hits = {}
	local half = box.Size / 2
	for gx = -half.X + 2, half.X - 2, GRID do
		for gz = -half.Z + 2, half.Z - 2, GRID do
			local base = box.CFrame:PointToWorldSpace(Vector3.new(gx, 0, gz))
			local columnFloor = floorY
			if not columnFloor then
				local top = Vector3.new(base.X, box.Position.Y + half.Y - 0.5, base.Z)
				local down = workspace:Raycast(top, Vector3.new(0, -box.Size.Y, 0), geometryParams)
				columnFloor = down and down.Normal.Y > 0.6 and down.Position.Y
			end
			for _, h in if columnFloor then HEIGHTS else {} do
				local floorY = columnFloor
				local origin = Vector3.new(base.X, floorY + h, base.Z)
				-- Only cast from open air.
				if #workspace:GetPartBoundsInBox(CFrame.new(origin), Vector3.one * 0.5, overlap) == 0 then
					for _, dir in DIRS do
						local r = workspace:Raycast(origin, dir * RAY, geometryParams)
						if r and math.abs(r.Normal.Y) < 0.35 and insideBox(box, r.Position, 1) then
							table.insert(hits, {
								pos = r.Position,
								normal = Vector3.new(r.Normal.X, r.Normal.Y * 0.3, r.Normal.Z).Unit,
							})
						end
					end
				end
			end
		end
		if gx % (GRID * 6) < GRID then
			task.wait()
		end
	end
	-- Keep the good ones, spaced out.
	local kept = {}
	local function farEnough(pos)
		for _, k in kept do
			if (k.pos - pos).Magnitude < SPACING then
				return false
			end
		end
		return true
	end
	-- Lower hits first, so most nodes sit at reachable heights.
	table.sort(hits, function(a, b)
		return a.pos.Y < b.pos.Y
	end)
	for _, hit in hits do
		local below =
			workspace:Raycast(hit.pos + hit.normal * 1.2, Vector3.new(0, -(MAX_HEIGHT + 3), 0), geometryParams)
		local height = if below then hit.pos.Y - below.Position.Y else math.huge
		if
			below
			and below.Normal.Y > 0.7
			and height >= MIN_HEIGHT
			and height <= MAX_HEIGHT
			and farEnough(hit.pos)
			and not blocked(avoid, hit.pos)
			and not workspace:Raycast(hit.pos + hit.normal * 0.3, hit.normal * FRONT_CLEAR, solidParams)
			and solidBehind(hit.pos, hit.normal)
		then
			hit.floorY = below.Position.Y
			table.insert(kept, hit)
		end
	end
	return kept
end

-- Floor markers: at the foot of a wall node's wall, corners first.
local function floorSpots(walls, count, avoid)
	local scored = {}
	for _, w in walls do
		local foot = Vector3.new(w.pos.X, w.floorY, w.pos.Z) + Vector3.new(w.normal.X, 0, w.normal.Z).Unit * 1.3
		-- A corner: another wall within a few studs to the side.
		local side = w.normal:Cross(Vector3.yAxis).Unit
		local corner = workspace:Raycast(foot + Vector3.new(0, 1, 0), side * 4, geometryParams)
			or workspace:Raycast(foot + Vector3.new(0, 1, 0), -side * 4, geometryParams)
		table.insert(scored, { pos = foot, corner = corner ~= nil, key = rng:NextNumber() })
	end
	table.sort(scored, function(a, b)
		if a.corner ~= b.corner then
			return a.corner
		end
		return a.key < b.key
	end)
	local out = {}
	for _, s in scored do
		if #out >= count then
			break
		end
		local ok = not blocked(avoid, s.pos)
		for _, o in out do
			if (o - s.pos).Magnitude < SPACING * 1.5 then
				ok = false
			end
		end
		for _, w in walls do
			if (w.pos - s.pos).Magnitude < 2.2 then
				ok = false
			end
		end
		if ok and not workspace:Raycast(s.pos + Vector3.new(0, 0.3, 0), Vector3.new(0, 2.5, 0), solidParams) then
			table.insert(out, s.pos)
		end
	end
	return out
end

-- A rock pillar standing in clear floor space in the room.
local function addPillar(parent, box, floorY, avoid, color, material)
	local half = box.Size / 2
	for _ = 1, 40 do
		local local_ =
			Vector3.new(rng:NextNumber(-half.X + 10, half.X - 10), 0, rng:NextNumber(-half.Z + 10, half.Z - 10))
		local base = box.CFrame:PointToWorldSpace(local_)
		local at = Vector3.new(base.X, floorY, base.Z)
		local clear = #workspace:GetPartBoundsInBox(
			CFrame.new(at + Vector3.new(0, PILLAR.Y / 2 + 0.5, 0)),
			PILLAR + Vector3.new(10, 0, 10),
			overlap
		) == 0
		if clear and not blocked(avoid, at) then
			local p = Instance.new("Part")
			p.Name = "Pillar"
			p.Size = Vector3.new(
				PILLAR.X * rng:NextNumber(0.85, 1.2),
				math.min(PILLAR.Y, box.Size.Y - 1),
				PILLAR.Z * rng:NextNumber(0.85, 1.2)
			)
			p.CFrame = CFrame.new(at + Vector3.new(0, p.Size.Y / 2, 0))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
			p.Color = color
			p.Material = material
			p.Anchored = true
			p.Parent = parent
			tag(p)
			return true
		end
	end
	return false
end

local function wallLook(caveFolder)
	for _, d in caveFolder:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Wall" and not d:GetAttribute("Pocket") then
			return d.Color, d.Material
		end
	end
	return Color3.fromRGB(120, 110, 100), Enum.Material.Rock
end

local function mainRoom(holder)
	local best, size = nil, 0
	for _, c in holder:GetChildren() do
		if c.Name == "Area" and c:IsA("BasePart") and c.Size.X * c.Size.Z > size then
			best, size = c, c.Size.X * c.Size.Z
		end
	end
	return best
end

-- The floor height inside a room: a ray straight down from its middle.
local function floorOf(box)
	local top = box.Position + Vector3.new(0, box.Size.Y / 2 - 1, 0)
	local r = workspace:Raycast(top, Vector3.new(0, -box.Size.Y - 4, 0), geometryParams)
	return if r then r.Position.Y else box.Position.Y - box.Size.Y / 2
end

-- Spaced-out wall hits across several boxes (one level of the quarry), capped at `cap`.
local function wallHitsMany(boxes, avoid, cap)
	local all = {}
	for _, box in boxes do
		for _, hit in wallHits(box, nil, avoid) do
			local ok = true
			for _, k in all do
				if (k.pos - hit.pos).Magnitude < SPACING then
					ok = false
					break
				end
			end
			if ok then
				table.insert(all, hit)
			end
		end
		task.wait()
	end
	while #all > cap do
		table.remove(all, rng:NextInteger(1, #all))
	end
	return all
end

local function place(folder, box, floorY, avoid, minWall, pillarParent, color, material, forcePillars, keepIfFewer)
	local added = 0
	for _ = 1, forcePillars or 0 do
		if addPillar(pillarParent, box, floorY, avoid, color, material) then
			added += 1
		end
	end
	refreshParams()
	local walls = if typeof(box) == "table" then wallHitsMany(box, avoid, MAX_MARKERS) else wallHits(box, floorY, avoid)
	local tries = 0
	while #walls < minWall and tries < 6 and pillarParent do
		if addPillar(pillarParent, box, floorY, avoid, color, material) then
			added += 1
		end
		tries += 1
		refreshParams()
		walls = wallHits(box, floorY, avoid)
		task.wait()
	end
	local floors = floorSpots(walls, math.floor(#walls * FLOOR_SHARE / (1 - FLOOR_SHARE) + 0.5), avoid)
	if keepIfFewer and #walls + #floors < keepIfFewer then
		local w, f = 0, 0
		for _, m in folder:GetChildren() do
			if m:GetAttribute("Surface") == "Wall" then
				w += 1
			else
				f += 1
			end
		end
		return w, f, 0
	end
	for _, old in folder:GetChildren() do
		old:Destroy()
	end
	for _, w in walls do
		marker(folder, w.pos, w.normal, "Wall")
	end
	for _, f in floors do
		marker(folder, f, Vector3.yAxis, "Floor")
	end
	return #walls, #floors, added
end

---------------------------------------------------------------- run

local function inRun(instance)
	if not ONLY then
		return true
	end
	for c in ONLY do
		local caveFolder = Caves:FindFirstChild(`Cave{c}`)
		if caveFolder and instance:IsDescendantOf(caveFolder) then
			-- Only the layers being redone.
			for _, l in LAYERS do
				local holder = if l == 1 then caveFolder else caveFolder:FindFirstChild(`Layer{l}`)
				local exploration = holder and holder:FindFirstChild("Exploration")
				if instance.Parent == holder or instance.Parent == exploration then
					return true
				end
			end
		end
	end
	return false
end
for _, old in CollectionService:GetTagged(TAG) do
	if old:IsA("BasePart") and old.Name == "Pillar" and inRun(old) then
		old:Destroy()
	end
end
refreshParams()
overlap.FilterDescendantsInstances = excluded(true)

local summary = {}
for c = 1, 12 do
	local caveFolder = Caves:FindFirstChild(`Cave{c}`)
	if not caveFolder or (ONLY and not ONLY[c]) then
		continue
	end
	local quarry = c <= 4 -- hand-built caves: several Area boxes per layer
	local avoid = keepouts(caveFolder)
	local color, material = wallLook(caveFolder)
	local row = {}
	for _, l in LAYERS do
		local layerFolder = caveFolder:FindFirstChild(`Layer{l}`)
		local holder = if l == 1 then caveFolder else layerFolder
		local box = holder and mainRoom(holder)
		local spawns = layerFolder and layerFolder:FindFirstChild("NodeSpawns")
		-- Space that belongs to another layer (Cave 3's stair flights, behind their blockers).
		local layerAvoid = table.clone(avoid)
		for _, v in caveFolder:GetDescendants() do
			if v.Name == "LayerVolume" and v:IsA("BasePart") and v:GetAttribute("Layer") ~= l then
				table.insert(layerAvoid, { box = v, margin = 0 })
			end
		end
		-- Caves 3 and 4 (layers beside and under each other): no marker in another layer's Area,
		-- so none sits on a ledge or corner where two layers meet.
		if c == 3 or c == 4 then
			for m = 1, 5 do
				local other = if m == 1 then caveFolder else caveFolder:FindFirstChild(`Layer{m}`)
				if m ~= l and other then
					for _, a in other:GetChildren() do
						if a.Name == "Area" and a:IsA("BasePart") then
							table.insert(layerAvoid, { box = a, margin = 0 })
						end
					end
				end
			end
		end
		if box and spawns then
			local parent = holder:FindFirstChild("Exploration") or holder
			local w, f, added
			if quarry then
				local boxes = {}
				for _, a in holder:GetChildren() do
					if a.Name == "Area" and a:IsA("BasePart") then
						table.insert(boxes, a)
					end
				end
				w, f, added = place(spawns, boxes, nil, layerAvoid, 0, nil, color, material, 0)
			else
				w, f, added = place(spawns, box, floorOf(box), layerAvoid, MIN_WALL, parent, color, material, 0)
			end
			-- Hidden pockets: their own small rooms.
			local pockets = layerFolder:FindFirstChild("Pockets")
			local pw, pf = 0, 0
			for _, pocket in if pockets then pockets:GetChildren() else {} do
				local pSpawns = pocket:FindFirstChild("NodeSpawns")
				local wall = pocket:FindFirstChild("Wall")
				if pSpawns and wall and #pSpawns:GetChildren() > 0 then
					-- The pocket room: the box around its old markers, grown to its walls.
					local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
					for _, m in pSpawns:GetChildren() do
						lo = lo:Min(m.Position)
						hi = hi:Max(m.Position)
					end
					local pocketBox = Instance.new("Part")
					pocketBox.Size = (hi - lo) + Vector3.new(8, 10, 8)
					pocketBox.CFrame = CFrame.new((lo + hi) / 2 + Vector3.new(0, 4, 0))
					local pocketAvoid = { { pos = wall.Position, r = 2.5 } }
					local a, b = place(
						pSpawns,
						pocketBox,
						floorOf(pocketBox),
						pocketAvoid,
						MIN_WALL_POCKET,
						nil,
						color,
						material,
						0,
						MIN_POCKET_SPAWNS
					)
					pw += a
					pf += b
				end
			end
			table.insert(
				row,
				`{l}:{w}w/{f}f`
					.. (if added > 0 then `+{added}p` else "")
					.. (if pw > 0 then ` (pocket {pw}w/{pf}f)` else "")
			)
		end
		task.wait()
	end
	table.insert(summary, `Cave{c} ` .. table.concat(row, " "))
end
return table.concat(summary, "\n")
