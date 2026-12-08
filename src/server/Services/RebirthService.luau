--!strict
-- Rebirth, Ascension and the token shop (docs/gdd/00-overview.md, Rebirth and prestige; numbers
-- in Config.Rebirth; the rules both sides use in Shared.RebirthRules).
--
-- Both happen at the rebirth altar (a part tagged "RebirthAltar" in Gem Plaza) and need Cave 5
-- and the next reset's cash cost. A rebirth pays Rebirth Tokens and raises n; the reset that
-- completes an Ascension (the 25th in Ascension 0, the 10th after) is the Ascension instead:
-- n back to 0, A + 1, tokens and the token shop reset, +4 perk points (up to 100 from Ascensions).
-- What resets and what stays is listed in Shared.RebirthRules. Before the reset, keep-best gems
-- go to the Vault; locked gems stay in the backpack.
--
-- Each request answers (ok, reason?). Reasons: "far", "cave", "cash", "ascend" (the next reset
-- is an Ascension), "rebirth" (it is not yet), "tokens", "max", "unknown".
--
-- API: RebirthService.preview(profile), .rebirth(player), .ascend(player),
--      .buyToken(player, id), .reset(data, ascending) (pure on a profile table; tests use it)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local CharacterService = require(script.Parent.CharacterService)
local TravelService = require(script.Parent.TravelService)
local ProgressionService = require(script.Parent.ProgressionService)
local AutomationService = require(script.Parent.AutomationService)

type Profile = Types.Profile

local ALTAR_TAG = "RebirthAltar"
local Rebirth = Config.Rebirth

local RebirthService = {}

-- What the Rebirth screen shows: the exact luck gain, the cost, tokens, the Head Start pickaxe
-- and the token shop.
function RebirthService.preview(profile: Profile): { [string]: any }
	local ascending = RebirthRules.ascensionNext(profile.rebirths, profile.ascensions)
	local luckNow, luckAfter = RebirthRules.luckAfter(profile.rebirths, profile.ascensions)
	local ascensionsAfter = profile.ascensions + (if ascending then 1 else 0)
	local headStartLevel = if ascending then 0 else RebirthRules.tokenLevel(profile, "HeadStart")
	local shop = {}
	for _, item in Rebirth.tokenShop do
		shop[item.id] = RebirthRules.tokenLevel(profile, item.id)
	end
	return {
		rebirths = profile.rebirths,
		ascensions = profile.ascensions,
		totalRebirths = profile.stats.totalRebirths,
		ascending = ascending,
		resetsLeft = RebirthRules.resetsPerAscension(profile.ascensions) - profile.rebirths,
		cost = RebirthRules.cost(profile.rebirths, profile.ascensions),
		blocker = RebirthRules.blocker(profile),
		luckNow = luckNow,
		luckAfter = luckAfter,
		tokens = profile.currency.rebirthTokens,
		tokensEarned = if ascending then 0 else RebirthRules.tokensFor(profile),
		bestRank = profile.run.bestRank,
		headStart = RebirthRules.headStart(profile.bestPickaxe, ascensionsAfter, headStartLevel),
		perkPoints = if ascending then RebirthService.ascensionPoints(profile.ascensions) else 0,
		shop = shop,
	}
end

-- Perk points the next Ascension gives (none past the cap).
function RebirthService.ascensionPoints(ascensionsBefore: number): number
	local a = Rebirth.ascension
	local given = ascensionsBefore * a.skillPoints
	return math.clamp(a.maxSkillPoints - given, 0, a.skillPoints)
end

-- The backpack copy Gem Memory keeps: the best tier, then the most valuable.
local function memoryGem(backpack: { [string]: number }, locked: { [string]: boolean }): string?
	local best, bestRank, bestValue = nil, -1, -1
	for key in backpack do
		local info = GemInfo.describe(key)
		if info and not locked[key] and not info.fool then
			local rank = info.tier.rank
			if rank > bestRank or (rank == bestRank and info.value > bestValue) then
				best, bestRank, bestValue = key, rank, info.value
			end
		end
	end
	return best
end

