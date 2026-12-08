--!strict
-- Every derived stat: the four luck stats, power, swing speed, hardness, sell bonus and
-- backpack size. Recomputed from the profile on load and after purchases, and sent to the owner.
--
-- Sources counted so far: pickaxe and its level, helmet, gloves, boots, backpack, stat enchants,
-- charms, finished collection sets, rebirths, Ascensions, Hot Streak, equipped companions (Boosters
-- add to B, capped at +0.9 Gem Luck), friends in the server (a boost, set by SocialService) and
-- perks (Config.Perks.totals: S for Gem Luck, plus every other perk stat). More boosts (B:
-- potions, passes, party; milestone 11) arrive through StatService.setBoost. Fully discovered caves
-- in the Explorer's Journal add +1% Gem Luck each (G). Heat and cold (MechanicService) slow walk
-- and swing speed through StatService.setHazard.
--
-- API: StatService.compute(profile, boosts?), StatService.recompute(player),
--      StatService.get(player, stat), StatService.gemLuck(player, context),
--      StatService.setBoost(player, source, amount), StatService.companions(player),
--      StatService.setHazard(player, slow), StatService.journalCaves(profile)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Perks = require(ReplicatedStorage.Shared.Config.Perks)
local Config = require(ReplicatedStorage.Shared.Config)
local Luck = require(ReplicatedStorage.Shared.Odds.Luck)
local CompanionOdds = require(ReplicatedStorage.Shared.Odds.Companions)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local BookService = require(script.Parent.BookService)

type Profile = Types.Profile
type Stats = Types.Stats

local StatService = {}

local cache: { [Player]: Stats } = {}
local worldSwingSpeed = 1 -- Miner's Frenzy doubles everyone's swing speed
local boostsOf: { [Player]: { [string]: number } } = {} -- player -> source -> Gem Luck (B)
local companionsOf: { [Player]: CompanionOdds.Bonuses } = {} -- equipped companions' bonuses
local hazardOf: { [Player]: number } = {} -- heat or cold slow, 0 to 1

-- Pure: how many caves the profile has fully discovered in the Explorer's Journal.
function StatService.journalCaves(profile: Profile): number
	local full = 0
	for _, list in Config.Journal.byCave do
		local all = true
		for _, discovery in list do
			if not profile.journal[discovery.id] then
				all = false
				break
			end
		end
		if all then
			full += 1
		end
	end
	return full
end

-- Sum of enchant bonuses per stat, from the equipped pickaxe's enchant slots.
local function enchantBonuses(profile: Profile): { [string]: number }
	local out: { [string]: number } = {}
	for _, slot in profile.pickaxes.enchants do
		local enchant = Config.Enchants.byId[slot.id]
		if enchant and enchant.stat and enchant.perLevel then
			local level = math.clamp(slot.level, 1, enchant.maxLevel)
			out[enchant.stat] = (out[enchant.stat] or 0) + enchant.perLevel * level
		end
	end
	return out
end

-- Sum of charm bonuses per stat, from equipped charms the player owns.
local function charmBonuses(profile: Profile): { [string]: number }
	local out: { [string]: number } = {}
	for _, charmId in profile.charms.equipped do
		local charm = Config.Charms.byId[charmId]
		local level = profile.charms.owned[charmId]
		if charm and charm.stat and level then
			out[charm.stat] = (out[charm.stat] or 0) + Config.Charms.valueAt(charmId, level)
		end
	end
	return out
end

