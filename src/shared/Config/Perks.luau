--!strict
-- The skill tree (docs/gdd/15-skill-tree.md): 5 branches of 5 tiers, 68 perks costing 498 points.
-- Each perk has ranks x cost, and `effects`: the stats it changes, per rank (StatService adds
-- them up). A KEY perk also has `key`, the unlock it enables (PerkService.has(player, key)).
-- Spending points in a branch opens its deeper tiers (tierPoints). Points per level and the
-- level cap live in Config.Levels; the respec price in Config.Rebirth.respec.

export type Perk = {
	id: string,
	name: string,
	branch: string,
	tier: number, -- 1 to 5 (5 is the capstone)
	ranks: number,
	cost: number, -- points per rank
	effects: { [string]: number }, -- stat -> amount per rank
	key: string?, -- the unlock a KEY perk enables
	text: string, -- what one rank does
	order: number, -- position in its tier, left to right
}

local function perk(
	branch: string,
	tier: number,
	id: string,
	name: string,
	ranks: number,
	cost: number,
	effects: { [string]: number },
	text: string,
	key: string?
): Perk
	return {
		id = id,
		name = name,
		branch = branch,
		tier = tier,
		ranks = ranks,
		cost = cost,
		effects = effects,
		key = key,
		text = text,
		order = 0,
	}
end

local P, G, M, S, E = "Prospector", "Gemcutter", "Miner", "Merchant", "Explorer"

