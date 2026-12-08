--!strict
-- Gems the player holds, always as counts under "gemId|size|quality|mutation" keys:
--   * the backpack, for the current mining trip
--   * Vault storage (docs/gdd/13-vault-and-style.md): Send to Vault works from anywhere;
--     storage starts at 500 gems (upgrades arrive in milestone 10)
--   * pedestals: one gem each, taken out of storage while on display, so a displayed gem can
--     never be sold; Best-of mode fills them with the most valuable or rarest gems
--   * locks: a locked key never sells
--   * keep-best: copies marked at find time go to the Vault, not the cart, when the bag is sold
--   * the Signature Gem: a gem key the player has found (default: their rarest find)
-- The owner gets only what changed: InventoryChanged (bag), StorageChanged, VaultChanged.
--
-- API: add, clear, used, capacity, isFull, sendToVault, takeFromVault, setLocked, display,
--      setMode, setSignature, signatureOf, keepBestRule, moveKeptToVault, storageUsed
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)

type Profile = Types.Profile

local MODES = { manual = true, value = true, rarest = true }
local KEEP_FROM_RANK = 4 -- Epic and better are always kept (docs/gdd/05-gems.md, keep-best)

local InventoryService = {}

-- Sets a count, removing the key at zero (counts tables never hold zeros).
local function setCount(counts: { [string]: number }, key: string, value: number)
	if value > 0 then
		counts[key] = value
	else
		counts[key] = nil
	end
end

local vaultListeners: { (Player) -> () } = {}

---------------------------------------------------------------- backpack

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

-- Adds gems to the backpack. `keep` marks them for the Vault under the keep-best rules.
function InventoryService.add(player: Player, key: string, count: number, keep: boolean?): boolean
	assert(GemInfo.describe(key), `InventoryService.add: bad gem key {key}`)
	local newCount
	local ok = DataService.update(player, function(data)
		newCount = (data.backpack[key] or 0) + count
		data.backpack[key] = newCount
		if keep then
			data.keep[key] = (data.keep[key] or 0) + count
		end
	end)
	if ok then
		send(player, { [key] = newCount })
	end
	return ok
end

