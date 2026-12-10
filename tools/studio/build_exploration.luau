--!nocheck
-- Placeholder exploration content for every cave (milestone 8), run in Studio's Edit data model
-- (Studio MCP execute_luau) after tools/studio/build_caves.luau. Running it again replaces what
-- it built (tag "M8Build"). Everything is placed from each layer's Area boxes, so it follows the
-- cave maps wherever they are:
--
--   * Zones: each layer's main room split into thirds, invisible "Zone" boxes with a
--     "Discovery" attribute ("<cave>.zone.<n>", Config.Journal). Zone boxes double as teleport
--     shrines.
--   * Hidden areas (layer 1 and layer 3): a small room in a corner behind a false wall you can
--     walk through, with a "Hidden" box and a chest inside.
--   * Hidden pockets (every layer): a small room in the other corner behind a cracked "Wall"
--     (attributes Cave, Layer, Pocket) with its own NodeSpawns: Layer<L>.Pockets.Pocket1.
--   * Lost Miner's Notes, Golden Ducks and easter eggs: parts tagged "JournalItem" with a
--     ProximityPrompt. Challenges: a "ChallengeStart" pad and a parkour tower to a
--     "ChallengeFinish" platform.
--   * Cave mechanics (docs/gdd/08-caves.md): CoolPool (4), Campfire (5), TideWater (6),
--     Minecart stations and HauntedLantern (7), LuckMushroom and BouncePad (8), the sleeping
--     dragon (9), GravityFlip room (10), a crater (11), the Heart (12).
-- Node spawn markers under anything built here are removed.
--
-- Free sides: halls (layer 1, Caves 2+) have doors south, north and east, so corners go west;
-- layer rooms open toward their stairwell (east for Caves 2+).
--
-- Cave 1 is the open-pit quarry (build_cave1_quarry.luau, build_cave1_world.luau) and is laid
-- out by hand in quarryContent below: zones on each level of the pit, the crane cab and the
-- room behind the waterfall as hidden areas, notes in the galleries, the duck on the
-- scaffolding, the easter egg on the crane hook, the scaffolding climb, and pockets in the
-- east galleries' end rooms, the north rim cliff and the floor's east wall.
--
-- Cave 2 is the root maze (build_cave2_tunnels.luau, build_cave2_world.luau), laid out by hand
-- in mossContent from Cave2.CaveMarks: zones on its halls (MOSS_ZONES), the room behind the
-- root curtain and the frog's cellar as hidden areas, notes, the duck in a puddle, the Root
-- Maze challenge, and a pocket off each layer. Its egg is only a reserved spot for now.
--
-- Cave 3 is the crystal cathedral (build_cave3_cathedral.luau, build_cave3_world.luau), laid
-- out in crystalContent from Cave3.CaveMarks: zones on the ring galleries and rooms
-- (CRYSTAL_ZONES), the Prism Chamber vault and the geode heart as hidden areas, notes, the
-- duck in a crystal, the Shard Bridge challenge, and a pocket off each layer (layer 2's is the
-- geode heart). Its egg is only a reserved spot for now.

local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local TAG = "M8Build"
-- Caves to (re)build; set to nil to rebuild every cave. Caves 1 to 3 are reworked by hand
-- (docs/gdd/08-caves.md, Cave rework; docs/caves/); the other caves keep what they have.
local ONLY = { [4] = true }
local T = 4 -- wall thickness used by build_caves
local CORNER_X, CORNER_Z, CORNER_H = 16, 14, 10
local rng = Random.new(8)

local Caves = workspace.World.Caves

---------------------------------------------------------------- helpers

local function tag(instance)
	CollectionService:AddTag(instance, TAG)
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
	return tag(f)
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