local list: { Perk } = {
	-- Prospector: gem luck (97 points)
	perk(P, 1, "KeenEye", "Keen Eye", 5, 1, { perkLuck = 0.02 }, "+0.02 Gem Luck"),
	perk(P, 1, "RockReader", "Rock Reader", 3, 1, { glimmerChance = 0.10 }, "Glimmers 10% more common"),
	perk(P, 2, "LuckyHands", "Lucky Hands", 5, 2, { perkLuck = 0.04 }, "+0.04 Gem Luck"),
	perk(P, 2, "GemWhisperer", "Gem Whisperer", 1, 3, {}, "Shows your pity counters on the HUD", "GemWhisperer"),
	perk(P, 2, "FoolsSense", "Fool's Sense", 2, 2, { foolsSell = 1 }, "Fool's gems sell for x2, then x3"),
	perk(P, 3, "FortunesFavour", "Fortune's Favour", 5, 3, { perkLuck = 0.06 }, "+0.06 Gem Luck"),
	perk(P, 3, "PityPact", "Pity Pact", 3, 3, { pityReduction = 0.05 }, "Pity limits 5% shorter"),
	perk(
		P,
		3,
		"OddsLens",
		"Odds Lens",
		1,
		4,
		{},
		"Shows your exact live odds for every tier, size, quality and mutation",
		"OddsLens"
	),
	perk(P, 4, "GoldenTouch", "Golden Touch", 5, 4, { perkLuck = 0.10 }, "+0.10 Gem Luck"),
	perk(
		P,
		4,
		"SecondLook",
		"Second Look",
		1,
		5,
		{ secondLook = 0.02 },
		"2% chance a Common rerolls once; enables the Shattered Star secret",
		"SecondLook"
	),
	perk(P, 4, "DepthSense", "Depth Sense", 3, 3, { depthLuck = 0.03 }, "Depth-layer luck +3% per layer"),
	perk(
		P,
		5,
		"LuckyStreak",
		"Lucky Streak",
		1,
		10,
		{ luckyStreak = 1 },
		"Every Common or Uncommon in a row adds +1% Gem Luck, up to +25%; resets on Rare or better; enables the Four-Leaf Emerald secret",
		"LuckyStreak"
	),

	-- Gemcutter: quality, size and mutations (106 points)
	perk(G, 1, "Polisher", "Polisher", 5, 1, { qualityLuck = 0.05 }, "+5% Quality Luck"),
	perk(G, 1, "BigGame", "Big Game", 5, 1, { sizeLuck = 0.05 }, "+5% Size Luck"),
	perk(G, 2, "SteadyHands", "Steady Hands", 3, 2, { lowQualityCut = 0.20 }, "Cracked and Flawed 20% less common"),
	perk(G, 2, "MutationSense", "Mutation Sense", 5, 2, { mutationChance = 0.08 }, "+8% Mutation Chance"),
	perk(
		G,
		2,
		"BenchApprentice",
		"Bench Apprentice",
		1,
		3,
		{ polishBonus = 0.10 },
		"+10% Polish success at the Gemcutter's Bench; unlocks Infuse",
		"Infuse"
	),
	perk(G, 3, "Lapidary", "Lapidary", 5, 3, { qualityLuck = 0.08 }, "+8% Quality Luck"),
	perk(
		G,
		3,
		"EventAttunement",
		"Event Attunement",
		1,
		4,
		{},
		"During a world event, its mutation can roll on any node, not only on event nodes",
		"EventAttunement"
	),
	perk(
		G,
		3,
		"Archaeologist",
		"Archaeologist",
		1,
		4,
		{},
		"Fossil mutation rolls on depth layer 3 and below, not only layer 5",
		"Archaeologist"
	),
	perk(G, 3, "GiantSlayer", "Giant Slayer", 3, 3, { giantChance = 0.10 }, "Giant and Colossal sizes 10% more common"),
	perk(
		G,
		4,
		"GlitchTheory",
		"Glitch Theory",
		1,
		6,
		{},
		"Glitched quality can roll in every cave; enables the Glitch in the Gem secret",
		"GlitchTheory"
	),
	perk(G, 4, "DarkArts", "Dark Arts", 1, 5, {}, "Cursed mutation can roll during a Blood Moon", "DarkArts"),
	perk(
		G,
		4,
		"PrismMastery",
		"Prism Mastery",
		5,
		3,
		{ prismLuck = 0.10 },
		"+10% Quality Luck for Prismatic and Glitched only"
	),
	perk(G, 4, "SecretSeeker", "Secret Seeker", 3, 3, { secretChance = 0.15 }, "+15% chance on every secret gem"),
	perk(
		G,
		5,
		"DoubleMutation",
		"Double Mutation",
		1,
		10,
		{ doubleMutation = 0.10 },
		"A gem can carry two mutations; the second rolls at 10% of the normal chance, and both multiply value",
		"DoubleMutation"
	),

	-- Miner: speed and power (91 points)
	perk(M, 1, "StrongArm", "Strong Arm", 5, 1, { power = 0.04 }, "+4% power"),
	perk(M, 1, "QuickSwing", "Quick Swing", 5, 1, { swingSpeed = 0.03 }, "+3% swing speed"),
	perk(M, 2, "DeepPockets", "Deep Pockets", 5, 2, { backpackBonus = 0.10 }, "+10% backpack capacity"),
	perk(M, 2, "CritStrike", "Crit Strike", 5, 2, { critChance = 0.02 }, "+2% crit chance; crits deal double damage"),
	perk(
		M,
		3,
		"HoldSteady",
		"Hold Steady",
		3,
		2,
		{ holdSteady = 0.05 },
		"Holding to mine ramps swing speed up by up to +5% over 3 seconds"
	),
	perk(
		M,
		3,
		"Shockwave",
		"Shockwave",
		3,
		3,
		{ shockwave = 0.05 },
		"5% chance a break hits nearby nodes for 50% damage"
	),
	perk(M, 3, "Geologist", "Geologist", 3, 2, { specialNodes = 0.10 }, "Geodes and special nodes 10% more common"),
	perk(M, 4, "HeavyHitter", "Heavy Hitter", 5, 3, { power = 0.06 }, "+6% power"),
	perk(M, 4, "GuardianBreaker", "Guardian Breaker", 3, 3, { guardianDamage = 0.15 }, "+15% damage to Guardians"),
	perk(
		M,
		4,
		"HardRock",
		"Hard Rock",
		1,
		6,
		{ hardness = 1 },
		"+1 pickaxe hardness, so you can keep gems one step harder than your pickaxe",
		"HardRock"
	),
	perk(
		M,
		5,
		"DoubleStrike",
		"Double Strike",
		1,
		10,
		{ doubleStrike = 0.05 },
		"5% chance to roll twice on one break; enables the Twin mutation and the Twinflame secret",
		"DoubleStrike"
	),

	-- Merchant: money (90 points)
	perk(S, 1, "Haggler", "Haggler", 5, 1, { sellBonus = 0.03 }, "+3% sale value"),
	perk(
		S,
		1,
		"PocketChange",
		"Pocket Change",
		5,
		1,
		{ pocketChange = 0.02 },
		"+2% of each gem's value paid as bonus cash on break"
	),
	perk(S, 2, "BulkSeller", "Bulk Seller", 3, 2, { bulkSell = 0.05 }, "+5% when selling 100 or more gems at once"),
	perk(S, 2, "Cheapskate", "Cheapskate", 5, 2, { upgradeDiscount = 0.03 }, "Gear and upgrade costs 3% lower"),
	perk(S, 2, "DustMiser", "Dust Miser", 3, 2, { grinderDust = 0.25 }, "+25% Gem Dust from the Grinder"),
	perk(S, 2, "NightShift", "Night Shift", 4, 2, { offlineRate = 0.025 }, "+2.5% offline earning rate"),
	perk(
		S,
		3,
		"AppraisersFriend",
		"Appraiser's Friend",
		3,
		2,
		{ appraiserDiscount = 0.15 },
		"Appraiser fees 15% lower; recuts can give a higher tier"
	),
	perk(S, 3, "RemoteSell", "Remote Sell", 1, 4, {}, "Sell from anywhere at full value", "RemoteSell"),
	perk(
		S,
		3,
		"Interest",
		"Interest",
		3,
		3,
		{ interest = 0.01 },
		"+1% of banked cash every 10 minutes, capped at 1 hour of income"
	),
	perk(S, 4, "MarketSense", "Market Sense", 5, 3, { sellBonus = 0.05 }, "+5% sale value"),
	perk(S, 4, "FuelSaver", "Fuel Saver", 3, 2, { fuelSaver = 0.15 }, "Drones burn 15% less fuel"),
	perk(
		S,
		5,
		"MidasTouch",
		"Midas Touch",
		1,
		10,
		{ midas = 1 },
		"Polished and better gems sell for +25%, and every sale has a 1% chance to pay double",
		"MidasTouch"
	),

	-- Explorer: utility and automation (114 points)
	perk(E, 1, "LightStep", "Light Step", 5, 1, { walkSpeed = 0.04 }, "+4% walk speed"),
	perk(E, 1, "BrightEyes", "Bright Eyes", 3, 1, { light = 10 }, "+10 light"),
	perk(
		E,
		1,
		"Waystone",
		"Waystone",
		1,
		3,
		{},
		"Teleport to Gem Plaza or the camp of any cave you have opened",
		"Waystone"
	),
	perk(
		E,
		1,
		"GoodCompany",
		"Good Company",
		3,
		1,
		{ friendLuck = 0.01 },
		"+1% luck per friend in your server (base +3%, up to 3 friends)"
	),
	perk(
		E,
		2,
		"DroneEngineer",
		"Drone Engineer",
		1,
		4,
		{ dronePlots = 1 },
		"+1 drone plot in every cave",
		"DroneEngineer"
	),
	perk(E, 2, "HazardWard", "Hazard Ward", 3, 2, { hazardWard = 0.20 }, "Heat and cold slow you 20% less"),
	perk(E, 2, "CharmSlot", "Charm Slot", 1, 5, { charmSlots = 1 }, "A second charm slot", "CharmSlot"),
	perk(
		E,
		2,
		"PingMaster",
		"Ping Master",
		3,
		2,
		{ pingCooldown = 5, pingRange = 0.20 },
		"Ping cooldown 5 seconds shorter and range +20 studs"
	),
	perk(E, 3, "LongNap", "Long Nap", 4, 3, { offlineHours = 2 }, "+2 offline hours"),
	perk(
		E,
		3,
		"TreasureNose",
		"Treasure Nose",
		3,
		2,
		{ treasureChance = 0.15 },
		"Chests and secret nodes 15% more common"
	),
	perk(E, 3, "EventChaser", "Event Chaser", 3, 2, { eventDuration = 0.15 }, "World events last 15% longer"),
	perk(
		E,
		3,
		"SmartTargeting",
		"Smart Targeting",
		1,
		4,
		{},
		"Unlocks the Auto-Miner's Value per Second and Collector modes",
		"SmartTargeting"
	),
	perk(E, 3, "AutoCrack", "Auto-Crack", 1, 3, {}, "Geodes crack automatically as they drop", "AutoCrack"),
	perk(
		E,
		4,
		"FastTravel",
		"Fast Travel",
		1,
		4,
		{},
		"Waystone can also teleport to any depth layer and Journal teleport shrine",
		"FastTravel"
	),
	perk(E, 4, "DroneOverclock", "Drone Overclock", 5, 3, { droneSpeed = 0.05 }, "Drones roll 5% faster"),
	perk(E, 4, "CompanionBond", "Companion Bond", 3, 3, { companionBond = 0.10 }, "Companion bonuses +10%"),
	perk(
		E,
		4,
		"GlimmerChaser",
		"Glimmer Chaser",
		1,
		5,
		{},
		"The Auto-Miner chases glimmers before they fade",
		"GlimmerChaser"
	),
	perk(
		E,
		4,
		"DreamMiner",
		"Dream Miner",
		1,
		5,
		{},
		"Offline time also earns XP and fills the companion roll bar at 25% speed",
		"DreamMiner"
	),
	perk(
		E,
		5,
		"DeepDelver",
		"Deep Delver",
		1,
		10,
		{ depthLuck = 0.05, layerDiscount = 0.5 },
		"Depth layers cost half as much and give +5% extra luck each",
		"DeepDelver"
	),
}

