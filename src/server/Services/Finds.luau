--!strict
-- What happens to a rolled gem once it is yours, wherever it came from (a mined rock, a worker
-- companion, a geode, an expedition, a drone's vault): a shattered gem is marked Seen in the
-- book; a kept gem is recorded in the book (or as a secret), marked by the keep-best rules and
-- put in the backpack. Finishing a set recomputes stats.
--
-- API: Finds.collect(player, find, cave, layer),
--      Finds.collectCopies(player, key, count, context) for a batch of one gem (drone vaults),
--      Finds.keepCount(profile, info, count, recorded) (pure)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local InventoryService = require(script.Parent.InventoryService)
local BookService = require(script.Parent.BookService)
local RollService = require(script.Parent.RollService)

local Finds = {}

function Finds.collect(player: Player, find: RollService.Find, cave: number, layer: number)
	if find.shattered then
		if not find.secret then
			BookService.recordSeen(player, find.gemId)
		end
		return
	end
	local context = { cave = cave, layer = layer, oneIn = find.oneIn }
	local recorded = nil
	if find.secret then
		BookService.recordSecret(player, find.secret, find.key, context)
	else
		recorded = BookService.recordFind(player, find.key, context)
	end
	local profile = DataService.get(player)
	local info = GemInfo.describe(find.key) :: GemInfo.Info
	local keep = profile ~= nil
		and InventoryService.keepBestRule(
			profile,
			info,
			recorded ~= nil and recorded.firstFind,
			recorded ~= nil and recorded.newRecord
		)
	InventoryService.add(player, find.key, 1, keep)
	if recorded and #recorded.sets > 0 then
		StatService.recompute(player) -- a finished set adds sale value or luck
	end
end

-- Pure: how many of `count` new copies the keep-best rules lock. A rule about the gem itself
-- (its tier, Prized, secret) keeps every copy; a first find or new record keeps just one.
function Finds.keepCount(profile: any, info: GemInfo.Info, count: number, recorded: BookService.Recorded?): number
	if InventoryService.keepBestRule(profile, info, false, false) then
		return count
	end
	local first = recorded ~= nil and recorded.firstFind
	local record = recorded ~= nil and recorded.newRecord
	return if InventoryService.keepBestRule(profile, info, first, record) then 1 else 0
end

-- Collects `count` kept copies of one gem key at once: one book record (counts, first-find
-- Prisms, Seen pages turned found, mastery stars, mutation rolls), keep-best and the backpack.
function Finds.collectCopies(player: Player, key: string, count: number, context: BookService.FindContext)
	local info = GemInfo.describe(key)
	if not info or count <= 0 then
		return
	end
	local recorded = BookService.recordFind(player, key, context, count)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local keep = Finds.keepCount(profile, info, count, recorded)
	if keep > 0 then
		InventoryService.add(player, key, keep, true)
	end
	if count - keep > 0 then
		InventoryService.add(player, key, count - keep)
	end
	if recorded and #recorded.sets > 0 then
		StatService.recompute(player)
	end
end

return Finds
