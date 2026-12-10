--!nocheck
-- Placeholder cave maps, run in Studio's Edit data model (Studio MCP execute_luau). World
-- content lives in the cloud-saved place, not git; this script is kept so the placeholders
-- can be rebuilt the same way. Running it again replaces what it built.
--
-- The mine is one straight line going forward (+Z) and down (docs/gdd/08-caves.md, World
-- layout and travel). Seen from the sky, every cave sits on x = LINE_X, ahead of the last:
--
--   Gem Plaza -> Cave 1 quarry -> junction -> ramp -> Cave 2 hall -> ramp -> Cave 3 hall -> ...
--
-- * Each ramp falls CAVE_DROP studs over RAMP_RUN. Halfway down sits the gate into the next
--   cave: an invisible collider named Gate with a themed blocker (child parts named "Piece",
--   Config.Caves gateTheme) low enough to look over into the cave below. GateController
--   breaks it open per player.
-- * A cave's depth layers are stacked under its hall, reached by a two-lane stairwell beside
--   it (east of the hall for Caves 2+; for Cave 1 behind the quarry, off the junction).
--   Each flight falls LAYER_STEP / 2; each layer's gate is at the top of its first flight.
-- * Cave n (n >= 2): hall floor at y = -14 - CAVE_DROP * (n - 1); south face at
--   z = FIRST_HALL_Z + (n - 2) * (HALL_Z + 2 * T + RAMP_RUN). All 12 caves are built
--   (milestone 8); each has a palette and its gate a themed blocker (THEMES).
-- Run tools/studio/build_exploration.luau afterwards for zones, Journal items, hidden pockets
-- and each cave's mechanic props, then tools/studio/place_nodes.luau, which replaces the node
-- spawn markers made here with wall markers found by raycasts (docs/gdd/04, Mining the cave
-- walls) and adds rock pillars where a room has too little wall.
--
-- Builds, in workspace.World (conventions: src/server/Services/TravelService.luau and
-- src/server/Services/NodeService/init.luau):
--   Cave1:      Area boxes, camp arrival and lift rope, the tunnel to the junction, the
--               stairwell and layers 2-5
--   Cave2..N:   Gate (on the ramp from the cave before), hall (layer 1) with a miner's camp
--               (Arrival, sell cart, lift rope, sign), stairwell, layers 2-5, Area boxes and
--               NodeSpawns markers
--   GemPlaza.Forge: the Forge stand (tag "Forge")
-- Cave 1's quarry, its hidden side tunnels and its back tunnel are part of the saved place and
-- are left alone. Run tools/studio/build_automation.luau afterwards: it puts the drone bays
-- beside the camps this script makes. Everything here is tagged "M3Build" so a rerun can clear
-- it first.

local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local BUILD_TAG = "M3Build"
local BUILT_CAVES = 12
local T = 4 -- wall thickness
local CORRIDOR_W, CORRIDOR_H = 12, 12
local ROOM_ALONG, ROOM_ACROSS, ROOM_H = 60, 44, 18 -- layer rooms: along the stairwell, across it
local HALL_X, HALL_Z, HALL_H = 90, 70, 24
local LINE_X = -14 -- the line every cave sits on
local CAVE_DROP, RAMP_RUN = 24, 64 -- each ramp: this much lower over this distance
local RAMP_W, RAMP_H = 16, 16
local FIRST_HALL_Z = 337 -- Cave 2's south face (Cave 1's junction ends at 273)
-- Caves reworked by hand (docs/caves/): this script neither clears nor rebuilds them.
local REWORKED = { [1] = true, [2] = true, [3] = true, [4] = true }
-- Cave 2 became a 260 x 220 landscape, so Caves 3-12 moved back and down as one block
-- (tools/studio/move_caves_3_12.luau); their halls, ramps and layers keep this offset.
local LATER_CAVES_OFFSET = Vector3.new(0, -94, 96)
-- Cave 3 became a crystal dome about 430 across, so Caves 4-12 moved again, as one block
-- (tools/studio/move_caves_4_12.luau), on top of LATER_CAVES_OFFSET.
local CAVE4_OFFSET = Vector3.new(0, -100, 220)
-- Cave 4 became a molten delta about 350 x 410 (docs/caves/cave04-magma-veins.md), so Caves 5-12
-- moved again as one block (tools/studio/move_caves_5_12.luau): Cave 5's ramp top meets the end
-- of the exit tunnel from Cave 4's Crucible.
local CAVE5_OFFSET = Vector3.new(22, -56, 376)
local LAYER_STEP = 22 -- floor to floor between layers; one flight falls half of it
local FLIGHT = 40 -- one flight's run
local BLOCKER_H, LAYER_BLOCKER_H = 9, 7 -- blocker heights: you can see over them

local World = workspace.World
local Caves = World.Caves
local rng = Random.new(3)

