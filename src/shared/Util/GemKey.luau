--!strict
-- Gems are stored as counts under a key, never one object per gem.
-- Key format: "gemId|size|quality|mutation", where mutation is "none", one id,
-- or two ids joined by "+" in alphabetical order (so the same gem always gets the same key).

export type Parts = {
	gemId: string,
	size: string,
	quality: string,
	mutations: { string },
}

local GemKey = {}

local NONE = "none"

local function valid(part: string): boolean
	return part ~= "" and not string.find(part, "[|+]")
end

function GemKey.encode(gemId: string, size: string, quality: string, mutations: { string }?): string
	assert(valid(gemId) and valid(size) and valid(quality), "GemKey.encode: empty part or separator in part")
	local mutationPart = NONE
	if mutations and #mutations > 0 then
		assert(#mutations <= 2, "GemKey.encode: at most two mutations")
		local sorted = table.clone(mutations)
		for _, m in sorted do
			assert(valid(m) and m ~= NONE, "GemKey.encode: bad mutation id")
		end
		table.sort(sorted)
		mutationPart = table.concat(sorted, "+")
	end
	return table.concat({ gemId, size, quality, mutationPart }, "|")
end

-- Returns nil for anything that is not a well-formed key.
function GemKey.decode(key: string): Parts?
	local gemId, size, quality, mutationPart = string.match(key, "^([^|+]+)|([^|+]+)|([^|+]+)|([^|]+)$")
	if not (gemId and size and quality and mutationPart) then
		return nil
	end
	local mutations = {}
	if mutationPart ~= NONE then
		for m in string.gmatch(mutationPart, "[^+]+") do
			table.insert(mutations, m)
		end
		if #mutations > 2 then
			return nil
		end
	end
	return { gemId = gemId, size = size, quality = quality, mutations = mutations }
end

return GemKey
