--!strict
-- The collection book (the build plan's CollectionService; renamed so it never clashes with
-- Roblox's CollectionService). Every reward tied to finding a gem is earned the moment it is
-- mined, so selling a gem never takes any of it away (docs/gdd/05-gems.md):
--   * the gem's page: copies found, best copy, first found; "Seen" for gems that only shattered
--   * the first-find reward: Prisms by tier (Config.Collection.firstFindPrisms)
--   * mastery stars by copies found (Bronze 10 to Master 100,000); every 25 stars across all
--     gems gives a skill point, up to 60
--   * cave sets (every gem native to a cave: +2% sale value) and tier sets (every gem of a tier:
--     Gem Luck and a title)
--   * where and when each exact gem key was first found, and its odds, for pedestal labels
-- Fool's gems have their own collection (a later milestone) and get no pages.
--
-- API: BookService.recordFind(player, find, context) -> Recorded?, BookService.recordSeen(player, gemId),
--      BookService.masteryOf(profile, gemId), BookService.setBonuses(profile)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)

type Profile = Types.Profile

export type FindContext = { cave: number, layer: number, oneIn: number }

-- What a find changed in the book, for the keep-best rules and the client's effects.
export type Recorded = {
	gemId: string,
	firstFind: boolean, -- the first copy of this gem ever
	newRecord: boolean, -- more valuable than any copy found before
	prisms: number, -- first-find Prisms paid
	star: string?, -- mastery star just reached
	sets: { string }, -- sets just finished
}

local BookService = {}

local Collection = Config.Collection

local gemsByCave: { [number]: { string } } = {}
local gemsByTier: { [string]: { string } } = {}
for _, gem in Config.Gems.list do
	gemsByCave[gem.cave] = gemsByCave[gem.cave] or {}
	table.insert(gemsByCave[gem.cave], gem.id)
	gemsByTier[gem.tier] = gemsByTier[gem.tier] or {}
	table.insert(gemsByTier[gem.tier], gem.id)
end

local function isBookGem(gemId: string): boolean
	return Config.Gems.byId[gemId] ~= nil
end

local function allFound(book: { [string]: Types.BookEntry }, ids: { string }): boolean
	for _, id in ids do
		local entry = book[id]
		if not (entry and entry.found > 0) then
			return false
		end
	end
	return true
end

-- Pure: total mastery stars across the book.
function BookService.totalStars(book: { [string]: Types.BookEntry }): number
	local total = 0
	for _, entry in book do
		total += Collection.starsFor(entry.found)
	end
	return total
end

-- Pure: the sale value bonus mastery gives one gem.
function BookService.masteryOf(profile: Profile, gemId: string): number
	local entry = profile.book[gemId]
	return if entry then Collection.masteryValue(entry.found) else 0
end

-- Pure: the permanent bonuses from finished sets: { sellBonus, gemLuck }.
function BookService.setBonuses(profile: Profile): { sellBonus: number, gemLuck: number }
	local sell, luck = 0, 0
	for setId in profile.collection.sets do
		local kind, id = string.match(setId, "^(%a+):(.+)$")
		if kind == "cave" then
			sell += Collection.caveSetSellBonus
		elseif kind == "tier" and id then
			luck += Collection.tierSetLuck[id] or 0
		end
	end
	return { sellBonus = sell, gemLuck = luck }
end

-- Pure: the set ids a book has finished (cave:<n>, tier:<id>).
function BookService.finishedSets(book: { [string]: Types.BookEntry }): { string }
	local out = {}
	for cave, ids in gemsByCave do
		if allFound(book, ids) then
			table.insert(out, `cave:{cave}`)
		end
	end
	for tierId, ids in gemsByTier do
		if allFound(book, ids) then
			table.insert(out, `tier:{tierId}`)
		end
	end
	return out
end

-- Records a kept find. Returns what changed (nil for Fool's gems or an unloaded profile).
function BookService.recordFind(player: Player, key: string, context: FindContext): Recorded?
	local info = GemInfo.describe(key)
	if not info or not isBookGem(info.gemId) then
		return nil
	end
	local gemId = info.gemId
	local result: Recorded = { gemId = gemId, firstFind = false, newRecord = false, prisms = 0, sets = {} }
	local pointsGained = 0
	local ok = DataService.update(player, function(data)
		local entry = data.book[gemId]
		if not entry then
			entry = { found = 0 }
			data.book[gemId] = entry
		end
		local starsBefore = Collection.starsFor(entry.found)
		result.firstFind = entry.found == 0
		entry.found += 1
		entry.seen = nil -- kept at last: no longer only seen
		entry.firstFoundAt = entry.firstFoundAt or os.time()

		local best = entry.bestKey and GemInfo.describe(entry.bestKey)
		if not best or info.value > best.value then
			result.newRecord = best ~= nil
			entry.bestKey = key
		end
		if not data.finds[key] then
			data.finds[key] = { cave = context.cave, layer = context.layer, at = os.time(), oneIn = context.oneIn }
		end

		if result.firstFind then
			result.prisms = Collection.firstFindPrisms[info.tier.id] or 0
			data.currency.prisms += result.prisms
		end

		local starsAfter, star = Collection.starsFor(entry.found)
		if starsAfter > starsBefore and star then
			result.star = star.id
			local earned = math.min(
				Collection.maxMasteryPerkPoints,
				BookService.totalStars(data.book) // Collection.starsPerPerkPoint
			)
			if earned > data.collection.masteryPoints then
				pointsGained = earned - data.collection.masteryPoints
				data.collection.masteryPoints = earned
				data.perkPoints += pointsGained
			end
		end

		if result.firstFind then
			for _, setId in BookService.finishedSets(data.book) do
				if not data.collection.sets[setId] then
					data.collection.sets[setId] = os.time()
					table.insert(result.sets, setId)
					local tierId = string.match(setId, "^tier:(.+)$")
					if tierId then
						data.cosmetics.titles[Collection.tierTitle(tierId)] = true
					end
				end
			end
		end
	end)
	if not ok then
		return nil
	end
	local profile = DataService.get(player) :: Profile
	Net.fire("BookChanged", player, gemId, table.clone(profile.book[gemId]), {
		firstFind = result.firstFind,
		newRecord = result.newRecord,
		prisms = result.prisms,
		star = result.star,
		sets = result.sets,
		masteryPoints = pointsGained,
		key = key,
		find = profile.finds[key],
	})
	return result
end

-- Marks a gem as seen (it shattered). A gem already found keeps its page.
function BookService.recordSeen(player: Player, gemId: string)
	if not isBookGem(gemId) then
		return
	end
	local changed = false
	DataService.update(player, function(data)
		if not data.book[gemId] then
			data.book[gemId] = { found = 0, seen = true }
			changed = true
		end
	end)
	local profile = DataService.get(player)
	if changed and profile then
		Net.fire("BookChanged", player, gemId, table.clone(profile.book[gemId]), {})
	end
end

return BookService
