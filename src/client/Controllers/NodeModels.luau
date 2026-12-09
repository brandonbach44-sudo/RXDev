--!strict
-- Builds node models for any cave. A node is set into a wall or floor: it is made in a frame
-- whose origin is the surface point and whose +Y points out of the surface.
--
-- Every node is assembled from parts (Config.Looks.nodes, docs/gdd/04 "Mining the cave walls"):
--   * one rock base, picked by weight from the cave's `bases`;
--   * 2 to 6 crystal pieces, picked from the cave's `crystals`, placed on the base's outer
--     side at random angles and sizes, tinted by one colour from the cave's palette;
--   * a random spin, a 80-120% scale, a random depth into the surface, and a slight colour
--     shift, so no two nodes look alike.
-- All of it is seeded per node, so a node always looks the same on this device.
--
-- Art: a model authored in Studio wins over the placeholder builder of the same name.
--   ReplicatedStorage.NodeModels.Bases.<name>     rock base: pivot on the surface, +Y out of it;
--       one part named "Body" (hit target and health bar). Optional Attachments named
--       "CrystalSocket" mark where crystals may grow (their +Y is the growth direction);
--       without them crystals are spread over Body's outer side. Make it neutral grey: it is
--       recoloured with the cave's `rock` colour (put textures in a SurfaceAppearance so the
--       tint applies; KeepColor = true opts a part out). A number attribute ExtraDepth on the
--       model sinks it that many studs further, to hide a flat back plate.
--   ReplicatedStorage.NodeModels.Crystals.<name>  crystal piece: pivot at its foot, grows
--       along +Y, about 2 studs tall. Every part is tinted except those with the attribute
--       KeepColor = true.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

type Look = typeof(Config.Looks.node(1))
type BaseBuilder = (look: Look, rng: Random) -> (Model, BasePart)
type CrystalBuilder = (rng: Random) -> Model

local NodeModels = {}

local function part(
	model: Model,
	class: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): BasePart
	local p = Instance.new(class) :: BasePart
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function setShape(p: BasePart, shape: Enum.PartType)
	(p :: Part).Shape = shape
end

-- A random direction on the outer part of a ball (y >= minY).
local function outward(rng: Random, minY: number): Vector3
	for _ = 1, 20 do
		local v = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(minY, 1), rng:NextNumber(-1, 1))
		if v.Magnitude > 0.2 and v.Magnitude <= 1 then
			return v.Unit
		end
	end
	return Vector3.yAxis
end

local function between(rng: Random, range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

-- A slight shift in hue, saturation and brightness.
local function vary(color: Color3, rng: Random, amount: number): Color3
	local h, s, v = color:ToHSV()
	h = (h + rng:NextNumber(-amount, amount) * 0.25) % 1
	s = math.clamp(s * (1 + rng:NextNumber(-amount, amount)), 0, 1)
	v = math.clamp(v * (1 + rng:NextNumber(-amount, amount)), 0, 1)
	return Color3.fromHSV(h, s, v)
end

-- Picks a name from a { name = weight } table; names are sorted so a seed always picks the same.
local function pickWeighted<T>(weights: { [T]: number }, rng: Random): T
	local names = {}
	local total = 0
	for name, weight in weights do
		table.insert(names, name)
		total += weight
	end
	table.sort(names :: { any }, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local roll = rng:NextNumber(0, total)
	for _, name in names do
		roll -= weights[name]
		if roll <= 0 then
			return name
		end
	end
	return names[1]
end

-- Placeholder rock bases ---------------------------------------------------------------------

local bases: { [string]: BaseBuilder } = {}

-- A rounded boulder with a couple of lumps.
function bases.Boulder(look: Look, rng: Random): (Model, BasePart)
	local model = Instance.new("Model")
	local size = rng:NextNumber(2.8, 3.3)
	local center = Vector3.new(0, size * 0.4, 0)
	local body = part(model, "Part", Vector3.one * size, CFrame.new(center), look.rock, look.rockMaterial)
	setShape(body, Enum.PartType.Ball)
	for _ = 1, rng:NextInteger(2, 3) do
		local lump = size * rng:NextNumber(0.5, 0.7)
		local dir = outward(rng, -0.1) * Vector3.new(1, 0, 1) - Vector3.yAxis * 0.25 -- low, never ears
		local p = part(
			model,
			"Part",
			Vector3.one * lump,
			CFrame.new(center + dir * size * 0.35),
			look.rock:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.12)),
			look.rockMaterial
		)
		setShape(p, Enum.PartType.Ball)
	end
	return model, body
