--!strict
-- The break pipeline (docs/gdd/06-variants-and-mutations.md, What happens on every break):
--   1. tier: the rarity ladder with Gem Luck x spot x event x Gem Rush, then pity
--   2. gem: from the cave's pool; the event's Spotlight gem is twice as likely in its tier
--   3. size (Size Luck), 4. quality (Quality Luck), 5. mutation (Mutation Chance; only mutations
--      possible here), 6. secret check (may replace the gem), 7. hardness: a gem harder than the
--      pickaxe shatters into Gem Dust and is marked "Seen", unless pity raised it
-- Crystal Bloom doubles Size and Quality Luck and Blood Moon doubles Mutation Chance for every
-- break; event nodes are where the event's own mutations and secrets come from.
-- Fool's gems stay plain (Normal, Standard, no mutation): they sell for a flat 10.
-- Perks (milestone 7): Lucky Streak raises luck for every Common or Uncommon in a row, Second
-- Look rerolls a Common once, Pity Pact shortens pity, Steady Hands, Giant Slayer and Prism Mastery
-- shape sizes and qualities, Event Attunement lets the event's mutation roll on any node, Double
-- Mutation adds a second mutation, and the perk secrets check their conditions.
--
-- Exploration (milestone 8): several spots at once (sparkle, vein, glimmer, pocket), Mimics and
-- shiny nodes (a tier floor), frozen and meteor nodes (tier steps), clams (a pearl), rift nodes
-- (a Common rerolls once), chests and heart nodes (bonus rolls, source "chest"). Cave mechanics
-- (tides, haunted lanterns, mushrooms, the wake meter, heat, gravity, heartbeats) reach the
-- mutation and secret rules through RollService.setMechanics.
--
-- API: RollService.rollBreak(player, context) -> Find, RollService.dustFor(key),
--      RollService.rollDrone(player, cave, luckMultiplier, rng?) -> gem key,
--      RollService.setMechanics(fn), RollService.raiseTier(cave, tier, steps, chance, rng),
--      RollService.floorTier(cave, tier, minTier)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Roll = require(ReplicatedStorage.Shared.Odds.Roll)
local Variants = require(ReplicatedStorage.Shared.Odds.Variants)
local SecretOdds = require(ReplicatedStorage.Shared.Odds.Secrets)
local Celebration = require(ReplicatedStorage.Shared.Odds.Celebration)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)
local Time = require(ReplicatedStorage.Shared.Util.Time)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local EventService = require(script.Parent.EventService)