local PALETTES = {
	[1] = { -- matches Cave 1's ground and rock
		wall = Color3.fromRGB(110, 104, 96),
		wallMat = Enum.Material.Slate,
		floor = Color3.fromRGB(128, 110, 88),
		floorMat = Enum.Material.Ground,
		roof = Color3.fromRGB(80, 74, 68),
		light = Color3.fromRGB(255, 200, 140),
	},
	[2] = { -- Mossy Tunnels: green moss, roots, dripping water
		wall = Color3.fromRGB(70, 84, 62),
		wallMat = Enum.Material.Slate,
		floor = Color3.fromRGB(74, 92, 54),
		floorMat = Enum.Material.Grass,
		roof = Color3.fromRGB(46, 56, 42),
		light = Color3.fromRGB(170, 255, 150),
		accent = Color3.fromRGB(96, 150, 70),
		accentMat = Enum.Material.LeafyGrass,
	},
	[3] = { -- Crystal Caverns: glowing crystals
		wall = Color3.fromRGB(70, 68, 104),
		wallMat = Enum.Material.Slate,
		floor = Color3.fromRGB(84, 80, 120),
		floorMat = Enum.Material.Basalt,
		roof = Color3.fromRGB(44, 40, 70),
		light = Color3.fromRGB(170, 190, 255),
		accent = Color3.fromRGB(140, 180, 255),
		accentMat = Enum.Material.Neon,
	},
	[4] = { -- Magma Veins: dark basalt split by glowing lava
		wall = Color3.fromRGB(58, 46, 44),
		wallMat = Enum.Material.Basalt,
		floor = Color3.fromRGB(72, 50, 42),
		floorMat = Enum.Material.CrackedLava,
		roof = Color3.fromRGB(36, 28, 28),
		light = Color3.fromRGB(255, 150, 90),
		accent = Color3.fromRGB(255, 110, 40),
		accentMat = Enum.Material.Neon,
	},
	[5] = { -- Frostbite Depths: ice caves, snow, blue light
		wall = Color3.fromRGB(150, 180, 205),
		wallMat = Enum.Material.Glacier,
		floor = Color3.fromRGB(225, 235, 245),
		floorMat = Enum.Material.Snow,
		roof = Color3.fromRGB(110, 140, 170),
		light = Color3.fromRGB(170, 210, 255),
		accent = Color3.fromRGB(190, 230, 255),
		accentMat = Enum.Material.Ice,
	},
	[6] = { -- Sunken Grotto: underwater caves, coral
		wall = Color3.fromRGB(50, 90, 110),
		wallMat = Enum.Material.Slate,
		floor = Color3.fromRGB(190, 175, 130),
		floorMat = Enum.Material.Sand,
		roof = Color3.fromRGB(30, 60, 80),
		light = Color3.fromRGB(110, 220, 255),
		accent = Color3.fromRGB(255, 120, 140),
		accentMat = Enum.Material.Neon,
	},
	[7] = { -- Abandoned Mineshaft: old timber, rails, lanterns
		wall = Color3.fromRGB(90, 74, 60),
		wallMat = Enum.Material.Slate,
		floor = Color3.fromRGB(100, 80, 60),
		floorMat = Enum.Material.Ground,
		roof = Color3.fromRGB(110, 80, 50),
		light = Color3.fromRGB(255, 190, 110),
		accent = Color3.fromRGB(130, 96, 60),
		accentMat = Enum.Material.WoodPlanks,
	},
	[8] = { -- Fungal Hollow: giant glowing mushrooms, spores
		wall = Color3.fromRGB(70, 50, 80),
		wallMat = Enum.Material.Slate,
		floor = Color3.fromRGB(80, 60, 70),
		floorMat = Enum.Material.Mud,
		roof = Color3.fromRGB(46, 32, 56),
		light = Color3.fromRGB(150, 255, 200),
		accent = Color3.fromRGB(120, 255, 180),
		accentMat = Enum.Material.Neon,
	},
	[9] = { -- Dragon's Hoard: gold piles, bones
		wall = Color3.fromRGB(100, 80, 60),
		wallMat = Enum.Material.Sandstone,
		floor = Color3.fromRGB(200, 160, 60),
		floorMat = Enum.Material.Pebble,
		roof = Color3.fromRGB(70, 56, 44),
		light = Color3.fromRGB(255, 210, 120),
		accent = Color3.fromRGB(255, 205, 60),
		accentMat = Enum.Material.Foil,
	},
	[10] = { -- Void Rift: floating rock, purple sky, glitching edges
		wall = Color3.fromRGB(50, 36, 70),
		wallMat = Enum.Material.Basalt,
		floor = Color3.fromRGB(60, 44, 84),
		floorMat = Enum.Material.Slate,
		roof = Color3.fromRGB(26, 16, 40),
		light = Color3.fromRGB(190, 120, 255),
		accent = Color3.fromRGB(170, 80, 255),
		accentMat = Enum.Material.Neon,
	},
	[11] = { -- Skyfall Crater: night sky, craters, falling stars
		wall = Color3.fromRGB(50, 50, 66),
		wallMat = Enum.Material.Basalt,
		floor = Color3.fromRGB(70, 66, 80),
		floorMat = Enum.Material.Asphalt,
		roof = Color3.fromRGB(18, 20, 40),
		light = Color3.fromRGB(200, 210, 255),
		accent = Color3.fromRGB(255, 220, 140),
		accentMat = Enum.Material.Neon,
	},
	[12] = { -- Heartstone Core: pulsing red-gold chamber
		wall = Color3.fromRGB(110, 36, 40),
		wallMat = Enum.Material.Rock,
		floor = Color3.fromRGB(130, 60, 40),
		floorMat = Enum.Material.CrackedLava,
		roof = Color3.fromRGB(70, 20, 26),
		light = Color3.fromRGB(255, 120, 90),
		accent = Color3.fromRGB(255, 190, 80),
		accentMat = Enum.Material.Neon,
	},
}