end

-- A tilted, blocky slab breaking out of the surface.
function bases.Slab(look: Look, rng: Random): (Model, BasePart)
	local model = Instance.new("Model")
	local w, h, d = rng:NextNumber(3, 3.6), rng:NextNumber(1.6, 2.1), rng:NextNumber(2.4, 3)
	local tilt = CFrame.Angles(rng:NextNumber(-0.25, 0.25), 0, rng:NextNumber(-0.3, 0.3))
	local body =
		part(model, "Part", Vector3.new(w, h, d), CFrame.new(0, h * 0.5, 0) * tilt, look.rock, look.rockMaterial)
	-- A wedge leaning on one side breaks up the box outline.
	part(
		model,
		"WedgePart",
		Vector3.new(w * 0.7, h * 0.9, d * 0.5),
		body.CFrame * CFrame.new(rng:NextNumber(-0.3, 0.3) * w, h * 0.25, d * 0.6),
		look.rock:Lerp(Color3.new(0, 0, 0), 0.08),
		look.rockMaterial
	)
	return model, body
end

-- A low, wide mound of a few flattened stones.
function bases.Mound(look: Look, rng: Random): (Model, BasePart)
	local model = Instance.new("Model")
	local size = rng:NextNumber(3, 3.5)
	local body = part(
		model,
		"Part",
		Vector3.new(size, size * 0.65, size),
		CFrame.new(0, size * 0.25, 0),
		look.rock,
		look.rockMaterial
	)
	setShape(body, Enum.PartType.Ball)
	for i = 1, 3 do
		local turn = i * math.pi * 2 / 3 + rng:NextNumber(-0.5, 0.5)
		local s = size * rng:NextNumber(0.45, 0.6)
		local p = part(
			model,
			"Part",
			Vector3.new(s, s * 0.6, s),
			CFrame.new(math.cos(turn) * size * 0.38, size * 0.12, math.sin(turn) * size * 0.38),
			look.rock:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.08)),
			look.rockMaterial
		)
		setShape(p, Enum.PartType.Ball)
	end
	return model, body
end

-- Placeholder crystal pieces (foot at the origin, about 2 studs along +Y) ------------------

local crystals: { [string]: CrystalBuilder } = {}

local function shard(model: Model, length: number, width: number, at: CFrame)
	local shaft = part(
		model,
		"Part",
		Vector3.new(width, length, width),
		at * CFrame.new(0, length / 2, 0),
		Color3.new(1, 1, 1),
		Enum.Material.Glass
	)
	-- A pointed cap: two wedges back to back make a ridge.
	local capHeight = width * 1.1
	for _, flip in { 0, math.pi } do
		part(
			model,
			"WedgePart",
			Vector3.new(width, capHeight, width / 2),
			shaft.CFrame
				* CFrame.new(0, length / 2 + capHeight / 2, 0)
				* CFrame.Angles(0, flip, 0)
				* CFrame.new(0, 0, -width / 4),
			Color3.new(1, 1, 1),
			Enum.Material.Glass
		)
	end
end

-- One hexagon-ish point.
function crystals.Shard(rng: Random): Model
	local model = Instance.new("Model")
	shard(model, rng:NextNumber(1.5, 1.9), rng:NextNumber(0.45, 0.55), CFrame.identity)
	return model
end

-- A tall thin point with a small one leaning off its foot.
function crystals.Spire(rng: Random): Model
	local model = Instance.new("Model")
	shard(model, rng:NextNumber(2, 2.4), rng:NextNumber(0.35, 0.42), CFrame.identity)
	shard(model, rng:NextNumber(0.8, 1.1), 0.3, CFrame.new(0.2, 0, 0) * CFrame.Angles(0, 0, -0.5))
	return model
end

-- Assembly -------------------------------------------------------------------------------------

local function authored(kind: string, name: string): Model?
	local root = ReplicatedStorage:FindFirstChild("NodeModels")
	local group = root and root:FindFirstChild(kind)
	local found = group and group:FindFirstChild(name)
	if found and found:IsA("Model") then
		local model = found:Clone()
		model:PivotTo(CFrame.identity)
		return model
	end
	return nil
end

