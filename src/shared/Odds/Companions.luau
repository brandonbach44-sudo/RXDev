--!strict
-- Pure companion maths, shared by the server, the Hatchery screen and tests:
-- roll odds per companion, the roll itself, milestone rolls from breaks, levelling and the
-- bonuses an equipped set gives. Nothing here touches players or the network.
local Config = require(script.Parent.Parent.Config)

local Companions = Config.Companions

local Odds = {}

-- A saved companion (profile.companions[id]); duplicates merge, so one entry per companion.
export type Owned = {
	id: string,
	level: number,
	xp: number,
	shiny: boolean,
	rainbow: boolean,
	spares: number, -- maxed duplicates waiting for Rainbow fusion
}

-- One line on a roll's reel: a companion and its exact chance (before the shiny roll).
export type Line = { id: string, rarity: string, chance: number }

function Odds.lines(kind: string): { Line }
	local out = {}
	for _, rarity in Companions.rarities do
		local percent = Companions.rollOdds[kind][rarity]
		local pool = Companions.byRarity[rarity]
		if percent and percent > 0 and pool then
			for _, companion in pool do
				table.insert(out, { id = companion.id, rarity = rarity, chance = percent / 100 / #pool })
			end
		end
	end
	return out
end

-- Rolls one companion. `legendaryOrBetter` forces the result to Legendary or rarer (Diamond
-- pity), keeping those rarities' relative odds.
function Odds.roll(kind: string, rng: Random, legendaryOrBetter: boolean?): (string, string)
	local lines = Odds.lines(kind)
	local legendaryRank = Companions.rarityRank.Legendary
	local total = 0
	for _, line in lines do
		if not legendaryOrBetter or Companions.rarityRank[line.rarity] >= legendaryRank then
			total += line.chance
		end
	end
	local pick = rng:NextNumber() * total
	local last: Line? = nil
	for _, line in lines do
		if not legendaryOrBetter or Companions.rarityRank[line.rarity] >= legendaryRank then
			last = line
			pick -= line.chance
			if pick < 0 then
				return line.id, line.rarity
			end
		end
	end
	local final = last :: Line
	return final.id, final.rarity
end

-- Celebration level of a result from its odds: 0 better than 1 in 10, 1 to 1 in 100, and so on.
function Odds.celebration(chance: number): number
	if chance <= 0 then
		return 6
	end
	return math.clamp(math.floor(math.log10(1 / chance)), 0, 6)
end

-- Roll kinds earned when the roll bar moves from `before` to `after` breaks (fractions count:
-- worker breaks add half). Returns { [kind] = count }.
function Odds.earned(before: number, after: number): { [string]: number }
	local out = {}
	for _, kind in Companions.rollKinds do
		local every = Companions.rollEvery[kind]
		local n = math.floor(after / every) - math.floor(before / every)
		if n > 0 then
			out[kind] = n
		end
	end
	return out
end

-- Applies `amount` companion XP. Returns the new level and XP; XP stops at the max level.
function Odds.addXP(level: number, xp: number, amount: number): (number, number)
	xp += amount
	while level < Companions.maxLevel and xp >= Companions.xpToNext(level) do
		xp -= Companions.xpToNext(level)
		level += 1
	end
	if level >= Companions.maxLevel then
		return Companions.maxLevel, 0
	end
	return level, xp
end

function Odds.levelMultiplier(level: number): number
	return 1 + Companions.levelBonus * (math.clamp(level, 1, Companions.maxLevel) - 1)
end

-- How strong one equipped companion is: level x shiny x Rainbow x Golden Duck x Family Bond.
function Odds.multiplier(owned: Owned, equipped: { [string]: boolean }): number
	local mult = Odds.levelMultiplier(owned.level)
	if owned.shiny then
		mult *= Companions.shinyMultiplier
	end
	if owned.rainbow then
		mult *= Companions.rainbowMultiplier
	end
	if equipped.GoldenDuck and owned.id ~= "GoldenDuck" then
		mult *= 1 + (Companions.byId.GoldenDuck.fixed :: any).companionBonus
	end
	if equipped.Olly and equipped.Earl and (owned.id == "Olly" or owned.id == "Earl") then
		mult *= 1 + Companions.familyBond
	end
	return mult
end

export type Worker = { id: string, share: number, crit: boolean }
export type Bonuses = { stats: { [string]: number }, workers: { Worker }, finder: { [string]: number } }

-- Everything an equipped set gives: summed stat bonuses (companion Gem Luck capped), each
-- Worker's share of your mining speed (capped per worker) and the Finder marks.
function Odds.bonuses(owned: { [string]: any }, equippedList: { string }): Bonuses
	local equipped: { [string]: boolean } = {}
	for _, id in equippedList do
		if owned[id] and Companions.byId[id] then
			equipped[id] = true
		end
	end
	local stats: { [string]: number } = {}
	local workers: { Worker } = {}
	local finder: { [string]: number } = {}
	for id in equipped do
		local companion = Companions.byId[id]
		local entry = owned[id] :: Owned
		local mult = Odds.multiplier(entry, equipped)
		for stat, amount in companion.bonus do
			stats[stat] = (stats[stat] or 0) + amount * mult
		end
		local fixed: { [string]: number } = companion.fixed or {}
		for stat, amount in fixed do
			stats[stat] = (stats[stat] or 0) + amount
		end
		local marks: { [string]: number } = companion.finder or {}
		for mark, amount in marks do
			finder[mark] = math.max(finder[mark] or 0, amount)
		end
		if companion.work then
			table.insert(workers, {
				id = id,
				share = math.min(companion.work * mult, Companions.workerCap),
				crit = companion.crit == true,
			})
		end
	end
	if stats.gemLuck then
		stats.gemLuck = math.min(stats.gemLuck, Companions.companionLuckCap)
	end
	table.sort(workers, function(a, b)
		return a.id < b.id
	end)
	return { stats = stats, workers = workers, finder = finder }
end

-- How many companions a player may equip.
function Odds.slots(ascensions: number): number
	return if ascensions >= 5 then Companions.slotsAtAscension5 else Companions.slots
end

-- True if every companion except Earl has been found (Earl joins then).
function Odds.allFound(owned: { [string]: any }): boolean
	for _, companion in Companions.list do
		if companion.rollable and not owned[companion.id] then
			return false
		end
	end
	return true
end

return Odds
