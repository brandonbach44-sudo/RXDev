--!strict
-- The pickaxe in the player's hand and the swing. One of 3 swings plays in turn (SWING);
-- when the pickaxe lands, the hit goes to the server and the rock reacts at once (HIT_ROCK).
--
-- The swing moves the shoulder joint on this device only, so for now other players see you
-- stand still while you mine. A real animation replaces it when final art arrives.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local State = require(script.Parent.State)
local SoundController = require(script.Parent.SoundController)
local RockController = require(script.Parent.RockController)

local MiningController = {}

local player = Players.LocalPlayer

-- Wind-up angle (radians forward-up) and sideways tilt for each of the 3 swings.
local SWINGS = {
	{ raise = 2.6, tilt = 0.0 },
	{ raise = 2.2, tilt = 0.5 },
	{ raise = 2.4, tilt = -0.4 },
}
local WIND_UP_SHARE = 0.45 -- of the swing time; the hit lands at the end of the strike
local STRIKE_SHARE = 0.2

local lastSwing = -math.huge
local swingIndex = 0
local shoulder: Motor6D? = nil
local shoulderC0 = CFrame.identity
local bagWarned = false

local function makePickaxe(hand: BasePart)
	local old = hand.Parent and hand.Parent:FindFirstChild("PlaceholderPickaxe")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "PlaceholderPickaxe"

	local function piece(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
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

	local handle = piece("Handle", Vector3.new(0.3, 0.3, 3.2), Color3.fromRGB(120, 80, 45), Enum.Material.Wood)
	local head = piece("Head", Vector3.new(0.35, 2.6, 0.45), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
	-- The handle points forward out of the fist; the head sits across its far end.
	handle.CFrame = hand.CFrame * CFrame.new(0, -0.15, -1.3)
	head.CFrame = handle.CFrame * CFrame.new(0, 0, -1.5)
	local grip = Instance.new("WeldConstraint")
	grip.Part0, grip.Part1 = hand, handle
	grip.Parent = handle
	local join = Instance.new("WeldConstraint")
	join.Part0, join.Part1 = handle, head
	join.Parent = head
	model.Parent = hand.Parent
end

local function onCharacter(character: Model)
	shoulder = nil
	local hand = character:WaitForChild("RightHand", 5) or character:WaitForChild("Right Arm", 5)
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local arm = character:FindFirstChild("RightUpperArm")
	local joint = if arm then arm:FindFirstChild("RightShoulder") else nil
	if not joint then
		local torso = character:FindFirstChild("Torso")
		joint = torso and torso:FindFirstChild("Right Shoulder")
	end
	if joint and joint:IsA("Motor6D") then
		shoulder = joint
		shoulderC0 = joint.C0
	end
	makePickaxe(hand)
end

local function playSwing(seconds: number, onImpact: () -> ())
	swingIndex = swingIndex % #SWINGS + 1
	local swing = SWINGS[swingIndex]
	SoundController.play("SWING", { pitch = 1 + (swingIndex - 2) * 0.05 })
	local joint = shoulder
	if not joint then
		task.delay(seconds * (WIND_UP_SHARE + STRIKE_SHARE), onImpact)
		return
	end
	local up = shoulderC0 * CFrame.Angles(swing.raise, 0, swing.tilt)
	local down = shoulderC0 * CFrame.Angles(-0.3, 0, swing.tilt * 0.3)
	local windUp = TweenService:Create(
		joint,
		TweenInfo.new(seconds * WIND_UP_SHARE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ C0 = up }
	)
	local strike = TweenService:Create(
		joint,
		TweenInfo.new(seconds * STRIKE_SHARE, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ C0 = down }
	)
	local recover = TweenService:Create(
		joint,
		TweenInfo.new(seconds * (1 - WIND_UP_SHARE - STRIKE_SHARE), Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ C0 = shoulderC0 }
	)
	windUp.Completed:Once(function()
		strike:Play()
	end)
	strike.Completed:Once(function()
		onImpact()
		recover:Play()
	end)
	windUp:Play()
end

-- True while a swing is still playing.
function MiningController.busy(): boolean
	return os.clock() - lastSwing < State.swingSeconds()
end

-- Swings at a rock if a swing is ready. The caller has already walked into range.
function MiningController.swingAt(rock: RockController.Rock): boolean
	if MiningController.busy() then
		return false
	end
	if State.isFull() then
		if not bagWarned then
			bagWarned = true
			MiningController.onBagFull()
		end
		return false
	end
	bagWarned = false
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	lastSwing = os.clock()
	-- Face the rock.
	local look = Vector3.new(rock.position.X, root.Position.Y, rock.position.Z)
	if (look - root.Position).Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(root.Position, look)
	end
	local id = rock.id
	playSwing(State.swingSeconds(), function()
		if RockController.rocks[id] then
			Net.send("HitNode", id)
			RockController.hitEffect(id, root.Position)
		end
	end)
	return true
end

function MiningController.inRange(rock: RockController.Rock): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- A little inside the server's limit, so the hit is never refused for range.
	return root ~= nil and (root.Position - rock.position).Magnitude <= Config.Economy.hitRangeStuds - 2
end

-- Replaced by the HUD to play BAG_FULL; called once each time a full bag stops a swing.
function MiningController.onBagFull() end

function MiningController.start()
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	State.changed:Connect(function(what)
		if what == "bag" and not State.isFull() then
			bagWarned = false
		end
	end)
end

return MiningController
