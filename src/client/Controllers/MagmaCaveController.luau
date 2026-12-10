--!strict
-- Cave 4's mood (docs/caves/cave04-magma-veins.md, "Dark but readable"), on this device only.
-- While your character is inside Cave 4 (the box between Cave4's MoodMin and MoodMax attributes,
-- set by tools/studio/build_cave4_veins.luau: the lava tube and the whole delta), the light
-- eases to a dim warm ambient and a warm-red colour correction, so the lava, cracks and Neon are
-- the light sources; leaving it eases everything back. No flashing: every change is a slow tween.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local MagmaCaveController = {}

local player = Players.LocalPlayer
local CHECK_SECONDS = 0.25
local EASE = TweenInfo.new(1.5, Enum.EasingStyle.Sine)

local MOOD = {
	ambient = Color3.fromRGB(62, 44, 38), -- never pure black: the route stays readable on mobile
	tint = Color3.fromRGB(255, 226, 206),
	contrast = 0.08,
	saturation = 0.12,
}

local inside = false
local saved: { ambient: Color3, outdoor: Color3 }? = nil
local effect: ColorCorrectionEffect? = nil

local function root(): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function caveBox(): (Vector3?, Vector3?)
	local world = workspace:FindFirstChild("World")
	local caves = world and world:FindFirstChild("Caves")
	local cave = caves and caves:FindFirstChild("Cave4")
	if not cave then
		return nil, nil
	end
	local lo, hi = cave:GetAttribute("MoodMin"), cave:GetAttribute("MoodMax")
	if typeof(lo) == "Vector3" and typeof(hi) == "Vector3" then
		return lo, hi
	end
	return nil, nil
end

local function within(at: Vector3, lo: Vector3, hi: Vector3): boolean
	return at.X >= lo.X and at.X <= hi.X and at.Y >= lo.Y and at.Y <= hi.Y and at.Z >= lo.Z and at.Z <= hi.Z
end

local function colourCorrection(): ColorCorrectionEffect
	if not effect then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "MagmaMood"
		made.TintColor = Color3.new(1, 1, 1)
		made.Parent = Lighting
		effect = made
	end
	return effect :: ColorCorrectionEffect
end

local function enter()
	inside = true
	saved = { ambient = Lighting.Ambient, outdoor = Lighting.OutdoorAmbient }
	TweenService:Create(Lighting, EASE, { Ambient = MOOD.ambient, OutdoorAmbient = MOOD.ambient }):Play()
	TweenService:Create(colourCorrection(), EASE, {
		TintColor = MOOD.tint,
		Contrast = MOOD.contrast,
		Saturation = MOOD.saturation,
	}):Play()
end

local function leave()
	inside = false
	local back = saved
	if back then
		TweenService:Create(Lighting, EASE, { Ambient = back.ambient, OutdoorAmbient = back.outdoor }):Play()
	end
	TweenService:Create(colourCorrection(), EASE, { TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0 })
		:Play()
end

function MagmaCaveController.start()
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			local r = root()
			local lo, hi = caveBox()
			local now = r ~= nil
				and lo ~= nil
				and hi ~= nil
				and within((r :: BasePart).Position, lo :: Vector3, hi :: Vector3)
			if now and not inside then
				enter()
			elseif not now and inside then
				leave()
			end
		end
	end)
end

return MagmaCaveController
