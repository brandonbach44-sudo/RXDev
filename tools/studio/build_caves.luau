--!nocheck
-- Placeholder maps for milestone 3, run once in Studio's Edit data model (Studio MCP
-- execute_luau). World content lives in the cloud-saved place, not git; this script is kept
-- so the placeholders can be rebuilt the same way. Running it again replaces what it built.
--
-- Builds, in workspace.World (conventions: src/server/Services/TravelService.luau and
-- src/server/Services/NodeService/init.luau):
--   Cave1:   Camp.Arrival, a lift rope, the corridor from the far tunnel to the Cave 2 gate,
--            and depth layers 2-5 off a junction in that corridor
--   Cave2-3: entrance gate, hall (layer 1) with a miner's camp (Arrival, sell cart, lift
--            rope, sign), depth layers 2-5 down ramps, Area boxes and NodeSpawns markers
--   GemPlaza.Forge: the Forge stand (tag "Forge")
-- Everything it makes is tagged "M3Build" so a rerun can clear it first.

local CollectionService = game:GetService("CollectionService")

local BUILD_TAG = "M3Build"
local T = 4 -- wall thickness
local RAMP_LENGTH, RAMP_DROP = 20, 8
local CORRIDOR_W, CORRIDOR_H = 12, 12
local ROOM_DEPTH, ROOM_ACROSS, ROOM_H = 60, 44, 18
local HALL_X, HALL_Z, HALL_H = 90, 70, 24

local World = workspace.World
local Caves = World.Caves
local rng = Random.new(3)

local PALETTES = {
	[1] = { -- matches Cave 1's ground and rock
		wall = Color3.fromRGB(110, 104, 96), wallMat = Enum.Material.Slate,
		floor = Color3.fromRGB(128, 110, 88), floorMat = Enum.Material.Ground,
		roof = Color3.fromRGB(80, 74, 68), light = Color3.fromRGB(255, 200, 140),
	},
	[2] = { -- Mossy Tunnels: green moss, roots, dripping water
		wall = Color3.fromRGB(70, 84, 62), wallMat = Enum.Material.Slate,
		floor = Color3.fromRGB(74, 92, 54), floorMat = Enum.Material.Grass,
		roof = Color3.fromRGB(46, 56, 42), light = Color3.fromRGB(170, 255, 150),
		accent = Color3.fromRGB(96, 150, 70), accentMat = Enum.Material.LeafyGrass,
	},
	[3] = { -- Crystal Caverns: glowing crystals
		wall = Color3.fromRGB(70, 68, 104), wallMat = Enum.Material.Slate,
		floor = Color3.fromRGB(84, 80, 120), floorMat = Enum.Material.Basalt,
		roof = Color3.fromRGB(44, 40, 70), light = Color3.fromRGB(170, 190, 255),
		accent = Color3.fromRGB(140, 180, 255), accentMat = Enum.Material.Neon,
	},
}

---------------------------------------------------------------- helpers

local function tag(instance)
	CollectionService:AddTag(instance, BUILD_TAG)
	return instance
end

