--!strict
-- Plays the game's sounds by name (Assets.Sounds). Each play picks a random take and shifts
-- the pitch by up to 5%, so repeated sounds never sound looped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Assets = require(ReplicatedStorage.Shared.Assets)

local SoundController = {}

local rng = Random.new()

export type Options = {
	at: any, -- a part or attachment to play from (nil plays flat, for UI sounds)
	pitch: number?, -- multiplies the random pitch
	volume: number?, -- multiplies the sound's volume
}

function SoundController.play(name: string, options: Options?)
	local def = Assets.Sounds[name]
	if not def then
		warn(`[SoundController] unknown sound {name}`)
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = def.takes[rng:NextInteger(1, #def.takes)]
	sound.Volume = def.volume * (options and options.volume or 1)
	sound.PlaybackSpeed = (options and options.pitch or 1) * rng:NextNumber(0.95, 1.05)
	sound.RollOffMaxDistance = 80
	local at = options and options.at
	sound.Parent = at or SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	if at then
		sound:Play()
	else
		SoundService:PlayLocalSound(sound)
		task.delay(5, function()
			sound:Destroy()
		end)
	end
end

return SoundController
