--!strict
-- Purchases that move a player forward: caves and depth layers (at their gates), pickaxes,
-- pickaxe upgrades, gear, Auto-Swing and the Auto-Miner (at the Forge). Prices, forge gems and upgrade costs
-- come from Config; the server re-checks money, gems, ownership and range on every request.
-- Opened caves and layers stay open forever (rebirth leaves them alone). Prices go through
-- Shared.Prices: Swift Climb (pickaxes below your best), Cheapskate (gear and upgrades) and
-- Deep Delver (layers). Buying a pickaxe better than any before raises bestPickaxe.
--
-- The Forge is a part tagged "Forge" (in a cave camp until Gem Plaza exists); the client opens
-- the Forge screen from its ProximityPrompt and every Forge purchase must be made near one.
--
-- Each request answers (ok, reason?). Reasons: "owned", "locked", "cash", "gems", "far",
-- "max", "rebirths", "unknown".
--
-- API: ProgressionService.buyCave(player, cave), .buyLayer(player, cave, layer),
--      .buyPickaxe(player, id), .equipPickaxe(player, id), .upgradePickaxe(player),
--      .buyGear(player, slot, id), .buyAutoSwing(player), .buyAutoMiner(player), .snapshot(profile)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Prices = require(ReplicatedStorage.Shared.Prices)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local InventoryService = require(script.Parent.InventoryService)
local NodeService = require(script.Parent.NodeService)
local CharacterService = require(script.Parent.CharacterService)
local TravelService = require(script.Parent.TravelService)

type Profile = Types.Profile

local FORGE_TAG = "Forge"

local GEAR = {
	helmet = { list = Config.Gear.helmets, byId = Config.Gear.helmetsById },
	backpack = { list = Config.Gear.backpacks, byId = Config.Gear.backpacksById },
	gloves = { list = Config.Gear.gloves, byId = Config.Gear.glovesById },
	boots = { list = Config.Gear.boots, byId = Config.Gear.bootsById },
} :: { [string]: { list: { any }, byId: { [string]: any } } }

local ProgressionService = {}

-- What the client needs to draw the Forge, gates and level bar.
function ProgressionService.snapshot(profile: Profile): { [string]: any }
	return {
		caves = table.clone(profile.caves),
		pickaxes = {
			owned = table.clone(profile.pickaxes.owned),
			equipped = profile.pickaxes.equipped,
			levels = table.clone(profile.pickaxes.levels),
		},
		gear = table.clone(profile.gear),
		unlocks = table.clone(profile.unlocks),
		level = profile.level,
		xp = profile.xp,
		perkPoints = profile.perkPoints,
		rebirths = profile.rebirths,
		ascensions = profile.ascensions,
		bestPickaxe = profile.bestPickaxe,
		tokenShop = table.clone(profile.tokenShop),
	}
end

local function nearForge(player: Player): boolean
	for _, forge in CollectionService:GetTagged(FORGE_TAG) do
		if forge:IsA("BasePart") and TravelService.near(player, forge) then
			return true
		end
	end
	return false
end

local function changed(player: Player, statsToo: boolean)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	if statsToo then
		StatService.recompute(player)
	end
	Net.fire("ProgressChanged", player, ProgressionService.snapshot(profile))
end

-- Pays `price` cash (and `gems`, { [gemId] = count }) and runs `apply` in one profile update.
-- Returns nil on success or the reason it failed; nothing changes on failure.
local function pay(player: Player, price: number, gems: { [string]: number }?, apply: (Profile) -> ()): string?
	local reason: string? = "unknown"
	local bagChanges: { [string]: number }? = nil
	DataService.update(player, function(data)
		if data.currency.cash < price then
			reason = "cash"
			return
		end
		if gems and next(gems) then
			bagChanges = InventoryService.takeGems(data, gems)
			if not bagChanges then
				reason = "gems"
				return
			end
		end
		data.currency.cash -= price
		apply(data)
		reason = nil
	end)
	if bagChanges then
		InventoryService.sendChanges(player, bagChanges)
	end
	return reason