local byId: { [string]: Perk } = {}
local byBranch: { [string]: { Perk } } = {}
local byKey: { [string]: Perk } = {}
local counts: { [string]: number } = {}
for _, p in list do
	assert(not byId[p.id], `duplicate perk {p.id}`)
	byId[p.id] = p
	byBranch[p.branch] = byBranch[p.branch] or {}
	table.insert(byBranch[p.branch], p)
	local slot = `{p.branch}{p.tier}`
	counts[slot] = (counts[slot] or 0) + 1
	p.order = counts[slot]
	if p.key then
		byKey[p.key] = p
	end
end

local Perks = {
	branches = { P, G, M, S, E },
	branchInfo = {
		[P] = { name = "Prospector", about = "Gem luck", color = Color3.fromRGB(90, 200, 120) },
		[G] = { name = "Gemcutter", about = "Quality, size and mutations", color = Color3.fromRGB(185, 120, 255) },
		[M] = { name = "Miner", about = "Speed and power", color = Color3.fromRGB(240, 140, 60) },
		[S] = { name = "Merchant", about = "Money", color = Color3.fromRGB(255, 205, 60) },
		[E] = { name = "Explorer", about = "Utility and automation", color = Color3.fromRGB(90, 170, 255) },
	},
	-- Points spent in a branch that open each tier (tier 1 is always open).
	tierPoints = { 0, 5, 15, 30, 50 },
	list = list,
	byId = byId,
	byBranch = byBranch,
	byKey = byKey,
	loadouts = { count = 3, fromRebirths = 5 },

	-- Effects that need more than a per-rank amount.
	foolsSellBase = 1, -- x1, then x2 and x3 with Fool's Sense
	pityReductionMax = 0.5, -- pity limits never shrink by more than half
	luckyStreakStep = 0.01, -- +1% Gem Luck per Common or Uncommon in a row
	luckyStreakMax = 0.25,
	holdSteadySeconds = 3, -- Hold Steady reaches its full bonus after 3 s of holding
	holdSteadyGapSwings = 2, -- a hold ends when no hit comes within 2 swings
	shockwave = { damage = 0.5, radiusStuds = 12 },
	critMultiplier = 2,
	bulkSellGems = 100,
	interest = { everySeconds = 600, capHours = 1 },
	midas = { fromQuality = "Polished", bonus = 0.25, doubleChance = 0.01 },
	walkSpeedBase = 16, -- Roblox default WalkSpeed that walk speed bonuses multiply
	dreamMiner = { share = 0.25 }, -- XP and roll bar while offline, as a share of active play
}