-- Placeholder looks for each blocker theme (Config.Caves gateTheme); the art pass replaces
-- them with models. style: heap (rubble), spikes (a wall of shards), boulder (a chained
-- stone), planks (a broken track and boards), grate (iron bars over water), caps (a wall of
-- mushroom stalks), rift (a torn, glowing seal), door (a low rune-carved slab, or for rootGate
-- a timber door).
local THEMES = {
	caveInRubble = { style = "heap", color = Color3.fromRGB(120, 108, 96), material = Enum.Material.Slate },
	-- Cave 2's Root Gate is built by tools/studio/build_cave2_world.luau (door, roots, sign);
	-- this is only the placeholder look if Cave 2 ever goes back to a plain hall.
	rootGate = {
		style = "door",
		color = Color3.fromRGB(120, 84, 50),
		material = Enum.Material.WoodPlanks,
		accent = Color3.fromRGB(120, 255, 140),
	},
	crystalWall = {
		style = "spikes",
		color = Color3.fromRGB(150, 190, 255),
		material = Enum.Material.Glass,
		glow = true,
	},
	cooledLava = {
		style = "heap",
		color = Color3.fromRGB(52, 42, 40),
		material = Enum.Material.Basalt,
		accent = Color3.fromRGB(255, 110, 40),
	},
	iceWall = { style = "spikes", color = Color3.fromRGB(185, 225, 255), material = Enum.Material.Ice },
	floodedGate = {
		style = "grate",
		color = Color3.fromRGB(70, 90, 100),
		material = Enum.Material.Metal,
		accent = Color3.fromRGB(60, 150, 200),
	},
	brokenTrack = { style = "planks", color = Color3.fromRGB(120, 84, 50), material = Enum.Material.WoodPlanks },
	fungusWall = {
		style = "caps",
		color = Color3.fromRGB(150, 90, 160),
		material = Enum.Material.SmoothPlastic,
		accent = Color3.fromRGB(120, 255, 180),
	},
	chainedBoulder = { style = "boulder", color = Color3.fromRGB(110, 96, 80), material = Enum.Material.Rock },
	voidSeal = { style = "rift", color = Color3.fromRGB(150, 70, 255), material = Enum.Material.Neon, glow = true },
	meteorRubble = {
		style = "heap",
		color = Color3.fromRGB(80, 70, 70),
		material = Enum.Material.Basalt,
		accent = Color3.fromRGB(255, 200, 120),
	},
	runeDoor = {
		style = "door",
		color = Color3.fromRGB(150, 60, 70),
		material = Enum.Material.Marble,
		accent = Color3.fromRGB(255, 200, 90),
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
	local board = part(
		parent,
		"CaveSign",
		Vector3.new(10, 3, 0.5),
		CFrame.lookAt(pos, pos + facing),
		Color3.fromRGB(120, 84, 50),
		Enum.Material.WoodPlanks
	)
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
-- (N is +Z, E is +X); a gap with a `height` gets a lintel above it. `clear` lists { pos, radius } where no floor rock may spawn.
local function room(geo, spawns, c, sx, sz, h, gaps, pal, clear)
	part(
		geo,
		"Floor",
		Vector3.new(sx + 2 * T, 2, sz + 2 * T),
		CFrame.new(c - Vector3.new(0, 1, 0)),
		pal.floor,
		pal.floorMat
	)
	part(
		geo,
		"Roof",
		Vector3.new(sx + 2 * T, 2, sz + 2 * T),
		CFrame.new(c + Vector3.new(0, h + 1, 0)),
		pal.roof,
		pal.wallMat
	)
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
	-- Lintels: a gap with a height is a doorway, closed above it.
	for side, list in gaps do
		for _, g in list do
			if g.height and g.height < h then
				local above = h - g.height
				local y = g.height + above / 2
				local pos, size
				if side == "N" then
					pos, size = c + Vector3.new(g.offset, y, sz / 2 + T / 2), Vector3.new(g.width, above, T)
				elseif side == "S" then
					pos, size = c + Vector3.new(g.offset, y, -sz / 2 - T / 2), Vector3.new(g.width, above, T)
				elseif side == "E" then
					pos, size = c + Vector3.new(sx / 2 + T / 2, y, g.offset), Vector3.new(T, above, g.width)
				else
					pos, size = c + Vector3.new(-sx / 2 - T / 2, y, g.offset), Vector3.new(T, above, g.width)
				end
				part(geo, "Lintel", size, CFrame.new(pos), pal.wall, pal.wallMat)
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
			local pos = if edge == 1
				then c + Vector3.new(rng:NextNumber(-sx / 2, sx / 2), 0, sz / 2 - 1)
				elseif edge == 2 then c + Vector3.new(rng:NextNumber(-sx / 2, sx / 2), 0, -sz / 2 + 1)
				elseif edge == 3 then c + Vector3.new(sx / 2 - 1, 0, rng:NextNumber(-sz / 2, sz / 2))
				else c + Vector3.new(-sx / 2 + 1, 0, rng:NextNumber(-sz / 2, sz / 2))
			local height = rng:NextNumber(2, 6)
			part(
				geo,
				"Accent",
				Vector3.new(rng:NextNumber(0.8, 2), height, rng:NextNumber(0.8, 2)),
				CFrame.new(pos + Vector3.new(0, height / 2 - 0.5, 0))
					* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)),
				pal.accent,
				pal.accentMat,
				{ CanCollide = false, CanQuery = false }
			)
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
	part(
		geo,
		"Floor",
		Vector3.new(w + 2 * T, 2, slope.Magnitude + 1),
		CFrame.lookAt(mid, mid + slope) * CFrame.new(0, -1, 0),
		pal.floor,
		pal.floorMat
	)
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

