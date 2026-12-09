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
	-- Milestone 3. Placeholders reuse the takes above (pitched by the caller) until audio is made.
	SHATTER = { takes = ids(9118588165), volume = 0.55 }, -- sharp glass break
	DUST_GAIN = { takes = ids(9114596112), volume = 0.25 }, -- sandy shimmer
	LEVEL_UP = { takes = ids(9116394876), volume = 0.6 },
	POINT_GAIN = { takes = ids(9116394545), volume = 0.4 },
	BUY_PICKAXE = { takes = ids(9118608146), volume = 0.6 }, -- anvil strikes
	FORGE_GEMS = { takes = ids(9125879362), volume = 0.5 }, -- furnace whoosh
	UPGRADE_LEVEL = { takes = ids(9118608146), volume = 0.5 }, -- clang
	UPGRADE_MAX = { takes = ids(9116395089), volume = 0.6 },
	BUY_GEAR = { takes = ids(9114597147), volume = 0.5 },
	BUY_CAVE = { takes = ids(9118588165), volume = 0.7 }, -- rumble
	BUY_LAYER = { takes = ids(9118588165), volume = 0.6 },
	CASH_SPEND = { takes = ids(9117246569), volume = 0.4 },
	CANT_AFFORD = { takes = ids(9113437465), volume = 0.4 }, -- soft bonk
	AUTO_TOGGLE = { takes = ids(9114596112), volume = 0.4 },
	UI_CLICK = { takes = ids(9114596112), volume = 0.3 },
	-- Milestone 4. Placeholders, as above.
	BOOK_PAGE = { takes = ids(9114596112), volume = 0.4 }, -- page flip
	SET_DONE = { takes = ids(9116394876), volume = 0.7 }, -- fanfare
	STAR_GAIN = { takes = ids(9116394545), volume = 0.5 },
	PRISM_GAIN = { takes = ids(9114597147), volume = 0.4 }, -- crystal chime
	CHIME = { takes = ids(9114597147), volume = 0.35 }, -- one tuned crystal note (pitched by the caller)
	SHARD_CRACK = { takes = ids(9118588165), volume = 0.4 }, -- a glass tile cracks and flashes
	VAULT_ENTER = { takes = ids(9118588165), volume = 0.5 }, -- heavy door and a hum
	VAULT_PLACE = { takes = ids(9125879362), volume = 0.5 }, -- rising whir, glass clink
	-- Milestone 5. Placeholders, as above.
	EVENT_START = { takes = ids(9116395089), volume = 0.6 }, -- event sting
	GEM_RUSH = { takes = ids(9116394876), volume = 0.7 }, -- fast drumroll
	METEOR_NODE = { takes = ids(9118588165), volume = 0.4 }, -- whistle and impact
	BLOOM_NODE = { takes = ids(9114596112), volume = 0.4 }, -- soft chimes
	BLOOD_NODE = { takes = ids(9113437465), volume = 0.35 }, -- low heartbeat
	SECRET_FOUND = { takes = ids(9116394876), volume = 0.8 },
	MUTATION = { takes = ids(9116394545), volume = 0.6 },
	-- Milestone 6. Placeholders, as above.
	ROLL_EARNED = { takes = ids(9114597147), volume = 0.5 }, -- pop, pitched by roll tier
	ROLL_REEL = { takes = ids(9114596112), volume = 0.25 }, -- reel tick
	HATCH = { takes = ids(9118588165), volume = 0.55 }, -- crack, then the companion's call
	SHINY = { takes = ids(9116394545), volume = 0.6 }, -- twinkling bell
	DUPE_MERGE = { takes = ids(9125879362), volume = 0.45 }, -- whoosh and a level ding
	COMP_LEVEL = { takes = ids(9116394545), volume = 0.45 }, -- ding
	RAINBOW_FUSE = { takes = ids(9116394876), volume = 0.7 }, -- rising arpeggio
	COMP_WORK = { takes = ids(9118608146), volume = 0.2 }, -- quieter hit
	EXPEDITION = { takes = ids(9125879362), volume = 0.5 }, -- portal whoosh; bag pop
	GEODE_CRACK = { takes = ids(9118588165), volume = 0.5 }, -- reel clicks, a ding per result
	OFFLINE_RETURN = { takes = ids(9117246569), volume = 0.6 }, -- ticking count, then ka-ching
	CASH_GAIN = { takes = ids(9117246569), volume = 0.4 }, -- short clink
	BUY_DRONE = { takes = ids(9125879362), volume = 0.55 }, -- mechanical unfold and a beep
	-- Milestone 7. Placeholders, as above.
	TREE_OPEN = { takes = ids(9116394545), volume = 0.4 }, -- soft magical swell
	NODE_HOVER = { takes = ids(9114596112), volume = 0.2 }, -- tiny tick
	NODE_BUY = { takes = ids(9114597147), volume = 0.5 }, -- rising chime, pitched by rank
	NODE_KEY = { takes = ids(9118588165), volume = 0.55 }, -- deep gong
	NODE_CAPSTONE = { takes = ids(9116394876), volume = 0.7 }, -- choir chord
	NODE_LOCKED = { takes = ids(9113437465), volume = 0.35 }, -- soft bonk
	RESPEC = { takes = ids(9125879362), volume = 0.5 }, -- reverse swell
	REBIRTH = { takes = ids(9118588165, 9116394876), volume = 0.8 }, -- deep whoomph, then a bell
	ASCEND = { takes = ids(9116394876), volume = 0.9 }, -- choir and a bass hit
	TOKEN_BUY = { takes = ids(9114597147), volume = 0.5 },
	TELEPORT = { takes = ids(9125879362), volume = 0.5 }, -- Waystone whoosh
	-- Milestone 8. Placeholders, as above.
	SPARKLE_ROCK = { takes = ids(9114596112), volume = 0.15 }, -- very quiet shimmer
	GLIMMER = { takes = ids(9116394545), volume = 0.6 }, -- bright chime, then ticking
	GLIMMER_TICK = { takes = ids(9114596112), volume = 0.25 },
	VEIN = { takes = ids(9125879362), volume = 0.25 }, -- hum when hit
	POCKET_OPEN = { takes = ids(9118588165, 9116394876), volume = 0.7 }, -- rumble and a choir "ahh"
	MIMIC_SQUEAK = { takes = ids(9114597147), volume = 0.6 }, -- squeak, scamper
	MIMIC_CAUGHT = { takes = ids(9116394876), volume = 0.7 }, -- fanfare
	MIMIC_ESCAPE = { takes = ids(9113437465), volume = 0.5 }, -- sad slide whistle
	PING = { takes = ids(9125879362), volume = 0.55 }, -- sonar ping and echo
	JOURNAL = { takes = ids(9114596112), volume = 0.5 }, -- pen scratch and a chime
	ZONE_ENTER = { takes = ids(9116394545), volume = 0.45 }, -- short sting
	HIDDEN_FOUND = { takes = ids(9116395089), volume = 0.6 }, -- chime and a map stamp
	THAW = { takes = ids(9118608146), volume = 0.35 }, -- hiss of melting ice
	MUSHROOM_EAT = { takes = ids(9114597147), volume = 0.5 }, -- squishy pop
	MINECART = { takes = ids(9125879362), volume = 0.5 }, -- rattling ride
	DRAGON_ROAR = { takes = ids(9118588165), volume = 0.9 }, -- the dragon stirs
	METEOR_DROP = { takes = ids(9118588165), volume = 0.6 }, -- whistle and impact
	HEARTBEAT = { takes = ids(9113437465), volume = 0.35 }, -- low thump
	HEARTBEAT_HIT = { takes = ids(9116394545), volume = 0.4 }, -- on-beat strike
	HEAT_WARN = { takes = ids(9113437465), volume = 0.3 }, -- sizzle
	CHALLENGE = { takes = ids(9116395089), volume = 0.6 }, -- start whistle / finish fanfare
}

return {
	Sounds = Sounds,
}
