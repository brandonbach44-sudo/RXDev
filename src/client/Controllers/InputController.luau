--!strict
-- Hold to mine, on every device. Press and hold on a rock (mouse button or finger): the
-- character walks to it and swings until it breaks, then moves on to the nearest rock while
-- you keep holding. Holding on empty ground near rocks mines the nearest one.
-- On touch screens a quick tap on the ground walks there.
-- Auto-Swing (once bought and switched on): while you are not holding, keep swinging at the
-- nearest rock within reach. It never walks; where to stand is still your choice.
-- Auto-Miner (once bought and switched on): while you are not holding, walk to a rock chosen by
-- the mode and mine it, at 70% swing speed (docs/gdd/04-mining-gameplay.md):
--   Nearest: the closest rock. Sparkle First: sparkle rocks before plain ones.
--   Stay Here: only rocks within 20 studs of where it was switched on.
-- It walks a PathfindingService route around walls and props (straight at the rock when there
-- is no route); a walk that stops moving for 2.5 s leaves that rock alone for 20 s.
-- Holding to mine always takes over; letting go hands back to the Auto-Miner.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RockController = require(script.Parent.RockController)
local MiningController = require(script.Parent.MiningController)
local State = require(script.Parent.State)
local Controls = require(script.Parent.Controls)

local InputController = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local TAP_SECONDS = 0.25
local TAP_MOVE_PIXELS = 12
local AUTO_TARGET_STUDS = 40 -- how far holding on empty ground looks for a rock
local MOVE_REFRESH_SECONDS = 0.3

local autoSwing = false
local autoMiner: string? = nil -- the Auto-Miner's mode while it runs
local stayAt: Vector3? = nil -- Stay Here's centre
local MINER_SEARCH_STUDS = 90 -- how far the Auto-Miner looks for rocks
local MINER_STALL_SECONDS = 2.5 -- has not moved in this long while walking: it is stuck
local MINER_SKIP_SECONDS = 20 -- a rock it could not reach is left alone this long
local WAYPOINT_REACHED_STUDS = 3
local unreachable: { [number]: number } = {} -- rock id -> when the Auto-Miner may try it again
local stall = { rockId = -1, at = Vector3.zero, since = 0 }
-- The Auto-Miner's route to its rock, worked out by PathfindingService around walls and props.
type Route = { rockId: number, computing: boolean, failed: boolean, waypoints: { PathWaypoint }, index: number }
local route: Route? = nil
local walkTo: (Humanoid, BasePart, RockController.Rock) -> ()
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

-- A hidden pocket's cracked wall under the pointer, if it is still closed for us.
local function pocketUnderPointer(): BasePart?
	local result = castAt(pointer)
	local part = result and result.Instance
	if part and part:IsA("BasePart") and part.Name == "Wall" and part:GetAttribute("Pocket") and part.CanCollide then
		return part
	end
	return nil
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

-- The rock the Auto-Miner goes for next.
local function minerTarget(root: BasePart): RockController.Rock?
	if target and RockController.rocks[target.id] and (unreachable[target.id] or 0) <= os.clock() then
		return target -- finish the rock it started
	end
	local best, bestScore = nil, math.huge
	local now = os.clock()
	for id, rock in RockController.rocks do
		local distance = (rock.position - root.Position).Magnitude
		-- It cannot chase running Mimics.
		if distance > MINER_SEARCH_STUDS or (unreachable[id] or 0) > now or rock.mimic then
			continue
		end
		if
			autoMiner == "StayHere"
			and stayAt
			and (rock.position - stayAt).Magnitude > Config.Economy.autoMiner.stayStuds
		then
			continue
		end
		local score = distance
		if autoMiner == "SparkleFirst" and not rock.sparkle then
			score += MINER_SEARCH_STUDS * 2 -- any sparkle rock in range comes first
		end
		-- Glimmer Chaser: glimmers come before anything else while they last.
		if rock.glimmerUntil and rock.glimmerUntil > now and State.stats.keys and State.stats.keys.GlimmerChaser then
			score -= MINER_SEARCH_STUDS * 4
		end
		if score < bestScore then
			best, bestScore = rock, score
		end
	end
	return best
end

local function giveUp(rock: RockController.Rock)
	unreachable[rock.id] = os.clock() + MINER_SKIP_SECONDS
	route = nil
	stall.rockId = -1
	target = nil
end