-- An Area box covering everything between two corners (any order), floor to ceiling.
local function area(parent, a, b)
	local lo, hi = a:Min(b), a:Max(b)
	invisible(parent, "Area", hi - lo, CFrame.new((lo + hi) / 2))
end

-- A straight passage between two floor-top points: floor, walls and roof all follow its
-- slope, so flights can stack closely in a stairwell.
local function flight(geo, a, b, pal, w, h)
	w, h = w or CORRIDOR_W, h or CORRIDOR_H
	local d = b - a
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, mid + d)
	local len = d.Magnitude + 1
	part(geo, "Floor", Vector3.new(w + 2 * T, 2, len), cf * CFrame.new(0, -1, 0), pal.floor, pal.floorMat)
	for _, s in { 1, -1 } do
		part(
			geo,
			"Wall",
			Vector3.new(T, h + 2, len),
			cf * CFrame.new(s * (w / 2 + T / 2), h / 2, 0),
			pal.wall,
			pal.wallMat
		)
	end
	part(geo, "Roof", Vector3.new(w + 2 * T, 2, len), cf * CFrame.new(0, h + 1, 0), pal.roof, pal.wallMat)
	lantern(geo, (cf * CFrame.new(w / 2 - 0.8, h - 2, 0)).Position, pal)
end

-- An Area box lying along a sloped passage.
local function slopeArea(parent, a, b, w, h)
	local d = b - a
	local mid = (a + b) / 2
	invisible(parent, "Area", Vector3.new(w, h, d.Magnitude), CFrame.lookAt(mid, mid + d) * CFrame.new(0, h / 2, 0))
end