end

local function answer(reason: string?): (boolean, string?)
	return reason == nil, reason
end

function ProgressionService.buyCave(player: Player, caveId: number): (boolean, string?)
	local profile = DataService.get(player)
	local cave = Config.Caves.list[caveId]
	if not (profile and cave) or caveId < 2 then
		return false, "unknown"
	end
	local entry = profile.caves[tostring(caveId)]
	if entry and entry.owned then
		return false, "owned"
	end
	local above = profile.caves[tostring(caveId - 1)]
	if not (above and above.owned) then
		return false, "locked" -- one linear descent: open the cave above first
	end
	if profile.stats.totalRebirths < cave.requiresRebirths then
		return false, "rebirths"
	end
	if not TravelService.near(player, TravelService.gate(caveId, 1)) then
		return false, "far"
	end
	local reason = pay(player, cave.price, nil, function(data)
		data.caves[tostring(caveId)] = { owned = true, layers = 1 }
	end)
	if reason == nil then
		Net.fire("Purchased", player, "cave", caveId) -- first, so the gate animates open
		NodeService.refresh(player)
		changed(player, false)
	end
	return answer(reason)
end

function ProgressionService.buyLayer(player: Player, caveId: number, layer: number): (boolean, string?)
	local profile = DataService.get(player)
	if not (profile and Config.Caves.list[caveId] and Config.Caves.layers[layer]) or layer < 2 then
		return false, "unknown"
	end
	local entry = profile.caves[tostring(caveId)]
	if not (entry and entry.owned) then
		return false, "locked"
	end
	if layer <= entry.layers then
		return false, "owned"
	end
	if layer ~= entry.layers + 1 then
		return false, "locked" -- layers open in order
	end
	if not TravelService.near(player, TravelService.gate(caveId, layer)) then
		return false, "far"
	end
	local price = Prices.layer(caveId, layer, StatService.get(player, "layerDiscount"))
	local reason = pay(player, price, nil, function(data)
		data.caves[tostring(caveId)].layers = layer
	end)
	if reason == nil then
		Net.fire("Purchased", player, "layer", caveId, layer)
		NodeService.refresh(player)
		changed(player, false)
	end
	return answer(reason)
end

function ProgressionService.buyPickaxe(player: Player, id: string): (boolean, string?)
	local profile = DataService.get(player)
	local pickaxe = Config.Pickaxes.byId[id]
	if not (profile and pickaxe) then
		return false, "unknown"
	end
	if profile.pickaxes.owned[id] then
		return false, "owned"
	end
	if not nearForge(player) then
		return false, "far"
	end
	local reason = pay(player, Prices.pickaxe(profile, id), pickaxe.forgeGems, function(data)
		data.pickaxes.owned[id] = true
		data.pickaxes.levels[id] = 0
		data.pickaxes.equipped = id
		local best = Config.Pickaxes.byId[data.bestPickaxe]
		if not best or pickaxe.order > best.order then
			data.bestPickaxe = id
		end
	end)
	if reason == nil then
		changed(player, true)
		CharacterService.refresh(player)
		Net.fire("Purchased", player, "pickaxe", id, next(pickaxe.forgeGems) ~= nil)
	end
	return answer(reason)
end

function ProgressionService.equipPickaxe(player: Player, id: string): (boolean, string?)
	local profile = DataService.get(player)
	if not (profile and Config.Pickaxes.byId[id]) then
		return false, "unknown"
	end
	if not profile.pickaxes.owned[id] then
		return false, "locked"
	end
	if profile.pickaxes.equipped == id then
		return true
	end
	DataService.update(player, function(data)
		data.pickaxes.equipped = id
	end)
	changed(player, true)
	CharacterService.refresh(player)
	return true
end

