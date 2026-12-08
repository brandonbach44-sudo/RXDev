--!strict
-- Puts each player's pickaxe in their hand. Built on the server so every player sees it.
-- Placeholder model, coloured by the equipped pickaxe (Config.Looks), until pickaxe art
-- arrives: a wooden handle with a leather grip, a collar, and a curved two-pointed head.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)

local CharacterService = {}

local PICKAXE_NAME = "Pickaxe"
local HANDLE_LENGTH = 3.6

local function piece(
	model: Model,
	name: string,
	class: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): BasePart
	local part = Instance.new(class) :: BasePart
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

-- Builds the pickaxe around `grip` (the CFrame of the fist): the handle runs along -Z from
-- the fist, the head crosses it along Y, so the lower point strikes on a downward swing.
local function build(lookId: string, grip: CFrame): (Model, BasePart)
	local look = Config.Looks.pickaxe(lookId)
	local model = Instance.new("Model")
	model.Name = PICKAXE_NAME

	local handle =
		piece(model, "Handle", "Part", Vector3.new(0.32, 0.32, HANDLE_LENGTH), look.handle, Enum.Material.Wood)
	handle.CFrame = grip * CFrame.new(0, 0, -HANDLE_LENGTH / 2 + 0.6)
	local wrap =
		piece(model, "Grip", "Part", Vector3.new(0.4, 0.4, 0.9), Color3.fromRGB(70, 44, 30), Enum.Material.Fabric)
	wrap.CFrame = grip * CFrame.new(0, 0, 0.1)
	local pommel = piece(model, "Pommel", "Part", Vector3.new(0.46, 0.46, 0.2), look.head, look.headMaterial)
	pommel.CFrame = grip * CFrame.new(0, 0, 0.6)

	local top = grip * CFrame.new(0, 0, -HANDLE_LENGTH + 0.75) -- where the head sits
	local collar = piece(model, "Collar", "Part", Vector3.new(0.6, 0.75, 0.6), look.head, look.headMaterial)
	collar.CFrame = top
	-- Two points, each curving back toward the hand: a straight arm, then a tapered tip.
	for _, side in { 1, -1 } do
		local arm = piece(model, "Arm", "Part", Vector3.new(0.42, 1.0, 0.45), look.head, look.headMaterial)
		arm.CFrame = top * CFrame.Angles(math.rad(10) * side, 0, 0) * CFrame.new(0, side * 0.8, 0)
		local tip = piece(model, "Tip", "WedgePart", Vector3.new(0.36, 0.95, 0.4), look.head, look.headMaterial)
		-- A wedge narrows toward its -Z top edge; turn it so it narrows outward, then bend it back.
		tip.CFrame = arm.CFrame
			* CFrame.new(0, side * 0.9, 0.06)
			* CFrame.Angles(math.rad(14) * side, 0, 0)
			* CFrame.Angles(if side > 0 then math.rad(-90) else math.rad(90), 0, 0)
	end

	local root = handle
	for _, part in model:GetChildren() do
		if part ~= root and part:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = root, part
			weld.Parent = part
		end
	end
	model.PrimaryPart = root
	return model, root
end

local function equip(player: Player, character: Model)
	local hand = character:WaitForChild("RightHand", 10) or character:FindFirstChild("Right Arm")
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local old = character:FindFirstChild(PICKAXE_NAME)
	if old then
		old:Destroy()
	end
	local profile = DataService.get(player)
	local equipped = if profile then profile.pickaxes.equipped else Config.Pickaxes.starting
	-- The fist is at the bottom of the hand.
	local grip = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.3, 0)
	local model, root = build(equipped, grip)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hand, root
	weld.Parent = root
	model.Parent = character
end

-- Rebuilds a player's pickaxe, e.g. after they equip another (milestone 3).
function CharacterService.refresh(player: Player)
	if player.Character then
		task.spawn(equip, player, player.Character)
	end
end

function CharacterService.start()
	local function watch(player: Player)
		if player.Character then
			task.spawn(equip, player, player.Character)
		end
		player.CharacterAdded:Connect(function(character)
			equip(player, character)
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	-- The profile can load after the character spawns; rebuild with the real pickaxe then.
	DataService.onLoaded(CharacterService.refresh)
end

return CharacterService