-- The themed blocker: child parts named "Piece" under the gate collider, standing on its
-- floor, at most `height` tall. Pieces never collide; the gate does.
local function blocker(gatePart, themeId, height)
	local theme = THEMES[themeId] or THEMES.caveInRubble
	local w = gatePart.Size.X
	local base = gatePart.CFrame * CFrame.new(0, -gatePart.Size.Y / 2, 0)
	local function piece(size, cf, color, material, shape)
		local p = part(gatePart, "Piece", size, cf, color or theme.color, material or theme.material, {
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
		if shape then
			p.Shape = shape
		end
		return p
	end
	if theme.style == "heap" then
		for _ = 1, 22 do
			local x = rng:NextNumber(-w / 2 + 1, w / 2 - 1)
			local top = height * (1 - 0.4 * (math.abs(x) / (w / 2)) ^ 2)
			local s = rng:NextNumber(2, 4.5)
			local y = rng:NextNumber(s / 2, math.max(top - s / 2, s / 2))
			piece(
				Vector3.new(s, s * rng:NextNumber(0.6, 1), s * rng:NextNumber(0.7, 1.2)),
				base
					* CFrame.new(x, y, rng:NextNumber(-1, 1))
					* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6))
			)
		end
		if theme.accent then
			for _ = 1, 5 do
				piece(
					Vector3.new(rng:NextNumber(2, 5), 0.3, 0.3),
					base
						* CFrame.new(rng:NextNumber(-w / 3, w / 3), rng:NextNumber(1, height * 0.7), -2)
						* CFrame.Angles(0, 0, rng:NextNumber(-0.6, 0.6)),
					theme.accent,
					Enum.Material.Neon
				)
			end
		end
	elseif theme.style == "spikes" then
		-- Shards with gaps between them, see-through, mostly below eye height.
		local count = math.floor(w / 2.6)
		for i = 1, count do
			local x = -w / 2 + (i - 0.5) * w / count + rng:NextNumber(-0.4, 0.4)
			local tall = height * rng:NextNumber(0.45, 1)
			local shard = piece(
				Vector3.new(rng:NextNumber(1, 1.8), tall, rng:NextNumber(1, 1.8)),
				base
					* CFrame.new(x, tall / 2 - 0.3, rng:NextNumber(-0.6, 0.6))
					* CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, 6), rng:NextNumber(-0.2, 0.2))
			)
			shard.Transparency = 0.35
			if theme.glow then
				local light = Instance.new("PointLight")
				light.Color = theme.color
				light.Range = 6
				light.Brightness = 0.6
				light.Parent = shard
			end
		end
	elseif theme.style == "boulder" then
		local d = math.min(w * 0.75, height)
		piece(Vector3.new(d, d, d), base * CFrame.new(0, d / 2, 0), nil, nil, Enum.PartType.Ball)
		for _, s in { 1, -1 } do
			piece(
				Vector3.new(w * 0.95, 0.5, 0.5),
				base * CFrame.new(0, d * 0.55, -d / 2 - 0.3) * CFrame.Angles(0, 0, s * 0.35),
				Color3.fromRGB(90, 90, 96),
				Enum.Material.DiamondPlate
			)
		end
	elseif theme.style == "grate" then
		-- Iron bars over a pool of dark water.
		piece(Vector3.new(w, 0.6, 6), base * CFrame.new(0, 0.3, -2), theme.accent, Enum.Material.Glass).Transparency =
			0.4
		local bars = math.floor(w / 1.6)
		for i = 1, bars do
			local x = -w / 2 + (i - 0.5) * w / bars
			piece(Vector3.new(0.35, height, 0.35), base * CFrame.new(x, height / 2, 0))
		end
		for _, y in { height * 0.3, height * 0.95 } do
			piece(Vector3.new(w, 0.5, 0.5), base * CFrame.new(0, y, 0))
		end
	elseif theme.style == "caps" then
		-- Mushroom stalks with glowing caps.
		for _ = 1, 7 do
			local x = rng:NextNumber(-w / 2 + 1.5, w / 2 - 1.5)
			local tall = rng:NextNumber(height * 0.4, height * 0.85)
			piece(
				Vector3.new(1.2, tall, 1.2),
				base * CFrame.new(x, tall / 2, rng:NextNumber(-1, 1)),
				Color3.fromRGB(230, 220, 200)
			)
			local cap = piece(
				Vector3.new(4, 1.4, 4),
				base * CFrame.new(x, tall, 0),
				theme.color,
				Enum.Material.SmoothPlastic,
				Enum.PartType.Ball
			)
			cap.Size = Vector3.new(rng:NextNumber(3, 4.5), 1.4, rng:NextNumber(3, 4.5))
			local light = Instance.new("PointLight")
			light.Color = theme.accent
			light.Range = 7
			light.Brightness = 0.8
			light.Parent = cap
		end
	elseif theme.style == "rift" then
		-- A torn glowing seal with shards hanging in it.
		local sheet = piece(Vector3.new(w - 1, height, 0.2), base * CFrame.new(0, height / 2, 0))
		sheet.Transparency = 0.55
		for _ = 1, 8 do
			piece(
				Vector3.new(rng:NextNumber(0.5, 1.2), rng:NextNumber(1, 2.5), 0.4),
				base
					* CFrame.new(rng:NextNumber(-w / 2 + 1, w / 2 - 1), rng:NextNumber(1, height), -0.6)
					* CFrame.Angles(0, 0, rng:NextNumber(0, 6)),
				Color3.fromRGB(40, 20, 60),
				Enum.Material.Glass
			)
		end
		local light = Instance.new("PointLight")
		light.Color = theme.color
		light.Range = 14
		light.Brightness = 1.5
		light.Parent = sheet
	elseif theme.style == "door" then
		-- A low stone slab carved with glowing runes.
		local slab = piece(Vector3.new(w - 1, height, 1.6), base * CFrame.new(0, height / 2, 0))
		for i = 1, 5 do
			piece(
				Vector3.new(0.9, 0.9, 0.2),
				base * CFrame.new(-w / 3 + (i - 1) * w / 6, height * 0.6, -0.9) * CFrame.Angles(0, 0, math.rad(45)),
				theme.accent,
				Enum.Material.Neon
			)
		end
		local light = Instance.new("PointLight")
		light.Color = theme.accent
		light.Range = 10
		light.Brightness = 1
		light.Parent = slab
	else -- planks
		for i = 1, 3 do
			piece(
				Vector3.new(w - 1, 0.8, 0.4),
				base * CFrame.new(0, i * height / 3.4, 0) * CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12))
			)
		end
		for _, x in { -w / 4, w / 4 } do
			piece(
				Vector3.new(0.6, 0.6, 8),
				base * CFrame.new(x, 0.6, -3) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.3, 0.3), 0),
				Color3.fromRGB(110, 110, 118),
				Enum.Material.Metal
			)
		end
		piece(
			Vector3.new(5, 3.5, 4),
			base * CFrame.new(w / 5, 1.6, -2) * CFrame.Angles(0.3, 0.4, 1.2),
			Color3.fromRGB(100, 70, 45),
			Enum.Material.WoodPlanks
		)
	end
	gatePart:SetAttribute("LabelHeight", -gatePart.Size.Y / 2 + height + 2.5)
end

-- A gate collider standing on floor point `at`, facing `dir`, filling the passage.
local function gate(parent, at, dir, w, h, themeId, blockerHeight)
	local pos = at + Vector3.new(0, h / 2, 0)
	local g = part(
		parent,
		"Gate",
		Vector3.new(w, h, 1.5),
		CFrame.lookAt(pos, pos + dir),
		Color3.fromRGB(150, 110, 60),
		Enum.Material.SmoothPlastic,
		{ Transparency = 1 }
	)
	blocker(g, themeId, blockerHeight)
	return g
