--!strict
-- Asset ids for sounds, by the SFX_ names in docs/gdd/03-game-feel.md (without the prefix).
-- Each sound lists its takes; SoundController plays a random take with a small pitch shift.
-- Placeholders from the Roblox audio library until final audio is made.

local function ids(...: number): { string }
	local out = {}
	for _, id in { ... } do
		table.insert(out, `rbxassetid://{id}`)
	end
	return out
end

export type Sound = { takes: { string }, volume: number }

local Sounds: { [string]: Sound } = {
	SWING = { takes = ids(9120972321, 9120972444), volume = 0.35 },
	HIT_ROCK = { takes = ids(9118608146), volume = 0.5 },
	ROCK_CRACK = { takes = ids(9118608146), volume = 0.3 },
	ROCK_BREAK = { takes = ids(9118588165), volume = 0.6 },
	ROCK_RESPAWN = { takes = ids(9125879362), volume = 0.25 },
	GEM_POP = { takes = ids(9114597147, 9114596112, 9114595903), volume = 0.5 },
	GEM_COLLECT = { takes = ids(9114596112), volume = 0.3 },
	REVEAL_1 = { takes = ids(9116394545), volume = 0.5 },
	REVEAL_2 = { takes = ids(9116395089), volume = 0.6 },
	REVEAL_3 = { takes = ids(9116394876), volume = 0.7 },
	SELL_COINS = { takes = ids(9117246569, 9125509503), volume = 0.6 },
	BAG_FULL = { takes = ids(9113437465), volume = 0.6 },
}

return {
	Sounds = Sounds,
}