-- Removes every copy of the given keys from the backpack. Returns { [key] = count removed }.
function InventoryService.clear(player: Player, keys: { string }): { [string]: number }
	local removed: { [string]: number } = {}
	DataService.update(player, function(data)
		for _, key in keys do
			local count = data.backpack[key]
			if count then
				removed[key] = count
				data.backpack[key] = nil
				data.keep[key] = nil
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
-- purchase pays cash and gems in one step. Returns nil (and changes nothing) if any is short.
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
			setCount(data.backpack, key, left)
			setCount(data.keep, key, math.min(data.keep[key] or 0, left))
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

---------------------------------------------------------------- keep-best

-- Pure: should this find be kept? Keep-best (on by default) keeps the first copy of a gem,
-- a new personal record, anything Epic and above, and every Prized gem.
function InventoryService.keepBestRule(
	profile: Profile,
	info: GemInfo.Info,
	firstFind: boolean,
	newRecord: boolean
): boolean
	if profile.settings.keepBest == false or info.fool then
		return false
	end
	return firstFind or newRecord or info.prized or info.secret or info.tier.rank >= KEEP_FROM_RANK
end

---------------------------------------------------------------- storage

-- Pure: gems in storage (each gem counts as one, whatever its size).
function InventoryService.storageUsed(storage: { [string]: number }): number
	local total = 0
	for _, count in storage do
		total += count
	end
	return total
end

local function sendStorage(player: Player, changes: { [string]: number })
	local profile = DataService.get(player)
	if not profile or not next(changes) then
		return
	end
	Net.fire("StorageChanged", player, changes, InventoryService.storageUsed(profile.storage), profile.storageSize)
end

-- Pure: the Signature Gem key: the chosen one, or the rarest find on record.
function InventoryService.signatureOf(profile: Profile): string?
	if profile.signatureGem and profile.finds[profile.signatureGem] then
		return profile.signatureGem
	end
	local best, bestOneIn = nil, 0
	for key, find in profile.finds do
		if find.oneIn > bestOneIn then
			best, bestOneIn = key, find.oneIn
		end
	end
	return best
end

-- The Vault snapshot the client draws its screens from.
function InventoryService.vaultView(profile: Profile): { [string]: any }
	return {
		pedestals = table.clone(profile.pedestals),
		mode = profile.vault.mode,
		signature = InventoryService.signatureOf(profile),
		chosenSignature = profile.signatureGem,
		locked = table.clone(profile.locked),
		keepBest = profile.settings.keepBest ~= false,
		pedestalCount = Config.Economy.vault.pedestalsStart,
	}
end

local function vaultChanged(player: Player)
	local profile = DataService.get(player)
	if profile then
		Net.fire("VaultChanged", player, InventoryService.vaultView(profile))
	end
	for _, listener in vaultListeners do
		task.spawn(listener, player)
	end
end

-- VaultService listens to redraw the player's pedestals and Signature Gem.
function InventoryService.onVaultChanged(fn: (Player) -> ())
	table.insert(vaultListeners, fn)
end

-- Pure: the keys Best-of mode puts on `slots` pedestals, from the gems in `pool` (storage plus
-- what is on display): one copy each, most valuable or rarest first.
function InventoryService.bestOf(
	pool: { [string]: number },
	finds: { [string]: Types.FindInfo },
	mode: string,
	slots: number
): { string }
	local keys = {}
	for key, count in pool do
		if count > 0 and GemInfo.describe(key) then
			table.insert(keys, key)
		end
	end
	local function score(key: string): number
		if mode == "rarest" then
			local find = finds[key]
			return if find then find.oneIn else 0
		end
		return (GemInfo.describe(key) :: GemInfo.Info).value
	end
	table.sort(keys, function(a, b)
		local sa, sb = score(a), score(b)
		if sa ~= sb then
			return sa > sb
		end
		return a < b
	end)
	local out = {}
	for i = 1, math.min(slots, #keys) do
		out[i] = keys[i]
	end
	return out
end

-- Re-fills the pedestals in Best-of mode. Runs inside a profile update.
local function refillBestOf(data: Profile, storageChanges: { [string]: number })
	if data.vault.mode == "manual" then
		return
	end
	local pool = table.clone(data.storage)
	for _, key in data.pedestals do
		pool[key] = (pool[key] or 0) + 1
	end
	local picks = InventoryService.bestOf(pool, data.finds, data.vault.mode, Config.Economy.vault.pedestalsStart)
	-- Everything back into storage, then the picks out of it.
	for slot, key in data.pedestals do
		data.storage[key] = (data.storage[key] or 0) + 1
		data.pedestals[slot] = nil
	end
	for i, key in picks do
		data.storage[key] -= 1
		if data.storage[key] <= 0 then
			data.storage[key] = nil
		end
		data.pedestals[tostring(i)] = key
	end
	for key in pool do
		storageChanges[key] = data.storage[key] or 0
	end
end

-- Moves backpack keys into storage, as many copies as fit. Returns the number moved.
function InventoryService.sendToVault(player: Player, keys: { string }): number
	local bagChanges, storageChanges = {}, {}
	local moved = 0
	DataService.update(player, function(data)
		local room = data.storageSize - InventoryService.storageUsed(data.storage)
		for _, key in keys do
			local count = data.backpack[key]
			if type(key) == "string" and count and room > 0 then
				local n = math.min(count, room)
				room -= n
				moved += n
				local left = count - n
				setCount(data.backpack, key, left)
				setCount(data.keep, key, math.min(data.keep[key] or 0, left))
				data.storage[key] = (data.storage[key] or 0) + n
				bagChanges[key] = left
				storageChanges[key] = data.storage[key]
			end
		end
		if moved > 0 then
			refillBestOf(data, storageChanges)
		end
	end)
	InventoryService.sendChanges(player, bagChanges)
	sendStorage(player, storageChanges)
	if moved > 0 then
		local profile = DataService.get(player)
		if profile and profile.vault.mode ~= "manual" then
			vaultChanged(player)
		end
	end
	return moved
end

-- Moves the keep-best copies in the backpack into storage (before a sale). Returns how many.
function InventoryService.moveKeptToVault(player: Player): number
	local profile = DataService.get(player)
	if not profile or not next(profile.keep) then
		return 0
	end
	local bagChanges, storageChanges = {}, {}
	local moved = 0
	DataService.update(player, function(data)
		local room = data.storageSize - InventoryService.storageUsed(data.storage)
		for key, keepCount in data.keep do
			local count = data.backpack[key] or 0
			local n = math.min(keepCount, count, room)
			if n > 0 then
				room -= n
				moved += n
				local left = count - n
				setCount(data.backpack, key, left)
				data.storage[key] = (data.storage[key] or 0) + n
				bagChanges[key] = left
				storageChanges[key] = data.storage[key]
			end
		end
		data.keep = {}
		if moved > 0 then
			refillBestOf(data, storageChanges)
		end
	end)
	InventoryService.sendChanges(player, bagChanges)
	sendStorage(player, storageChanges)
	if moved > 0 then
		vaultChanged(player)
	end
	return moved
end

-- Moves copies of a key from storage back to the backpack, as many as the bag has room for.
function InventoryService.takeFromVault(player: Player, key: string, count: number): number
	local info = GemInfo.describe(key)
	if not info or count < 1 then
		return 0
	end
	local moved = 0
	local bagChanges, storageChanges = {}, {}
	local room = InventoryService.capacity(player) - InventoryService.used(player)
	DataService.update(player, function(data)
		local have = data.storage[key] or 0
		moved = math.min(have, count, math.floor(room / info.slots))
		if moved > 0 then
			setCount(data.storage, key, have - moved)
			data.backpack[key] = (data.backpack[key] or 0) + moved
			bagChanges[key] = data.backpack[key]
			storageChanges[key] = data.storage[key] or 0
		end
	end)
	InventoryService.sendChanges(player, bagChanges)
	sendStorage(player, storageChanges)
	return moved
end

-- Locks or unlocks a key (wherever its copies are). Locked keys never sell.
function InventoryService.setLocked(player: Player, key: string, locked: boolean): boolean
	if not GemInfo.describe(key) then
		return false
	end
	DataService.update(player, function(data)
		if locked then
			data.locked[key] = true
		else
			data.locked[key] = nil
		end
	end)
	vaultChanged(player)
	return true
end

---------------------------------------------------------------- pedestals and Signature

-- Puts a stored gem on pedestal `slot`, or takes the gem off it when `key` is nil. Placing a gem
-- by hand switches Best-of mode off. Returns false if the slot or gem is not valid.
function InventoryService.display(player: Player, slot: number, key: string?): boolean
	local profile = DataService.get(player)
	if not profile or slot < 1 or slot > Config.Economy.vault.pedestalsStart or slot % 1 ~= 0 then
		return false
	end
	if key and ((profile.storage[key] or 0) < 1 or not GemInfo.describe(key)) then
		return false
	end
	local storageChanges = {}
	DataService.update(player, function(data)
		local id = tostring(slot)
		local old = data.pedestals[id]
		if old then
			data.storage[old] = (data.storage[old] or 0) + 1
			storageChanges[old] = data.storage[old]
			data.pedestals[id] = nil
		end
		if key then
			data.storage[key] -= 1
			if data.storage[key] <= 0 then
				data.storage[key] = nil
			end
			storageChanges[key] = data.storage[key] or 0
			data.pedestals[id] = key
		end
		data.vault.mode = "manual"
	end)
	sendStorage(player, storageChanges)
	vaultChanged(player)
	return true
end

-- Sets Best-of mode ("value" or "rarest") and fills the pedestals, or "manual" to stop.
function InventoryService.setMode(player: Player, mode: string): boolean
	if not MODES[mode] then
		return false
	end
	local storageChanges = {}
	DataService.update(player, function(data)
		data.vault.mode = mode
		refillBestOf(data, storageChanges)
	end)
	sendStorage(player, storageChanges)
	vaultChanged(player)
	return true
end

-- Chooses the Signature Gem (a key the player has found), or nil for "my rarest find".
function InventoryService.setSignature(player: Player, key: string?): boolean
	local profile = DataService.get(player)
	if not profile or (key and not profile.finds[key]) then
		return false
	end
	DataService.update(player, function(data)
		data.signatureGem = key
	end)
	vaultChanged(player)
	return true
end

function InventoryService.setKeepBest(player: Player, on: boolean)
	DataService.update(player, function(data)
		data.settings.keepBest = on
		if not on then
			data.keep = {}
		end
	end)
	vaultChanged(player)
end

---------------------------------------------------------------- start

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
	Net.handle("GetVault", function(player)
		local profile = DataService.get(player)
		if not profile then
			return nil
		end
		return table.clone(profile.storage),
			InventoryService.storageUsed(profile.storage),
			profile.storageSize,
			InventoryService.vaultView(profile)
	end)
	Net.handle("SendToVault", function(player, keys: { string })
		return InventoryService.sendToVault(player, keys)
	end)
	Net.handle("TakeFromVault", function(player, key: string, count: number)
		return InventoryService.takeFromVault(player, key, count)
	end)
	Net.handle("Lock", function(player, key: string, locked: boolean)
		return InventoryService.setLocked(player, key, locked)
	end)
	Net.handle("Display", function(player, slot: number, key: string?)
		return InventoryService.display(player, slot, key)
	end)
	Net.handle("SetPedestalMode", function(player, mode: string)
		return InventoryService.setMode(player, mode)
	end)
	Net.handle("SetSignature", function(player, key: string?)
		return InventoryService.setSignature(player, key)
	end)
	Net.handle("SetKeepBest", function(player, on: boolean)
		InventoryService.setKeepBest(player, on)
		return true
	end)
end

return InventoryService