function ProgressionService.upgradePickaxe(player: Player): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	local id = profile.pickaxes.equipped
	local level = profile.pickaxes.levels[id] or 0
	if not Config.Pickaxes.canUpgrade(id) then
		return false, "locked" -- the Wooden pickaxe has no upgrades
	end
	if level >= Config.Pickaxes.upgrade.maxLevel then
		return false, "max"
	end
	if not nearForge(player) then
		return false, "far"
	end
	local cost = Prices.upgrade(id, level + 1, StatService.get(player, "upgradeDiscount"))
	local reason = pay(player, cost, nil, function(data)
		data.pickaxes.levels[id] = level + 1
	end)
	if reason == nil then
		changed(player, true)
		Net.fire("Purchased", player, "upgrade", id, level + 1)
	end
	return answer(reason)
end

-- Gear is bought outright and replaces the slot's item; only a better (pricier) item is sold.
function ProgressionService.buyGear(player: Player, slot: string, id: string): (boolean, string?)
	local profile = DataService.get(player)
	local kind = GEAR[slot]
	local item = kind and kind.byId[id]
	if not (profile and item) then
		return false, "unknown"
	end
	local current = kind.byId[(profile.gear :: any)[slot]]
	if current and item.price <= current.price then
		return false, "owned"
	end
	if not nearForge(player) then
		return false, "far"
	end
	local reason = pay(player, Prices.gear(item.price, StatService.get(player, "upgradeDiscount")), nil, function(data)
		(data.gear :: any)[slot] = id
	end)
	if reason == nil then
		changed(player, true)
		Net.fire("Purchased", player, "gear", id, slot)
		if slot == "backpack" then -- show the new capacity at once
			Net.fire("InventoryChanged", player, {}, InventoryService.used(player), InventoryService.capacity(player))
		end
	end
	return answer(reason)
end

function ProgressionService.buyAutoSwing(player: Player): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	if profile.unlocks.autoSwing then
		return false, "owned"
	end
	if not nearForge(player) then
		return false, "far"
	end
	local reason = pay(player, Config.Economy.autoSwing.price, nil, function(data)
		data.unlocks.autoSwing = true
	end)
	if reason == nil then
		changed(player, false)
		Net.fire("Purchased", player, "autoSwing", "autoSwing")
	end
	return answer(reason)
end

-- The Auto-Miner: Cave 3 owned and 250K cash, at the Forge.
function ProgressionService.buyAutoMiner(player: Player): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	if profile.unlocks.autoMiner then
		return false, "owned"
	end
	local needed = profile.caves[tostring(Config.Economy.autoMiner.cave)]
	if not (needed and needed.owned) then
		return false, "locked"
	end
	if not nearForge(player) then
		return false, "far"
	end
	local reason = pay(player, Config.Economy.autoMiner.price, nil, function(data)
		data.unlocks.autoMiner = true
	end)
	if reason == nil then
		changed(player, false)
		Net.fire("Purchased", player, "autoMiner", "autoMiner")
	end
	return answer(reason)
end

-- Sends the progress snapshot again (after a rebirth or a token purchase).
function ProgressionService.send(player: Player)
	changed(player, true)
end

function ProgressionService.start()
	Net.handle("BuyCave", ProgressionService.buyCave)
	Net.handle("BuyLayer", ProgressionService.buyLayer)
	Net.handle("BuyPickaxe", ProgressionService.buyPickaxe)
	Net.handle("EquipPickaxe", ProgressionService.equipPickaxe)
	Net.handle("UpgradePickaxe", ProgressionService.upgradePickaxe)
	Net.handle("BuyGear", ProgressionService.buyGear)
	Net.handle("BuyAutoSwing", ProgressionService.buyAutoSwing)
	Net.handle("BuyAutoMiner", ProgressionService.buyAutoMiner)
	DataService.onLoaded(function(player, data)
		Net.fire("ProgressChanged", player, ProgressionService.snapshot(data))
	end)
end

return ProgressionService
