--!strict
-- Puts each player's pickaxe in their hand. Built on the server so every player sees it.
-- Placeholder model until pickaxe art arrives (milestone 3 swaps it by equipped pickaxe).
local Players = game:GetService("Players")

local CharacterService = {}

local PICKAXE_NAME = "Pickaxe"

local function piece(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Parent = model
	return part
end

local function equip(character: Model)
	local hand = character:WaitForChild("RightHand", 10) or character:FindFirstChild("Right Arm")
	if not (hand and hand:IsA("BasePart")) or character:FindFirstChild(PICKAXE_NAME) then
		return
	end
	local model = Instance.new("Model")
	model.Name = PICKAXE_NAME
	local handle = piece(model, "Handle", Vector3.new(0.3, 0.3, 3.2), Color3.fromRGB(120, 80, 45), Enum.Material.Wood)
	local head = piece(model, "Head", Vector3.new(0.35, 2.6, 0.45), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
	-- The handle points forward out of the fist; the head sits across its far end.
	handle.CFrame = hand.CFrame * CFrame.new(0, -0.15, -1.3)
	head.CFrame = handle.CFrame * CFrame.new(0, 0, -1.5)
	local grip = Instance.new("WeldConstraint")
	grip.Part0, grip.Part1 = hand, handle
	grip.Parent = handle
	local join = Instance.new("WeldConstraint")
	join.Part0, join.Part1 = handle, head
	join.Parent = head
	model.Parent = character
end

function CharacterService.start()
	local function watch(player: Player)
		if player.Character then
			task.spawn(equip, player.Character)
		end
		player.CharacterAdded:Connect(equip)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
end

return CharacterService