-- Imported rock bases are neutral grey; each cave recolours them with its rock colour.
-- Plain parts take the colour; a SurfaceAppearance's colour map is tinted by it. Parts with
-- the attribute KeepColor = true are left alone.
local function tintRock(model: Model, color: Color3)
	for _, item in model:GetDescendants() do
		local holder = item.Parent
		if item:IsA("BasePart") and not item:GetAttribute("KeepColor") then
			item.Color = color
		elseif item:IsA("SurfaceAppearance") and holder and not holder:GetAttribute("KeepColor") then
			pcall(function()
				(item :: any).Color = color
			end)
		end
	end
end

local function makeBase(name: string, look: Look, rng: Random): (Model, BasePart)
	local model = authored("Bases", name)
	if model then
		local found = model:FindFirstChild("Body", true)
		local body = if found and found:IsA("BasePart")
			then found
			else model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		if body then
			tintRock(model, look.rock)
			return model, body
		end
		model:Destroy()
	end
	local builder = bases[name] or bases.Boulder
	local built, body = builder(look, rng)
	-- A buried root: a wide, flat stone reaching below the surface, so a placeholder always
	-- meets a bumpy wall or floor instead of touching it at one point.
	local extents = body.Size
	local width = math.max(extents.X, extents.Z) * 1.05
	local root = part(
		built,
		"Part",
		Vector3.new(width, width * 0.55, width),
		CFrame.new(0, -width * 0.12, 0),
		look.rock:Lerp(Color3.new(0, 0, 0), 0.06),
		look.rockMaterial
	)
	setShape(root, Enum.PartType.Ball)
	root.Name = "Root"
	return built, body
end

local function makeCrystal(name: string, rng: Random): Model
	local model = authored("Crystals", name) or (crystals[name] or crystals.Shard)(rng)
	model.WorldPivot = CFrame.identity -- the foot, so placing and scaling work from there
	return model
end

