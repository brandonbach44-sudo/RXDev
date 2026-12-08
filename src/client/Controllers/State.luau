--!strict
-- The client's copy of what the server has told it: currencies, backpack, stats and progress
-- (caves, pickaxes, gear, unlocks, level and XP).
-- Screens read from here and listen to `changed`; only the server changes the real values.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local State = {
	cash = 0,
	dust = 0,
	prisms = 0,
	book = {} :: { [string]: any }, -- gemId -> { found, seen, firstFoundAt, bestKey }
	finds = {} :: { [string]: any }, -- gem key -> { cave, layer, at, oneIn }
	sets = {} :: { [string]: number }, -- finished set id -> time
	storage = {} :: { [string]: number },
	storageUsed = 0,
	storageSize = 0,
	vault = nil :: { [string]: any }?, -- pedestals, mode, signature, locked, keepBest, pedestalCount
	inVaultOf = nil :: number?, -- owner user id while inside a Vault
	-- What decides which mutations are possible: enchants, charms, perks, Ascensions.
	loadout = { enchants = {}, charms = {}, perks = {}, ascensions = 0 } :: { [string]: any },
	secrets = {} :: { [string]: number }, -- secret id -> time first found
	mutationsFound = {} :: { [string]: number }, -- the Mutation Book
	rushUntil = 0, -- Gem Rush end time (os.time), 0 when none
	level = 1,
	xp = 0,
	perkPoints = 0,
	-- { caves, pickaxes = { owned, equipped, levels }, gear, unlocks }; nil until loaded
	progress = nil :: { [string]: any }?,
	bag = {} :: { [string]: number },
	used = 0,
	capacity = 0,
	stats = {} :: { [string]: any },
	pickaxe = nil :: string?, -- equipped pickaxe id (colours the hit sparks)
	-- Companions: { companions, equipped, index, rolls, expeditions, slots, expeditionSlots, decor }
	companions = nil :: { [string]: any }?,
	rollProgress = 0, -- breaks toward roll milestones
	rollBanked = {} :: { [string]: number }, -- unopened rolls by kind
	geodes = {} :: { [string]: number }, -- tostring(cave) -> closed geodes
	drones = {} :: { [string]: any }, -- tostring(cave) -> plots
	tokens = 0, -- Rebirth Tokens
	-- The skill tree: { perks, points, spent, respecs, respecCost, loadouts, loadoutsOpen }
	perks = nil :: { [string]: any }?,
	rebirth = nil :: { [string]: any }?, -- the Rebirth screen's preview (RebirthService.preview)
	pity = nil :: { [string]: number }?, -- Gem Whisperer: pity counters
	streak = 0, -- Lucky Streak: Commons and Uncommons in a row
	-- Fires with the part that changed: "cash", "dust", "prisms", "bag", "stats", "progress",
	-- "xp", "book", "storage", "vault", "where" (entered or left a Vault), "event", "secrets",
	-- "companions", "rolls", "geodes", "drones", "perks", "rebirth" or "pity".
	changed = Signal.new() :: Signal.Signal<string>,
}

function State.ownsCave(cave: number): boolean
	local caves = State.progress and State.progress.caves
	local entry = caves and caves[tostring(cave)]
	return entry ~= nil and entry.owned == true
end

-- Layers open in the cave (0 if the cave is not owned).
function State.layersOpen(cave: number): number
	local caves = State.progress and State.progress.caves
	local entry = caves and caves[tostring(cave)]
	return if entry and entry.owned then entry.layers else 0
end

local function applyProgress(progress: { [string]: any })
	State.progress = progress
	State.pickaxe = progress.pickaxes.equipped
	State.level, State.xp, State.perkPoints = progress.level, progress.xp, progress.perkPoints
	State.changed:Fire("progress")
	State.changed:Fire("xp")
end

function State.isFull(): boolean
	return State.capacity > 0 and State.used >= State.capacity
end

function State.swingSeconds(): number
	return State.stats.swingSeconds or Config.Economy.swingSeconds
end

local function applyBag(changes: { [string]: number }, used: number, capacity: number)
	for key, count in changes do
		if count > 0 then
			State.bag[key] = count
		else
			State.bag[key] = nil
		end
	end
	State.used, State.capacity = used, capacity
	State.changed:Fire("bag")
end