-- Pure: the total of every effect for a set of owned ranks ({ perkId = rank }).
function Perks.totals(owned: { [string]: number }): { [string]: number }
	local out: { [string]: number } = {}
	for id, rank in owned do
		local p = byId[id]
		if p and rank > 0 then
			local r = math.min(rank, p.ranks)
			for stat, amount in p.effects do
				out[stat] = (out[stat] or 0) + amount * r
			end
		end
	end
	return out
end

-- Pure: points spent in each branch, and in total.
function Perks.spent(owned: { [string]: number }): ({ [string]: number }, number)
	local byBranchSpent: { [string]: number } = {}
	local total = 0
	for id, rank in owned do
		local p = byId[id]
		if p and rank > 0 then
			local cost = p.cost * math.min(rank, p.ranks)
			byBranchSpent[p.branch] = (byBranchSpent[p.branch] or 0) + cost
			total += cost
		end
	end
	return byBranchSpent, total
end

-- Pure: points spent in a branch's tiers above `tier` (what opens `tier`).
function Perks.spentAbove(owned: { [string]: number }, branch: string, tier: number): number
	local total = 0
	for id, rank in owned do
		local p = byId[id]
		if p and p.branch == branch and p.tier < tier and rank > 0 then
			total += p.cost * math.min(rank, p.ranks)
		end
	end
	return total
