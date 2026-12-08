--!strict
-- Builds node models for any cave. A node is set into a wall or floor: its model is made in a
-- frame whose origin is the surface point and whose +Y points out of the surface.
--
-- Which model a cave uses comes from Config.Looks.nodes. A model authored in Studio at
-- ReplicatedStorage.NodeModels.<name> wins (same convention: pivot on the surface, +Y out,
-- one part named "Body"); otherwise a placeholder builder below makes it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

type Look = typeof(Config.Looks.node(1))
type Builder = (look: Look, rng: Random) -> (Model, BasePart)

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

-- A random direction on the outer half of a ball (y >= minY).
local function outward(rng: Random, minY: number): Vector3
	for _ = 1, 20 do
		local v = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(minY, 1), rng:NextNumber(-1, 1))
		if v.Magnitude > 0.2 and v.Magnitude <= 1 then
			return v.Unit
		end
	end
	return Vector3.yAxis
end

local builders: { [string]: Builder } = {}

-- A lumpy stone outcrop bulging out of the surface, flecked with ore.
function builders.Outcrop(look: Look, rng: Random): (Model, BasePart)
	local model = Instance.new("Model")
	local size = rng:NextNumber(2.8, 3.4)
	local radius = size / 2
	local center = Vector3.new(0, radius * 0.45, 0) -- a little over half of it stands proud
	local body = part(model, "Part", Vector3.one * size, CFrame.new(center), look.rock, look.rockMaterial)
	setShape(body, Enum.PartType.Ball)
	body.Name = "Body"
	body.CanCollide = true
	for _ = 1, rng:NextInteger(2, 3) do
		local lump = size * rng:NextNumber(0.5, 0.7)
		local dir = outward(rng, -0.1) * Vector3.new(1, 0.4, 1)
		local p = part(
			model,
			"Part",
			Vector3.one * lump,
			CFrame.new(center + dir * radius * 0.7),
			look.rock:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.12)),
			look.rockMaterial
		)
		setShape(p, Enum.PartType.Ball)
	end
	for _ = 1, rng:NextInteger(3, 5) do
		local dir = outward(rng, 0.15)
		local s = rng:NextNumber(0.35, 0.6)
		part(
			model,
			"Part",
			Vector3.new(s, s * rng:NextNumber(0.6, 1), s),
			CFrame.new(center + dir * radius * 0.93)
				* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)),
			look.ore,
			Enum.Material.Metal
		)
	end
	return model, body
end

-- A low stone base with crystal points growing out of it.
function builders.CrystalCluster(look: Look, rng: Random): (Model, BasePart)
	local model = Instance.new("Model")
	local size = rng:NextNumber(2.4, 2.8)
	local center = Vector3.new(0, size * 0.15, 0)
	local body = part(model, "Part", Vector3.one * size, CFrame.new(center), look.rock, look.rockMaterial)
	setShape(body, Enum.PartType.Ball)
	body.Name = "Body"
	body.CanCollide = true
	local count = rng:NextInteger(4, 6)
	for i = 1, count do
		local length = if i == 1 then rng:NextNumber(2.6, 3.2) else rng:NextNumber(1.3, 2.4)
		local width = length * rng:NextNumber(0.24, 0.32)
		local spread = if i == 1 then 0 else rng:NextNumber(0.25, 0.65)
		local turn = (i / count) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local base = CFrame.new(
			center + Vector3.new(math.cos(turn), 0, math.sin(turn)) * size * 0.18 * (if i == 1 then 0 else 1)
		) * CFrame.Angles(0, -turn, 0) * CFrame.Angles(0, 0, -spread)
		local shaft = part(
			model,
			"Part",
			Vector3.new(width, length, width),
			base * CFrame.new(0, length / 2 + size * 0.2, 0),
			look.crystal,
			Enum.Material.Glass
		)
		shaft.Transparency = 0.15
		shaft.Reflectance = 0.15
		-- A pointed cap: two wedges back to back make a ridge.
		local capHeight = width * 1.1
		for _, flip in { 0, math.pi } do
			local cap = part(
				model,
				"WedgePart",
				Vector3.new(width, capHeight, width / 2),
				shaft.CFrame
					* CFrame.new(0, length / 2 + capHeight / 2, 0)
					* CFrame.Angles(0, flip, 0)
					* CFrame.new(0, 0, -width / 4),
				look.crystal,
				Enum.Material.Glass
			)
			cap.Transparency = 0.15
		end
	end
	return model, body
end

-- Builds the named model at `frame` (surface point, +Y out of the surface).
function NodeModels.build(name: string, look: Look, rng: Random, frame: CFrame): (Model, BasePart)
	local folder = ReplicatedStorage:FindFirstChild("NodeModels")
	local authored = folder and folder:FindFirstChild(name)
	local model, body
	if authored and authored:IsA("Model") then
		model = authored:Clone()
		local found = model:FindFirstChild("Body", true)
		body = if found and found:IsA("BasePart")
			then found
			else model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		model:PivotTo(CFrame.identity)
	else
		local builder = builders[name] or builders.Outcrop
		model, body = builder(look, rng)
	end
	model.WorldPivot = CFrame.identity
	model:PivotTo(frame)
	return model, body :: BasePart
end

-- Picks a model name for a cave by weight; seeded per node so it never changes for that node.
function NodeModels.pick(look: Look, rng: Random): string
	local total = 0
	for _, weight in look.models do
		total += weight
	end
	local roll = rng:NextNumber(0, total)
	local names = {}
	for name in look.models do
		table.insert(names, name)
	end
	table.sort(names) -- stable order so the same seed picks the same model
	for _, name in names do
		roll -= look.models[name]
		if roll <= 0 then
			return name
		end
	end
	return names[1]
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