end

-- The ramp from one cave down to the next, with the next cave's gate halfway. a and b are
-- floor-top points on the outer faces of the two doorways; the lower half belongs to the next
-- cave (its Area).
local function caveRamp(caveFolder, geo, a, b, pal, themeId)
	flight(geo, a, b, pal, RAMP_W, RAMP_H)
	local slope = (b - a).Unit
	local flat = Vector3.new(slope.X, 0, slope.Z)
	local mid = (a + b) / 2
	local clear = RAMP_H / flat.Magnitude - 0.5 -- floor to roof, straight up
	gate(caveFolder, mid, flat.Unit, RAMP_W, clear, themeId, BLOCKER_H)
	slopeArea(caveFolder, mid + slope * 1.5, b, RAMP_W, RAMP_H)
end

-- A cave's depth layers, stacked under it, and the stairwell down to them. D is the floor-top
-- centre of the top landing; `along` (+-Z) is where the first flight runs and `away` (+-X)
-- points from the layer rooms across the stairwell. The top landing is entered from the
-- room side (a hall beside it) or, with entryOnAway, from the far side.
local function stairwell(caveFolder, geo, pal, D, along, away, entryOnAway)
	local function at(a, y, l)
		return D + away * a + Vector3.new(0, y, 0) + along * l
	end
	local awaySide = if away.X > 0 then "E" else "W"
	local roomSide = if away.X > 0 then "W" else "E"
	local ahead = if along.Z > 0 then "N" else "S"
	local behind = if along.Z > 0 then "S" else "N"
	local outer, inner = 10 * away.X, -10 * away.X -- lane offsets along world X
	local LANDING = CORRIDOR_W
	local drop = LAYER_STEP / 2
	local turnAt = FLIGHT + 2 * (LANDING / 2 + T) -- along: the turn landings' centre
	local roomAlong = ROOM_ALONG / 2 - CORRIDOR_W / 2 - 2 -- along: the rooms' centre, inside the hall above
	for k = 0, 4 do
		local y = -LAYER_STEP * k
		local gaps = { [ahead] = {} }
		if k < 4 then
			table.insert(gaps[ahead], { offset = outer, width = CORRIDOR_W })
		end
		if k > 0 then
			table.insert(gaps[ahead], { offset = inner, width = CORRIDOR_W })
			gaps[roomSide] = { { offset = 0, width = CORRIDOR_W } }
		elseif entryOnAway then
			gaps[awaySide] = { { offset = 0, width = CORRIDOR_W } }
		else
			gaps[roomSide] = { { offset = 0, width = CORRIDOR_W } }
		end
		room(geo, Instance.new("Folder"), at(0, y, 0), 32, LANDING, CORRIDOR_H, gaps, pal, {})
		if k < 4 then
			local layer = k + 2
			local layerFolder = folder(caveFolder, `Layer{layer}`)
			local spawns = folder(layerFolder, "NodeSpawns")
			-- Down: the outer lane to the turn landing, the inner lane back to the next level.
			room(
				geo,
				Instance.new("Folder"),
				at(0, y - drop, turnAt),
				32,
				LANDING,
				CORRIDOR_H,
				{ [behind] = { { offset = outer, width = CORRIDOR_W }, { offset = inner, width = CORRIDOR_W } } },
				pal,
				{}
			)
			local a1, b1 = at(10, y, LANDING / 2 + T), at(10, y - drop, turnAt - LANDING / 2 - T)
			local a2, b2 = at(-10, y - drop, turnAt - LANDING / 2 - T), at(-10, y - LAYER_STEP, LANDING / 2 + T)
			flight(geo, a1, b1, pal)
			flight(geo, a2, b2, pal)
			gate(
				layerFolder,
				at(10, y, LANDING / 2 + T / 2),
				along,
				CORRIDOR_W,
				CORRIDOR_H,
				"caveInRubble",
				LAYER_BLOCKER_H
			)
			-- The layer's room, under the one above, its door facing the stairwell.
			local level = y - LAYER_STEP
			local c = at(-(16 + T + ROOM_ACROSS / 2 + T), level, roomAlong)
			local door = at(-(16 + T), level, 0)
			room(
				geo,
				spawns,
				c,
				ROOM_ACROSS,
				ROOM_ALONG,
				ROOM_H,
				{ [awaySide] = { { offset = -roomAlong * along.Z, width = CORRIDOR_W, height = CORRIDOR_H } } },
				pal,
				{ { door, 10 } }
			)
			-- The layer begins past its gate: both flights, the landings below and the room.
			slopeArea(layerFolder, a1, b1, CORRIDOR_W, CORRIDOR_H)
			slopeArea(layerFolder, a2, b2, CORRIDOR_W, CORRIDOR_H)
			invisible(
				layerFolder,
				"Area",
				Vector3.new(32, CORRIDOR_H, LANDING),
				CFrame.new(at(0, y - drop + CORRIDOR_H / 2, turnAt))
			)
			invisible(
				layerFolder,
				"Area",
				Vector3.new(32, CORRIDOR_H, LANDING),
				CFrame.new(at(0, level + CORRIDOR_H / 2, 0))
			)
			invisible(
				layerFolder,
				"Area",
				Vector3.new(ROOM_ACROSS + 2 * T, ROOM_H, ROOM_ALONG + 2 * T),
				CFrame.new(c + Vector3.new(0, ROOM_H / 2, 0))
			)
			task.wait()
		end
	end
