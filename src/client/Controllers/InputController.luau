--!strict
-- Hold to mine, on every device. Press and hold on a rock (mouse button or finger): the
-- character walks to it and swings until it breaks, then moves on to the nearest rock while
-- you keep holding. Holding on empty ground near rocks mines the nearest one.
-- On touch screens a quick tap on the ground walks there.
-- Auto-Swing (once bought and switched on): while you are not holding, keep swinging at the
-- nearest rock within reach. It never walks; where to stand is still your choice.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RockController = require(script.Parent.RockController)
local MiningController = require(script.Parent.MiningController)

local InputController = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local TAP_SECONDS = 0.25
local TAP_MOVE_PIXELS = 12
local AUTO_TARGET_STUDS = 40 -- how far holding on empty ground looks for a rock
local MOVE_REFRESH_SECONDS = 0.3

local autoSwing = false
local holding = false
local holdInput: InputObject? = nil
local pointer = Vector2.zero
local holdStart = 0
local holdStartPointer = Vector2.zero
local target: RockController.Rock? = nil
local lastMoveOrder = 0
local walkingToRock = false

local function rayParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	return params
end

local function castAt(screen: Vector2): RaycastResult?
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	return workspace:Raycast(ray.Origin, ray.Direction * 500, rayParams())
end

local function humanoidAndRoot(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function stopWalking()
	local humanoid, root = humanoidAndRoot()
	if walkingToRock and humanoid and root then
		humanoid:MoveTo(root.Position)
	end
	walkingToRock = false
end

local function pickTarget(): RockController.Rock?
	local hit = castAt(pointer)
	local underPointer = hit and RockController.fromPart(hit.Instance)
	if underPointer then
		return underPointer
	end
	if target and RockController.rocks[target.id] then
		return target
	end
	local _, root = humanoidAndRoot()
	return root and RockController.nearest(root.Position, AUTO_TARGET_STUDS)
end

local function autoStep()
	local _, root = humanoidAndRoot()
	if not root or MiningController.busy() then
		return
	end
	local rock = RockController.nearest(root.Position, Config.Economy.hitRangeStuds)
	if rock and MiningController.inRange(rock) then
		MiningController.swingAt(rock)
	end
end

local function step()
	if not holding then
		if autoSwing then
			autoStep()
		end
		return
	end
	target = pickTarget()
	local rock = target
	if not rock then
		return
	end
	if MiningController.inRange(rock) then
		stopWalking()
		MiningController.swingAt(rock)
		return
	end
	local humanoid, root = humanoidAndRoot()
	if humanoid and root and os.clock() - lastMoveOrder > MOVE_REFRESH_SECONDS then
		lastMoveOrder = os.clock()
		walkingToRock = true
		humanoid:MoveTo(RockController.standPoint(rock, root.Position))
	end
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function onBegan(input: InputObject, processed: boolean)
	if processed or holding or not isPress(input) then
		return
	end
	holding = true
	holdInput = input
	pointer = Vector2.new(input.Position.X, input.Position.Y)
	holdStart = os.clock()
	holdStartPointer = pointer
	target = nil
	-- Only start mining if the press is on a rock or a rock is close by.
	step()
end

local function onChanged(input: InputObject)
	if
		input == holdInput
		or (
			input.UserInputType == Enum.UserInputType.MouseMovement
			and holdInput
			and holdInput.UserInputType == Enum.UserInputType.MouseButton1
		)
	then
		pointer = Vector2.new(input.Position.X, input.Position.Y)
	end
end

local function onEnded(input: InputObject)
	if input ~= holdInput then
		return
	end
	holding = false
	holdInput = nil
	stopWalking()
	-- A quick tap on the ground walks there (touch screens; PC players walk with the keys).
	local quick = os.clock() - holdStart < TAP_SECONDS and (pointer - holdStartPointer).Magnitude < TAP_MOVE_PIXELS
	if quick and input.UserInputType == Enum.UserInputType.Touch then
		local hit = castAt(pointer)
		local humanoid = humanoidAndRoot()
		if hit and humanoid and not RockController.fromPart(hit.Instance) then
			humanoid:MoveTo(hit.Position)
		end
	end
	target = nil
end

function InputController.setAutoSwing(on: boolean)
	autoSwing = on
end

function InputController.start()
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputChanged:Connect(onChanged)
	UserInputService.InputEnded:Connect(onEnded)
	RunService.Heartbeat:Connect(step)
end

return InputController