local function ghost(parent, name, size, cf)
	return part(parent, name, size, cf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
end

local function prompt(parent, action, object, distance)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 10
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function surfaceFrame(pos, normal)
	local right = normal:Cross(Vector3.yAxis)
	right = if right.Magnitude < 0.1 then Vector3.xAxis else right.Unit
	return CFrame.fromMatrix(pos, right, normal)
end

local function marker(spawns, pos, normal, surface)
	local m = ghost(spawns, surface, Vector3.new(1, 0.2, 1), surfaceFrame(pos, normal))
	m:SetAttribute("Surface", surface)
end

-- The biggest Area box directly in `holder`: the layer's main room.
local function mainRoom(holder)
	local best, size = nil, 0
	for _, child in holder:GetChildren() do
		if child.Name == "Area" and child:IsA("BasePart") then
			local s = child.Size.X * child.Size.Z
			if s > size then
				best, size = child, s
			end
		end
	end
	return best
end

-- Removes node markers within a box (centre, half sizes) so nothing grows inside props.
local function clearMarkers(spawns, centre, half)
	if not spawns then
		return
	end
	for _, m in spawns:GetChildren() do
		local d = m.Position - centre
		if math.abs(d.X) <= half.X and math.abs(d.Z) <= half.Z and math.abs(d.Y) <= half.Y then
			m:Destroy()
		end
	end
end

local function label(parent, text, color)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(200, 40)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.MaxDistance = 40
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color or Color3.fromRGB(255, 240, 200)
	l.TextStrokeTransparency = 0.3
	l.Text = text
	l.Parent = gui
	gui.Parent = parent
end

---------------------------------------------------------------- rooms

-- A room's inner floor rectangle: floor y, x and z ranges (inside the walls).
local function inner(box)
	local half = box.Size / 2
	local c = box.Position
	return {
		y = c.Y - half.Y,
		x0 = c.X - half.X + T,
		x1 = c.X + half.X - T,
		z0 = c.Z - half.Z + T,
		z1 = c.Z + half.Z - T,
		h = box.Size.Y,
	}
end

-- A corner room against the free side's walls. `side` is -1 (west) or 1 (east), `end_` -1 (south)
-- or 1 (north). Its opening faces along X into the room. Returns the room's centre and the
-- opening's frame (looking into the corner room).
local function cornerRoom(geo, r, side, end_, color, material)
	local x = if side < 0 then r.x0 + CORNER_X / 2 else r.x1 - CORNER_X / 2
	local z = if end_ < 0 then r.z0 + CORNER_Z / 2 else r.z1 - CORNER_Z / 2
	local centre = Vector3.new(x, r.y, z)
	-- The inner wall along X (closing the corner toward the room's middle on Z) and the roof.
	local innerZ = z - end_ * (CORNER_Z / 2 + 1)
	part(
		geo,
		"CornerWall",
		Vector3.new(CORNER_X + 2, CORNER_H, 2),
		CFrame.new(x, r.y + CORNER_H / 2, innerZ),
		color,
		material
	)
	part(
		geo,
		"CornerRoof",
		Vector3.new(CORNER_X + 2, 1, CORNER_Z + 2),
		CFrame.new(x, r.y + CORNER_H + 0.5, z - end_ * 1),
		color,
		material
	)
	-- The opening: the wall along Z on the room side.
	local openX = x - side * (CORNER_X / 2 + 1)
	local opening = CFrame.lookAt(Vector3.new(openX, r.y + CORNER_H / 2, z), Vector3.new(x, r.y + CORNER_H / 2, z))
	return centre, opening
end

---------------------------------------------------------------- per cave content

local EGG_LOOKS = {
	[1] = {
		color = Color3.fromRGB(255, 220, 60),
		shape = Enum.PartType.Ball,
		size = Vector3.new(1.2, 1.2, 1.2),
		action = "Squeak",
	},
	[2] = {
		color = Color3.fromRGB(90, 170, 70),
		shape = Enum.PartType.Ball,
		size = Vector3.new(1.4, 1.2, 1.4),
		action = "Listen",
	},
	[3] = {
		color = Color3.fromRGB(170, 200, 255),
		shape = Enum.PartType.Block,
		size = Vector3.new(2, 4, 0.4),
		action = "Look",
	},
	[4] = {
		color = Color3.fromRGB(250, 250, 240),
		shape = Enum.PartType.Block,
		size = Vector3.new(0.3, 2.5, 0.3),
		action = "Toast",
	},
	[5] = {
		color = Color3.fromRGB(245, 245, 255),
		shape = Enum.PartType.Ball,
		size = Vector3.new(2.5, 2.5, 2.5),
		action = "Admire",
	},
	[6] = {
		color = Color3.fromRGB(120, 200, 160),
		shape = Enum.PartType.Cylinder,
		size = Vector3.new(1.6, 0.6, 0.6),
		action = "Read",
	},
	[7] = {
		color = Color3.fromRGB(110, 110, 120),
		shape = Enum.PartType.Block,
		size = Vector3.new(1.4, 2.6, 0.8),
		action = "Clock in",
	},
	[8] = {
		color = Color3.fromRGB(255, 120, 200),
		shape = Enum.PartType.Ball,
		size = Vector3.new(1.6, 1.6, 1.6),
		action = "Dance",
	},
	[9] = {
		color = Color3.fromRGB(180, 60, 50),
		shape = Enum.PartType.Ball,
		size = Vector3.new(3, 3, 3),
		action = "Pet",
	},
	[10] = {
		color = Color3.fromRGB(150, 150, 150),
		shape = Enum.PartType.Block,
		size = Vector3.new(2, 2.5, 0.3),
		action = "Read",
	},
	[11] = {
		color = Color3.fromRGB(200, 200, 210),
		shape = Enum.PartType.Block,
		size = Vector3.new(2, 1.2, 1.4),
		action = "Listen",
	},
	[12] = {
		color = Color3.fromRGB(200, 190, 170),
		shape = Enum.PartType.Block,
		size = Vector3.new(1.4, 4, 1.4),
		action = "Read",
	},
}

local function journalItem(parent, id, name, cf, size, color, material, action, shape)
	local p = part(parent, "JournalItem", size, cf, color, material, { CanCollide = false })
	if shape then
		p.Shape = shape
	end
	p:SetAttribute("Discovery", id)
	CollectionService:AddTag(p, "JournalItem")
	prompt(p, action, name)
	return p
end

local function note(parent, id, pos)
	local p = journalItem(
		parent,
		id,
		"Lost Miner's Note",
		CFrame.new(pos + Vector3.new(0, 0.6, 0)) * CFrame.Angles(math.rad(-20), rng:NextNumber(0, 6), 0),
		Vector3.new(1.4, 0.1, 1.8),
		Color3.fromRGB(240, 225, 190),
		Enum.Material.Fabric,
		"Read"
	)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 240, 200)
	light.Range = 5
	light.Brightness = 0.6
	light.Parent = p
end

local function duck(parent, id, pos)
	local body = journalItem(
		parent,
		id,
		"Golden Duck",
		CFrame.new(pos + Vector3.new(0, 0.5, 0)),
		Vector3.new(1, 0.8, 1.3),
		Color3.fromRGB(255, 210, 60),
		Enum.Material.SmoothPlastic,
		"Pick up",
		Enum.PartType.Ball
	)
	part(
		body,
		"Head",
		Vector3.new(0.6, 0.6, 0.6),
		CFrame.new(pos + Vector3.new(0, 1.1, 0.4)),
		Color3.fromRGB(255, 210, 60),
		Enum.Material.SmoothPlastic,
		{ Shape = Enum.PartType.Ball, CanCollide = false }
	)
	part(
		body,
		"Beak",
		Vector3.new(0.3, 0.15, 0.3),
		CFrame.new(pos + Vector3.new(0, 1.05, 0.75)),
		Color3.fromRGB(255, 140, 40),
		Enum.Material.SmoothPlastic,
		{ CanCollide = false }
	)
end

local function egg(parent, cave, id, name, pos)
	local look = EGG_LOOKS[cave]
	journalItem(
		parent,
		id,
		name,
		CFrame.new(pos + Vector3.new(0, look.size.Y / 2, 0)),
		look.size,
		look.color,
		Enum.Material.SmoothPlastic,
		look.action,
		look.shape
	)
end

-- A chest for a hidden area (just a look; the Hidden box pays the reward).
local function chest(parent, pos)
	part(
		parent,
		"Chest",
		Vector3.new(3, 2, 2),
		CFrame.new(pos + Vector3.new(0, 1, 0)),
		Color3.fromRGB(140, 90, 40),
		Enum.Material.WoodPlanks
	)
	part(
		parent,
		"ChestLid",
		Vector3.new(3.1, 0.5, 2.1),
		CFrame.new(pos + Vector3.new(0, 2.2, 0)),
		Color3.fromRGB(220, 180, 60),
		Enum.Material.Metal
	)
end

-- The challenge: a start pad and a tower of stepping blocks up to a finish platform.
local function challenge(parent, id, name, start, corner, floorY, height, color)
	local pad = part(
		parent,
		"ChallengeStart",
		Vector3.new(5, 0.4, 5),
		CFrame.new(start + Vector3.new(0, 0.2, 0)),
		Color3.fromRGB(90, 200, 120),
		Enum.Material.Neon,
		{ CanCollide = false }
	)
	pad:SetAttribute("Discovery", id)
	prompt(pad, "Start", name)
	label(pad, "CHALLENGE", Color3.fromRGB(150, 255, 170))
	local steps = 6
	for i = 1, steps do
		local angle = i * 1.1
		local p = corner + Vector3.new(math.cos(angle) * 4.5, 0, math.sin(angle) * 4.5)
		part(
			parent,
			"Step",
			Vector3.new(3.2, 1, 3.2),
			CFrame.new(p.X, floorY + i * height / (steps + 1), p.Z),
			color,
			Enum.Material.WoodPlanks
		)
	end
	local top = Vector3.new(corner.X, floorY + height, corner.Z)
	part(parent, "FinishPlatform", Vector3.new(5, 1, 5), CFrame.new(top), color, Enum.Material.WoodPlanks)
	local finish = ghost(parent, "ChallengeFinish", Vector3.new(5, 4, 5), CFrame.new(top + Vector3.new(0, 2.5, 0)))
	finish:SetAttribute("Discovery", id)
	local flag = part(
		parent,
		"Flag",
		Vector3.new(0.3, 4, 0.3),
		CFrame.new(top + Vector3.new(2, 2.5, 2)),
		Color3.fromRGB(240, 240, 240),
		Enum.Material.Metal,
		{ CanCollide = false }
	)
	part(
		flag,
		"Cloth",
		Vector3.new(0.1, 1.2, 2),
		CFrame.new(top + Vector3.new(2, 3.8, 3)),
		Color3.fromRGB(255, 80, 80),
		Enum.Material.Fabric,
		{ CanCollide = false }
	)
end

---------------------------------------------------------------- mechanic props

local function mushroom(parent, pos, scale, glow)
	local stalk = part(
		parent,
		"Stalk",
		Vector3.new(0.8, 2.5, 0.8) * scale,
		CFrame.new(pos + Vector3.new(0, 1.25 * scale, 0)),
		Color3.fromRGB(235, 225, 200),
		Enum.Material.SmoothPlastic,
		{ CanCollide = false }
	)
	local cap = part(
		parent,
		"LuckMushroom",
		Vector3.new(3, 1.2, 3) * scale,
		CFrame.new(pos + Vector3.new(0, 2.6 * scale, 0)),
		Color3.fromRGB(120, 255, 180),
		Enum.Material.Neon,
		{ Shape = Enum.PartType.Ball, CanCollide = false }
	)
	if glow then
		CollectionService:AddTag(cap, "LuckMushroom")
		prompt(cap, "Eat", "Luck mushroom (+10% luck)")
	end
	return stalk
end

local function mechanicProps(cave, holder, r, spawns, layer)
	local geo = folder(holder, "Mechanics")
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	local function spot(fx, fz)
		return Vector3.new(r.x0 + (r.x1 - r.x0) * fx, r.y, r.z0 + (r.z1 - r.z0) * fz)
	end
	if cave == 4 then
		for _, at in (if layer == 1 then { spot(0.35, 0.5), spot(0.7, 0.75) } else { spot(0.5, 0.5) }) do
			local pool = part(
				geo,
				"CoolPool",
				Vector3.new(8, 0.4, 8),
				CFrame.new(at + Vector3.new(0, 0.2, 0)),
				Color3.fromRGB(90, 220, 200),
				Enum.Material.Glass,
				{ Transparency = 0.3, CanCollide = false }
			)
			CollectionService:AddTag(pool, "CoolPool")
			label(pool, "Cool pool", Color3.fromRGB(150, 255, 230))
			clearMarkers(spawns, at, Vector3.new(5, 3, 5))
		end
		-- Lava rivers along the floor (decoration).
		part(
			geo,
			"LavaRiver",
			Vector3.new(r.x1 - r.x0 - 10, 0.2, 2.5),
			CFrame.new(cx, r.y + 0.1, r.z0 + (r.z1 - r.z0) * 0.3),
			Color3.fromRGB(255, 110, 30),
			Enum.Material.Neon,
			{ CanCollide = false }
		)
	elseif cave == 5 then
		for _, at in (if layer == 1 then { spot(0.35, 0.5), spot(0.7, 0.75) } else { spot(0.5, 0.5) }) do
			local fire = part(
				geo,
				"Campfire",
				Vector3.new(4, 1, 4),
				CFrame.new(at + Vector3.new(0, 0.5, 0)),
				Color3.fromRGB(110, 70, 40),
				Enum.Material.Wood,
				{ CanCollide = false }
			)
			CollectionService:AddTag(fire, "Campfire")
			local flame = part(
				fire,
				"Flame",
				Vector3.new(2, 2.5, 2),
				CFrame.new(at + Vector3.new(0, 2, 0)),
				Color3.fromRGB(255, 150, 40),
				Enum.Material.Neon,
				{ CanCollide = false, Transparency = 0.2 }
			)
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 170, 80)
			light.Range = 18
			light.Brightness = 2
			light.Parent = flame
			label(fire, "Campfire", Color3.fromRGB(255, 200, 140))
			clearMarkers(spawns, at, Vector3.new(4, 3, 4))
		end
	elseif cave == 6 and layer == 1 then
		local water = part(
			geo,
			"TideWater",
			Vector3.new(r.x1 - r.x0, 6, r.z1 - r.z0),
			CFrame.new(cx, r.y - 3 + 1.5, cz),
			Color3.fromRGB(40, 120, 170),
			Enum.Material.Glass,
			{ Transparency = 0.6, CanCollide = false, CanQuery = false, CanTouch = false }
		)
		CollectionService:AddTag(water, "TideWater")
	elseif cave == 7 then
		if layer == 1 then
			local carts = folder(geo, "Minecarts")
			local a, b = spot(0.3, 0.2), spot(0.75, 0.8)
			for _, pair in { { "StationA", a, "StationB" }, { "StationB", b, "StationA" } } do
				local station = part(
					carts,
					pair[1],
					Vector3.new(4, 2, 6),
					CFrame.new(pair[2] + Vector3.new(0, 1, 0)),
					Color3.fromRGB(120, 84, 50),
					Enum.Material.WoodPlanks
				)
				station:SetAttribute("To", pair[3])
				CollectionService:AddTag(station, "Minecart")
				prompt(station, "Ride", "Minecart")
				label(station, "Minecart", Color3.fromRGB(255, 210, 150))
				clearMarkers(spawns, pair[2], Vector3.new(4, 3, 5))
			end
			-- Rails between them.
			local mid, d = (a + b) / 2, b - a
			for _, s in { -1.2, 1.2 } do
				part(
					geo,
					"Rail",
					Vector3.new(0.3, 0.3, d.Magnitude),
					CFrame.lookAt(mid, b) * CFrame.new(s, 0.15, 0),
					Color3.fromRGB(110, 110, 118),
					Enum.Material.Metal,
					{ CanCollide = false }
				)
			end
		end
		-- The cave's lanterns haunt.
		for _, lamp in holder:GetDescendants() do
			if lamp.Name == "Lantern" and lamp:IsA("BasePart") then
				CollectionService:AddTag(lamp, "HauntedLantern")
			end
		end
	elseif cave == 8 then
		for _, at in
			(if layer == 1
				then { spot(0.3, 0.4), spot(0.6, 0.6), spot(0.45, 0.8), spot(0.75, 0.3) }
				else { spot(0.4, 0.4), spot(0.6, 0.7) })
		do
			mushroom(geo, at, 1, true)
			clearMarkers(spawns, at, Vector3.new(3, 4, 3))
		end
		if layer == 1 then
			-- Bounce pads up to the canopy ledge.
			local ledge = spot(0.55, 0.95)
			part(
				geo,
				"CanopyLedge",
				Vector3.new(14, 1, 5),
				CFrame.new(ledge + Vector3.new(0, 15, 0)),
				Color3.fromRGB(150, 90, 160),
				Enum.Material.SmoothPlastic
			)
			for i, at in { spot(0.45, 0.75), spot(0.6, 0.85) } do
				local pad = part(
					geo,
					"BouncePad",
					Vector3.new(5, 0.6, 5),
					CFrame.new(at + Vector3.new(0, 0.3 + (i - 1) * 6, 0)),
					Color3.fromRGB(255, 120, 200),
					Enum.Material.Neon
				)
				CollectionService:AddTag(pad, "BouncePad")
				clearMarkers(spawns, at, Vector3.new(4, 3, 4))
			end
			part(
				geo,
				"PadStand",
				Vector3.new(5, 6, 5),
				CFrame.new(spot(0.6, 0.85) + Vector3.new(0, 3 - 0.0, 0)),
				Color3.fromRGB(110, 70, 120),
				Enum.Material.SmoothPlastic
			)
		end
	elseif cave == 9 and layer == 1 then
		local at = spot(0.5, 0.8)
		local body = part(
			geo,
			"SleepingDragon",
			Vector3.new(16, 8, 10),
			CFrame.new(at + Vector3.new(0, 4, 0)),
			Color3.fromRGB(150, 50, 40),
			Enum.Material.SmoothPlastic,
			{ Shape = Enum.PartType.Ball }
		)
		part(
			geo,
			"DragonHead",
			Vector3.new(5, 4, 6),
			CFrame.new(at + Vector3.new(9, 2.5, -3)),
			Color3.fromRGB(160, 55, 45),
			Enum.Material.SmoothPlastic
		)
		for i = 1, 6 do
			part(
				geo,
				"GoldPile",
				Vector3.new(4, 1.5, 4),
				CFrame.new(spot(rng:NextNumber(0.2, 0.8), rng:NextNumber(0.2, 0.6)) + Vector3.new(0, 0.5, 0))
					* CFrame.Angles(0, i, 0),
				Color3.fromRGB(255, 205, 60),
				Enum.Material.Foil,
				{ CanCollide = false }
			)
		end
		clearMarkers(spawns, at, Vector3.new(11, 6, 7))
		local _ = body
	elseif cave == 10 and layer == 1 then
		local box = ghost(
			geo,
			"GravityFlip",
			Vector3.new((r.x1 - r.x0) / 3, r.h, r.z1 - r.z0),
			CFrame.new(r.x1 - (r.x1 - r.x0) / 6, r.y + r.h / 2, cz)
		)
		CollectionService:AddTag(box, "GravityFlip")
		part(
			geo,
			"FlipMark",
			Vector3.new((r.x1 - r.x0) / 3, 0.1, r.z1 - r.z0),
			CFrame.new(r.x1 - (r.x1 - r.x0) / 6, r.y + 0.05, cz),
			Color3.fromRGB(170, 80, 255),
			Enum.Material.Neon,
			{ Transparency = 0.7, CanCollide = false }
		)
		for _ = 1, 6 do
			part(
				geo,
				"FloatingRock",
				Vector3.new(3, 2, 3),
				CFrame.new(
					spot(rng:NextNumber(0.7, 0.95), rng:NextNumber(0.1, 0.9)) + Vector3.new(0, rng:NextNumber(5, 12), 0)
				),
				Color3.fromRGB(60, 44, 84),
				Enum.Material.Basalt
			)
		end
	elseif cave == 11 and layer == 1 then
		part(
			geo,
			"Crater",
			Vector3.new(1, 14, 14),
			CFrame.new(spot(0.5, 0.5) + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(40, 38, 50),
			Enum.Material.Basalt,
			{ Shape = Enum.PartType.Cylinder, CanCollide = false }
		)
		part(
			geo,
			"Observatory",
			Vector3.new(10, 10, 10),
			CFrame.new(spot(0.8, 0.8) + Vector3.new(0, 0, 0)),
			Color3.fromRGB(200, 200, 220),
			Enum.Material.Metal,
			{ Shape = Enum.PartType.Ball }
		)
		clearMarkers(spawns, spot(0.8, 0.8), Vector3.new(6, 6, 6))
	elseif cave == 12 and layer == 1 then
		local at = spot(0.5, 0.75)
		local heart = part(
			geo,
			"Heart",
			Vector3.new(8, 8, 8),
			CFrame.new(at + Vector3.new(0, 6, 0)),
			Color3.fromRGB(230, 40, 60),
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, CanCollide = false }
		)
		CollectionService:AddTag(heart, "Heart")
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 80, 90)
		light.Range = 40
		light.Brightness = 2
		light.Parent = heart
		clearMarkers(spawns, at, Vector3.new(5, 12, 5))
	end