-- Where crystals may grow on a base, in the node's frame: authored sockets, or else points
-- spread over the outer side of Body (treated as an ellipsoid).
local function sockets(model: Model, body: BasePart, rng: Random, count: number): { CFrame }
	local list = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Attachment") and item.Name == "CrystalSocket" then
			table.insert(list, item.WorldCFrame)
		end
	end
	if #list > 0 then
		local picked = {}
		for _ = 1, count do
			table.insert(picked, list[rng:NextInteger(1, #list)])
		end
		return picked
	end
	local half = body.Size / 2
	for _ = 1, count do
		local dir = outward(rng, 0.45) -- toward the open side, never into the wall
		local localDir = body.CFrame:VectorToObjectSpace(dir)
		local onSurface = body.CFrame:PointToWorldSpace(localDir * half * 0.8)
		local up = (dir + Vector3.yAxis * 0.6).Unit
		local helper = if math.abs(up.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
		local right = helper:Cross(up).Unit
		table.insert(list, CFrame.fromMatrix(onSurface, right, up, right:Cross(up)))
	end
	return list
end

local function tint(model: Model, color: Color3, rng: Random)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and not item:GetAttribute("KeepColor") then
			item.Color = vary(color, rng, 0.06)
			item.Transparency = math.max(item.Transparency, 0.12)
			item.Reflectance = math.max(item.Reflectance, 0.15)
			item.CanCollide = false
			item.CanTouch = false
			item.Anchored = true
		end
	end
end

export type Built = {
	model: Model,
	body: BasePart,
	pivot: CFrame, -- where the model sits (below the surface frame by its depth)
	scale: number,
	tint: Color3, -- the palette colour of its crystals (cosmetic)
}

-- Assembles a node at `frame` (surface point, +Y out of the surface). `rng` is seeded per node.
function NodeModels.build(look: Look, rng: Random, frame: CFrame): Built
	local model, body = makeBase(pickWeighted(look.bases, rng), look, rng)
	body.Name = "Body"
	body.CanCollide = true

	-- On a wall the surface bulges and leans, so the root is wider and reaches deeper into the
	-- rock: the node then meets the wall all round instead of at its centre.
	local root = model:FindFirstChild("Root")
	if root and root:IsA("BasePart") and math.abs(frame.UpVector.Y) < 0.6 then
		local width = root.Size.X
		root.Size = Vector3.new(width * 1.3, width * 1.2, width * 1.3)
		root.CFrame = CFrame.new(0, -width * 0.45, 0)
	end

	-- Slight colour shift for the whole base, kept relative to each part's own colour.
	local shift = rng:NextNumber(-look.colorJitter, look.colorJitter)
	local hueShift = rng:NextNumber(-look.colorJitter, look.colorJitter) * 0.25
	local function shifted(color: Color3): Color3
		local h, s, v = color:ToHSV()
		return Color3.fromHSV((h + hueShift) % 1, s, math.clamp(v * (1 + shift), 0, 1))
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			if not item:GetAttribute("KeepColor") then
				item.Color = shifted(item.Color)
			end
			item.Anchored = true
			item.CanTouch = false
		elseif item:IsA("SurfaceAppearance") then
			local holder = item.Parent
			if holder and not holder:GetAttribute("KeepColor") then
				pcall(function()
					local appearance = item :: any
					appearance.Color = shifted(appearance.Color)
				end)
			end
		end
	end

	-- 2 to 6 crystal pieces, all one colour from the cave's palette (never linked to the drop).
	local weights = {}
	for i, entry in look.crystalPalette do
		weights[i] = entry.weight
	end
	local color = look.crystalPalette[pickWeighted(weights, rng)].color
	local count = rng:NextInteger(look.crystalCount[1], look.crystalCount[2])
	for _, socket in sockets(model, body, rng, count) do
		local piece = makeCrystal(pickWeighted(look.crystals, rng), rng)
		tint(piece, color, rng)
		local lean = CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.3, 0.3))
		piece:PivotTo(socket * lean * CFrame.new(0, -0.25, 0)) -- foot sunk a little into the rock
		piece:ScaleTo(between(rng, look.crystalScale))
		for _, item in piece:GetChildren() do
			item.Parent = model
		end
		piece:Destroy()
	end

	-- Size and depth: the node sinks into the wall or floor, at least `sinkShare` of its body's
	-- height (docs/gdd/04: "sunk at least half their depth into the surface"), so it bulges out
	-- of the rock instead of sitting on it. Floor nodes are smaller clusters.
	local onFloor = math.abs(frame.UpVector.Y) >= 0.6
	local scale = between(rng, look.scale) * (if onFloor then look.floorScale or 1 else 1)
	-- A base can ask to sit deeper (attribute ExtraDepth, studs), e.g. to hide a flat back plate.
	local extra = model:GetAttribute("ExtraDepth")
	model.WorldPivot = CFrame.identity
	model:ScaleTo(scale)
	-- The body's top along the surface normal (the model's +Y while it sits at the origin).
	local r = body.CFrame
	local halfUp = math.abs(r.RightVector.Y) * body.Size.X / 2
		+ math.abs(r.UpVector.Y) * body.Size.Y / 2
		+ math.abs(r.LookVector.Y) * body.Size.Z / 2
	local bodyTop = body.Position.Y + halfUp
	local depth = math.max(between(rng, look.depth) * scale, bodyTop * (look.sinkShare or 0))
		+ (if type(extra) == "number" then extra * scale else 0)
	local pivot = frame * CFrame.new(0, -depth, 0)
	model:PivotTo(pivot)
	return { model = model, body = body, pivot = pivot, scale = scale, tint = color }
end

-- The dark hollow a broken node leaves in the surface.
function NodeModels.hollow(look: Look, frame: CFrame, size: number): Model
	local model = Instance.new("Model")
	model.Name = "Hollow"
	local disc = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X; turn it to +Y
	local outer = part(
		model,
		"Part",
		Vector3.new(0.3, size * 1.1, size * 1.1),
		frame * CFrame.new(0, 0.05, 0) * disc,
		look.hollow:Lerp(look.rock, 0.35),
		look.rockMaterial
	)
	setShape(outer, Enum.PartType.Cylinder)
	local inner = part(
		model,
		"Part",
		Vector3.new(0.3, size * 0.75, size * 0.75),
		frame * CFrame.new(0, 0.12, 0) * disc,
		look.hollow,
		Enum.Material.Slate
	)
	setShape(inner, Enum.PartType.Cylinder)
	for _, child in model:GetChildren() do
		local p = child :: BasePart
		p.CanQuery = false
		p.CastShadow = false
	end
	return model
end

-- A frame on the surface: origin at `position`, +Y along `normal`, spun about it.
function NodeModels.surfaceFrame(position: Vector3, normal: Vector3, spin: number): CFrame
	local up = if normal.Magnitude > 0 then normal.Unit else Vector3.yAxis
	local helper = if math.abs(up.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local right = helper:Cross(up).Unit
	local back = right:Cross(up)
	return CFrame.fromMatrix(position, right, up, back) * CFrame.Angles(0, spin, 0)
end

return NodeModels