function State.start()
	Net.listen("CurrencyChanged", function(currency)
		if currency.cash ~= State.cash then
			State.cash = currency.cash
			State.changed:Fire("cash")
		end
		if currency.dust ~= State.dust then
			State.dust = currency.dust
			State.changed:Fire("dust")
		end
		if (currency.rebirthTokens or 0) ~= State.tokens then
			State.tokens = currency.rebirthTokens or 0
			State.changed:Fire("rebirth")
		end
		if currency.prisms ~= State.prisms then
			State.prisms = currency.prisms
			State.changed:Fire("prisms")
		end
	end)
	Net.listen("ProgressChanged", applyProgress)
	Net.listen("PerksChanged", function(snapshot)
		State.perks = snapshot
		State.perkPoints = snapshot.points
		State.loadout.perks = snapshot.perks
		if snapshot.pity and not State.pity then
			State.pity = snapshot.pity
			State.changed:Fire("pity")
		end
		State.changed:Fire("perks")
		State.changed:Fire("xp")
	end)
	Net.listen("RebirthChanged", function(preview)
		State.rebirth = preview
		State.changed:Fire("rebirth")
	end)
	Net.listen("GemFound", function(find)
		if find.streak ~= nil then
			State.streak = find.streak
		end
		if find.pity then
			State.pity = find.pity
			State.changed:Fire("pity")
		end
	end)
	Net.listen("EventChanged", function(_index: number, rushUntil: number)
		State.rushUntil = rushUntil
		State.changed:Fire("event")
	end)
	Net.listen("SecretFound", function(secretId: string, info)
		State.secrets[secretId] = State.secrets[secretId] or os.time()
		if info and info.key and info.find then
			State.finds[info.key] = info.find
		end
		State.changed:Fire("secrets")
	end)
	Net.listen("BookChanged", function(gemId: string, entry, flags)
		if flags and flags.newMutation then
			State.mutationsFound[flags.newMutation] = os.time()
		end
		State.book[gemId] = entry
		if flags and flags.key and flags.find then
			State.finds[flags.key] = flags.find
		end
		for _, setId in (flags and flags.sets) or {} do
			State.sets[setId] = os.time()
		end
		State.changed:Fire("book")
	end)
	Net.listen("StorageChanged", function(changes: { [string]: number }, used: number, size: number)
		for key, count in changes do
			if count > 0 then
				State.storage[key] = count
			else
				State.storage[key] = nil
			end
		end
		State.storageUsed, State.storageSize = used, size
		State.changed:Fire("storage")
	end)
	Net.listen("VaultChanged", function(view)
		State.vault = view
		State.changed:Fire("vault")
	end)
	Net.listen("VaultEntered", function(ownerUserId: number?)
		State.inVaultOf = ownerUserId
		State.changed:Fire("where")
	end)
	Net.listen("XPChanged", function(level: number, xp: number, perkPoints: number)
		State.level, State.xp, State.perkPoints = level, xp, perkPoints
		State.changed:Fire("xp")
	end)
	Net.listen("StatsChanged", function(stats)
		State.stats = stats
		State.changed:Fire("stats")
	end)
	Net.listen("InventoryChanged", applyBag)
	Net.listen("CompanionsChanged", function(snapshot)
		State.companions = snapshot
		State.rollBanked = snapshot.rolls.banked
		State.rollProgress = snapshot.rolls.progress
		State.changed:Fire("companions")
		State.changed:Fire("rolls")
	end)
	Net.listen("RollProgress", function(progress: number, banked)
		State.rollProgress, State.rollBanked = progress, banked
		State.changed:Fire("rolls")
	end)
	Net.listen("GeodesChanged", function(geodes)
		State.geodes = geodes
		State.changed:Fire("geodes")
	end)
	Net.listen("DronesChanged", function(drones)
		State.drones = drones
		State.changed:Fire("drones")
	end)

	-- The profile loads a moment after joining; ask until the server has it.
	task.spawn(function()
		for _ = 1, 30 do
			local profile = Net.invoke("GetProfile")
			if profile then
				State.cash = profile.currency.cash
				State.dust = profile.currency.dust
				State.prisms = profile.currency.prisms
				State.tokens = profile.currency.rebirthTokens or 0
				State.book = profile.book or {}
				State.finds = profile.finds or {}
				State.sets = (profile.collection and profile.collection.sets) or {}
				State.mutationsFound = (profile.collection and profile.collection.mutations) or {}
				State.secrets = profile.secrets or {}
				local enchants, charms = {}, {}
				for _, slot in profile.pickaxes.enchants or {} do
					enchants[slot.id] = true
				end
				for _, id in profile.charms.equipped or {} do
					charms[id] = true
				end
				State.loadout = {
					enchants = enchants,
					charms = charms,
					perks = profile.perks or {},
					ascensions = profile.ascensions or 0,
				}
				State.rushUntil = (game:GetService("ReplicatedStorage"):GetAttribute("GemRushUntil") :: number?) or 0
				State.changed:Fire("cash")
				State.changed:Fire("dust")
				State.changed:Fire("prisms")
				State.changed:Fire("book")
				local storage, storageUsed, size, view = Net.invoke("GetVault")
				if storage then
					State.storage, State.storageUsed, State.storageSize, State.vault = storage, storageUsed, size, view
					State.changed:Fire("storage")
					State.changed:Fire("vault")
				end
				if not State.progress then
					applyProgress({
						caves = profile.caves,
						pickaxes = profile.pickaxes,
						gear = profile.gear,
						unlocks = profile.unlocks or {},
						level = profile.level,
						xp = profile.xp,
						perkPoints = profile.perkPoints,
						rebirths = profile.rebirths,
					})
				end
				State.geodes = profile.geodes or {}
				State.changed:Fire("geodes")
				local companions = Net.invoke("GetCompanions")
				if companions then
					State.companions = companions
					State.rollBanked = companions.rolls.banked
					State.rollProgress = companions.rolls.progress
					State.changed:Fire("companions")
					State.changed:Fire("rolls")
				end
				local drones = Net.invoke("GetDrones")
				if drones then
					State.drones = drones
					State.changed:Fire("drones")
				end
				local bag, used, capacity = Net.invoke("GetBag")
				if bag then
					State.bag = {}
					applyBag(bag, used, capacity)
				end
				return
			end
			task.wait(1)
		end
		warn("[State] profile did not load")
	end)
end

return State
