--!strict
-- How things look: per-cave node models and colours, and pickaxe colours. Visual only; no
-- balance numbers live here. A new cave needs its map (with NodeSpawns, docs/gdd/04) and an
-- entry in `nodes` naming its node models.
--
-- Node models: each name is either a model authored in Studio under
-- ReplicatedStorage.NodeModels.<name> (final art), or one of the placeholder builders in
-- the client's NodeModels module ("Outcrop", "CrystalCluster"). Weights pick between them;
-- the pick is cosmetic and never hints at what a node holds.

export type NodeLook = {
	models: { [string]: number }, -- model name -> weight
	rock: Color3, -- the outcrop's stone
	rockMaterial: Enum.Material,
	ore: Color3, -- flecks of ore in outcrops
	crystal: Color3, -- crystal cluster points
	hollow: Color3, -- the dark hollow a broken node leaves
}

export type PickaxeLook = {
	handle: Color3,
	head: Color3,
	headMaterial: Enum.Material,
	hitSparks: Color3, -- docs/gdd/03: chips and sparks coloured by the pickaxe's material
}

local nodes: { [number]: NodeLook } = {
	[1] = { -- Sunlit Quarry: warm sandstone outcrops with copper flecks, a few quartz clusters
		models = { Outcrop = 3, CrystalCluster = 1 },
		rock = Color3.fromRGB(170, 142, 112),
		rockMaterial = Enum.Material.Rock,
		ore = Color3.fromRGB(196, 120, 64),
		crystal = Color3.fromRGB(235, 225, 255),
		hollow = Color3.fromRGB(42, 34, 28),
	},
}

local defaultNode: NodeLook = {
	models = { Outcrop = 1 },
	rock = Color3.fromRGB(120, 112, 104),
	rockMaterial = Enum.Material.Slate,
	ore = Color3.fromRGB(180, 180, 190),
	crystal = Color3.fromRGB(200, 220, 255),
	hollow = Color3.fromRGB(30, 28, 26),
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