end

---------------------------------------------------------------- hidden pockets

-- A pocket's cracked wall (attributes Cave, Layer, Pocket) filling an opening `size` wide and
-- tall, its frame looking into the pocket, with cracks, a draft of dust and a health bar.
local function pocketWall(pocketFolder, opening, size, cave, layer, wallColor, wallMat)
	local wall = part(
		pocketFolder,
		"Wall",
		Vector3.new(size.X, size.Y, 2),
		opening,
		wallColor:Lerp(Color3.new(0, 0, 0), 0.15),
		wallMat
	)
	wall:SetAttribute("Cave", cave)
	wall:SetAttribute("Layer", layer)
	wall:SetAttribute("Pocket", 1)
	-- Fine cracks and a faint draft of dust.
	for _ = 1, 5 do
		part(
			wall,
			"Crack",
			Vector3.new(0.2, rng:NextNumber(2, 5), 0.2),
			opening
				* CFrame.new(rng:NextNumber(-size.X / 2 + 1, size.X / 2 - 1), rng:NextNumber(-3, 3), -1.05)
				* CFrame.Angles(0, 0, rng:NextNumber(-0.8, 0.8)),
			Color3.fromRGB(30, 26, 22),
			Enum.Material.SmoothPlastic,
			{ CanCollide = false, CanQuery = false }
		)
	end
	local dust = Instance.new("ParticleEmitter")
	dust.Color = ColorSequence.new(Color3.fromRGB(200, 190, 170))
	dust.Size = NumberSequence.new(0.3, 0)
	dust.Rate = 2
	dust.Lifetime = NumberRange.new(1, 2)
	dust.Speed = NumberRange.new(0.5, 1)
	dust.Parent = wall
	local gui = Instance.new("BillboardGui")
	gui.Name = "PocketHealth"
	gui.Size = UDim2.fromOffset(120, 10)
	gui.StudsOffset = Vector3.new(0, size.Y / 2 + 1, 0)
	gui.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 27, 44)
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 200, 120)
	fill.BorderSizePixel = 0
	fill.Parent = back
	gui.Parent = wall
	return wall
end

---------------------------------------------------------------- Cave 1: the open-pit quarry

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }

-- The ground under (x, z), searching down from `from`.
local function groundAt(x, z, from)
	local r = workspace:Raycast(Vector3.new(x, from or 60, z), Vector3.new(0, -200, 0), terrainOnly)
	return r and r.Position.Y
end

-- Zone n: centre x, z, size x, z and the level it is on (its floor y, where the search for
-- the ground starts just above). A zone box's bottom centre is its teleport shrine, so each
-- centre stands on open ground of its level.
local QUARRY_ZONES = {
	{ -152, 185, 30, 200, 0 }, -- 1 Crane Yard: the rim's west side
	{ -95, 89, 90, 20, 0 }, -- 2 First Cut: the rim's south side, by the camp
	{ 152, 185, 30, 200, 0 }, -- 3 Sandstone Steps: the rim's east side
	{ -124, 185, 30, 120, -18 }, -- 4 Pulley Hall: terrace 2, west
	{ 124, 185, 30, 100, -18 }, -- 5 Dusty Store: terrace 2, east
	{ 0, 262, 200, 14, -18 }, -- 6 Timber Run: terrace 2, north
	{ -20, 118, 36, 40, -36 }, -- 7 Waterfall Ledge: terrace 3, by the falls
	{ -92, 200, 30, 90, -36 }, -- 8 Lamp Gallery: terrace 3, west
	{ 85, 185, 16, 60, -36 }, -- 9 Amber Seam: terrace 3, east
	{ -60, 185, 28, 90, -54 }, -- 10 Old Sump: terrace 4, west
	{ 60, 185, 28, 80, -54 }, -- 11 Echo Pit: terrace 4, east
	{ 30, 140, 50, 14, -54 }, -- 12 Foreman's Ledge: terrace 4, south
	{ 0, 185, 70, 56, -72 }, -- 13 Quarry Floor
	{ 0, 140, 30, 24, -72 }, -- 14 Bedrock Shelf: by the pool
	{ -14, 236, 12, 40, -72 }, -- 15 Root Cellar: the tunnel toward Cave 2
}
local ZONE_H = 16

local function quarryContent(caveFolder, journalFolder, entries)
	local marks = caveFolder:FindFirstChild("QuarryMarks")
	if not marks then
		warn(
			"[build_exploration] Cave1.QuarryMarks is missing: run build_cave1_quarry.luau and build_cave1_world.luau first"
		)
		return
	end
	local function mark(name, filter)
		for _, m in marks:GetChildren() do
			if m.Name == name and (not filter or filter(m)) then
				return m
			end
		end
		return nil
	end
	local wallColor, wallMat = Color3.fromRGB(110, 104, 96), Enum.Material.Slate

	for i, z in QUARRY_ZONES do
		local id = `1.zone.{i}`
		local y = groundAt(z[1], z[2], z[5] + 10) or z[5]
		local zone =
			ghost(journalFolder, "Zone", Vector3.new(z[3], ZONE_H, z[4]), CFrame.new(z[1], y - 1 + ZONE_H / 2, z[2]))
		zone:SetAttribute("Discovery", id)
		zone:SetAttribute("ZoneName", entries[id] and entries[id].name or "")
	end

	-- Hidden area 1: the old crane cab, reached up the scaffolding and across the walkway.
	local cab = mark("CraneCab")
	if cab then
		local box = ghost(journalFolder, "Hidden", cab.Size, cab.CFrame)
		box:SetAttribute("Discovery", "1.hidden.1")
	end
	-- Hidden area 2: the room behind the waterfall, along the wet ledge.
	local room = mark("HiddenRoom")
	if room then
		local box = ghost(journalFolder, "Hidden", Vector3.new(14, 9, 12), room.CFrame)
		box:SetAttribute("Discovery", "1.hidden.2")
		chest(journalFolder, room.Position + Vector3.new(-4, -4.5, -2))
	end

	-- Notes: the site office (layer 1), then the west galleries' end rooms (layers 2-4) and
	-- the pool's edge (layer 5).
	local office = mark("SiteOffice")
	if office then
		note(journalFolder, "1.note.5", office.Position - Vector3.new(0, 0.5, 0))
	end
	for noteIndex, galleryIndex in { [1] = 1, [2] = 3, [3] = 5 } do
		local g = mark("GalleryRoom", function(m)
			return m:GetAttribute("Index") == galleryIndex
		end)
		if g then
			note(journalFolder, `1.note.{noteIndex}`, g.Position + Vector3.new(3, -5, 3))
		end
	end
	local poolY = groundAt(-12, 142, -60)
	if poolY then
		note(journalFolder, "1.note.4", Vector3.new(-12, poolY, 142))
	end

	-- The duck on the scaffolding; the easter egg on the crane hook.
	local perch = mark("DuckPerch")
	if perch then
		duck(journalFolder, "1.duck", perch.Position - Vector3.new(0, 0.2, 0))
	end
	local hook = mark("CraneHook")
	if hook then
		egg(journalFolder, 1, "1.egg", entries["1.egg"].name, hook.Position - Vector3.new(0, 1.4, 0))
	end

	-- The challenge: climb the scaffolding tower to the platform by the crane cab.
	local tower = mark("ScaffoldTower")
	if tower then
		local base = tower.Position
		local startY = groundAt(base.X + 9, base.Z - 6) or base.Y
		challenge(
			journalFolder,
			"1.challenge",
			entries["1.challenge"].name,
			Vector3.new(base.X + 9, startY, base.Z - 6),
			base,
			base.Y,
			22,
			Color3.fromRGB(150, 110, 70)
		)
	end

	-- Pockets: a cracked wall across each pocket room's way in, and spawn points inside.
	local POCKETS = {}
	local rim = mark("PocketRoom", function(m)
		return m:GetAttribute("Layer") == 1
	end)
	if rim then
		local floor = rim.Position - Vector3.new(0, 5, 0)
		table.insert(POCKETS, {
			layer = 1,
			opening = CFrame.lookAt(Vector3.new(60, floor.Y + 4.5, 297), Vector3.new(60, floor.Y + 4.5, 300)),
			size = Vector2.new(8, 9),
			floor = floor,
			back = Vector3.new(0, 0, 1),
			depth = 6,
		})
	end
	local deep = mark("PocketRoom", function(m)
		return m:GetAttribute("Layer") == 5
	end)
	if deep then
		local floor = deep.Position - Vector3.new(0, 5, 0)
		table.insert(POCKETS, {
			layer = 5,
			opening = CFrame.lookAt(Vector3.new(55, floor.Y + 4.5, 205), Vector3.new(58, floor.Y + 4.5, 205)),
			size = Vector2.new(8, 9),
			floor = floor,
			back = Vector3.new(1, 0, 0),
			depth = 6,
		})
	end
	for _, gi in { 2, 4, 6 } do
		local g = mark("GalleryRoom", function(m)
			return m:GetAttribute("Index") == gi
		end)
		if g then
			-- The east galleries turn south (bend -1) into their end rooms.
			local floor = g.Position - Vector3.new(0, 5, 0)
			local doorZ = floor.Z + 10
			table.insert(POCKETS, {
				layer = g:GetAttribute("Layer"),
				opening = CFrame.lookAt(
					Vector3.new(floor.X - 4, floor.Y + 4.5, doorZ),
					Vector3.new(floor.X - 4, floor.Y + 4.5, doorZ - 3)
				),
				size = Vector2.new(8, 9),
				floor = floor,
				back = Vector3.new(0, 0, -1),
				depth = 7,
			})
		end
	end
	for _, p in POCKETS do
		local layerFolder = folder(caveFolder, `Layer{p.layer}`)
		local pocketFolder = folder(folder(layerFolder, "Pockets"), "Pocket1")
		pocketWall(pocketFolder, p.opening, p.size, 1, p.layer, wallColor, wallMat)
		local pocketSpawns = folder(pocketFolder, "NodeSpawns")
		local side = p.back:Cross(Vector3.yAxis)
		for gx = -1, 1 do
			for gz = -1, 1 do
				marker(pocketSpawns, p.floor + side * gx * 3.5 + p.back * gz * 3.5, Vector3.yAxis, "Floor")
			end
		end
		for _, s in { -3.5, 0, 3.5 } do
			marker(pocketSpawns, p.floor + p.back * p.depth + side * s + Vector3.new(0, 1.5, 0), -p.back, "Wall")
		end
	end
end

---------------------------------------------------------------- Cave 2: the root maze