end

-- How far cave n's placeholder layout moved from where this script first put it.
local function offsetOf(n)
	return (if n >= 3 then LATER_CAVES_OFFSET else Vector3.zero)
		+ (if n >= 4 then CAVE4_OFFSET else Vector3.zero)
		+ (if n >= 5 then CAVE5_OFFSET else Vector3.zero)
end

-- A hall's floor-top centre for cave n (n >= 2).
local function hallCentre(n)
	local south = FIRST_HALL_Z + (n - 2) * (HALL_Z + 2 * T + RAMP_RUN)
	local c = Vector3.new(LINE_X, -14 - CAVE_DROP * (n - 1), south + T + HALL_Z / 2)
	return c + offsetOf(n)
end

local function buildCave(id)
	local pal = PALETTES[id]
	local name = Config.Caves.list[id].name
	local caveFolder = folder(Caves, `Cave{id}`)
	local geo = folder(caveFolder, "Geometry")
	local layer1 = folder(caveFolder, "Layer1")
	local spawns = folder(layer1, "NodeSpawns")
	local c = hallCentre(id)
	local camp = c + Vector3.new(0, 0, -HALL_Z / 2 + 9)
	local stairZ = -HALL_Z / 2 + 10 -- the stairwell door, near the entrance and the camp
	local gaps = {
		S = { { offset = 0, width = RAMP_W, height = RAMP_H + 1 } },
		E = { { offset = stairZ, width = CORRIDOR_W, height = CORRIDOR_H } },
	}
	if id < BUILT_CAVES then
		gaps.N = { { offset = 0, width = RAMP_W, height = RAMP_H + 1 } }
	end
	local south = c - Vector3.new(0, 0, HALL_Z / 2)
	local north = c + Vector3.new(0, 0, HALL_Z / 2)
	local east = c + Vector3.new(HALL_X / 2, 0, stairZ)
	room(geo, spawns, c, HALL_X, HALL_Z, HALL_H, gaps, pal, {
		{ camp, 16 },
		{ south, 10 },
		{ north, 10 },
		{ east, 10 },
	})
	invisible(
		caveFolder,
		"Area",
		Vector3.new(HALL_X + 2 * T, HALL_H, HALL_Z + 2 * T),
		CFrame.new(c + Vector3.new(0, HALL_H / 2, 0))
	)

	-- Miner's camp: arrival pad, sell cart, lift rope, sign and lantern.
	local campFolder = folder(caveFolder, "Camp")
	invisible(campFolder, "Arrival", Vector3.new(6, 1, 6), CFrame.new(camp + Vector3.new(0, 0.5, 0)))
	local cart = part(
		campFolder,
		"SellCart",
		Vector3.new(6, 3, 4),
		CFrame.new(camp + Vector3.new(9, 1.5, 2)),
		Color3.fromRGB(140, 90, 50),
		Enum.Material.WoodPlanks
	)
	CollectionService:AddTag(cart, "SellPoint")
	prompt(cart, "Sell all", "Sell cart").KeyboardKeyCode = Enum.KeyCode.E
	local rope = part(
		campFolder,
		"LiftRope",
		Vector3.new(0.6, 12, 0.6),
		CFrame.new(camp + Vector3.new(-9, 6, 2)),
		Color3.fromRGB(150, 110, 70),
		Enum.Material.Fabric
	)
	CollectionService:AddTag(rope, "LiftRope")
	prompt(rope, "Ride up", "Lift to the surface")
	sign(campFolder, camp + Vector3.new(0, 2, 6), Vector3.new(0, 0, -1), string.upper(name))
	lantern(campFolder, camp + Vector3.new(5, 4, 4), pal)
	task.wait()

	stairwell(
		caveFolder,
		geo,
		pal,
		Vector3.new(c.X + HALL_X / 2 + T + 16 + T, c.Y, c.Z + stairZ),
		Vector3.zAxis,
		Vector3.xAxis,
		false
	)
	return north + Vector3.new(0, 0, T) -- the floor-top point outside the north doorway
end

---------------------------------------------------------------- build

-- Clear an earlier run (never inside a reworked cave, or what its own scripts parked).
local function inReworked(i)
	for id in REWORKED do
		local f = Caves:FindFirstChild(`Cave{id}`)
		if f and i:IsDescendantOf(f) then
			return true
		end
	end
	return i:IsDescendantOf(game:GetService("ServerStorage"))
end
for _, old in CollectionService:GetTagged(BUILD_TAG) do
	if not inReworked(old) then
		old:Destroy()
	end