-- Starts working out a route to `rock` (ComputeAsync yields, so it runs on its own thread).
local function planRoute(root: BasePart, rock: RockController.Rock)
	local stand = RockController.standPoint(rock, root.Position)
	local goal = Vector3.new(stand.X, root.Position.Y, stand.Z)
	local plan: Route = { rockId = rock.id, computing = true, failed = false, waypoints = {}, index = 2 }
	route = plan
	task.spawn(function()
		local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
		local ok = pcall(function()
			path:ComputeAsync(root.Position, goal)
		end)
		if route ~= plan then
			return -- the Auto-Miner moved on meanwhile
		end
		plan.computing = false
		if ok and path.Status == Enum.PathStatus.Success then
			plan.waypoints = path:GetWaypoints()
		else
			plan.failed = true
		end
	end)
end

-- Walks the route to `rock`, one waypoint at a time, or straight at it when there is no route.
-- A walk that stops moving leaves the rock alone for a while, so the Auto-Miner never stands
-- still.
walkTo = function(humanoid: Humanoid, root: BasePart, rock: RockController.Rock)
	local now = os.clock()
	if not route or route.rockId ~= rock.id then
		planRoute(root, rock)
		stall.rockId, stall.at, stall.since = rock.id, root.Position, now
	end
	local plan = route :: Route
	if plan.computing then
		return
	end
	if (root.Position - stall.at).Magnitude > 1 then
		stall.at, stall.since = root.Position, now
	elseif now - stall.since > MINER_STALL_SECONDS then
		humanoid.Jump = true
		giveUp(rock)
		return
	end
	-- No route (e.g. standing on a prop, off the walkable floor): walk straight at the rock and
	-- let the stall check decide.
	local waypoint = if plan.failed then nil else plan.waypoints[plan.index]
	while
		waypoint and ((waypoint.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude < WAYPOINT_REACHED_STUDS
	do
		plan.index += 1
		waypoint = plan.waypoints[plan.index]
	end
	local goal = if waypoint then waypoint.Position else RockController.standPoint(rock, root.Position)
	if waypoint and waypoint.Action == Enum.PathWaypointAction.Jump then
		humanoid.Jump = true
	end
	if now - lastMoveOrder > MOVE_REFRESH_SECONDS then
		lastMoveOrder = now
		walkingToRock = true
		humanoid:MoveTo(goal)
	end
end

local function minerStep()
	local humanoid, root = humanoidAndRoot()
	if not (humanoid and root) or State.isFull() then
		return
	end
	local rock = minerTarget(root)
	target = rock
	if not rock then
		return
	end
	if MiningController.inRange(rock) then
		stopWalking()
		route = nil
		MiningController.swingAt(rock)
		return
	end
	walkTo(humanoid, root, rock)
end

local function step()
	if not holding then
		if autoMiner then
			minerStep()
		elseif autoSwing then
			autoStep()
		end
		return
	end
	local hit = castAt(pointer)
	local wall = if hit and not RockController.fromPart(hit.Instance) then pocketUnderPointer() else nil
	if wall then
		target = nil
		if MiningController.inPocketRange(wall) then
			stopWalking()
			MiningController.swingAtPocket(wall)
			return
		end
		local humanoid, root = humanoidAndRoot()
		if humanoid and root and os.clock() - lastMoveOrder > MOVE_REFRESH_SECONDS then
			lastMoveOrder = os.clock()
			walkingToRock = true
			local toward = (root.Position - wall.Position) * Vector3.new(1, 0, 1)
			humanoid:MoveTo(
				wall.Position + (if toward.Magnitude > 0 then toward.Unit else Vector3.zero) * (wall.Size.Z / 2 + 4)
			)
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

-- Starts the Auto-Miner in `mode`, or stops it with nil. The server already agreed.
function InputController.setAutoMiner(mode: string?)
	autoMiner = mode
	target = nil
	route = nil
	MiningController.setSpeed(if mode then Config.Economy.autoMiner.swingSpeed else 1)
	local _, root = humanoidAndRoot()
	stayAt = if mode == "StayHere" and root then root.Position else nil
	if not mode then
		stopWalking()
	end
end

-- Hold E (keyboard) or R2 (gamepad): mine the rock under the cursor, or the nearest one.
local function keyMineBegan()
	if holding then
		return
	end
	holding = true
	holdInput = nil
	local viewport = camera.ViewportSize
	pointer = if Controls.gamepad() then viewport / 2 else UserInputService:GetMouseLocation()
	holdStart = os.clock()
	holdStartPointer = pointer
	target = nil
	step()
end

local function keyMineEnded()
	if holding and holdInput == nil then
		holding = false
		stopWalking()
		target = nil
	end
end

function InputController.start()
	Controls.onHold("mine", keyMineBegan, keyMineEnded)
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputChanged:Connect(onChanged)
	UserInputService.InputEnded:Connect(onEnded)
	RunService.Heartbeat:Connect(step)
end

return InputController