local function folder(parent, name)
	local found = parent:FindFirstChild(name)
	if found then
		return found
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function part(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props or {} do
		p[key] = value
	end
	p.Parent = parent
	return tag(p)
end

local function invisible(parent, name, size, cf)
	return part(parent, name, size, cf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
end

-- A frame at `pos` whose UpVector is `normal` (how NodeService reads markers).
local function surfaceFrame(pos, normal)
	local right = normal:Cross(Vector3.yAxis)
	right = if right.Magnitude < 0.1 then Vector3.xAxis else right.Unit
	return CFrame.fromMatrix(pos, right, normal)
end

local function marker(spawns, pos, normal, surface)
	local m = invisible(spawns, surface, Vector3.new(1, 0.2, 1), surfaceFrame(pos, normal))
	m:SetAttribute("Surface", surface)
end

local function lantern(parent, pos, pal)
	local lamp = part(parent, "Lantern", Vector3.new(1, 1.4, 1), CFrame.new(pos), pal.light, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = pal.light
	light.Range = 32
	light.Brightness = 1.6
	light.Parent = lamp
end

local function sign(parent, pos, facing, text)
	local board = part(parent, "CaveSign", Vector3.new(10, 3, 0.5), CFrame.lookAt(pos, pos + facing),
		Color3.fromRGB(120, 84, 50), Enum.Material.WoodPlanks)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(240, 50)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 230, 160)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = board
end

local function prompt(parent, action, object)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

---------------------------------------------------------------- rooms and corridors

-- Wall pieces along one side, leaving gaps. Offsets run along the side from its centre.
local function pieces(length, gaps)
	local cuts = {}
	for _, g in gaps or {} do
		table.insert(cuts, { g.offset - g.width / 2, g.offset + g.width / 2 })
	end
	table.sort(cuts, function(a, b)
		return a[1] < b[1]
	end)
	local out, start = {}, -length / 2
	for _, cut in cuts do
		if cut[1] > start then
			table.insert(out, { start, cut[1] })
		end
		start = math.max(start, cut[2])
	end
	if start < length / 2 then
		table.insert(out, { start, length / 2 })
	end
	return out
end

-- A box room: floor, roof, walls with gaps, wall and floor spawn markers, lanterns.
-- `c` is the centre of the floor's top face. gaps = { N = {{offset, width}}, S = ..., E = ..., W = ... }
-- (N is +Z, E is +X). `clear` lists { pos, radius } where no floor rock may spawn.
local function room(geo, spawns, c, sx, sz, h, gaps, pal, clear)
	part(geo, "Floor", Vector3.new(sx + 2 * T, 2, sz + 2 * T), CFrame.new(c - Vector3.new(0, 1, 0)), pal.floor, pal.floorMat)
	part(geo, "Roof", Vector3.new(sx + 2 * T, 2, sz + 2 * T), CFrame.new(c + Vector3.new(0, h + 1, 0)), pal.roof, pal.wallMat)
	local sides = {
		N = { length = sx + 2 * T, normal = Vector3.new(0, 0, -1) },
		S = { length = sx + 2 * T, normal = Vector3.new(0, 0, 1) },
		E = { length = sz, normal = Vector3.new(-1, 0, 0) },
		W = { length = sz, normal = Vector3.new(1, 0, 0) },
	}
	for side, info in sides do
		for _, piece in pieces(info.length, gaps[side]) do
			local len, mid = piece[2] - piece[1], (piece[1] + piece[2]) / 2
			local pos, size, along
			if side == "N" then
				pos, size, along = c + Vector3.new(mid, h / 2, sz / 2 + T / 2), Vector3.new(len, h, T), Vector3.xAxis
			elseif side == "S" then
				pos, size, along = c + Vector3.new(mid, h / 2, -sz / 2 - T / 2), Vector3.new(len, h, T), Vector3.xAxis
			elseif side == "E" then
				pos, size, along = c + Vector3.new(sx / 2 + T / 2, h / 2, mid), Vector3.new(T, h, len), Vector3.zAxis
			else
				pos, size, along = c + Vector3.new(-sx / 2 - T / 2, h / 2, mid), Vector3.new(T, h, len), Vector3.zAxis
			end
			part(geo, "Wall", size, CFrame.new(pos), pal.wall, pal.wallMat)
			-- Wall markers on the inside face, 0.5 to 2.5 studs above the floor, every ~4.5 studs.
			local half = if along == Vector3.xAxis then sx / 2 else sz / 2
			local from, to = math.max(piece[1] + 2.5, -half + 3), math.min(piece[2] - 2.5, half - 3)
			local face = pos + info.normal * (T / 2) - Vector3.new(0, h / 2, 0)
			local t = from
			while t <= to do
				local along_pos = face + along * (t - mid) + Vector3.new(0, rng:NextNumber(0.5, 2.5), 0)
				local tilt = (info.normal + Vector3.new(0, rng:NextNumber(-0.06, 0.06), 0)).Unit
				marker(spawns, along_pos, tilt, "Wall")
				t += rng:NextNumber(3.8, 5.4)
			end
			-- A lantern every ~24 studs, high on the wall.
			local l = from + 6
			while l <= to - 4 do
				lantern(geo, face + along * (l - mid) + Vector3.new(0, h * 0.7, 0) + info.normal * 0.8, pal)
				l += 24
			end
		end
	end
	-- Floor markers on a jittered grid, kept off walls, doorways and the camp.
	for x = -sx / 2 + 7, sx / 2 - 7, 8 do
		for z = -sz / 2 + 7, sz / 2 - 7, 8 do
			local pos = c + Vector3.new(x + rng:NextNumber(-2, 2), 0, z + rng:NextNumber(-2, 2))
			local ok = true
			for _, zone in clear do
				if (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(zone[1].X, 0, zone[1].Z)).Magnitude < zone[2] then
					ok = false
					break
				end
			end
			if ok then
				marker(spawns, pos, Vector3.yAxis, "Floor")
			end
		end
	end
	-- Cave colour: moss tufts or glowing crystals along the base of the walls.
	if pal.accent then
		for _ = 1, math.floor((sx + sz) / 12) do
			local edge = rng:NextInteger(1, 4)
			local pos = if edge == 1 then c + Vector3.new(rng:NextNumber(-sx / 2, sx / 2), 0, sz / 2 - 1)
				elseif edge == 2 then c + Vector3.new(rng:NextNumber(-sx / 2, sx / 2), 0, -sz / 2 + 1)
				elseif edge == 3 then c + Vector3.new(sx / 2 - 1, 0, rng:NextNumber(-sz / 2, sz / 2))
				else c + Vector3.new(-sx / 2 + 1, 0, rng:NextNumber(-sz / 2, sz / 2))
			local height = rng:NextNumber(2, 6)
			part(geo, "Accent", Vector3.new(rng:NextNumber(0.8, 2), height, rng:NextNumber(0.8, 2)),
				CFrame.new(pos + Vector3.new(0, height / 2 - 0.5, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)),
				pal.accent, pal.accentMat, { CanCollide = false, CanQuery = false })
		end
	end
end

-- A straight corridor (flat or sloping) between two floor-top points with the same X or Z.
local function corridor(geo, a, b, pal, w, h)
	w, h = w or CORRIDOR_W, h or CORRIDOR_H
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local len, dir = flat.Magnitude, flat.Unit
	local mid = (a + b) / 2
	local slope = (b - a)
	part(geo, "Floor", Vector3.new(w + 2 * T, 2, slope.Magnitude + 1),
		CFrame.lookAt(mid, mid + slope) * CFrame.new(0, -1, 0), pal.floor, pal.floorMat)
	local right = dir:Cross(Vector3.yAxis).Unit
	local top, bottom = math.max(a.Y, b.Y) + h, math.min(a.Y, b.Y) - 2
	for _, s in { 1, -1 } do
		local pos = Vector3.new(mid.X, (top + bottom) / 2, mid.Z) + right * s * (w / 2 + T / 2)
		part(geo, "Wall", Vector3.new(T, top - bottom, len), CFrame.lookAt(pos, pos + dir), pal.wall, pal.wallMat)
	end
	local roof = Vector3.new(mid.X, top + 1, mid.Z)
	part(geo, "Roof", Vector3.new(w + 2 * T, 2, len), CFrame.lookAt(roof, roof + dir), pal.roof, pal.wallMat)
	lantern(geo, Vector3.new(mid.X, top - 2, mid.Z) + right * (w / 2 - 0.8), pal)
	return dir
end

local function gate(parent, at, dir, h)
	local pos = at + Vector3.new(0, (h or CORRIDOR_H) / 2, 0)
	return part(parent, "Gate", Vector3.new(CORRIDOR_W, h or CORRIDOR_H, 1.5), CFrame.lookAt(pos, pos + dir),
		Color3.fromRGB(150, 110, 60), Enum.Material.WoodPlanks)
end

-- An Area box covering everything between two corners (any order), floor to ceiling.
local function area(parent, a, b)
	local lo, hi = a:Min(b), a:Max(b)
	invisible(parent, "Area", hi - lo, CFrame.new((lo + hi) / 2))
end

-- Layers 2 to 5 of a cave: from `start` (a floor-top point on the outer face of a wall
-- opening) each layer is a gate, a ramp down and a room, heading along `dir` (+X or -X).
local function layerChain(caveFolder, geo, start, dir, pal)
	local point = start
	for layer = 2, 5 do
		local layerFolder = folder(caveFolder, `Layer{layer}`)
		local spawns = folder(layerFolder, "NodeSpawns")
		local rampEnd = point + dir * RAMP_LENGTH - Vector3.new(0, RAMP_DROP, 0)
		corridor(geo, point, rampEnd, pal)
		gate(layerFolder, point + dir * 1, dir)
		local c = rampEnd + dir * (T + ROOM_DEPTH / 2)
		local entrance, exit = if dir.X > 0 then "W" else "E", if dir.X > 0 then "E" else "W"
		local gaps = { [entrance] = { { offset = 0, width = CORRIDOR_W } } }
		if layer < 5 then
			gaps[exit] = { { offset = 0, width = CORRIDOR_W } }
		end
		local doorIn = c - dir * (ROOM_DEPTH / 2)
		local doorOut = c + dir * (ROOM_DEPTH / 2)
		room(geo, spawns, c, ROOM_DEPTH, ROOM_ACROSS, ROOM_H, gaps, pal, { { doorIn, 10 }, { doorOut, 10 } })
		-- The layer begins just past its gate: the ramp and the room.
		area(layerFolder, point + dir * 1.8 + Vector3.new(0, -RAMP_DROP - 1, -CORRIDOR_W / 2),
			rampEnd + Vector3.new(0, CORRIDOR_H + RAMP_DROP, CORRIDOR_W / 2))
		area(layerFolder, c - dir * (ROOM_DEPTH / 2 + T) - Vector3.new(0, 1, ROOM_ACROSS / 2 + T),
			c + dir * (ROOM_DEPTH / 2 + T) + Vector3.new(0, ROOM_H, ROOM_ACROSS / 2 + T))
		point = c + dir * (ROOM_DEPTH / 2 + T)
		task.wait()
	end
end

---------------------------------------------------------------- build

-- Clear an earlier run.
for _, old in CollectionService:GetTagged(BUILD_TAG) do
	old:Destroy()
end
for _, name in { "Cave2", "Cave3" } do
	local old = Caves:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
for layer = 2, 5 do
	local old = Caves.Cave1:FindFirstChild(`Layer{layer}`)
	if old then
		old:Destroy()
	end
end

-- Cave 1: camp arrival point and lift rope.
local cave1 = Caves.Cave1
local pal1 = PALETTES[1]
local camp1 = folder(cave1, "Camp")
invisible(camp1, "Arrival", Vector3.new(6, 1, 6), CFrame.new(3, -13.5, 104))
local rope1 = part(camp1, "LiftRope", Vector3.new(0.6, 10, 0.6), CFrame.new(-8, -9, 108), Color3.fromRGB(150, 110, 70), Enum.Material.Fabric)
CollectionService:AddTag(rope1, "LiftRope")
prompt(rope1, "Ride up", "Lift to the surface")

-- Corridor from Cave 1's far tunnel (floor top -14, x = -14, ends at z = 242).
workspace.Terrain:FillBlock(CFrame.new(-14, -7, 247), Vector3.new(12, 14, 14), Enum.Material.Air)
local geo1 = folder(cave1, "DeepGeometry")
corridor(geo1, Vector3.new(-14, -14, 240), Vector3.new(-14, -14, 268), pal1)
-- Junction with a west door to Cave 1's layers.
local junction = Vector3.new(-14, -14, 279)
-- A throwaway spawns folder, never parented: the junction gets no rocks.
room(geo1, Instance.new("Folder"), junction, 14, 14, CORRIDOR_H, {
	S = { { offset = 0, width = CORRIDOR_W } },
	N = { { offset = 0, width = CORRIDOR_W } },
	W = { { offset = 0, width = CORRIDOR_W } },
}, pal1, {})
layerChain(cave1, geo1, junction + Vector3.new(-7 - T, 0, 0), Vector3.new(-1, 0, 0), pal1)
corridor(geo1, Vector3.new(-14, -14, 290), Vector3.new(-14, -14, 324), pal1)

-- Caves 2 and 3: gate, hall (layer 1) with camp, then layers 2-5 to the east.
local function buildCave(id, name, entranceZ)
	local pal = PALETTES[id]
	local caveFolder = folder(Caves, `Cave{id}`)
	local geo = folder(caveFolder, "Geometry")
	local layer1 = folder(caveFolder, "Layer1")
	local spawns = folder(layer1, "NodeSpawns")
	local entrance = Vector3.new(-14, -14, entranceZ) -- floor top at the hall's south wall (outer face)
	gate(caveFolder, entrance - Vector3.new(0, 0, 4), Vector3.zAxis)

	local c = entrance + Vector3.new(0, 0, T + HALL_Z / 2)
	local camp = c + Vector3.new(0, 0, -HALL_Z / 2 + 9)
	local gaps = {
		S = { { offset = 0, width = CORRIDOR_W } },
		E = { { offset = 0, width = CORRIDOR_W } },
	}
	if id < 3 then
		gaps.N = { { offset = 0, width = CORRIDOR_W } }
	end
	local north = c + Vector3.new(0, 0, HALL_Z / 2)
	local east = c + Vector3.new(HALL_X / 2, 0, 0)
	room(geo, spawns, c, HALL_X, HALL_Z, HALL_H, gaps, pal, {
		{ camp, 16 }, { c - Vector3.new(0, 0, HALL_Z / 2), 10 }, { north, 10 }, { east, 10 },
	})
	-- Layer 1 begins just past the gate: the last bit of corridor and the hall.
	area(caveFolder, entrance - Vector3.new(CORRIDOR_W / 2, 1, 3), entrance + Vector3.new(CORRIDOR_W / 2, CORRIDOR_H, 0))
	area(caveFolder, c - Vector3.new(HALL_X / 2 + T, 1, HALL_Z / 2 + T), c + Vector3.new(HALL_X / 2 + T, HALL_H, HALL_Z / 2 + T))

	-- Miner's camp: arrival pad, sell cart, lift rope, sign and lantern.
	local campFolder = folder(caveFolder, "Camp")
	invisible(campFolder, "Arrival", Vector3.new(6, 1, 6), CFrame.new(camp + Vector3.new(0, 0.5, 0)))
	local cart = part(campFolder, "SellCart", Vector3.new(6, 3, 4), CFrame.new(camp + Vector3.new(9, 1.5, 2)),
		Color3.fromRGB(140, 90, 50), Enum.Material.WoodPlanks)
	CollectionService:AddTag(cart, "SellPoint")
	prompt(cart, "Sell all", "Sell cart").KeyboardKeyCode = Enum.KeyCode.E
	local rope = part(campFolder, "LiftRope", Vector3.new(0.6, 12, 0.6), CFrame.new(camp + Vector3.new(-9, 6, 2)),
		Color3.fromRGB(150, 110, 70), Enum.Material.Fabric)
	CollectionService:AddTag(rope, "LiftRope")
	prompt(rope, "Ride up", "Lift to the surface")
	sign(campFolder, camp + Vector3.new(0, 2, 6), Vector3.new(0, 0, -1), string.upper(name))
	lantern(campFolder, camp + Vector3.new(5, 4, 4), pal)

	task.wait()
	layerChain(caveFolder, geo, east + Vector3.new(T, 0, 0), Vector3.xAxis, pal)
	return north + Vector3.new(0, 0, T)
end

local after2 = buildCave(2, "Mossy Tunnels", 324)
corridor(folder(Caves.Cave2, "Geometry"), after2, Vector3.new(-14, -14, 450), PALETTES[2])
buildCave(3, "Crystal Caverns", 450)

-- The Forge stand in Gem Plaza.
local plaza = World.GemPlaza
local forge = part(plaza, "Forge", Vector3.new(7, 4, 5), CFrame.new(-26, 2, 40), Color3.fromRGB(60, 56, 60), Enum.Material.Brick)
part(plaza, "ForgeFire", Vector3.new(5, 0.6, 3), CFrame.new(-26, 4.3, 40), Color3.fromRGB(255, 120, 30), Enum.Material.Neon)
CollectionService:AddTag(forge, "Forge")
prompt(forge, "Open", "Forge")
sign(plaza, Vector3.new(-26, 7.5, 37.4), Vector3.new(0, 0, -1), "FORGE")

local counts = {}
for _, caveFolder in Caves:GetChildren() do
	for _, layerFolder in caveFolder:GetChildren() do
		local spawns = layerFolder:FindFirstChild("NodeSpawns")
		if spawns then
			table.insert(counts, `{caveFolder.Name}.{layerFolder.Name}={#spawns:GetChildren()}`)
		end
	end
end
return table.concat(counts, " ")
