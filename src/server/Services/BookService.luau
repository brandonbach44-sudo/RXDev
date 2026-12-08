--!strict
-- The collection book's records (the build plan's CollectionService; renamed so it never
-- clashes with Roblox's CollectionService). Milestone 3 records finds and the grey "Seen"
-- mark for gems that shattered before they were ever kept. The book screen, best size and
-- quality, mutations, sets and mastery arrive in milestone 4.
--
-- API: BookService.recordFind(player, gemId), BookService.recordSeen(player, gemId)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)

local BookService = {}

-- Fool's gems have their own collection; only real gems get book pages.
local function isBookGem(gemId: string): boolean
	return Config.Gems.byId[gemId] ~= nil
end

function BookService.recordFind(player: Player, gemId: string)
	if not isBookGem(gemId) then
		return
	end
	DataService.update(player, function(data)
		local entry = data.book[gemId]
		if not entry then
			entry = { found = 0 }
			data.book[gemId] = entry
		end
		entry.found += 1
		entry.seen = nil -- kept at last: no longer only seen
		entry.firstFoundAt = entry.firstFoundAt or os.time()
	end)
end

-- Marks a gem as seen (it shattered). A gem already found keeps its page.
function BookService.recordSeen(player: Player, gemId: string)
	if not isBookGem(gemId) then
		return
	end
	DataService.update(player, function(data)
		if not data.book[gemId] then
			data.book[gemId] = { found = 0, seen = true }
		end
	end)
end

return BookService
