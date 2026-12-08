--!strict
-- The backpack: gems stored as counts under "gemId|size|quality|mutation" keys.
-- The owner gets only what changed (InventoryChanged), never the whole bag.
-- The Vault, storage, locks and pedestals arrive in milestone 4.
--
-- API: InventoryService.add(player, key, count), InventoryService.clear(player, keys),
--      InventoryService.used(player), InventoryService.capacity(player), InventoryService.isFull(player)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)

local InventoryService = {}

function InventoryService.capacity(player: Player): number
	return StatService.get(player, "backpackCapacity") or 0
end

function InventoryService.used(player: Player): number
	local profile = DataService.get(player)
	return if profile then GemInfo.slotsUsed(profile.backpack) else 0
end

-- Full means no free slot. A gem that needs more room than is left still goes in
-- (a Giant into the last 3 slots), so a lucky find is never thrown away.
function InventoryService.isFull(player: Player): boolean
	return InventoryService.used(player) >= InventoryService.capacity(player)
end

local function send(player: Player, changes: { [string]: number })
	Net.fire("InventoryChanged", player, changes, InventoryService.used(player), InventoryService.capacity(player))
end

function InventoryService.add(player: Player, key: string, count: number): boolean
	assert(GemInfo.describe(key), `InventoryService.add: bad gem key {key}`)
	local newCount
	local ok = DataService.update(player, function(data)
		newCount = (data.backpack[key] or 0) + count
		data.backpack[key] = newCount
	end)
	if ok then
		send(player, { [key] = newCount })
	end
	return ok
end

-- Removes every copy of the given keys. Returns { [key] = count removed }.
function InventoryService.clear(player: Player, keys: { string }): { [string]: number }
	local removed: { [string]: number } = {}
	DataService.update(player, function(data)
		for _, key in keys do
			local count = data.backpack[key]
			if count then
				removed[key] = count
				data.backpack[key] = nil
			end
		end
	end)
	local changes = {}
	for key in removed do
		changes[key] = 0
	end
	if next(changes) then
		send(player, changes)
	end
	return removed
end

-- Pure: how many of a gem (any size, quality or mutation) a bag holds, not counting locked keys.
function InventoryService.countGem(bag: { [string]: number }, locked: { [string]: boolean }, gemId: string): number
	local total = 0
	for key, count in bag do
		local info = GemInfo.describe(key)
		if info and info.gemId == gemId and not locked[key] then
			total += count
		end
	end
	return total
end

-- Pure: which keys to take `count` of a gem from, cheapest first, skipping locked keys.
-- Returns { [key] = count } or nil if the bag does not hold enough.
function InventoryService.pickGem(
	bag: { [string]: number },
	locked: { [string]: boolean },
	gemId: string,
	count: number
): { [string]: number }?
	local keys = {}
	for key in bag do
		local info = GemInfo.describe(key)
		if info and info.gemId == gemId and not locked[key] then
			table.insert(keys, key)
		end
	end
	table.sort(keys, function(a, b)
		local va, vb = (GemInfo.describe(a) :: GemInfo.Info).value, (GemInfo.describe(b) :: GemInfo.Info).value
		if va ~= vb then
			return va < vb
		end
		return a < b
	end)
	local out, left = {}, count
	for _, key in keys do
		if left <= 0 then
			break
		end
		local n = math.min(left, bag[key])
		out[key] = n
		left -= n
	end
	return if left <= 0 then out else nil
end

-- Removes the gems in `cost` ({ [gemId] = count }) inside an existing profile update, so a
-- purchase pays cash and gems in one step. Returns false (and changes nothing) if any is short.
-- The caller sends the changes with InventoryService.sendChanges afterwards.
function InventoryService.takeGems(data: any, cost: { [string]: number }): { [string]: number }?
	local picks = {}
	for gemId, count in cost do
		local pick = InventoryService.pickGem(data.backpack, data.locked, gemId, count)
		if not pick then
			return nil
		end
		table.insert(picks, pick)
	end
	local changes = {}
	for _, pick in picks do
		for key, n in pick do
			local left = data.backpack[key] - n
			data.backpack[key] = if left > 0 then left else nil
			changes[key] = math.max(left, 0)
		end
	end
	return changes
end

-- Tells the owner about bag changes made by someone else's profile update.
function InventoryService.sendChanges(player: Player, changes: { [string]: number })
	if next(changes) then
		send(player, changes)
	end
end

-- Sends the whole bag once, when the profile loads (later changes are deltas).
function InventoryService.start()
	DataService.onLoaded(function(player, data)
		send(player, table.clone(data.backpack))
	end)
	-- The client asks too, in case the push above arrived before it was listening.
	Net.handle("GetBag", function(player)
		local profile = DataService.get(player)
		if not profile then
			return nil
		end
		return table.clone(profile.backpack), InventoryService.used(player), InventoryService.capacity(player)
	end)
end

return InventoryService
