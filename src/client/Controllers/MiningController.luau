--!strict
-- Your swing. One of 3 swings plays in turn (SWING); when the pickaxe lands, the hit goes to
-- the server and the rock reacts at once (HIT_ROCK). The server relays accepted hits to
-- nearby players, whose OthersController plays the same swing on your character.
-- The pickaxe itself is welded on by the server (CharacterService), so everyone sees it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local State = require(script.Parent.State)
local SoundController = require(script.Parent.SoundController)
local RockController = require(script.Parent.RockController)
local Swing = require(script.Parent.Swing)

local MiningController = {}

local player = Players.LocalPlayer

local lastSwing = -math.huge
local bagWarned = false
local speedScale = 1 -- the Auto-Miner swings at 70% speed
local holdStart = 0 -- when the current run of back-to-back swings began (Hold Steady)

-- Seconds per swing right now (slower while the Auto-Miner runs, faster as Hold Steady ramps up),
-- matching the server's check.
function MiningController.swingSeconds(): number
	local base = State.swingSeconds() / speedScale
	local ramp = Config.Perks.holdRamp(State.stats.holdSteady or 0, os.clock() - holdStart)
	return base / (1 + ramp)
end

function MiningController.setSpeed(scale: number)
	speedScale = scale
end

-- True while a swing is still playing.
function MiningController.busy(): boolean
	return os.clock() - lastSwing < MiningController.swingSeconds()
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
	local now = os.clock()
	if now - lastSwing > State.swingSeconds() / speedScale * Config.Perks.holdSteadyGapSwings then
		holdStart = now
	end
	lastSwing = now
	-- Face the rock.
	local look = Vector3.new(rock.position.X, root.Position.Y, rock.position.Z)
	if (look - root.Position).Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(root.Position, look)
	end
	local id = rock.id
	local index = Swing.play(character :: Model, MiningController.swingSeconds(), function()
		if RockController.rocks[id] then
			Net.send("HitNode", id)
			RockController.hitEffect(id, root.Position)
		end
	end)
	SoundController.play("SWING", { pitch = 1 + (index - 2) * 0.05 })
	return true
end

-- Swings at a hidden pocket's cracked wall (docs/gdd/04: "a cracked wall that takes a while
-- to break"). `wall` carries Cave, Layer and Pocket attributes.
function MiningController.swingAtPocket(wall: BasePart): boolean
	if MiningController.busy() then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cave, layer, index = wall:GetAttribute("Cave"), wall:GetAttribute("Layer"), wall:GetAttribute("Pocket")
	if not root or type(cave) ~= "number" or type(layer) ~= "number" or type(index) ~= "number" then
		return false
	end
	lastSwing = os.clock()
	local look = Vector3.new(wall.Position.X, root.Position.Y, wall.Position.Z)
	if (look - root.Position).Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(root.Position, look)
	end
	Swing.play(character :: Model, MiningController.swingSeconds(), function()
		Net.send("HitPocket", cave, layer, index)
		MiningController.pocketHit(wall, root.Position)
	end)
	SoundController.play("SWING")
	return true
end

-- Replaced by ExplorationController: chips and a crack sound on a pocket wall.
function MiningController.pocketHit(_wall: BasePart, _from: Vector3) end

-- How close you must stand to a pocket wall (to its surface, as the server measures).
function MiningController.inPocketRange(wall: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local localPos = wall.CFrame:PointToObjectSpace(root.Position)
	local half = wall.Size / 2
	local outside = Vector3.new(
		math.max(math.abs(localPos.X) - half.X, 0),
		math.max(math.abs(localPos.Y) - half.Y, 0),
		math.max(math.abs(localPos.Z) - half.Z, 0)
	)
	return outside.Magnitude <= Config.Economy.hitRangeStuds - 4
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
	State.changed:Connect(function(what)
		if what == "bag" and not State.isFull() then
			bagWarned = false
		end
	end)
end

return MiningController
