--!strict
-- Everything about a stored gem, read from its key: which gem, its tier, display name,
-- value and backpack slots. Server (selling) and client (bag, pop-ups) use the same maths.
-- value = base x size x quality x every mutation (docs/gdd/06-variants-and-mutations.md);
-- sell bonuses are applied by EconomyService on top.
local Shared = script.Parent
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local GemKey = require(Shared.Util.GemKey)

export type Info = {
	key: string,
	gemId: string,
	name: string, -- "Huge Radiant Molten Ruby"; size and quality are left out when Normal / Standard
	gemName: string,
	tier: Types.Tier,
	disguise: Types.Tier?, -- Fool's gems: the tier the reveal pretends to be
	color: Color3,
	size: string,
	quality: string,
	mutations: { string },
	value: number,
	slots: number,
	prized: boolean,
	fool: boolean,
	secret: boolean, -- a secret gem: key "<secretId>:<cave>"
	cave: number?, -- secrets: the cave where it was found
}

local GemInfo = {}

local cache: { [string]: Info } = {}

-- nil for keys that do not decode or name an unknown gem, size, quality or mutation.
function GemInfo.describe(key: string): Info?
	local cached = cache[key]
	if cached then
		return cached
	end
	local parts = GemKey.decode(key)
	if not parts then
		return nil
	end
	local size = Config.Sizes.byId[parts.size]
	local quality = Config.Qualities.byId[parts.quality]
	if not (size and quality) then
		return nil
	end
	local mutationMultiplier = 1
	for _, id in parts.mutations do
		local mutation = Config.Mutations.byId[id]
		if not mutation then
			return nil
		end
		mutationMultiplier *= mutation.multiplier
	end

	local gem = Config.Gems.byId[parts.gemId]
	local fool = Config.Gems.foolsById[parts.gemId]
	local secretId, secretCave = string.match(parts.gemId, "^(%w+):(%d+)$")
	local secret = secretId and Config.Secrets.byId[secretId]
	local caveId = secretCave and tonumber(secretCave)
	local base, gemName, color, tier, disguise, prized
	if gem then
		base, gemName, color, tier, prized = gem.value, gem.name, gem.color, Config.Tiers.byId[gem.tier], gem.prized
	elseif secret and caveId and Config.Caves.list[caveId] then
		-- Sells like its value class tier x 3 in the cave where it was found.
		tier = Config.Tiers.byId[secret.valueClass]
		base = tier.baseValue * Config.Caves.list[caveId].valueMultiplier * Config.Secrets.valueClassMultiplier
		gemName, color, prized = secret.name, secret.color, false
	elseif fool then
		base, gemName, color, prized = fool.value, fool.name, fool.color, false
		tier, disguise = Config.Tiers.fool, Config.Tiers.byId[fool.disguise]
	else
		return nil
	end

	local words = {}
	if parts.size ~= Config.Sizes.default then
		table.insert(words, parts.size)
	end
	if parts.quality ~= Config.Qualities.default then
		table.insert(words, parts.quality)
	end
	for _, id in parts.mutations do
		table.insert(words, id)
	end
	table.insert(words, gemName)

	local info: Info = {
		key = key,
		gemId = parts.gemId,
		name = table.concat(words, " "),
		gemName = gemName,
		tier = tier,
		disguise = disguise,
		color = color,
		size = parts.size,
		quality = parts.quality,
		mutations = parts.mutations,
		value = base * size.multiplier * quality.multiplier * mutationMultiplier,
		slots = size.backpackSlots,
		prized = prized,
		fool = fool ~= nil,
		secret = secret ~= nil and caveId ~= nil,
		cave = caveId,
	}
	cache[key] = info
	return info
end

-- Backpack slots used by a { [gemKey] = count } table. Unknown keys count as 1 slot each.
function GemInfo.slotsUsed(bag: { [string]: number }): number
	local used = 0
	for key, count in bag do
		local info = GemInfo.describe(key)
		used += count * (if info then info.slots else 1)
	end
	return used
end

return GemInfo