-- Pure on a profile table: applies a rebirth (or an Ascension) and returns the backpack changes
-- ({ [key] = new count }) and the tokens paid. Cost is not taken here.
function RebirthService.reset(data: Profile, ascending: boolean, now: number?): ({ [string]: number }, number)
	local tokens = if ascending then 0 else RebirthRules.tokensFor(data)
	local headStartLevel = if ascending then 0 else RebirthRules.tokenLevel(data, "HeadStart")
	local earlyAutomation = not ascending and RebirthRules.tokenLevel(data, "EarlyAutomation") > 0
	local pityKeep = 0
	local pityLevel = RebirthRules.tokenLevel(data, "PityMemory")
	if not ascending and pityLevel > 0 then
		pityKeep = RebirthRules.tokenItem("PityMemory").levels[pityLevel]
	end
	local gemMemory = not ascending and RebirthRules.tokenLevel(data, "GemMemory") > 0
	local ascensionsAfter = data.ascensions + (if ascending then 1 else 0)

	-- Cash, pickaxes (Head Start), pickaxe levels and gear.
	data.currency.cash = 0
	local start = RebirthRules.headStart(data.bestPickaxe, ascensionsAfter, headStartLevel)
	local starting = Config.Pickaxes.starting
	data.pickaxes.owned = { [starting] = true, [start] = true }
	data.pickaxes.levels = { [starting] = 0, [start] = 0 }
	data.pickaxes.equipped = start
	data.gear = {
		helmet = Config.Gear.starting.helmet,
		backpack = Config.Gear.starting.backpack,
		gloves = Config.Gear.starting.gloves,
		boots = Config.Gear.starting.boots,
	}
	-- Upgrades bought with cash: Auto-Swing (Early Automation keeps it) and the Auto-Miner.
	local unlocks = data.unlocks :: { [string]: boolean? }
	unlocks.autoSwing = if earlyAutomation then true else nil
	unlocks.autoMiner = nil

	-- Backpack: locked gems stay; Gem Memory keeps one copy of the run's best gem.
	local changes: { [string]: number } = {}
	local backpack = data.backpack :: { [string]: number? }
	local keepKey = if gemMemory then memoryGem(data.backpack, data.locked) else nil
	for key, count in table.clone(data.backpack) do
		if not data.locked[key] then
			local left = if key == keepKey then 1 else 0
			if left ~= count then
				changes[key] = left
				backpack[key] = if left > 0 then left else nil
			end
		end
	end
	data.keep = {}

	-- Pity: Pity Memory keeps a share.
	local pity = {}
	for tierId, count in data.pity do
		local kept = math.floor(count * pityKeep)
		if kept > 0 then
			pity[tierId] = kept
		end
	end
	data.pity = pity

	data.run = { bestRank = 0, breaks = 0, startedAt = now or os.time() }
	data.stats.totalRebirths += 1
	if ascending then
		data.perkPoints += RebirthService.ascensionPoints(data.ascensions)
		data.rebirths = 0
		data.ascensions += 1
		data.currency.rebirthTokens = 0
		data.tokenShop = {}
	else
		data.rebirths += 1
		data.currency.rebirthTokens += tokens
	end
	return changes, tokens
end

local function nearAltar(player: Player): boolean
	for _, altar in CollectionService:GetTagged(ALTAR_TAG) do
		if altar:IsA("BasePart") and TravelService.near(player, altar) then
			return true
		end
	end
	return false
end

local function doReset(player: Player, ascending: boolean): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	if RebirthRules.ascensionNext(profile.rebirths, profile.ascensions) ~= ascending then
		return false, if ascending then "rebirth" else "ascend"
	end
	local blocker = RebirthRules.blocker(profile)
	if blocker then
		return false, blocker
	end
	if not nearAltar(player) then
		return false, "far"
	end
	-- Keep-best copies (first finds, records, Epic and up) go to the Vault first.
	InventoryService.moveKeptToVault(player)
	local luckBefore, luckAfter = RebirthRules.luckAfter(profile.rebirths, profile.ascensions)
	local cost = RebirthRules.cost(profile.rebirths, profile.ascensions)
	local changes, tokens = {}, 0
	local ok = false
	DataService.update(player, function(data)
		if data.currency.cash < cost then
			return
		end
		changes, tokens = RebirthService.reset(data, ascending)
		ok = true
	end)
	if not ok then
		return false, "cash"
	end
	AutomationService.setAutoMiner(player, nil)
	InventoryService.sendChanges(player, changes)
	ProgressionService.send(player) -- recomputes stats and sends progress
	CharacterService.refresh(player)
	local after = DataService.get(player) :: Profile
	Net.fire("Reborn", player, {
		ascending = ascending,
		rebirths = after.rebirths,
		ascensions = after.ascensions,
		totalRebirths = after.stats.totalRebirths,
		luckBefore = luckBefore,
		luckAfter = luckAfter,
		tokens = tokens,
	})
	Net.fire("RebirthChanged", player, RebirthService.preview(after))
	return true
end

function RebirthService.rebirth(player: Player): (boolean, string?)
	return doReset(player, false)
end

function RebirthService.ascend(player: Player): (boolean, string?)
	return doReset(player, true)
end

-- Buys the next level of a token upgrade (at the altar's screen; tokens are only spent there).
function RebirthService.buyToken(player: Player, id: string): (boolean, string?)
	local profile = DataService.get(player)
	local known = false
	for _, item in Rebirth.tokenShop do
		known = known or item.id == id
	end
	if not (profile and known) then
		return false, "unknown"
	end
	local price = RebirthRules.tokenPrice(profile, id)
	if not price then
		return false, "max"
	end
	if profile.currency.rebirthTokens < price then
		return false, "tokens"
	end
	if not nearAltar(player) then
		return false, "far"
	end
	DataService.update(player, function(data)
		data.currency.rebirthTokens -= price
		data.tokenShop[id] = (data.tokenShop[id] or 0) + 1
	end)
	local after = DataService.get(player) :: Profile
	Net.fire("RebirthChanged", player, RebirthService.preview(after))
	ProgressionService.send(player) -- Swift Climb prices
	Net.fire("DronesChanged", player, AutomationService.dronesView(after)) -- Bigger Drone Vault
	return true
end

function RebirthService.start()
	Net.handle("GetRebirth", function(player)
		local profile = DataService.get(player)
		return if profile then RebirthService.preview(profile) else nil
	end)
	Net.handle("Rebirth", RebirthService.rebirth)
	Net.handle("Ascend", RebirthService.ascend)
	Net.handle("BuyTokenUpgrade", RebirthService.buyToken)
end

return RebirthService
