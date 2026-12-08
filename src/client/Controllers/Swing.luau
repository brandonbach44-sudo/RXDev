--!strict
-- The pickaxe swing on any character: yours when you mine, and other players' when the
-- server says they hit something (so everyone sees everyone mine). One of 3 swings in turn.
-- It moves the right shoulder joint on this device; each device animates every miner it sees.
local TweenService = game:GetService("TweenService")

local Swing = {}

-- Wind-up angle (radians forward-up) and sideways tilt for each of the 3 swings.
local SWINGS = {
	{ raise = 2.6, tilt = 0.0 },
	{ raise = 2.2, tilt = 0.5 },
	{ raise = 2.4, tilt = -0.4 },
}
Swing.WIND_UP_SHARE = 0.45 -- of the swing time
Swing.STRIKE_SHARE = 0.2 -- the hit lands at the end of the strike

local restC0: { [Motor6D]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local playing: { [Motor6D]: { Tween } } = setmetatable({}, { __mode = "k" }) :: any
local turn: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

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

	-- Stop a swing still playing; remember the resting pose the first time.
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

	local windUp = TweenService:Create(
		joint,
		TweenInfo.new(seconds * Swing.WIND_UP_SHARE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ C0 = base * CFrame.Angles(swing.raise, 0, swing.tilt) }
	)
	local strike = TweenService:Create(
		joint,
		TweenInfo.new(seconds * Swing.STRIKE_SHARE, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ C0 = base * CFrame.Angles(-0.3, 0, swing.tilt * 0.3) }
	)
	local recover = TweenService:Create(
		joint,
		TweenInfo.new(
			seconds * (1 - Swing.WIND_UP_SHARE - Swing.STRIKE_SHARE),
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		),
		{ C0 = base }
	)
	playing[joint] = { windUp, strike, recover }
	windUp.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			strike:Play()
		end
	end)
	strike.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			onImpact()
			recover:Play()
		end
	end)
	windUp:Play()
	return index
end

return Swing