-- `node` is the event node kind ("meteor", "bloom", "blood") when the rock was one.
-- `source`: "hand" (default; the Auto-Miner too), "worker" (a Worker companion: half luck),
-- "geode" (x1.25 luck), "expedition" (half luck) or "chest" (a chest's or heart node's extra
-- rolls, a hidden area's chest). Geode, expedition and chest rolls are bonus rolls: they never
-- shatter and leave pity, break counts and secrets alone.
-- `step` is a geode's extra size or quality step chance (Crystal and Star Geodes).
export type Context = {
	cave: number,
	layer: number,
	sparkle: boolean,
	node: string?,
	source: string?,
	step: string?,
	twinOf: string?, -- Double Strike's second roll: the first roll's gem id (Twinflame)
	-- Exploration (milestone 8)
	spots: { string }?, -- "vein", "glimmer", "pocket" (sparkle comes from `sparkle`)
	luckMultiplier: number?, -- extra Gem Luck (a hidden area's chest)
	special: string?, -- the cave's special node id, when the rock was one
	minTier: string?, -- the find is at least this tier (or the cave's top): Mimics, shiny nodes
	tierSteps: number?, -- the rolled tier may step up this many times...
	stepChance: number?, -- ...each at this chance (frozen and meteor nodes)
	pearl: string?, -- a clam's pearl gem id...
	pearlChance: number?, -- ...and the chance it replaces the find
	rerollCommon: boolean?, -- a rift node: a Common rerolls once
}

-- Cave mechanics for one player's break (MechanicService): mutation and secret rule inputs.
export type Mechanics = {
	highTide: boolean?,
	hauntedLanterns: boolean?,
	mushroomStacks: number?,
	wakeMeter: number?,
	perfectHeartbeats: number?,
	heat: number?,
	upsideDown: boolean?,
	place: string?, -- the hidden area the player stands in (discovery id)
}

-- What the owner's client needs to show the find.
export type Find = {
	key: string,
	gemId: string,
	tier: string,
	value: number,
	forced: boolean, -- raised by pity
	level: number, -- Celebration level 0 to 6
	shattered: boolean, -- too hard for the pickaxe: Dust instead of the gem
	dust: number, -- Gem Dust paid for a shattered gem (0 otherwise)
	hardness: number, -- the gem's hardness
	pickaxeHardness: number, -- the player's at the moment of the break
	oneIn: number, -- odds of this exact find at the player's luck, as "1 in X"
	secret: string?, -- the secret gem's id, when a secret replaced the find
	mutation: string?,
	mutations: { string }?, -- every mutation (two with Double Mutation)
	pity: { [string]: number }?, -- Gem Whisperer: pity counters after this break
	streak: number?, -- Lucky Streak: Commons and Uncommons in a row
}

local RollService = {}

local rng = Random.new()

local PERFECT_FORGERY = "PerfectForgery"

local mechanicsOf: (Player, number) -> Mechanics = function(_player: Player, _cave: number)
	return {}
end

-- MechanicService tells the pipeline where each player's cave mechanics stand.
function RollService.setMechanics(fn: (Player, number) -> Mechanics)
	mechanicsOf = fn
end

local function rankOf(tier: string): number
	local def = Config.Tiers.byId[tier]
	return if def then def.rank else 0
end

-- The tiers a cave can roll, Common first.
local function caveTiers(cave: number): { string }
	local out = { "Common" }
	local oneIn = Config.Caves.list[cave].oneIn
	for _, def in Config.Tiers.list do
		if def.rank > 1 and oneIn[def.id] then
			table.insert(out, def.id)
		end
	end
	table.sort(out, function(a, b)
		return rankOf(a) < rankOf(b)
	end)
	return out
end

-- The tier `minTier` asks for in this cave: itself, or the cave's top tier if that is lower.
function RollService.floorTier(cave: number, tier: string, minTier: string): string
	local tiers = caveTiers(cave)
	local floor = tiers[#tiers]
	for _, id in tiers do
		if rankOf(id) >= rankOf(minTier) then
			floor = id
			break
		end
	end
	return if rankOf(tier) >= rankOf(floor) then tier else floor
end

-- Steps `tier` up the cave's ladder: each step at `chance`, stopping at the first miss or the top.
function RollService.raiseTier(cave: number, tier: string, steps: number, chance: number, r: Random): string
	if tier == "Fool" then
		return tier
	end
	local tiers = caveTiers(cave)
	local index = table.find(tiers, tier) or 1
	for _ = 1, steps do
		if index >= #tiers or r:NextNumber() >= chance then
			break
		end
		index += 1
	end
	return tiers[index]
end

-- Per player, for this session: the cave they are mining in and since when (Patience Pearl),
-- and how many Fool's gems in a row (Fool's Crown).
type Session = { cave: number, since: number, fakes: number, streak: number }
local session: { [Player]: Session } = {}

-- Gem Dust for a shattered (or ground) gem: the tier's Dust x size x quality, at least 1.
function RollService.dustFor(key: string): number
	local info = GemInfo.describe(key)
	if not info then
		return 0
	end
	local size = Config.Sizes.byId[info.size]
	local quality = Config.Qualities.byId[info.quality]
	return math.max(1, math.floor(info.tier.dustPerGem * size.multiplier * quality.multiplier))
end

local function setOf(list: { string }): { [string]: boolean }
	local out = {}
	for _, id in list do
		out[id] = true
	end
	return out
end

local function enchantSet(profile: any): { [string]: boolean }
	local out = {}
	for _, slot in profile.pickaxes.enchants do
		out[slot.id] = true
	end
	return out
end

-- The variant and secret context for a break, built from the profile and the world.
local function contextFor(profile: any, context: Context, eventId: string, mechanics: Mechanics?)
	local charms = setOf(profile.charms.equipped)
	local m: Mechanics = mechanics or {}
	return {
		highTide = m.highTide,
		hauntedLanterns = m.hauntedLanterns,
		mushroomStacks = m.mushroomStacks,
		wakeMeter = m.wakeMeter,
		perfectHeartbeats = m.perfectHeartbeats,
		cave = context.cave,
		layer = context.layer,
		event = eventId,
		node = context.node,
		enchants = enchantSet(profile),
		charms = charms,
		perks = profile.perks,
		ascensions = profile.ascensions,
		attuned = (profile.perks.EventAttunement or 0) > 0,
	}
end

local function qualityContext(
	player: Player,
	profile: any,
	cave: number,
	charms: { [string]: boolean }
): Variants.QualityContext
	return {
		cave = cave,
		glitchTheory = (profile.perks.GlitchTheory or 0) > 0,
		glitchChip = charms.GlitchChip,
		glitchedBonus = StatService.get(player, "glitchedBonus"),
		lowQualityCut = StatService.get(player, "lowQualityCut"),
		prismLuck = StatService.get(player, "prismLuck"),
	}
end

-- Rolls the mutations for one break: none, one, or two with Double Mutation.
local function rollMutations(player: Player, variantContext: any, eventMultiplier: number, r: Random): { string }?
	local bonus = StatService.get(player, "mutationChance") or 0
	local first = Variants.rollMutation(variantContext, bonus, eventMultiplier, r)
	if not first then
		return nil
	end
	local second = Variants.rollSecondMutation(
		variantContext,
		first,
		StatService.get(player, "doubleMutation") or 0,
		bonus,
		eventMultiplier,
		r
	)
	return if second then { first, second } else { first }
end

function RollService.rollBreak(player: Player, context: Context): Find?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	local now = os.time()
	local world = EventService.now()
	local mults = EventService.multipliers()
	local source = context.source or "hand"
	local isBonus = source == "geode" or source == "expedition" or source == "chest"
	local mechanics = mechanicsOf(player, context.cave)
	local luck = StatService.gemLuck(player, {
		layer = context.layer,
		spot = if context.sparkle then "sparkle" else nil,
		spots = context.spots,
		eventMultiplier = mults.gemLuck,
	}) * (context.luckMultiplier or 1) * (if source == "worker"
		then Config.Companions.workerLuck
		elseif source == "geode" then Config.Economy.geodes.luck
		elseif source == "expedition" then Config.Expeditions.luck
		else 1)

	-- Session trackers.
	local previous = session[player]
	local mine: Session = if previous and previous.cave == context.cave
		then previous
		else {
			cave = context.cave,
			since = now,
			fakes = if previous then previous.fakes else 0,
			streak = if previous then previous.streak else 0,
		} :: Session
	session[player] = mine

	-- Lucky Streak: +1% Gem Luck per Common or Uncommon in a row, up to +25%.
	local hasStreak = (StatService.get(player, "luckyStreak") or 0) > 0 and not isBonus
	local streakFull = false
	if hasStreak then
		luck *= Config.Perks.streakMultiplier(mine.streak)
		streakFull = Config.Perks.luckyStreakStep * mine.streak >= Config.Perks.luckyStreakMax
	end

	-- 1-2. Tier and gem.
	local tierId, forced, pity
	local rolled: Types.TierId = Roll.tier(context.cave, luck, rng)
	-- Second Look: a Common rerolls once.
	local secondLook = false
	if rolled == "Common" and rng:NextNumber() < (StatService.get(player, "secondLook") or 0) then
		rolled, secondLook = Roll.tier(context.cave, luck, rng), true
	end
	-- Rift node: a Common rerolls once.
	if rolled == "Common" and context.rerollCommon then
		rolled = Roll.tier(context.cave, luck, rng)
	end
	-- Mimics and shiny nodes: at least a tier. The roll repeats until it reaches the floor, so the
	-- result follows the cave's own odds above it; after 200 misses it is the floor itself.
	if context.minTier then
		local floor = RollService.floorTier(context.cave, "Common", context.minTier)
		local tries = 0
		while rankOf(rolled) < rankOf(floor) and tries < 200 do
			rolled = Roll.tier(context.cave, luck, rng)
			tries += 1
		end
		rolled = RollService.floorTier(context.cave, rolled, context.minTier) :: Types.TierId
	end
	-- Frozen and meteor nodes: the tier may step up.
	if context.tierSteps then
		rolled =
			RollService.raiseTier(context.cave, rolled, context.tierSteps, context.stepChance or 0, rng) :: Types.TierId
	end
	if isBonus then
		tierId, forced, pity = rolled, false, profile.pity
	else
		tierId, forced, pity =
			Roll.applyPity(profile.pity, context.cave, rolled, StatService.get(player, "pityReduction"))
	end
	local gemId = Roll.gem(context.cave, tierId, rng, EventService.spotlight(context.cave))
	-- Clam node: the cave's pearl replaces the find.
	if context.pearl and Config.Gems.byId[context.pearl] and rng:NextNumber() < (context.pearlChance or 0) then
		gemId = context.pearl
		tierId = Config.Gems.byId[context.pearl].tier
	end
	local forgery = Config.Gems.foolsById[PERFECT_FORGERY]
	if
		not forced
		and Config.Caves.list[context.cave].foolsGems
		and rng:NextNumber() < 1 / (forgery.oneIn :: number)
	then
		tierId, gemId = "Fool", PERFECT_FORGERY
	end
	local isFool = tierId == "Fool"
	mine.fakes = if isFool then mine.fakes + 1 else 0
	if hasStreak then
		local rank = Config.Tiers.byId[tierId].rank
		mine.streak = if rank <= 2 then mine.streak + 1 else 0
	end

	-- 3-5. Size, quality and mutation (Fool's gems stay plain).
	local variantContext: any = contextFor(profile, context, world.event.id, mechanics)
	local size, quality, mutations = Config.Sizes.default, Config.Qualities.default, nil
	if not isFool then
		local sizeLuck = (StatService.get(player, "sizeLuck") or 1) * mults.sizeLuck
		local qualityLuck = (StatService.get(player, "qualityLuck") or 1) * mults.qualityLuck
		size = Variants.rollSize(sizeLuck, rng, StatService.get(player, "giantChance"))
		quality =
			Variants.rollQuality(qualityLuck, qualityContext(player, profile, context.cave, variantContext.charms), rng)
		if context.step and rng:NextNumber() < Config.Economy.geodes.stepChance then
			size, quality = RollService.stepUp(context.step, size, quality)
		end
		variantContext.quality = quality
		mutations = rollMutations(player, variantContext, mults.mutationChance, rng)
	end
	local mutation = if mutations then mutations[1] else nil
	local rolledTier = tierId

	-- 6. Secret check: may replace the gem (it keeps the size, quality and mutation rolled).
	local today = Time.dayKey(now)
	local dailyBreaks = (if profile.daily.day == today then profile.daily.breaks else 0) + 1
	local runBreaks = profile.run.breaks + 1
	local secret = if isBonus
		then nil
		else SecretOdds.roll({
			cave = context.cave,
			layer = context.layer,
			event = world.event.id,
			now = now,
			dailyBreaks = dailyBreaks,
			secondsInCave = now - mine.since,
			pickaxeOrder = (Config.Pickaxes.byId[profile.pickaxes.equipped] or { order = 1 }).order,
			rebirths = profile.rebirths,
			ascensions = profile.ascensions,
			charms = variantContext.charms,
			fakesInARow = mine.fakes,
			breaksSinceRebirth = runBreaks,
			tier = rolledTier,
			quality = quality,
			glitchTheory = (profile.perks.GlitchTheory or 0) > 0,
			secondLook = secondLook,
			luckyStreakFull = streakFull,
			twinSame = context.twinOf ~= nil and context.twinOf == gemId,
			-- Cave mechanics (milestone 8)
			node = context.node or context.special,
			highTide = mechanics.highTide,
			hauntedLanterns = mechanics.hauntedLanterns,
			mushroomStacks = mechanics.mushroomStacks,
			heat = mechanics.heat,
			upsideDown = mechanics.upsideDown,
			perfectHeartbeats = mechanics.perfectHeartbeats,
			place = mechanics.place,
			relic = profile.pickaxes.equipped,
		}, StatService.get(player, "secretChance") or 0, rng)
	if secret then
		gemId = `{secret.id}:{context.cave}`
		tierId = secret.valueClass
		if isFool then
			size, quality = Config.Sizes.default, Config.Qualities.default
		end
	end

	local key = GemKey.encode(gemId, size, quality, mutations)
	local info = GemInfo.describe(key) :: GemInfo.Info

	-- 7. Hardness.
	local hardness = Roll.hardness(gemId, context.cave)
	local pickaxeHardness = StatService.get(player, "hardness") or 1
	local shattered = not forced and not isBonus and hardness > pickaxeHardness
	local dust = if shattered then RollService.dustFor(key) else 0

	local foundRank = Config.Tiers.byId[tierId] and Config.Tiers.byId[tierId].rank or 0
	DataService.update(player, function(data)
		if not isBonus then
			data.pity = pity
			data.stats.breaks += 1
			data.currency.dust += dust
			data.daily = { day = today, breaks = dailyBreaks }
			data.run.breaks = runBreaks
		end
		-- Rebirth Tokens pay for the best tier kept this run.
		if not shattered and foundRank > data.run.bestRank then
			data.run.bestRank = foundRank
		end
	end)

	local chance = Roll.findChance(context.cave, luck, gemId, size, quality)
	if mutation then
		-- Times the chance that this break mutated into this mutation here.
		local ids, weights = Variants.possibleMutations(variantContext)
		local total, own = 0, 0
		for i, id in ids do
			total += weights[i]
			if id == mutation then
				own = weights[i]
			end
		end
		chance *= Variants.mutationChance(StatService.get(player, "mutationChance") or 0, mults.mutationChance) * (if total
				> 0
			then own / total
			else 0)
	end

	return {
		key = key,
		gemId = gemId,
		tier = tierId,
		value = info.value,
		forced = forced,
		shattered = shattered,
		dust = dust,
		hardness = hardness,
		pickaxeHardness = pickaxeHardness,
		oneIn = if chance > 0 then math.floor(1 / chance + 0.5) else 0,
		secret = if secret then secret.id else nil,
		mutation = mutation,
		mutations = mutations,
		pity = if (profile.perks.GemWhisperer or 0) > 0 then pity else nil,
		streak = if hasStreak then mine.streak else nil,
		level = Celebration.level(context.cave, luck, info.value, {
			size = info.size,
			quality = info.quality,
			mutations = info.mutations,
			prized = info.prized,
			secret = secret ~= nil,
			tier = tierId,
			perfectForgery = gemId == PERFECT_FORGERY,
		}),
	}
end

-- One step up the size or quality list ("size" or "quality"), never past the last real step
-- (Glitched stays an unlock, not a step).
function RollService.stepUp(step: string, size: string, quality: string): (string, string)
	local function after(list: { any }, id: string, last: number): string
		for i, item in list do
			if item.id == id then
				return list[math.min(i + 1, last)].id
			end
		end
		return id
	end
	if step == "size" then
		return after(Config.Sizes.list, size, #Config.Sizes.list), quality
	end
	local qualities = Config.Qualities.list
	local last = #qualities
	if qualities[last].id == "Glitched" then
		last -= 1
	end
	if quality == "Glitched" then
		return size, quality
	end
	return size, after(qualities, quality, last)
end

-- One drone roll in `cave`: the cave's table capped one tier below its top, at the owner's Gem
-- Luck x the drone's luck, with size, quality and mutation. No pity, secrets or shattering.
function RollService.rollDrone(player: Player, cave: number, luckMultiplier: number, random: Random?): string?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	local r = random or rng
	local world = EventService.now()
	local luck = (StatService.get(player, "gemLuck") or 1) * luckMultiplier
	local tierId = Roll.tier(cave, luck, r, Config.Drones.tiersBelowTop)
	local gemId = Roll.gem(cave, tierId, r, EventService.spotlight(cave))
	if tierId == "Fool" then
		return GemKey.encode(gemId, Config.Sizes.default, Config.Qualities.default)
	end
	local variantContext: any = contextFor(profile, { cave = cave, layer = 1, sparkle = false }, world.event.id)
	local size = Variants.rollSize(StatService.get(player, "sizeLuck") or 1, r, StatService.get(player, "giantChance"))
	local quality = Variants.rollQuality(
		StatService.get(player, "qualityLuck") or 1,
		qualityContext(player, profile, cave, variantContext.charms),
		r
	)
	variantContext.quality = quality
	return GemKey.encode(gemId, size, quality, rollMutations(player, variantContext, 1, r))
end

-- The odds of an exact gem key (gem, size and quality) in a cave at the player's Gem Luck times
-- `luckMultiplier`, as "1 in X", for the book's find label of gems that were not rolled through
-- rollBreak (drone vaults). Mutations are left out of the odds.
function RollService.oneInFor(player: Player, cave: number, key: string, luckMultiplier: number): number
	local info = GemInfo.describe(key)
	if not info or info.secret then
		return 0
	end
	local luck = (StatService.get(player, "gemLuck") or 1) * luckMultiplier
	local chance = Roll.findChance(cave, luck, info.gemId, info.size, info.quality)
	return if chance > 0 then math.floor(1 / chance + 0.5) else 0
end

function RollService.start()
	Players.PlayerRemoving:Connect(function(player)
		session[player] = nil
	end)
end

return RollService