-- Zone n: centre x, z, size x, z and the floor it was carved at; optional shrine x, z when the
-- centre is water (a small Zone box there comes first, so it is the teleport shrine).
local MOSS_ZONES = {
	{ -104, 302, 100, 76, -84 }, -- 1 Root Maze: the lanes west of the camp
	{ 57, 304, 54, 64, -84 }, -- 2 Dripping Hall
	{ 107, 306, 30, 48, -84 }, -- 3 Glowworm Grotto
	{ -118, 378, 76, 52, -96 }, -- 4 Fern Hollow
	{ -26, 380, 76, 44, -96 }, -- 5 Puddle Walk
	{ 64, 378, 72, 52, -96 }, -- 6 Lichen Wall
	{ 82, 436, 60, 44, -104 }, -- 7 Moss Stair
	{ 62, 474, 48, 32, -112 }, -- 8 Tangle Bend
	{ 104, 474, 36, 36, -112, 112, 488 }, -- 9 Spring Pool (the pool is in the middle)
	{ 7, 458, 34, 58, -120 }, -- 10 Rootknot Deep
	{ -25, 470, 34, 34, -120 }, -- 11 Fungus Bank
	{ -31, 432, 46, 44, -120, -47, 432 }, -- 12 Still Water (the pool is in the middle)
	{ -84, 431, 24, 34, -132, -84, 422 }, -- 13 Green Bedrock (the stream crosses its middle)
	{ -121, 420, 62, 20, -132 }, -- 14 Dark Loam
	{ -118, 460, 64, 64, -132, -96, 470 }, -- 15 Old Well (the well is in the middle)
}

local function mossContent(caveFolder, journalFolder, entries)
	local marks = caveFolder:FindFirstChild("CaveMarks")
	if not marks then
		warn(
			"[build_exploration] Cave2.CaveMarks is missing: run build_cave2_tunnels.luau and build_cave2_world.luau first"
		)
		return
	end
	local function mark(name, filter)
		for _, m in marks:GetChildren() do
			if m.Name == name and (not filter or filter(m)) then
				return m
			end
		end
		return nil
	end
	local function floorAt(x, z, floor)
		return groundAt(x, z, floor + 8) or (floor + 1.7)
	end
	-- Layer folders and their NodeSpawns are shared containers (build_cave2_world.luau puts
	-- Areas and gates in them, place_nodes.luau fills NodeSpawns), so they are made untagged:
	-- a rerun of this script must not delete them.
	local function shared(parent, name)
		local f = parent:FindFirstChild(name)
		if not f then
			f = Instance.new("Folder")
			f.Name = name
			f.Parent = parent
		end
		return f
	end
	for layer = 1, 5 do
		shared(shared(caveFolder, `Layer{layer}`), "NodeSpawns")
	end

	for i, z in MOSS_ZONES do
		local id = `2.zone.{i}`
		local name = entries[id] and entries[id].name or ""
		if z[6] then
			local y = floorAt(z[6], z[7], z[5])
			local shrine =
				ghost(journalFolder, "Zone", Vector3.new(8, ZONE_H, 8), CFrame.new(z[6], y - 1 + ZONE_H / 2, z[7]))
			shrine:SetAttribute("Discovery", id)
			shrine:SetAttribute("ZoneName", name)
		end
		local y = floorAt(z[1], z[2], z[5])
		local zone =
			ghost(journalFolder, "Zone", Vector3.new(z[3], ZONE_H, z[4]), CFrame.new(z[1], z[5] - 3 + ZONE_H / 2, z[2]))
		if not z[6] then
			zone.CFrame = CFrame.new(z[1], y - 1 + ZONE_H / 2, z[2])
		end
		zone:SetAttribute("Discovery", id)
		zone:SetAttribute("ZoneName", name)
	end

	-- Hidden area 1: the room behind the root curtain east of the Lichen Wall.
	local room = mark("HiddenRoom1")
	if room then
		local box = ghost(journalFolder, "Hidden", room:GetAttribute("Size"), room.CFrame)
		box:SetAttribute("Discovery", "2.hidden.1")
		chest(
			journalFolder,
			Vector3.new(
				room.Position.X + 3,
				floorAt(room.Position.X + 3, room.Position.Z + 6, -96),
				room.Position.Z + 6
			)
		)
	end
	-- Hidden area 2: the frog's sunken cellar, off the Old Well.
	local cellar = mark("Cellar")
	if cellar then
		local box = ghost(journalFolder, "Hidden", cellar:GetAttribute("Size"), cellar.CFrame)
		box:SetAttribute("Discovery", "2.hidden.2")
		chest(
			journalFolder,
			Vector3.new(cellar.Position.X - 4, floorAt(-169, cellar.Position.Z + 7, -132), cellar.Position.Z + 7)
		)
	end

	-- Notes: the Glowworm Grotto (1), the Spring Pool's bank (2), the talking mushroom's nook
	-- (3), Rootknot Deep (4), the exit ledge (5).
	for i, at in
		{
			{ 112, 327, -84 },
			{ 112, 490, -112 },
			{ -160, 396, -96 },
			{ 20, 448, -120 },
			{ -16, 502, -132 },
		}
	do
		note(journalFolder, `2.note.{i}`, Vector3.new(at[1], floorAt(at[1], at[2], at[3]), at[2]))
	end

	-- The duck floats in a Puddle Walk puddle. The frog choir egg is not built yet: its spot
	-- is CaveMarks.EasterEggSpot (the flooded alcove at Still Water), left empty.
	local puddle = mark("DuckPuddle")
	if puddle then
		duck(journalFolder, "2.duck", Vector3.new(puddle.Position.X, -97.4, puddle.Position.Z))
	end

	-- The challenge: escape the Root Maze, from its mouth by the camp to its far exit before
	-- the steps down to Fern Hollow.
	local start, finish = mark("MazeStart"), mark("MazeExit")
	if start and finish then
		local id = "2.challenge"
		local sy = floorAt(start.Position.X, start.Position.Z, -84)
		local pad = part(
			journalFolder,
			"ChallengeStart",
			Vector3.new(5, 0.4, 5),
			CFrame.new(start.Position.X, sy + 0.2, start.Position.Z),
			Color3.fromRGB(90, 200, 120),
			Enum.Material.Neon,
			{ CanCollide = false }
		)
		pad:SetAttribute("Discovery", id)
		prompt(pad, "Start", entries[id].name)
		label(pad, "CHALLENGE", Color3.fromRGB(150, 255, 170))
		local fy = floorAt(-140, finish.Position.Z, -84)
		local goal =
			ghost(journalFolder, "ChallengeFinish", Vector3.new(24, 10, 6), CFrame.new(-140, fy + 5, finish.Position.Z))
		goal:SetAttribute("Discovery", id)
		for _, x in { -151, -129 } do
			local post = part(
				journalFolder,
				"FinishPost",
				Vector3.new(0.5, 7, 0.5),
				CFrame.new(x, fy + 3.5, finish.Position.Z),
				Color3.fromRGB(240, 240, 240),
				Enum.Material.Wood,
				{ CanCollide = false }
			)
			part(
				post,
				"Flag",
				Vector3.new(0.1, 1.2, 2),
				CFrame.new(x, fy + 6.2, finish.Position.Z + 1),
				Color3.fromRGB(255, 80, 80),
				Enum.Material.Fabric,
				{ CanCollide = false }
			)
		end
	end

	-- Pockets: a cracked wall across each pocket's way in, spawn points in its room.
	local wallColor, wallMat = Color3.fromRGB(92, 104, 80), Enum.Material.Slate
	for _, m in marks:GetChildren() do
		if m.Name ~= "PocketRoom" then
			continue
		end
		local layer = m:GetAttribute("Layer")
		local entry, entrySize = m:GetAttribute("Entry"), m:GetAttribute("EntrySize")
		local toRoom = Vector3.new(m.Position.X - entry.X, 0, m.Position.Z - entry.Z)
		local dir = if math.abs(toRoom.X) > math.abs(toRoom.Z)
			then Vector3.new(math.sign(toRoom.X), 0, 0)
			else Vector3.new(0, 0, math.sign(toRoom.Z))
		local across = if dir.X ~= 0 then entrySize.Z else entrySize.X
		local floorY = entry.Y
		local opening = CFrame.lookAt(
			Vector3.new(entry.X, floorY + 6.5, entry.Z),
			Vector3.new(entry.X, floorY + 6.5, entry.Z) + dir
		)
		local layerFolder = shared(caveFolder, `Layer{layer}`)
		local pocketFolder = folder(folder(layerFolder, "Pockets"), "Pocket1")
		pocketWall(pocketFolder, opening, Vector2.new(across + 1, 13), 2, layer, wallColor, wallMat)
		local pocketSpawns = folder(pocketFolder, "NodeSpawns")
		local side = dir:Cross(Vector3.yAxis)
		local y = floorAt(m.Position.X, m.Position.Z, floorY)
		local centre = Vector3.new(m.Position.X, y, m.Position.Z)
		for gx = -1, 1 do
			for gz = -1, 1 do
				marker(pocketSpawns, centre + side * gx * 3.5 + dir * gz * 3, Vector3.yAxis, "Floor")
			end
		end
		for _, sOff in { -3.5, 0, 3.5 } do
			marker(pocketSpawns, centre + dir * 3.5 + side * sOff + Vector3.new(0, 1.5, 0), -dir, "Wall")
		end
	end
end

---------------------------------------------------------------- Cave 3: the crystal cathedral

