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
--   * the first find of each mutation: Prisms, and a companion roll (Config.Collection.
--     firstMutationRoll, granted by CompanionService through onNewMutation)
-- Fool's gems have their own collection (a later milestone) and get no pages.
--
-- API: BookService.recordFind(player, key, context, count?) -> Recorded?,
--      BookService.applyFind(profile, key, context, count?) (pure), BookService.onNewMutation(fn),
--      BookService.recordSeen(player, gemId), BookService.masteryOf(profile, gemId),
--      BookService.setBonuses(profile)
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
	newMutation: string?, -- the first find ever of this mutation
	firstFind: boolean, -- the first copy of this gem ever
	newRecord: boolean, -- more valuable than any copy found before
	prisms: number, -- first-find Prisms paid
	star: string?, -- mastery star just reached
	sets: { string }, -- sets just finished
	newMutations: number, -- how many mutations this find was the first ever of (each earns a roll)
}

local BookService = {}

local Collection = Config.Collection
local mutationListeners: { (Player, number) -> () } = {}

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

-- Pure: records `count` kept copies of one gem in a profile and returns what changed (nil for
-- Fool's gems) and the mastery perk points gained. Every kept find goes through here: mined,
-- worker, geode, expedition and drone gems alike. The first find of a mutation pays Prisms
-- here; its companion roll is granted by the caller (see BookService.onNewMutation).
function BookService.applyFind(data: Profile, key: string, context: FindContext, count: number?): (Recorded?, number)
	local info = GemInfo.describe(key)
	if not info or not isBookGem(info.gemId) then
		return nil, 0
	end
	local copies = math.max(1, math.floor(count or 1))
	local gemId = info.gemId
	local result: Recorded =
		{ gemId = gemId, firstFind = false, newRecord = false, prisms = 0, sets = {}, newMutations = 0 }
	local pointsGained = 0
	local entry = data.book[gemId]
	if not entry then
		entry = { found = 0 }
		data.book[gemId] = entry
	end
	local starsBefore = Collection.starsFor(entry.found)
	result.firstFind = entry.found == 0
	entry.found += copies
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

	-- The Mutation Book.
	for _, mutationId in info.mutations do
		entry.mutations = entry.mutations or {}
		(entry.mutations :: any)[mutationId] = true
		if not data.collection.mutations[mutationId] then
			data.collection.mutations[mutationId] = os.time()
			result.newMutation = mutationId
			result.newMutations += 1
			result.prisms += Collection.firstMutationPrisms
			data.currency.prisms += Collection.firstMutationPrisms
			local found = 0
			for _ in data.collection.mutations do
				found += 1
			end
			if found >= #Config.Mutations.list then
				data.cosmetics.titles[Collection.allMutationsTitle] = true
			end
		end
	end

	local starsAfter, star = Collection.starsFor(entry.found)
	if starsAfter > starsBefore and star then
		result.star = star.id
		local earned =
			math.min(Collection.maxMasteryPerkPoints, BookService.totalStars(data.book) // Collection.starsPerPerkPoint)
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
	return result, pointsGained
end

-- Called with (player, how many) when kept finds were the first ever of one or more mutations:
-- CompanionService grants the companion roll each one earns.
function BookService.onNewMutation(fn: (Player, number) -> ())
	table.insert(mutationListeners, fn)
end

-- Records `count` (default 1) kept copies of a gem for a player. Returns what changed (nil for
-- Fool's gems or an unloaded profile).
function BookService.recordFind(player: Player, key: string, context: FindContext, count: number?): Recorded?
	local result: Recorded? = nil
	local pointsGained = 0
	local ok = DataService.update(player, function(data)
		result, pointsGained = BookService.applyFind(data, key, context, count)
	end)
	local recorded = result
	if not ok or not recorded then
		return nil
	end
	local profile = DataService.get(player) :: Profile
	Net.fire("BookChanged", player, recorded.gemId, table.clone(profile.book[recorded.gemId]), {
		firstFind = recorded.firstFind,
		newRecord = recorded.newRecord,
		prisms = recorded.prisms,
		star = recorded.star,
		sets = recorded.sets,
		masteryPoints = pointsGained,
		key = key,
		find = profile.finds[key],
		newMutation = recorded.newMutation,
	})
	if recorded.newMutations > 0 then
		for _, fn in mutationListeners do
			task.spawn(fn, player, recorded.newMutations)
		end
	end
	return recorded
end

-- Records a secret gem find: its page in the Secret book, and the rewards for secrets found
-- (docs/gdd/07-secret-gems.md): 5 the Riddle Locket charm, 10 a title, every permanent secret
-- the "Riddle Solver" aura. The 20-secret showcase pedestal arrives with Vault upgrades.
function BookService.recordSecret(player: Player, secretId: string, key: string, context: FindContext)
	local secret = Config.Secrets.byId[secretId]
	if not secret then
		return
	end
	local firstTime, count = false, 0
	DataService.update(player, function(data)
		if not data.secrets[secretId] then
			data.secrets[secretId] = os.time()
			firstTime = true
		end
		if not data.finds[key] then
			data.finds[key] = { cave = context.cave, layer = context.layer, at = os.time(), oneIn = context.oneIn }
		end
		local permanent = 0
		for id in data.secrets do
			count += 1
			local s = Config.Secrets.byId[id]
			if s and s.permanent then
				permanent += 1
			end
		end
		local rewards = Config.Secrets.rewards
		if count >= rewards.riddleLocketAt and not data.charms.owned.RiddleLocket then
			data.charms.owned.RiddleLocket = 1
		end
		if count >= rewards.titleAt then
			data.cosmetics.titles[rewards.title] = true
		end
		local allPermanent = 0
		for _, s in Config.Secrets.list do
			if s.permanent then
				allPermanent += 1
			end
		end
		if permanent >= allPermanent then
			data.cosmetics.auras[rewards.allTitle] = true
		end
	end)
	local profile = DataService.get(player)
	Net.fire("SecretFound", player, secretId, {
		count = count,
		firstTime = firstTime,
		key = key,
		find = profile and profile.finds[key],
	})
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
