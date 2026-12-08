--!strict
-- The skill tree (docs/gdd/15-skill-tree.md): buying perk ranks, respecs and loadouts.
--   * A rank costs its perk's points; a perk's tier opens once enough points are spent in the
--     tiers above it in its branch (Config.Perks.tierPoints).
--   * Respec: every point comes back. The first is free; later ones cost cash rising with level
--     (Config.Rebirth.respec).
--   * Loadouts: from Rebirth 5, 3 saved trees, swapped for free at the skill statue (a part
--     tagged "SkillStatue"). Loading refunds the current tree and buys the saved one.
-- Perks feed StatService (every perk stat, and `keys` for KEY perks), so every change recomputes.
--
-- Each request answers (ok, reason?). Reasons: "points", "max", "locked", "cash", "far",
-- "rebirths", "empty", "unknown".
--
-- API: PerkService.buyRank(player, id), .respec(player), .saveLoadout(player, slot),
--      .loadLoadout(player, slot), .has(player, key), .snapshot(profile)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local TravelService = require(script.Parent.TravelService)

type Profile = Types.Profile

local STATUE_TAG = "SkillStatue"
local Perks = Config.Perks

local PerkService = {}

-- What the Skill Tree screen needs.
function PerkService.snapshot(profile: Profile): { [string]: any }
	local _, spent = Perks.spent(profile.perks)
	local loadouts = {}
	for i = 1, Perks.loadouts.count do
		local saved = profile.perkLoadouts[i]
		loadouts[i] = if saved then table.clone(saved) else false
	end
	return {
		perks = table.clone(profile.perks),
		points = profile.perkPoints,
		spent = spent,
		respecs = profile.perkRespecs,
		respecCost = RebirthRules.respecCost(profile.level, profile.perkRespecs),
		loadouts = loadouts,
		loadoutsOpen = profile.stats.totalRebirths >= Perks.loadouts.fromRebirths,
		-- Gem Whisperer shows pity on the HUD; it needs the counters to start from.
		pity = if (profile.perks.GemWhisperer or 0) > 0 then table.clone(profile.pity) else nil,
	}
end

local function changed(player: Player)
	StatService.recompute(player)
	local profile = DataService.get(player)
	if profile then
		Net.fire("PerksChanged", player, PerkService.snapshot(profile))
	end
end

-- True if the player owns the KEY perk that enables `key`.
function PerkService.has(player: Player, key: string): boolean
	local profile = DataService.get(player)
	local perk = Perks.byKey[key]
	return profile ~= nil and perk ~= nil and (profile.perks[perk.id] or 0) > 0
end

function PerkService.buyRank(player: Player, id: string): (boolean, string?)
	local profile = DataService.get(player)
	local perk = Perks.byId[id]
	if not (profile and perk) then
		return false, "unknown"
	end
	local rank = profile.perks[id] or 0
	if rank >= perk.ranks then
		return false, "max"
	end
	if not Perks.tierOpen(profile.perks, perk.branch, perk.tier) then
		return false, "locked"
	end
	if profile.perkPoints < perk.cost then
		return false, "points"
	end
	local ok = false
	DataService.update(player, function(data)
		local nextRanks = table.clone(data.perks)
		nextRanks[id] = (nextRanks[id] or 0) + 1
		if data.perkPoints < perk.cost or not Perks.valid(nextRanks) then
			return
		end
		data.perks = nextRanks
		data.perkPoints -= perk.cost
		ok = true
	end)
	if not ok then
		return false, "locked"
	end
	changed(player)
	Net.fire("PerkBought", player, id, rank + 1)
	return true
end

function PerkService.respec(player: Player): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	local _, spent = Perks.spent(profile.perks)
	if spent <= 0 then
		return false, "empty"
	end
	local cost = RebirthRules.respecCost(profile.level, profile.perkRespecs)
	if profile.currency.cash < cost then
		return false, "cash"
	end
	DataService.update(player, function(data)
		data.currency.cash -= cost
		data.perkPoints += spent
		data.perks = {}
		data.perkRespecs += 1
	end)
	changed(player)
	Net.fire("PerksRespecced", player, spent)
	return true
end

local function nearStatue(player: Player): boolean
	for _, statue in CollectionService:GetTagged(STATUE_TAG) do
		if statue:IsA("BasePart") and TravelService.near(player, statue) then
			return true
		end
	end
	return false
end

local function slotOk(profile: Profile, slot: number): string?
	if slot < 1 or slot > Perks.loadouts.count then
		return "unknown"
	end
	if profile.stats.totalRebirths < Perks.loadouts.fromRebirths then
		return "rebirths"
	end
	return nil
end

-- Saves the current tree into a loadout slot.
function PerkService.saveLoadout(player: Player, slot: number): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	local reason = slotOk(profile, slot)
	if reason then
		return false, reason
	end
	DataService.update(player, function(data)
		for i = #data.perkLoadouts + 1, slot - 1 do
			data.perkLoadouts[i] = {}
		end
		data.perkLoadouts[slot] = table.clone(data.perks)
	end)
	changed(player)
	return true
end

-- Swaps to a saved loadout, free, at the skill statue.
function PerkService.loadLoadout(player: Player, slot: number): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	local reason = slotOk(profile, slot)
	if reason then
		return false, reason
	end
	local saved = profile.perkLoadouts[slot]
	if not saved or next(saved) == nil then
		return false, "empty"
	end
	if not nearStatue(player) then
		return false, "far"
	end
	local _, spentNow = Perks.spent(profile.perks)
	local _, cost = Perks.spent(saved)
	if not Perks.valid(saved) then
		return false, "unknown"
	end
	if cost > profile.perkPoints + spentNow then
		return false, "points"
	end
	DataService.update(player, function(data)
		data.perkPoints = data.perkPoints + spentNow - cost
		data.perks = table.clone(saved)
	end)
	changed(player)
	Net.fire("PerksRespecced", player, 0)
	return true
end

function PerkService.start()
	Net.handle("GetPerks", function(player)
		local profile = DataService.get(player)
		return if profile then PerkService.snapshot(profile) else nil
	end)
	Net.handle("BuyPerk", PerkService.buyRank)
	Net.handle("Respec", PerkService.respec)
	Net.handle("SaveLoadout", PerkService.saveLoadout)
	Net.handle("LoadLoadout", PerkService.loadLoadout)
	DataService.onLoaded(function(player, data)
		Net.fire("PerksChanged", player, PerkService.snapshot(data))
	end)
end

return PerkService
