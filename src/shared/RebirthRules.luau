--!strict
-- Pure rebirth and Ascension rules, shared by RebirthService and the Rebirth screen so the
-- screen shows exactly what the server will do (docs/gdd/00-overview.md, Rebirth and prestige;
-- numbers in Config.Rebirth).
--
-- n (profile.rebirths) counts rebirths since the last Ascension. In Ascension 0 the 25th reset
-- is the Ascension; in every later one the 10th is. A rebirth or Ascension:
--   resets: cash, pickaxes (back to the Head Start tier), pickaxe levels, gear, the Auto-Swing and
--     Auto-Miner unlocks (Early Automation gives Auto-Swing back), the backpack (Gem Memory keeps
--     one gem of the run's best tier) and pity counters (Pity Memory keeps part)
--   keeps: caves and depth layers, drones, the collection book and Vault, the skill tree, level,
--     companions, geodes, enchants, charms, cosmetics, Prisms, Gem Dust, Shards and tokens
-- An Ascension also resets n, the tokens and the token shop, and gives 4 perk points.
local Shared = script.Parent
local Config = require(Shared.Config)
local Luck = require(Shared.Odds.Luck)

local RebirthRules = {}

local Rebirth = Config.Rebirth

-- Resets in this Ascension, the last of which is the Ascension itself.
function RebirthRules.resetsPerAscension(ascensions: number): number
	return if ascensions == 0 then Rebirth.ascension.firstRequiresRebirths else Rebirth.ascension.laterRequiresRebirths
end

-- True when the next reset is an Ascension, not a rebirth.
function RebirthRules.ascensionNext(rebirths: number, ascensions: number): boolean
	return rebirths + 1 >= RebirthRules.resetsPerAscension(ascensions)
end

-- Cash cost of the next reset (rebirth or Ascension).
function RebirthRules.cost(rebirths: number, ascensions: number): number
	local index = math.clamp(rebirths + 1, 1, RebirthRules.resetsPerAscension(ascensions))
	if ascensions == 0 then
		return Rebirth.costs[index]
	end
	local rows = Rebirth.afterAscension
	if ascensions <= #rows then
		return rows[ascensions][index]
	end
	return math.floor(rows[#rows][index] * Rebirth.beyondGrowth ^ (ascensions - #rows))
end

-- Gem Luck multiplier R now and after the next reset.
function RebirthRules.luckAfter(rebirths: number, ascensions: number): (number, number)
	local now = Luck.rebirthMultiplier(rebirths, ascensions)
	if RebirthRules.ascensionNext(rebirths, ascensions) then
		return now, Luck.rebirthMultiplier(0, ascensions + 1)
	end
	return now, Luck.rebirthMultiplier(rebirths + 1, ascensions)
end

-- Tokens this reset pays: the best tier found this run plus 1 per cave opened.
function RebirthRules.tokensFor(profile: any): number
	local caves = 0
	for _, entry in profile.caves do
		if entry.owned then
			caves += 1
		end
	end
	return (profile.run.bestRank or 0) + caves * Rebirth.tokens.perCave
end

-- Why the player cannot reset right now (nil if they can): "cave" (Cave 5 not owned) or "cash".
function RebirthRules.blocker(profile: any): string?
	local cave = profile.caves[tostring(Rebirth.requiresCave)]
	if not (cave and cave.owned) then
		return "cave"
	end
	if profile.currency.cash < RebirthRules.cost(profile.rebirths, profile.ascensions) then
		return "cash"
	end
	return nil
end

local function tokenItem(id: string): { [string]: any }
	for _, item in Rebirth.tokenShop do
		if item.id == id then
			return item
		end
	end
	error(`no token upgrade {id}`)
end
RebirthRules.tokenItem = tokenItem

-- Level of a token upgrade the player owns (0 if none).
function RebirthRules.tokenLevel(profile: any, id: string): number
	return (profile.tokenShop and profile.tokenShop[id]) or 0
end

-- Price of the next level of a token upgrade, or nil at max.
function RebirthRules.tokenPrice(profile: any, id: string): number?
	return tokenItem(id).costs[RebirthRules.tokenLevel(profile, id) + 1]
end

-- The pickaxe a reset restarts at, given the best pickaxe ever owned and the Ascensions after
-- the reset: the starting pickaxe without Head Start in Ascension 0, else `gap` tiers below the best.
function RebirthRules.headStart(bestPickaxe: string, ascensionsAfter: number, headStartLevel: number): string
	local Pickaxes = Config.Pickaxes
	local best = Pickaxes.byId[bestPickaxe] or Pickaxes.byId[Pickaxes.starting]
	local gaps = Rebirth.headStartGap
	local gap
	if ascensionsAfter >= 1 then
		gap = gaps.afterAscension
	elseif headStartLevel >= 2 then
		gap = gaps.fromRebirth5
	elseif headStartLevel >= 1 then
		gap = gaps.base
	else
		return Pickaxes.starting
	end
	local order = math.max(1, best.order - gap)
	for _, pickaxe in Pickaxes.list do
		if pickaxe.order == order then
			return pickaxe.id
		end
	end
	return Pickaxes.starting
end

-- Cash price of a respec: the first is free.
function RebirthRules.respecCost(level: number, respecsDone: number): number
	if respecsDone <= 0 then
		return 0
	end
	return math.floor(Rebirth.respec.base * level ^ Rebirth.respec.exponent)
end

-- Price of a pickaxe after Swift Climb: pickaxes below your best cost 2% less per level.
function RebirthRules.pickaxePrice(profile: any, pickaxeId: string): number
	local Pickaxes = Config.Pickaxes
	local pickaxe = Pickaxes.byId[pickaxeId]
	local best = Pickaxes.byId[profile.bestPickaxe or Pickaxes.starting]
	local price = pickaxe.price
	if best and pickaxe.order < best.order then
		local level = RebirthRules.tokenLevel(profile, "SwiftClimb")
		price = math.floor(price * (1 - tokenItem("SwiftClimb").perLevel * level))
	end
	return price
end

return RebirthRules
