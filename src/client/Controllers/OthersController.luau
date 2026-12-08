--!strict
-- Other players mining near you. Their rocks are never drawn here, but when the server says
-- one of them hit a rock (OtherHit), their character swings, you hear the whoosh and the
-- crack from where they stand, and chips and sparks fly where the rock is.
-- Their gem reveals are shown by RevealController (OtherFound).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Swing = require(script.Parent.Swing)
local SoundController = require(script.Parent.SoundController)
local RockController = require(script.Parent.RockController)

local OthersController = {}

local function onOtherHit(other: Player, position: Vector3, sparkle: boolean, swingSeconds: number, normal: Vector3?)
	if typeof(other) ~= "Instance" or not other:IsA("Player") or other == Players.LocalPlayer then
		return
	end
	local character = other.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and root) then
		return
	end
	-- Their hit already landed on their screen; play the same swing here, a touch quicker
	-- so the chips are not far behind, with the strike at the end.
	local seconds = math.clamp(swingSeconds or 0.5, 0.15, 1) * 0.8
	local index = Swing.play(character, seconds, function()
		RockController.otherHitEffect(
			position,
			sparkle == true,
			root.Position,
			if typeof(normal) == "Vector3" then normal else nil
		)
	end)
	SoundController.play("SWING", { at = root, pitch = 1 + (index - 2) * 0.05, volume = 0.7 })
end

function OthersController.start()
	Net.listen("OtherHit", onOtherHit)
end

return OthersController