-- Cave 3 is a dome round the Sleeping King (build_cave3_cathedral.luau, build_cave3_world.luau):
-- ring galleries round an axis at (-14, 690), decks at these heights. Each zone is a list of
-- boxes: { "arc", layer, fromDeg, toDeg, r0, r1 } (split into chunks of 30 degrees or less)
-- or { "mark", name } (a CaveMarks room, its Size) or { "box", x0, x1, z0, z1, layer }. The
-- first box of a zone is its teleport shrine, so it stands on open floor.
local CRYSTAL_AXIS = Vector3.new(-14, 0, 690)
local CRYSTAL_Y = { -130, -152, -174, -196, -218 }
local CRYSTAL_ZONES = {
	{ { "box", -36, 8, 598, 626, 1 }, { "arc", 1, 292, 460, 112, 143 } }, -- 1 Echo Hall
	{ { "arc", 1, 160, 248, 112, 143 }, { "box", -128, -62, 682, 698, 1 } }, -- 2 Shard Bridge
	{ { "mark", "PrismChamber" }, { "arc", 1, 100, 160, 112, 143 } }, -- 3 Prism Chamber
	{ { "arc", 2, 0, 130, 96, 143 } }, -- 4 Chime Gallery
	{ { "arc", 2, 130, 210, 96, 143 } }, -- 5 Glass Narrows
	{ { "arc", 2, 210, 360, 96, 143 }, { "mark", "VioletHollow" } }, -- 6 Violet Hollow
	{ { "box", -34, 6, 630, 650, 3 }, { "arc", 3, 240, 300, 74, 143 } }, -- 7 Mirror Pool
	{ { "arc", 3, 150, 240, 74, 143 } }, -- 8 Quartz Forest
	{ { "arc", 3, 300, 510, 74, 143 }, { "box", 42, 64, 680, 700, 3 } }, -- 9 Singing Ledge
	{ { "arc", 4, 180, 300, 54, 143 } }, -- 10 Refraction Deep
	{ { "arc", 4, 300, 400, 54, 143 }, { "mark", "HaloCave" } }, -- 11 Halo Cave
	{ { "arc", 4, 40, 180, 54, 143 }, { "mark", "CrystalThroat" } }, -- 12 Crystal Throat
	{ { "arc", 5, 270, 390, 60, 143 } }, -- 13 Prism Bedrock
	{ { "arc", 5, 30, 270, 60, 143 } }, -- 14 Glass Root
	{ { "box", -46, 18, 668, 732, 0 }, { "box", -24, -4, 732, 872, 0 } }, -- 15 Hum Chamber, the exit
}