-- Pure: the stats a profile has, plus any Gem Luck boosts (B) by source.
-- Unknown item ids fall back to the starting gear.
function StatService.compute(
	profile: Profile,
	boostSources: { [string]: number }?,
	worldSpeed: number?,
	hazard: number?
): Stats
	local Pickaxes, Gear = Config.Pickaxes, Config.Gear
	local pickaxe = Pickaxes.byId[profile.pickaxes.equipped] or Pickaxes.byId[Pickaxes.starting]
	local pickLevel = if Pickaxes.canUpgrade(pickaxe.id)
		then math.clamp(profile.pickaxes.levels[pickaxe.id] or 0, 0, Pickaxes.upgrade.maxLevel)
		else 0
	local helmet = Gear.helmetsById[profile.gear.helmet] or Gear.helmetsById[Gear.starting.helmet]
	local backpack = Gear.backpacksById[profile.gear.backpack] or Gear.backpacksById[Gear.starting.backpack]
	local gloves = Gear.glovesById[profile.gear.gloves] or Gear.glovesById[Gear.starting.gloves]
	local boots = Gear.bootsById[profile.gear.boots] or Gear.bootsById[Gear.starting.boots]

	local enchants = enchantBonuses(profile)
	local charms = charmBonuses(profile)
	local sets = BookService.setBonuses(profile) -- finished cave and tier sets
	local perk = Perks.totals(profile.perks)
	local function p(stat: string): number
		return perk[stat] or 0
	end
	-- Companion Bond: every companion bonus +10% per rank (Booster luck stays under its cap).
	local pets: { [string]: number } = {}
	for stat, amount in CompanionOdds.bonuses(profile.companions, profile.equippedCompanions).stats do
		pets[stat] = amount * (1 + p("companionBond"))
	end
	if pets.gemLuck then
		pets.gemLuck = math.min(pets.gemLuck, Config.Companions.companionLuckCap)
	end
	local keys: { [string]: boolean } = {}
	for id, rank in profile.perks do
		local def = Perks.byId[id]
		if def and def.key and rank > 0 then
			keys[def.key] = true
		end
	end

	-- G: gear, plus the permanent luck from finished tier sets
	local journalLuck = StatService.journalCaves(profile) * Config.Journal.fullCaveGemLuck
	local gear = pickaxe.luck
		+ helmet.luck
		+ (enchants.gemLuck or 0)
		+ (charms.gemLuck or 0)
		+ sets.gemLuck
		+ journalLuck
	local slow = math.clamp(hazard or 0, 0, 0.9)
	local perks = p("perkLuck") -- S (Luck.gemLuck caps it)
	local boosts = pets.gemLuck or 0 -- B: booster companions, then potions, friends and so on
	if boostSources then
		for _, amount in boostSources do
			boosts += amount
		end
	end

	local hardness = pickaxe.hardness + p("hardness")
	if pickLevel >= Pickaxes.upgrade.maxLevel then
		hardness += Pickaxes.upgrade.hardnessBonusAtMax
	end
	if profile.pickaxes.awakened and pickaxe.id == "Starforged" then
		hardness += Pickaxes.awakening.hardnessBonus
	end

	return {
		gemLuck = Luck.gemLuck({
			gear = gear,
			perks = perks,
			boosts = boosts,
			rebirths = profile.rebirths,
			ascensions = profile.ascensions,
			streakDays = profile.wheels.streak,
		}),
		sizeLuck = 1 + (enchants.sizeLuck or 0) + p("sizeLuck"),
		qualityLuck = 1 + (enchants.qualityLuck or 0) + (pets.qualityLuck or 0) + p("qualityLuck"),
		mutationChance = (enchants.mutationChance or 0) + p("mutationChance"),
		power = pickaxe.power * (1 + Pickaxes.upgrade.powerPerLevel * pickLevel) * (1 + (enchants.power or 0) + p(
			"power"
		)) * (1 + (pets.power or 0)),
		swingSeconds = Config.Economy.swingSeconds / (1 + gloves.swingSpeed + (enchants.swingSpeed or 0) + p(
			"swingSpeed"
		)) / (worldSpeed or 1) / (1 - slow),
		secretChance = (enchants.secretChance or 0) + (charms.secretChance or 0) + p("secretChance"),
		hardness = hardness,
		sellBonus = (enchants.sellBonus or 0) + (charms.sellBonus or 0) + sets.sellBonus + (pets.sellBonus or 0) + p(
			"sellBonus"
		),
		backpackCapacity = math.floor(backpack.capacity * (1 + (pets.backpackBonus or 0) + p("backpackBonus"))),
		walkSpeedBonus = (1 + boots.walkSpeed + p("walkSpeed")) * (1 - slow) - 1,
		light = helmet.light + (pets.light or 0) + p("light"),
		xpBonus = pets.xpBonus or 0,
		glitchedBonus = pets.glitchedBonus or 0,
		geodeRolls = Config.Economy.geodes.rolls + (pets.geodeRolls or 0),
		hotCaveDamage = pets.hotCaveDamage or 0,
		collectRadius = pets.collectRadius or 0,
		companionLuck = pets.gemLuck or 0,
		perkLuck = perks,
		depthLuck = p("depthLuck"),
		glimmerChance = p("glimmerChance"),
		foolsSell = p("foolsSell"),
		pityReduction = math.min(p("pityReduction"), Perks.pityReductionMax),
		secondLook = p("secondLook"),
		luckyStreak = p("luckyStreak"),
		lowQualityCut = p("lowQualityCut"),
		giantChance = p("giantChance"),
		prismLuck = p("prismLuck"),
		polishBonus = p("polishBonus"),
		doubleMutation = p("doubleMutation"),
		critChance = (gloves.crit or 0) + p("critChance"), -- gloves and Crit Strike
		holdSteady = p("holdSteady"),
		shockwave = p("shockwave"),
		specialNodes = p("specialNodes"),
		guardianDamage = p("guardianDamage"),
		doubleStrike = p("doubleStrike"),
		pocketChange = p("pocketChange"),
		bulkSell = p("bulkSell"),
		upgradeDiscount = p("upgradeDiscount"),
		grinderDust = p("grinderDust"),
		offlineRate = p("offlineRate"),
		offlineHours = p("offlineHours"),
		appraiserDiscount = p("appraiserDiscount"),
		interest = p("interest"),
		fuelSaver = p("fuelSaver"),
		midas = p("midas"),
		friendLuck = p("friendLuck"),
		dronePlots = p("dronePlots"),
		hazardWard = p("hazardWard"),
		charmSlots = p("charmSlots"),
		pingCooldown = p("pingCooldown"),
		pingRange = p("pingRange"),
		treasureChance = p("treasureChance"),
		eventDuration = p("eventDuration"),
		droneSpeed = p("droneSpeed"),
		companionBond = p("companionBond"),
		layerDiscount = p("layerDiscount"),
		keys = keys,
		journalLuck = journalLuck,
		charmStats = charms,
		hazardSlow = slow,
	}
