--!strict
-- The pickaxe swing on any character: yours when you mine, and other players' when the
-- server says they hit something (so everyone sees everyone mine). One of 3 swings in turn.
-- It moves the right shoulder joint on this device; each device animates every miner it sees.
local TweenService = game:GetService("TweenService")

local Swing = {}

-- The 3 swings: an overhead chop, a swing in from the right and one from the left.
-- raise: how far the arm lifts (radians); tilt: arm swung sideways; twist: the upper body
-- turns into the wind-up and back through the strike; lean: back on wind-up, forward on hit.
local SWINGS = {
	{ raise = 2.9, tilt = 0.0, twist = 0.0, lean = 0.3 },
	{ raise = 2.2, tilt = -0.75, twist = 0.45, lean = 0.2 },
	{ raise = 2.4, tilt = 0.6, twist = -0.4, lean = 0.22 },
}
Swing.WIND_UP_SHARE = 0.45 -- of the swing time
Swing.STRIKE_SHARE = 0.2 -- the hit lands at the end of the strike

local restC0: { [Motor6D]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local playing: { [Motor6D]: { Tween } } = setmetatable({}, { __mode = "k" }) :: any
local turn: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- The R15 waist (absent on R6 characters, which then swing with the arm alone).
local function waist(character: Model): Motor6D?
	local torso = character:FindFirstChild("UpperTorso")
	local joint = torso and torso:FindFirstChild("Waist")
	return if joint and joint:IsA("Motor6D") then joint else nil
end

-- Tweens one joint through wind-up, strike and recover poses (relative to its rest pose).
local function poseTweens(joint: Motor6D, seconds: number, upPose: CFrame, hitPose: CFrame): { Tween }
	local previous = playing[joint]
	if previous then
		for _, tween in previous do
			tween:Cancel()
		end
	end
	local rest = restC0[joint]
	if not rest then
		rest = joint.C0
		restC0[joint] = rest
	end
	local base = rest :: CFrame
	local tweens = {
		TweenService:Create(
			joint,
			TweenInfo.new(seconds * Swing.WIND_UP_SHARE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ C0 = base * upPose }
		),
		TweenService:Create(
			joint,
			TweenInfo.new(seconds * Swing.STRIKE_SHARE, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ C0 = base * hitPose }
		),
		TweenService:Create(
			joint,
			TweenInfo.new(
				seconds * (1 - Swing.WIND_UP_SHARE - Swing.STRIKE_SHARE),
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			),
			{ C0 = base }
		),
	}
	playing[joint] = tweens
	return tweens
end

function Swing.shoulder(character: Model): Motor6D?
	local arm = character:FindFirstChild("RightUpperArm")
	local joint = if arm then arm:FindFirstChild("RightShoulder") else nil
	if not joint then
		local torso = character:FindFirstChild("Torso")
		joint = torso and torso:FindFirstChild("Right Shoulder")
	end
	return if joint and joint:IsA("Motor6D") then joint else nil
end

-- Plays one swing over `seconds` and calls onImpact when the pickaxe lands.
-- Returns which of the 3 swings played (for pitching the whoosh).
function Swing.play(character: Model, seconds: number, onImpact: () -> ()): number
	local index = (turn[character] or 0) % #SWINGS + 1
	turn[character] = index
	local swing = SWINGS[index]
	local joint = Swing.shoulder(character)
	local impactAt = seconds * (Swing.WIND_UP_SHARE + Swing.STRIKE_SHARE)
	if not joint then
		task.delay(impactAt, onImpact)
		return index
	end

	local arm = poseTweens(
		joint,
		seconds,
		CFrame.Angles(swing.raise, 0, swing.tilt),
		CFrame.Angles(-0.35, 0, -swing.tilt * 0.4)
	)
	local windUp, strike, recover = arm[1], arm[2], arm[3]
	local body = waist(character)
	local torso = if body
		then poseTweens(
			body,
			seconds,
			-- +X tips the upper body back (its top moves toward +Z, behind the character).
			CFrame.Angles(swing.lean, swing.twist, 0),
			CFrame.Angles(-swing.lean, -swing.twist * 0.6, 0)
		)
		else nil
	windUp.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			strike:Play()
			if torso then
				torso[2]:Play()
			end
		end
	end)
	strike.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			onImpact()
			recover:Play()
			if torso then
				torso[3]:Play()
			end
		end
	end)
	if torso then
		torso[1]:Play()
	end
	windUp:Play()
	return index
end

return Swing
