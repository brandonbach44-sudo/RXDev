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
--
-- API: RollService.rollBreak(player, context) -> Find, RollService.dustFor(key)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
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
export type Context = { cave: number, layer: number, sparkle: boolean, node: string? }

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
}

local RollService = {}

local rng = Random.new()

local PERFECT_FORGERY = "PerfectForgery"

-- Per player, for this session: the cave they are mining in and since when (Patience Pearl),
-- and how many Fool's gems in a row (Fool's Crown).
type Session = { cave: number, since: number, fakes: number }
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
local function contextFor(profile: any, context: Context, eventId: string)
	local charms = setOf(profile.charms.equipped)
	return {
		cave = context.cave,
		layer = context.layer,
		event = eventId,
		node = context.node,
		enchants = enchantSet(profile),
		charms = charms,
		perks = profile.perks,
		ascensions = profile.ascensions,
	}
end

function RollService.rollBreak(player: Player, context: Context): Find?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	local now = os.time()
	local world = EventService.now()
	local mults = EventService.multipliers()
	local luck = StatService.gemLuck(player, {
		layer = context.layer,
		spot = if context.sparkle then "sparkle" else nil,
		eventMultiplier = mults.gemLuck,
	})

	-- Session trackers.
	local previous = session[player]
	local mine: Session = if previous and previous.cave == context.cave
		then previous
		else { cave = context.cave, since = now, fakes = if previous then previous.fakes else 0 } :: Session
	session[player] = mine

	-- 1-2. Tier and gem.
	local tierId, forced, pity = Roll.applyPity(profile.pity, context.cave, Roll.tier(context.cave, luck, rng))
	local gemId = Roll.gem(context.cave, tierId, rng, EventService.spotlight(context.cave))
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

	-- 3-5. Size, quality and mutation (Fool's gems stay plain).
	local variantContext: any = contextFor(profile, context, world.event.id)
	local size, quality, mutation = Config.Sizes.default, Config.Qualities.default, nil
	if not isFool then
		local sizeLuck = (StatService.get(player, "sizeLuck") or 1) * mults.sizeLuck
		local qualityLuck = (StatService.get(player, "qualityLuck") or 1) * mults.qualityLuck
		size = Variants.rollSize(sizeLuck, rng)
		quality = Variants.rollQuality(qualityLuck, {
			cave = context.cave,
			glitchTheory = (profile.perks.GlitchTheory or 0) > 0,
			glitchChip = variantContext.charms.GlitchChip,
		}, rng)
		variantContext.quality = quality
		mutation = Variants.rollMutation(
			variantContext,
			StatService.get(player, "mutationChance") or 0,
			mults.mutationChance,
			rng
		)
	end

	-- 6. Secret check: may replace the gem (it keeps the size, quality and mutation rolled).
	local today = Time.dayKey(now)
	local dailyBreaks = (if profile.daily.day == today then profile.daily.breaks else 0) + 1
	local secret = SecretOdds.roll({
		cave = context.cave,
		layer = context.layer,
		event = world.event.id,
		node = context.node,
		now = now,
		dailyBreaks = dailyBreaks,
		secondsInCave = now - mine.since,
		pickaxeOrder = (Config.Pickaxes.byId[profile.pickaxes.equipped] or { order = 1 }).order,
		rebirths = profile.rebirths,
		ascensions = profile.ascensions,
		charms = variantContext.charms,
		fakesInARow = mine.fakes,
	}, StatService.get(player, "secretChance") or 0, rng)
	if secret then
		gemId = `{secret.id}:{context.cave}`
		tierId = secret.valueClass
		if isFool then
			size, quality = Config.Sizes.default, Config.Qualities.default
		end
	end

	local key = GemKey.encode(gemId, size, quality, if mutation then { mutation } else nil)
	local info = GemInfo.describe(key) :: GemInfo.Info

	-- 7. Hardness.
	local hardness = Roll.hardness(gemId, context.cave)
	local pickaxeHardness = StatService.get(player, "hardness") or 1
	local shattered = not forced and hardness > pickaxeHardness
	local dust = if shattered then RollService.dustFor(key) else 0

	DataService.update(player, function(data)
		data.pity = pity
		data.stats.breaks += 1
		data.currency.dust += dust
		data.daily = { day = today, breaks = dailyBreaks }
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

function RollService.start()
	Players.PlayerRemoving:Connect(function(player)
		session[player] = nil
	end)
end

return RollService