end
for id = 2, #Config.Caves.list do
	local old = Caves:FindFirstChild(`Cave{id}`)
	if old and not REWORKED[id] then
		old:Destroy()
	end
end

-- Cave 1 (the placeholder version; skipped now that Cave 1 is reworked): Area boxes, camp
-- arrival point and lift rope.
local cave1 = Caves.Cave1
local junction = Vector3.new(LINE_X, -14, 262)
local pal1 = PALETTES[1]
if not REWORKED[1] then
	for _, name in { "Layer2", "Layer3", "Layer4", "Layer5", "DeepGeometry" } do
		local old = cave1:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	-- The quarry and its tunnels: x -90..90, floor at -14 up to the rim, z 86..242.
	invisible(cave1, "Area", Vector3.new(182, 30, 158), CFrame.new(0, 0, 164))
	local camp1 = folder(cave1, "Camp")
	invisible(camp1, "Arrival", Vector3.new(6, 1, 6), CFrame.new(3, -13.5, 104))
	local rope1 = part(
		camp1,
		"LiftRope",
		Vector3.new(0.6, 10, 0.6),
		CFrame.new(-8, -9, 108),
		Color3.fromRGB(150, 110, 70),
		Enum.Material.Fabric
	)
	CollectionService:AddTag(rope1, "LiftRope")
	prompt(rope1, "Ride up", "Lift to the surface")

	-- From Cave 1's back tunnel (floor top -14, x = LINE_X, ends at z = 242): a short tunnel to a
	-- junction with the stairwell to its east, then the ramp down to Cave 2.
	workspace.Terrain:FillBlock(CFrame.new(LINE_X, -7, 247), Vector3.new(12, 14, 14), Enum.Material.Air)
	local geo1 = folder(cave1, "DeepGeometry")
	corridor(geo1, Vector3.new(LINE_X, -14, 240), junction - Vector3.new(0, 0, 7 + T), pal1)
	-- A throwaway spawns folder, never parented: the junction gets no rocks.
	room(geo1, Instance.new("Folder"), junction, RAMP_W, 14, RAMP_H, {
		S = { { offset = 0, width = CORRIDOR_W } },
		N = { { offset = 0, width = RAMP_W } },
		E = { { offset = 0, width = CORRIDOR_W, height = CORRIDOR_H } },
	}, pal1, {})
	invisible(cave1, "Area", Vector3.new(RAMP_W + 2 * T, RAMP_H, 30), CFrame.new(LINE_X, -14 + RAMP_H / 2, 254))
	-- Cave 1's layers: rooms east of the stairwell, behind the quarry.
	stairwell(
		cave1,
		geo1,
		pal1,
		junction + Vector3.new(RAMP_W / 2 + T + 16 + T, 0, 0),
		Vector3.zAxis,
		-Vector3.xAxis,
		true
	)
end

-- Caves 2 onwards, each with the ramp down into it from the cave before.
local exit = junction + Vector3.new(0, 0, 7 + T)
local exitPal = pal1
for id = 2, BUILT_CAVES do
	if REWORKED[id] then
		-- Its own scripts build it; the next ramp starts where the placeholder hall's north
		-- doorway was, moved with the caves after it (Cave 2: its exit ledge's ramp mouth,
		-- (-14, -132, 511); Cave 3: the end of the Hum Chamber's exit tunnel, (-14, -256, 873);
		-- Cave 4: the end of the Crucible's exit tunnel, (8, -336, 1390)).
		exit = hallCentre(id) + Vector3.new(0, 0, HALL_Z / 2 + T) + offsetOf(id + 1) - offsetOf(id)
		exitPal = PALETTES[id]
		continue
	end
	local caveFolder = folder(Caves, `Cave{id}`)
	local entrance = hallCentre(id) - Vector3.new(0, 0, HALL_Z / 2 + T)
	caveRamp(caveFolder, folder(caveFolder, "Geometry"), exit, entrance, exitPal, Config.Caves.list[id].gateTheme)
	task.wait()
	exit = buildCave(id)
	exitPal = PALETTES[id]
end

-- The Forge stand in Gem Plaza.
local plaza = World.GemPlaza
local forge =
	part(plaza, "Forge", Vector3.new(7, 4, 5), CFrame.new(-26, 2, 40), Color3.fromRGB(60, 56, 60), Enum.Material.Brick)
part(
	plaza,
	"ForgeFire",
	Vector3.new(5, 0.6, 3),
	CFrame.new(-26, 4.3, 40),
	Color3.fromRGB(255, 120, 30),
	Enum.Material.Neon
)
CollectionService:AddTag(forge, "Forge")
prompt(forge, "Open", "Forge")
sign(plaza, Vector3.new(-26, 7.5, 37.4), Vector3.new(0, 0, -1), "FORGE")

local counts = {}
for id = 1, BUILT_CAVES do
	local caveFolder = Caves[`Cave{id}`]
	for layer = 1, 5 do
		local layerFolder = caveFolder:FindFirstChild(`Layer{layer}`)
		local spawns = layerFolder and layerFolder:FindFirstChild("NodeSpawns")
		table.insert(counts, `{id}.{layer}={spawns and #spawns:GetChildren() or 0}`)
	end
end
return table.concat(counts, " ")