end

function StatService.recompute(player: Player): Stats?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	local stats = StatService.compute(profile, boostsOf[player], worldSwingSpeed, hazardOf[player])
	cache[player] = stats
	StatService.applyWalkSpeed(player)
	companionsOf[player] = CompanionOdds.bonuses(profile.companions, profile.equippedCompanions)
	Net.fire("StatsChanged", player, stats)
	return stats
end

-- Boots and Light Step: the character's WalkSpeed is the Roblox default x (1 + walk speed bonus).
function StatService.applyWalkSpeed(player: Player)
	local stats = cache[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if stats and humanoid then
		humanoid.WalkSpeed = Perks.walkSpeedBase * (1 + stats.walkSpeedBonus)
	end
end

-- True if the player owns the KEY perk that enables `key`.
function StatService.hasKey(player: Player, key: string): boolean
	local stats = cache[player]
	return stats ~= nil and stats.keys[key] == true
end

function StatService.get(player: Player, stat: string): number?
	local stats = cache[player]
	return if stats then (stats :: any)[stat] else nil
end

-- The equipped companions' Workers and Finder marks (see Odds/Companions.bonuses).
function StatService.companions(player: Player): CompanionOdds.Bonuses?
	return companionsOf[player]
end

-- Full Gem Luck for one break: base Gem Luck x spot (layer, vein...) x event.
function StatService.gemLuck(player: Player, context: Types.LuckContext?): number
	local stats = cache[player]
	if not stats then
		return 1
	end
	local withDepth = table.clone(context or {}) :: Types.LuckContext
	withDepth.depthBonus = stats.depthLuck
	return stats.gemLuck * Luck.contextMultiplier(withDepth)
end

-- Sets the world's swing speed multiplier (Miner's Frenzy) and recomputes everyone.
function StatService.setWorldSwingSpeed(multiplier: number)
	if multiplier == worldSwingSpeed then
		return
	end
	worldSwingSpeed = multiplier
	for player in cache do
		StatService.recompute(player)
	end
end

-- Sets one source of Gem Luck boost (B), e.g. "friends", and recomputes if it changed.
function StatService.setBoost(player: Player, source: string, amount: number)
	local boosts = boostsOf[player]
	if not boosts then
		boosts = {}
		boostsOf[player] = boosts
	end
	local old = boosts[source] or 0
	if amount ~= 0 then
		boosts[source] = amount
	else
		boosts[source] = nil
	end
	if old ~= amount then
		StatService.recompute(player)
	end
end

-- Heat or cold: the share of walk and swing speed the player loses right now (0 to 1). Callers
-- round it, so stats are only recomputed when it moves a step.
function StatService.setHazard(player: Player, slow: number)
	if (hazardOf[player] or 0) == slow then
		return
	end
	if slow > 0 then
		hazardOf[player] = slow
	else
		hazardOf[player] = nil
	end
	StatService.recompute(player)
end

-- The current boost from one source (0 if none).
function StatService.boost(player: Player, source: string): number
	local boosts = boostsOf[player]
	return boosts and boosts[source] or 0
end

-- Stats are computed when a profile loads. Anything that changes gear, pickaxes, perks or
-- boosts calls StatService.recompute(player) afterwards.
function StatService.start()
	DataService.onLoaded(function(player)
		StatService.recompute(player)
	end)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 10)
			StatService.applyWalkSpeed(player)
		end)
	end
	for _, player in game:GetService("Players"):GetPlayers() do
		watch(player)
	end
	game:GetService("Players").PlayerAdded:Connect(watch)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		cache[player] = nil
		boostsOf[player] = nil
		companionsOf[player] = nil
		hazardOf[player] = nil
	end)
end

return StatService