local function crystalContent(caveFolder, journalFolder, entries)
	local marks = caveFolder:FindFirstChild("CaveMarks")
	if not marks then
		warn("[build_exploration] Cave3.CaveMarks is missing: run build_cave3_cathedral.luau and build_cave3_world.luau first")
		return
	end
	local function mark(name, filter)
		for _, m in marks:GetChildren() do
			if m.Name == name and (not filter or filter(m)) then
				return m
			end
		end
		error(`Cave3.CaveMarks.{name} is missing`)
	end
	-- Layer folders and their NodeSpawns are shared containers (see mossContent).
	local function shared(parent, name)
		local f = parent:FindFirstChild(name)
		if not f then
			f = Instance.new("Folder")
			f.Name = name
			f.Parent = parent
		end
		return f
	end
	for layer = 1, 5 do
		shared(shared(caveFolder, `Layer{layer}`), "NodeSpawns")
	end
	local function polarFrame(r, deg, y)
		local t = math.rad(deg)
		local radial = Vector3.new(math.cos(t), 0, math.sin(t))
		return CFrame.fromMatrix(CRYSTAL_AXIS + radial * r + Vector3.new(0, y, 0), radial, Vector3.yAxis)
	end

	-- Zones.
	for i, boxes in CRYSTAL_ZONES do
		local id = `3.zone.{i}`
		local name = entries[id] and entries[id].name or ""
		local function zone(size, cf)
			local z = ghost(journalFolder, "Zone", size, cf)
			z:SetAttribute("Discovery", id)
			z:SetAttribute("ZoneName", name)
		end
		for _, b in boxes do
			if b[1] == "arc" then
				local top = CRYSTAL_Y[b[2]]
				local span = b[4] - b[3]
				local n = math.ceil(span / 30)
				local step = span / n
				for k = 0, n - 1 do
					local mid = b[3] + (k + 0.5) * step
					local len = 2 * b[6] * math.sin(math.rad(step / 2)) + 2
					zone(Vector3.new(b[6] - b[5], ZONE_H, len), polarFrame((b[5] + b[6]) / 2, mid, top - 1 + ZONE_H / 2))
				end
			elseif b[1] == "mark" then
				local m = mark(b[2])
				local size = m:GetAttribute("Size") or Vector3.new(40, 16, 28)
				zone(Vector3.new(size.X, ZONE_H, size.Z), m.CFrame * CFrame.new(0, ZONE_H / 2 - 1, 0))
			else
				local top = if b[6] == 0 then -256 else CRYSTAL_Y[b[6]]
				zone(Vector3.new(b[3] - b[2], ZONE_H, b[5] - b[4]), CFrame.new((b[2] + b[3]) / 2, top - 1 + ZONE_H / 2, (b[4] + b[5]) / 2))
			end
		end
	end

	-- Hidden area 1: the Prism Chamber vault (the Echo Crystal's place, Odds/Secrets.luau),
	-- behind the door the singing crystals open. Hidden area 2: the geode heart, behind the
	-- glinting seam in Violet Hollow (layer 2's pocket wall: break it to get in).
	for _, h in { { "Vault", "3.hidden.1" }, { "GeodeHeart", "3.hidden.2" } } do
		local m = mark(h[1])
		local size = m:GetAttribute("Size")
		local box = ghost(journalFolder, "Hidden", Vector3.new(size.X, 14, size.Z), m.CFrame * CFrame.new(0, 7, 0))
		box:SetAttribute("Discovery", h[2])
		if h[1] == "Vault" then
			box:SetAttribute("Rocks", true) -- place_nodes puts layer 1 rocks in it (the Echo Crystal)
		end
		chest(journalFolder, (m.CFrame * CFrame.new(size.X / 2 - 3, 0, 0)).Position)
	end

	-- Notes: by the Prism Chamber (1), in the vault (2), in Violet Hollow by the seam (3), on
	-- the basin terrace (4), in the Hum Chamber under the throne (5).
	local notes = {
		polarFrame(128, 146, CRYSTAL_Y[1]).Position,
		(mark("Vault").CFrame * CFrame.new(2, 0, 6)).Position,
		(mark("VioletHollow").CFrame * CFrame.new(14, 0, 12)).Position,
		Vector3.new(2, CRYSTAL_Y[3], 634),
		mark("HumChamber").Position + Vector3.new(12, 0, -16),
	}
	for i, at in notes do
		note(journalFolder, `3.note.{i}`, at)
	end

	-- The duck, frozen inside a crystal in the Quartz Forest. The crown-reflection egg is not
	-- built yet: its spot is CaveMarks.EasterEggSpot at the basin's edge, left empty.
	local duckAt = polarFrame(112, 203, CRYSTAL_Y[3]).Position + Vector3.new(0, 1.2, 0)
	duck(journalFolder, "3.duck", duckAt)
	part(journalFolder, "DuckCrystal", Vector3.new(3, 4.2, 3), CFrame.new(duckAt + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, math.rad(30), 0), Color3.fromRGB(200, 225, 255), Enum.Material.Glass, {
		Transparency = 0.55,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})

	-- The challenge: cross the Shard Bridge without touching a glowing tile (each glowing
	-- tile is a ChallengeFail part; the cathedral script built them).
	do
		local id = "3.challenge"
		local s, f = mark("ShardStart").Position, mark("ShardFinish").Position
		local pad = part(journalFolder, "ChallengeStart", Vector3.new(5, 0.4, 5), CFrame.new(s + Vector3.new(0, 0.2, 0)), Color3.fromRGB(90, 200, 255), Enum.Material.Neon, { CanCollide = false })
		pad:SetAttribute("Discovery", id)
		prompt(pad, "Start", entries[id].name)
		label(pad, "CHALLENGE", Color3.fromRGB(170, 220, 255))
		local goal = ghost(journalFolder, "ChallengeFinish", Vector3.new(12, 10, 16), CFrame.new(f + Vector3.new(2, 5, 0)))
		goal:SetAttribute("Discovery", id)
		local flag = part(journalFolder, "FinishPost", Vector3.new(0.5, 7, 0.5), CFrame.new(f + Vector3.new(6, 3.5, 7)), Color3.fromRGB(240, 240, 255), Enum.Material.Glass, { CanCollide = false })
		part(flag, "Flag", Vector3.new(0.1, 1.2, 2), CFrame.new(f + Vector3.new(6, 6.2, 8)), Color3.fromRGB(120, 170, 255), Enum.Material.Fabric, { CanCollide = false })
	end

	-- Pockets: a cracked crystal wall across each pocket's way in, spawn points in its room.
	local wallColor, wallMat = Color3.fromRGB(120, 116, 168), Enum.Material.Glacier
	for _, m in marks:GetChildren() do
		if m.Name ~= "PocketRoom" then
			continue
		end
		local layer = m:GetAttribute("Layer")
		local entry, entrySize, dir = m:GetAttribute("Entry"), m:GetAttribute("EntrySize"), m:GetAttribute("Dir")
		local floorY = entry.Y
		local at = Vector3.new(entry.X, floorY + 6.5, entry.Z)
		local opening = CFrame.lookAt(at, at + dir)
		local layerFolder = shared(caveFolder, `Layer{layer}`)
		local pocketFolder = folder(folder(layerFolder, "Pockets"), "Pocket1")
		pocketWall(pocketFolder, opening, Vector2.new(entrySize.X + 1, 13), 3, layer, wallColor, wallMat)
		local pocketSpawns = folder(pocketFolder, "NodeSpawns")
		local side = dir:Cross(Vector3.yAxis)
		local centre = Vector3.new(m.Position.X, floorY, m.Position.Z)
		for gx = -1, 1 do
			for gz = -1, 1 do
				marker(pocketSpawns, centre + side * gx * 3.5 + dir * gz * 3, Vector3.yAxis, "Floor")
			end
		end
		for _, sOff in { -3.5, 0, 3.5 } do
			marker(pocketSpawns, centre + dir * 5 + side * sOff + Vector3.new(0, 1.5, 0), -dir, "Wall")
		end
	end
end

---------------------------------------------------------------- Cave 4: Magma Veins, the molten delta

-- Built by build_cave4_veins.luau and build_cave4_world.luau (docs/caves/cave04-magma-veins.md).
-- Stage floors and zone boxes { x0, x1, z0, z1, stage } (three zones per layer).
local MAGMA_Y = { -254, -274, -294, -314, -334 } -- walking surfaces (build_cave4_veins W)
local MAGMA_ZONES = {
	{ { -168, 16, 942, 985, 1 } },
	{ { -168, 16, 985, 1032, 1 } },
	{ { 16, 184, 944, 1032, 1 } },
	{ { -168, -80, 1032, 1100, 2 } },
	{ { -80, 112, 1032, 1100, 2 } },
	{ { 112, 184, 1032, 1100, 2 } },
	{ { -168, -80, 1100, 1172, 3 } },
	{ { -80, 94, 1100, 1172, 3 } },
	{ { 94, 184, 1100, 1172, 3 } },
	{ { -46, 50, 1172, 1244, 4 } },
	{ { -168, -46, 1172, 1244, 4 } },
	{ { 50, 184, 1172, 1244, 4 } },
	{ { -168, -32, 1270, 1352, 5 }, { 48, 184, 1270, 1290, 5 } },
	{ { 48, 184, 1290, 1352, 5 } },
	{ { -32, 48, 1270, 1388, 5 } },
}

local function magmaContent(caveFolder, journalFolder, entries)
	local marks = caveFolder:FindFirstChild("MagmaMarks")
	if not marks then
		warn("[build_exploration] Cave4.MagmaMarks is missing: run build_cave4_veins.luau and build_cave4_world.luau first")
		return
	end
	local function mark(name)
		local m = marks:FindFirstChild(name)
		assert(m, `Cave4.MagmaMarks.{name} is missing`)
		return m
	end
	local function shared(parent, name)
		local f = parent:FindFirstChild(name)
		if not f then
			f = Instance.new("Folder")
			f.Name = name
			f.Parent = parent
		end
		return f
	end
	for layer = 1, 5 do
		shared(shared(caveFolder, `Layer{layer}`), "NodeSpawns")
	end
	local Y = MAGMA_Y

	-- Zones.
	for i, boxes in MAGMA_ZONES do
		local id = `4.zone.{i}`
		for _, b in boxes do
			local z = ghost(journalFolder, "Zone", Vector3.new(b[2] - b[1], ZONE_H, b[4] - b[3]), CFrame.new((b[1] + b[2]) / 2, Y[b[5]] - 1 + ZONE_H / 2, (b[3] + b[4]) / 2))
			z:SetAttribute("Discovery", id)
			z:SetAttribute("ZoneName", entries[id] and entries[id].name or "")
		end
	end

	-- Hidden area 1: the obsidian altar chamber on the island (the Ember Heart's source).
	-- Hidden area 2: the sealed forge, L3's pocket room (break its cracked wall to get in).
	for _, h in { { "Altar", "4.hidden.1", Vector3.new(0, 0, -5) }, { "SealedForge", "4.hidden.2", nil } } do
		local m = mark(h[1])
		local size = m:GetAttribute("Size")
		local box = ghost(journalFolder, "Hidden", Vector3.new(size.X, 12, size.Z), m.CFrame * CFrame.new(0, 6, 0))
		box:SetAttribute("Discovery", h[2])
		local at = if h[3] then m.Position + h[3] else m.Position + Vector3.new(math.sign(m.Position.X) * (size.X / 2 - 3), 0, 4)
		chest(journalFolder, at + (if h[3] then Vector3.new(3.5, 0, 0) else Vector3.zero))
	end

	-- Notes: the warm anvil (1), by the Ash Run pool (2), in the Slag Pits (3), at the ruined
	-- cart track on Glass Shore (4), at the start of the exit tunnel (5).
	local notes = {
		Vector3.new(-107.5, Y[1] + 2.7, 1006),
		Vector3.new(-131, Y[2], 1082),
		Vector3.new(-20, Y[3], 1140),
		Vector3.new(-104, Y[4], 1212),
		mark("ExitStart").Position + Vector3.new(5, 0, 2),
	}
	for i, at in notes do
		note(journalFolder, `4.note.{i}`, at)
	end

	-- The duck, in its fireproof bucket in the Forge Ruins.
	duck(journalFolder, "4.duck", Vector3.new(-80, Y[1] + 1.4, 1006))

	-- The challenge: hop the basalt columns over the pit's lava from HopStart to HopFinish;
	-- the catch grating under them is a ChallengeFail part (build_cave4_veins.luau).
	do
		local id = "4.challenge"
		local s, f = mark("HopStart").Position, mark("HopFinish").Position
		local pad = part(journalFolder, "ChallengeStart", Vector3.new(5, 0.4, 5), CFrame.new(s + Vector3.new(0, 0.2, 0)), Color3.fromRGB(255, 140, 60), Enum.Material.Neon, { CanCollide = false })
		pad:SetAttribute("Discovery", id)
		prompt(pad, "Start", entries[id].name)
		label(pad, "CHALLENGE", Color3.fromRGB(255, 200, 140))
		local goal = ghost(journalFolder, "ChallengeFinish", Vector3.new(10, 10, 14), CFrame.new(f + Vector3.new(0, 5, 0)))
		goal:SetAttribute("Discovery", id)
		local flag = part(journalFolder, "FinishPost", Vector3.new(0.5, 7, 0.5), CFrame.new(f + Vector3.new(3, 3.5, 6)), Color3.fromRGB(60, 52, 48), Enum.Material.Metal, { CanCollide = false })
		part(flag, "Flag", Vector3.new(0.1, 1.2, 2), CFrame.new(f + Vector3.new(3, 6.2, 7)), Color3.fromRGB(255, 120, 40), Enum.Material.Fabric, { CanCollide = false })
	end

	-- Pockets: a cracked cooled-lava wall across each doorway, spawn points in the room.
	local wallColor, wallMat = Color3.fromRGB(40, 34, 32), Enum.Material.Basalt
	for _, m in marks:GetChildren() do
		if m.Name ~= "PocketRoom" then
			continue
		end
		local layer = m:GetAttribute("Layer")
		local entry, entrySize, dir = m:GetAttribute("Entry"), m:GetAttribute("EntrySize"), m:GetAttribute("Dir")
		local size = m:GetAttribute("Size")
		local floorY = entry.Y
		local at = Vector3.new(entry.X, floorY + 7.5, entry.Z)
		local opening = CFrame.lookAt(at, at + dir)
		local layerFolder = shared(caveFolder, `Layer{layer}`)
		local pocketFolder = folder(folder(layerFolder, "Pockets"), "Pocket1")
		pocketWall(pocketFolder, opening, Vector2.new(entrySize.X + 2, 15.5), 4, layer, wallColor, wallMat)
		local pocketSpawns = folder(pocketFolder, "NodeSpawns")
		local side = dir:Cross(Vector3.yAxis)
		local centre = Vector3.new(m.Position.X, floorY, m.Position.Z)
		for gx = -1, 1 do
			for gz = -1, 1 do
				marker(pocketSpawns, centre + side * gx * 3.5 + dir * gz * 3, Vector3.yAxis, "Floor")
			end
		end
		for _, sOff in { -3.5, 0, 3.5 } do
			marker(pocketSpawns, centre + dir * (size.X / 2 - 0.2) + side * sOff + Vector3.new(0, 1.5, 0), -dir, "Wall")
		end
	end

	-- Cooling pools (MechanicService: standing in one empties the heat bar).
	local mech = folder(caveFolder, "Mechanics")
	for _, m in marks:GetChildren() do
		if m.Name ~= "PoolSpot" then
			continue
		end
		local at = m.Position
		-- The tagged CoolPool is an invisible box from just under the surface to 5 over it, so a
		-- character standing (root about 3 up) or jumping in it counts; the water is a slab.
		local cool = ghost(mech, "CoolPool", Vector3.new(14, 6, 14), CFrame.new(at + Vector3.new(0, 2, 0)))
		cool:SetAttribute("Layer", m:GetAttribute("Layer"))
		CollectionService:AddTag(cool, "CoolPool")
		local pool = part(mech, "PoolWater", Vector3.new(14, 0.6, 14), CFrame.new(at + Vector3.new(0, 0.1, 0)), Color3.fromRGB(70, 230, 150), Enum.Material.Neon, {
			Transparency = 0.35,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		part(mech, "PoolRim", Vector3.new(15, 0.4, 15), CFrame.new(at + Vector3.new(0, 0.05, 0)), Color3.fromRGB(30, 60, 50), Enum.Material.Slate, {
			CanCollide = false,
			CanQuery = false,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(120, 255, 180)
		light.Range = 16
		light.Brightness = 0.8
		light.Shadows = false
		light.Parent = pool
		local steam = Instance.new("ParticleEmitter")
		steam.Color = ColorSequence.new(Color3.fromRGB(220, 255, 235))
		steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4) })
		steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.8), NumberSequenceKeypoint.new(1, 1) })
		steam.Lifetime = NumberRange.new(3, 5)
		steam.Speed = NumberRange.new(0.5, 1.5)
		steam.Rate = 3
		steam.EmissionDirection = Enum.NormalId.Top
		steam.Parent = pool
		label(pool, "Cool pool", Color3.fromRGB(150, 255, 200))
	end
end

---------------------------------------------------------------- build

local function rebuilding(instance)
	if not ONLY then
		return true
	end
	for cave in ONLY do
		local caveFolder = Caves:FindFirstChild(`Cave{cave}`)
		if caveFolder and instance:IsDescendantOf(caveFolder) then
			return true
		end
	end
	return not instance:IsDescendantOf(Caves) -- left over somewhere else (a parked copy)
end
for _, old in CollectionService:GetTagged(TAG) do
	if old.Parent and rebuilding(old) then
		old:Destroy()
	end
end

local Journal = Config.Journal
local counts = {}
for cave = 1, #Config.Caves.list do
	local caveFolder = Caves:FindFirstChild(`Cave{cave}`)
	if not caveFolder or (ONLY and not ONLY[cave]) then
		continue
	end
	local journalFolder = folder(caveFolder, "Journal")
	local entries = {}
	for _, d in Journal.byCave[cave] do
		entries[d.id] = d
	end
	if cave == 1 then
		quarryContent(caveFolder, journalFolder, entries)
		table.insert(counts, "1=quarry")
		continue
	end
	if cave == 2 then
		mossContent(caveFolder, journalFolder, entries)
		table.insert(counts, "2=moss")
		continue
	end
	if cave == 3 then
		crystalContent(caveFolder, journalFolder, entries)
		table.insert(counts, "3=crystal")
		continue
	end
	if cave == 4 then
		magmaContent(caveFolder, journalFolder, entries)
		table.insert(counts, "4=magma")
		continue
	end
	for layer = 1, 5 do
		local holder = if layer == 1 then caveFolder else caveFolder:FindFirstChild(`Layer{layer}`)
		local layerFolder = caveFolder:FindFirstChild(`Layer{layer}`)
		local box = holder and mainRoom(holder)
		if not (box and layerFolder) then
			continue
		end
		local spawns = layerFolder:FindFirstChild("NodeSpawns")
		local r = inner(box)
		-- Zones: thirds along the longer axis.
		local alongX = (r.x1 - r.x0) >= (r.z1 - r.z0)
		for i = 1, 3 do
			local id = `{cave}.zone.{(layer - 1) * 3 + i}`
			local size, centre
			if alongX then
				local w = (r.x1 - r.x0) / 3
				size = Vector3.new(w, r.h, r.z1 - r.z0)
				centre = Vector3.new(r.x0 + w * (i - 0.5), r.y + r.h / 2, (r.z0 + r.z1) / 2)
			else
				local w = (r.z1 - r.z0) / 3
				size = Vector3.new(r.x1 - r.x0, r.h, w)
				centre = Vector3.new((r.x0 + r.x1) / 2, r.y + r.h / 2, r.z0 + w * (i - 0.5))
			end
			local zone = ghost(journalFolder, "Zone", size, CFrame.new(centre))
			zone:SetAttribute("Discovery", id)
			zone:SetAttribute("ZoneName", entries[id] and entries[id].name or "")
		end
		-- The free side: west.
		local side = -1
		local wallColor, wallMat = Color3.fromRGB(110, 104, 96), Enum.Material.Slate
		for _, g in
			(caveFolder:FindFirstChild("Geometry") or caveFolder:FindFirstChild("DeepGeometry") or caveFolder):GetChildren()
		do
			if g.Name == "Wall" and g:IsA("BasePart") then
				wallColor, wallMat = g.Color, g.Material
				break
			end
		end

		-- Hidden pocket: the south corner of the free side.
		do
			local geo = folder(holder, "Exploration")
			local centre, opening = cornerRoom(geo, r, side, -1, wallColor, wallMat)
			clearMarkers(spawns, centre, Vector3.new(CORNER_X / 2 + 3, 6, CORNER_Z / 2 + 3))
			local pocketFolder = folder(folder(layerFolder, "Pockets"), "Pocket1")
			pocketWall(pocketFolder, opening, Vector2.new(CORNER_Z, CORNER_H), cave, layer, wallColor, wallMat)
			-- Spawn points inside: a floor grid and the two room walls.
			local pocketSpawns = folder(pocketFolder, "NodeSpawns")
			for gx = -1, 1 do
				for gz = -1, 1 do
					marker(pocketSpawns, centre + Vector3.new(gx * 4, 0, gz * 3.5), Vector3.yAxis, "Floor")
				end
			end
			local backX = centre.X + side * (CORNER_X / 2)
			for _, dz in { -3.5, 0, 3.5 } do
				marker(pocketSpawns, Vector3.new(backX, r.y + 1.5, centre.Z + dz), Vector3.new(-side, 0, 0), "Wall")
			end
		end

		-- Hidden area on layers 1 and 3: the north corner of the free side, behind a false wall.
		local hiddenIndex = if layer == 1 then 1 elseif layer == 3 then 2 else nil
		if hiddenIndex then
			local id = `{cave}.hidden.{hiddenIndex}`
			do
				local geo = folder(holder, "Exploration")
				local centre, opening = cornerRoom(geo, r, side, 1, wallColor, wallMat)
				clearMarkers(spawns, centre, Vector3.new(CORNER_X / 2 + 3, 6, CORNER_Z / 2 + 3))
				part(
					geo,
					"FalseWall",
					Vector3.new(CORNER_Z, CORNER_H, 2),
					opening,
					wallColor,
					wallMat,
					{ CanCollide = false, CanQuery = false }
				)
				local hidden = ghost(
					journalFolder,
					"Hidden",
					Vector3.new(CORNER_X, CORNER_H, CORNER_Z),
					CFrame.new(centre + Vector3.new(0, CORNER_H / 2, 0))
				)
				hidden:SetAttribute("Discovery", id)
				chest(geo, centre + Vector3.new(side * 4, 0, 0))
			end
		end

		-- Notes: one per layer (2-5 take notes 1-4; layer 1 takes note 5).
		local noteIndex = if layer == 1 then 5 else layer - 1
		local notePos =
			Vector3.new(if side < 0 then r.x0 + 2 else r.x1 - 2, r.y, (r.z0 + r.z1) / 2 + rng:NextNumber(-4, 4))
		note(journalFolder, `{cave}.note.{noteIndex}`, notePos)
		clearMarkers(spawns, notePos, Vector3.new(2, 3, 2))

		if layer == 1 then
			-- The duck sits on the hidden area's roof.
			local duckPos =
				Vector3.new(if side < 0 then r.x0 + CORNER_X - 1 else r.x1 - CORNER_X + 1, r.y + CORNER_H + 1, r.z1 - 4)
			duck(journalFolder, `{cave}.duck`, duckPos)
			-- The easter egg near the middle of the room's free side.
			local eggPos = Vector3.new(if side < 0 then r.x0 + 6 else r.x1 - 6, r.y, (r.z0 + r.z1) / 2 + 8)
			if cave == 9 then
				eggPos = Vector3.new((r.x0 + r.x1) / 2 + 9, r.y + 4.5, r.z0 + (r.z1 - r.z0) * 0.8 - 3) -- on the dragon's snout
			end
			egg(journalFolder, cave, `{cave}.egg`, entries[`{cave}.egg`].name, eggPos)
			clearMarkers(spawns, eggPos, Vector3.new(3, 4, 3))
			-- The challenge: start by the camp, tower in the north-east corner.
			local id = `{cave}.challenge`
			do
				local corner = Vector3.new(r.x1 - 8, 0, r.z1 - 8)
				local start = Vector3.new(r.x1 - 14, r.y, (r.z0 + r.z1) / 2 - 6)
				challenge(journalFolder, id, entries[id].name, start, corner, r.y, 14, Color3.fromRGB(150, 110, 70))
				clearMarkers(spawns, Vector3.new(corner.X, r.y, corner.Z), Vector3.new(8, 20, 8))
				clearMarkers(spawns, start, Vector3.new(3, 3, 3))
			end
		end

		mechanicProps(cave, holder, r, spawns, layer)
		table.insert(counts, `{cave}.{layer}={spawns and #spawns:GetChildren() or 0}`)
		task.wait()
	end
end
return table.concat(counts, " ")