end

-- Pure: true if `tier` of `branch` is open with these ranks.
function Perks.tierOpen(owned: { [string]: number }, branch: string, tier: number): boolean
	return Perks.spentAbove(owned, branch, tier) >= Perks.tierPoints[tier]
end

-- Pure: true if a set of ranks could have been bought in some order: every rank in range and
-- every perk's tier open from the points spent in the tiers above it in its branch.
function Perks.valid(owned: { [string]: number }): boolean
	for id, rank in owned do
		local p = byId[id]
		if type(rank) ~= "number" or not p or rank < 0 or rank > p.ranks or rank % 1 ~= 0 then
			return false
		end
	end
	for id, rank in owned do
		local p = byId[id]
		if rank > 0 and not Perks.tierOpen(owned, p.branch, p.tier) then
			return false
		end
	end
	return true
end

-- Pure: Hold Steady's swing speed bonus after holding for `heldSeconds` (0 to `holdSteady`).
function Perks.holdRamp(holdSteady: number, heldSeconds: number): number
	if holdSteady <= 0 then
		return 0
	end
	return holdSteady * math.clamp(heldSeconds / Perks.holdSteadySeconds, 0, 1)
end

-- Pure: Lucky Streak's Gem Luck multiplier after `streak` Commons and Uncommons in a row.
function Perks.streakMultiplier(streak: number): number
	return 1 + math.min(Perks.luckyStreakMax, Perks.luckyStreakStep * streak)
end

-- Total cost of the whole tree.
function Perks.fullCost(): number
	local total = 0
	for _, p in list do
		total += p.ranks * p.cost
	end
	return total
end

return Perks
