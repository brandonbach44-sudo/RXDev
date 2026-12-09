--!strict
-- How things look: per-cave node models and colours, and pickaxe colours. Visual only; no
-- balance numbers live here. A new cave needs its map (with NodeSpawns, docs/gdd/04) and an
-- entry in `nodes`.
--
-- Nodes are assembled on the client (NodeModels): a rock base picked from `bases`, plus 2-6
-- crystal pieces picked from `crystals`, tinted by a colour from `crystalPalette`. Each name is
-- either a model authored in Studio under ReplicatedStorage.NodeModels.Bases/<name> or
-- .Crystals/<name> (final art), or a placeholder builder in NodeModels (bases "Boulder",
-- "Slab", "Mound"; crystals "Shard", "Spire"). A name with no model in Studio and no builder
-- falls back to the Shard placeholder.
--
-- Everything here is cosmetic and picked from the node's id, never from what it holds: the
-- server rolls the gem when the node breaks, and the crystal palette is the cave's own, not
-- gem tier colours. Sparkle rocks are the only visual hint (docs/gdd/04).

export type Tint = { color: Color3, weight: number }

export type NodeLook = {
	bases: { [string]: number }, -- rock base name -> weight
	crystals: { [string]: number }, -- crystal piece name -> weight
	crystalPalette: { Tint }, -- the cave's crystal colours; one is picked per node
	crystalCount: { number }, -- { min, max } pieces per node
	crystalScale: { number }, -- { min, max } size of each piece
	scale: { number }, -- { min, max } size of the whole node
	depth: { number }, -- { min, max } studs the node sinks into the surface (before scale)
	sinkShare: number?, -- at least this share of the body's height sinks into the surface
	floorScale: number?, -- floor nodes (rare, against walls) are drawn this much smaller
	colorJitter: number, -- per-node brightness shift, as a fraction
	rock: Color3, -- the cave's stone: placeholder bases, and the tint for imported grey bases
	rockMaterial: Enum.Material,
	hollow: Color3, -- the dark hollow a broken node leaves
	sparkle: Color3, -- chips seen when someone else hits a sparkle node
}

export type PickaxeLook = {
	handle: Color3,
	head: Color3,
	headMaterial: Enum.Material,
	hitSparks: Color3, -- docs/gdd/03: chips and sparks coloured by the pickaxe's material
}

local nodes: { [number]: NodeLook } = {
	[1] = { -- Sunlit Quarry: warm sandstone with pale quartz and warm amber crystals
		bases = { Boulder = 3, Slab = 2, Mound = 2 },
		crystals = { -- art/concepts/crystal_a-f, built in Studio under NodeModels.Crystals
			crystal_a = 3, -- pointed hexagonal shard
			crystal_b = 2, -- chunky, blunt slanted tip
			crystal_c = 1, -- double-terminated, tilted
			crystal_d = 1, -- two shards on a stone base
			crystal_e = 2, -- chipped tip, cracked face
			crystal_f = 2, -- small squat nub
		},
		crystalPalette = {
			{ color = Color3.fromRGB(236, 232, 244), weight = 3 }, -- clear quartz
			{ color = Color3.fromRGB(244, 226, 214), weight = 2 }, -- rose-tinged quartz
			{ color = Color3.fromRGB(224, 220, 206), weight = 2 }, -- milky quartz
			{ color = Color3.fromRGB(242, 178, 82), weight = 2 }, -- amber
			{ color = Color3.fromRGB(214, 138, 60), weight = 1 }, -- dark amber
			{ color = Color3.fromRGB(250, 206, 120), weight = 1 }, -- honey
		},
		crystalCount = { 2, 6 },
		crystalScale = { 0.55, 1.1 },
		scale = { 0.8, 1.2 },
		depth = { 0.1, 0.5 },
		sinkShare = 0.5,
		floorScale = 0.7,
		colorJitter = 0.08,
		rock = Color3.fromRGB(170, 142, 112),
		rockMaterial = Enum.Material.Rock,
		hollow = Color3.fromRGB(42, 34, 28),
		sparkle = Color3.fromRGB(235, 225, 255),
	},
}

local defaultNode: NodeLook = {
	bases = { Boulder = 1 },
	crystals = { Shard = 1 },
	crystalPalette = { { color = Color3.fromRGB(220, 228, 240), weight = 1 } },
	crystalCount = { 2, 6 },
	crystalScale = { 0.55, 1.1 },
	scale = { 0.8, 1.2 },
	depth = { 0.1, 0.5 },
	sinkShare = 0.5,
	floorScale = 0.7,
	colorJitter = 0.08,
	rock = Color3.fromRGB(120, 112, 104),
	rockMaterial = Enum.Material.Slate,
	hollow = Color3.fromRGB(30, 28, 26),
	sparkle = Color3.fromRGB(200, 220, 255),
}

local pickaxes: { [string]: PickaxeLook } = {
	Wooden = {
		handle = Color3.fromRGB(150, 104, 60),
		head = Color3.fromRGB(120, 84, 50),
		headMaterial = Enum.Material.Wood,
		hitSparks = Color3.fromRGB(214, 170, 110), -- wood splinters
	},
	Stone = {
		handle = Color3.fromRGB(140, 96, 56),
		head = Color3.fromRGB(128, 128, 132),
		headMaterial = Enum.Material.Slate,
		hitSparks = Color3.fromRGB(200, 196, 188), -- stone dust
	},
}

local defaultPickaxe: PickaxeLook = {
	handle = Color3.fromRGB(110, 76, 46),
	head = Color3.fromRGB(170, 172, 180),
	headMaterial = Enum.Material.Metal,
	hitSparks = Color3.fromRGB(255, 220, 140), -- metal sparks
}

return {
	nodes = nodes,
	pickaxes = pickaxes,
	node = function(caveId: number): NodeLook
		return nodes[caveId] or defaultNode
	end,
	pickaxe = function(id: string): PickaxeLook
		return pickaxes[id] or defaultPickaxe
	end,
}
