--!strict
-- Which cave and layer the player is standing in, from the same Area boxes the server's gate
-- check uses (workspace.World.Caves.Cave<N>[.Layer<L>].Area). nil in Gem Plaza, a Vault or a
-- corridor without an Area. With streaming on, only nearby Areas are loaded, which is enough.
local Players = game:GetService("Players")

local Where = {}

local player = Players.LocalPlayer

local function contains(part: BasePart, position: Vector3): boolean
	local localPos = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(localPos.X) <= half.X and math.abs(localPos.Y) <= half.Y and math.abs(localPos.Z) <= half.Z
end

-- (cave, layer) the player is in, or nil.
function Where.now(): (number?, number?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local world = workspace:FindFirstChild("World")
	local caves = world and world:FindFirstChild("Caves")
	if not (root and caves) then
		return nil, nil
	end
	for _, caveFolder in caves:GetChildren() do
		local cave = tonumber(string.match(caveFolder.Name, "^Cave(%d+)$"))
		if cave then
			for _, area in caveFolder:GetDescendants() do
				if area.Name == "Area" and area:IsA("BasePart") and contains(area, root.Position) then
					local parent = area.Parent
					local layer = parent and tonumber(string.match(parent.Name, "^Layer(%d+)$")) or 1
					return cave, layer
				end
			end
		end
	end
	return nil, nil
end

return Where
