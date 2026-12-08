--!strict
-- Celebration (reveal) level 0 to 6 for a find: the higher of the value check against the
-- cave's cash cutoffs at the player's luck, and the trait floors (docs/gdd/03-game-feel.md).
-- The table comes from tools/balance/celebration.py --luau, so no odds maths runs live.
local Shared = script.Parent.Parent
local Table = require(Shared.Config.Celebration)

export type Traits = {
	size: string?,
	quality: string?,
	mutations: { string }?,
	prized: boolean?,
	secret: boolean?,
	tier: string?,
	perfectForgery: boolean?,
}

local Celebration = {}

-- Index of the highest luck bucket at or below `luck` (buckets start at 1).
local function bucket(luck: number): number
	local index = 1
	for i, b in Table.luckBuckets do
		if luck >= b then
			index = i
		end
	end
	return index
end

function Celebration.valueLevel(caveId: number, luck: number, value: number): number
	local cutoffs = Table.cutoffs[caveId][bucket(luck)]
	local level = 0
	for i, cutoff in cutoffs do
		if value >= cutoff then
			level = i
		end
	end
	return level
end

function Celebration.floor(traits: Traits): number
	local f = Table.floors
	local level = 0
	local function raise(n: number?)
		if n and n > level then
			level = n
		end
	end
	raise(traits.size and (f.size :: any)[traits.size])
	raise(traits.quality and (f.quality :: any)[traits.quality])
	if traits.mutations and #traits.mutations > 0 then
		raise(f.anyMutation)
		for _, id in traits.mutations do
			raise((f.mutation :: any)[id])
		end
	end
	if traits.prized then
		raise(f.prized)
	end
	if traits.secret then
		raise(f.secret)
	end
	raise(traits.tier and (f.tier :: any)[traits.tier])
	if traits.perfectForgery then
		raise(f.perfectForgery)
	end
	return level
end

function Celebration.level(caveId: number, luck: number, value: number, traits: Traits): number
	return math.max(Celebration.valueLevel(caveId, luck, value), Celebration.floor(traits))
end

return Celebration
