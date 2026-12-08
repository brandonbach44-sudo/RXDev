--!strict
-- Companions (docs/gdd/11-companions-and-rolls.md): roll milestones, hatching, the index,
-- equipping, levelling, Rainbow fusion, Worker companions and expeditions.
--
--   * Every break moves the roll bar (a Worker's break counts half). Each milestone banks a roll
--     of that kind; auto-hatch opens it at once unless the player chose to keep that kind.
--   * Hatching rolls the kind's fixed odds (Gem Luck never applies) and a 1 in 50 shiny. Every
--     10th Diamond Roll without a Legendary or better is guaranteed one. A duplicate merges and
--     adds a level; at level 25 it becomes a spare for Rainbow fusion (5 maxed copies).
--   * Earl joins when every other companion has been found.
--   * Up to 3 equipped (4 from Ascension 5), at most 2 Workers. Workers hit the owner's nearest
--     rock within 15 studs, one swing every swingSeconds / share seconds; finds roll at half luck.
--   * Spare companions go on expeditions to owned caves and come back with gem rolls (half luck),
--     Gem Dust, geodes, sometimes a roll and rarely a Vault decoration.
--
-- Equipped companions are shown to everyone through the player attribute "Companions"
-- ("Mole,FrostFox*" — * marks a shiny, ! a Rainbow); every client draws them.
--
-- API: CompanionService.hatch(player, kind), .grantRoll(player, kind, count), .equip(player, ids),
--      .feed(player, id, key, count), .fuse(player, id), .startExpedition(player, id, cave, length),
--      .claimExpedition(player, index), .snapshot(profile), .expeditionSlots(profile)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local CompanionOdds = require(ReplicatedStorage.Shared.Odds.Companions)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local InventoryService = require(script.Parent.InventoryService)
local LevelService = require(script.Parent.LevelService)
local NodeService = require(script.Parent.NodeService)
local RollService = require(script.Parent.RollService)
local GeodeService = require(script.Parent.GeodeService)
local Finds = require(script.Parent.Finds)
local BookService = require(script.Parent.BookService)

type Profile = Types.Profile

local Companions = Config.Companions
local Expeditions = Config.Expeditions
local ExpeditionsConfig = require(ReplicatedStorage.Shared.Config.Expeditions)

local CompanionService = {}

local rng = Random.new()
local workerClock: { [Player]: { [string]: number } } = {} -- worker id -> next hit (os.clock)
local announced: { [Player]: { [number]: boolean } } = {} -- expeditions already announced home

---------------------------------------------------------------- views

function CompanionService.expeditionSlots(profile: Profile): number
	return Expeditions.slots
		+ (if profile.rebirths >= Expeditions.slotAtRebirths then 1 else 0)
		+ (if profile.ascensions >= Expeditions.slotAtAscensions then 1 else 0)
end

function CompanionService.snapshot(profile: Profile): { [string]: any }
	return {
		companions = profile.companions,
		equipped = profile.equippedCompanions,
		index = profile.companionIndex,
		rolls = profile.rolls,
		expeditions = profile.expeditions,
		slots = CompanionOdds.slots(profile.ascensions),
		expeditionSlots = CompanionService.expeditionSlots(profile),
		decor = profile.decor,
	}
end

local function showFollowers(player: Player, profile: Profile)
	local parts = {}
	for _, id in profile.equippedCompanions do
		local owned = profile.companions[id]
		if owned then
			table.insert(parts, id .. (if owned.rainbow then "!" elseif owned.shiny then "*" else ""))
		end
	end
	player:SetAttribute("Companions", table.concat(parts, ","))
end

local function changed(player: Player, statsToo: boolean)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	if statsToo then
		StatService.recompute(player)
	end
	showFollowers(player, profile)
	Net.fire("CompanionsChanged", player, CompanionService.snapshot(profile))
end

local function isEquipped(profile: Profile, id: string): boolean
	return table.find(profile.equippedCompanions, id) ~= nil
end

local function onExpedition(profile: Profile, id: string): boolean
	for _, trip in profile.expeditions do
		if trip.companion == id then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- hatching

-- Adds one copy of a companion to the profile (inside an update). Returns what happened.
local function addCopy(data: Profile, id: string, shiny: boolean): { [string]: any }
	local owned = data.companions[id]
	local isNew = owned == nil
	local spare = false
	if not owned then
		owned = { id = id, level = 1, xp = 0, shiny = shiny, rainbow = false, spares = 0 }
		data.companions[id] = owned
	elseif owned.level >= Companions.maxLevel then
		owned.spares += 1
		spare = true
	else
		owned.level += 1
		owned.xp = 0
	end
	if shiny then
		owned.shiny = true
	end
	local index: { [string]: boolean? } = data.companionIndex[id] or {} :: any
	if shiny then
		index.shiny = true
	else
		index.normal = true
	end
	data.companionIndex[id] = index :: any
	return { isNew = isNew, level = owned.level, spare = spare, shinyNow = owned.shiny }
end

-- Gives a player one copy of a companion outside the rolls (the Journal's Golden Duck), and
-- sends the new snapshot. Returns what happened, or nil for an unknown id.
function CompanionService.give(player: Player, id: string): { [string]: any }?
	if not Companions.byId[id] then
		return nil
	end
	local result
	DataService.update(player, function(data)
		result = addCopy(data, id, false)
	end)
	local profile = DataService.get(player)
	if profile then
		Net.fire("CompanionsChanged", player, CompanionService.snapshot(profile))
		StatService.recompute(player)
	end
	return result
end

-- Opens one banked roll. Answers (ok, reason?, result).
function CompanionService.hatch(player: Player, kind: string): (boolean, string?, { [string]: any }?)
	local profile = DataService.get(player)
	if not (profile and Companions.rollEvery[kind]) then
		return false, "unknown", nil
	end
	if (profile.rolls.banked[kind] or 0) < 1 then
		return false, "none", nil
	end
	local result: { [string]: any }? = nil
	local earl = false
	DataService.update(player, function(data)
		data.rolls.banked[kind] -= 1
		if data.rolls.banked[kind] <= 0 then
			data.rolls.banked[kind] = nil :: any
		end
		local forced = kind == "Diamond" and data.rolls.diamondPity >= Companions.diamondPity - 1
		local id, rarity = CompanionOdds.roll(kind, rng, forced)
		if kind == "Diamond" then
			local good = Companions.rarityRank[rarity] >= Companions.rarityRank.Legendary
			data.rolls.diamondPity = if good then 0 else data.rolls.diamondPity + 1
		end
		local shiny = rng:NextInteger(1, Companions.shinyOneIn) == 1
		local copy = addCopy(data, id, shiny)
		local chance = 0
		for _, line in CompanionOdds.lines(kind) do
			if line.id == id then
				chance = line.chance
			end
		end
		chance *= if shiny then 1 / Companions.shinyOneIn else 1
		result = {
			id = id,
			rarity = rarity,
			shiny = shiny,
			forced = forced,
			isNew = copy.isNew,
			level = copy.level,
			spare = copy.spare,
			chance = chance,
			celebration = CompanionOdds.celebration(chance),
		}
		-- Earl joins as the last page of the index.
		if CompanionOdds.allFound(data.companions) and not data.companions.Earl then
			data.companions.Earl = { id = "Earl", level = 1, xp = 0, shiny = false, rainbow = false, spares = 0 }
			data.companionIndex.Earl = { normal = true }
			earl = true
		end
	end)
	if not result then
		return false, "unknown", nil
	end
	local hatched = result :: { [string]: any }
	Net.fire("Hatched", player, kind, hatched)
	if earl then
		Net.fire("Hatched", player, "Earl", {
			id = "Earl",
			rarity = "Unique",
			shiny = false,
			isNew = true,
			level = 1,
			chance = 0,
			celebration = 5,
		})
	end
	changed(player, isEquipped(profile, hatched.id))
	return true, nil, hatched
end

-- Banks `count` rolls of `kind` and opens them if auto-hatch is on for that kind.
function CompanionService.grantRoll(player: Player, kind: string, count: number)
	local keep = false
	local ok = DataService.update(player, function(data)
		data.rolls.banked[kind] = (data.rolls.banked[kind] or 0) + count
		keep = data.rolls.keep[kind] == true
	end)
	if not ok then
		return
	end
	Net.fire("RollEarned", player, kind, count)
	if keep then
		changed(player, false)
		return
	end
	for _ = 1, count do
		CompanionService.hatch(player, kind)
	end
end

-- Moves the roll bar for one break (NodeService calls it after every break).
function CompanionService.onBreak(player: Player, info: { [string]: any })
	CompanionService.addBreaks(player, if info.source == "worker" then Companions.workerBreakWeight else 1)
end

-- Moves the roll bar by `weight` breaks and grants any rolls passed (Dream Miner uses it too).
function CompanionService.addBreaks(player: Player, weight: number)
	local before, after
	local ok = DataService.update(player, function(data)
		before = data.rolls.progress
		after = before + weight
		data.rolls.progress = after
	end)
	if not ok then
		return
	end
	local profile = DataService.get(player) :: Profile
	Net.fire("RollProgress", player, after, profile.rolls.banked)
	local earned = CompanionOdds.earned(before, after)
	for _, kind in Companions.rollKinds do
		local count = earned[kind]
		if count then
			CompanionService.grantRoll(player, kind, count)
		end
	end
end

function CompanionService.setAutoHatch(player: Player, kind: string, keep: boolean): boolean
	local ok = DataService.update(player, function(data)
		data.rolls.keep[kind] = (if keep then true else nil) :: any
	end)
	if ok then
		changed(player, false)
	end
	return ok
end

---------------------------------------------------------------- equipping, feeding, fusing

function CompanionService.equip(player: Player, ids: { string }): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	if #ids > CompanionOdds.slots(profile.ascensions) then
		return false, "slots"
	end
	local seen, workers = {}, 0
	for _, id in ids do
		if seen[id] or not profile.companions[id] then
			return false, "unknown"
		end
		if onExpedition(profile, id) then
			return false, "away"
		end
		seen[id] = true
		if Companions.byId[id].isWorker then
			workers += 1
		end
	end
	if workers > Companions.maxWorkers then
		return false, "workers"
	end
	DataService.update(player, function(data)
		data.equippedCompanions = table.clone(ids)
	end)
	changed(player, true)
	return true
end

-- Feeds `count` copies of a backpack gem to a companion for XP (the XP that gem gives you on a
-- break). Locked gems are never eaten.
function CompanionService.feed(player: Player, id: string, key: string, count: number): (boolean, string?)
	local profile = DataService.get(player)
	local info = GemInfo.describe(key)
	if not (profile and info and profile.companions[id]) or count < 1 then
		return false, "unknown"
	end
	local owned = profile.companions[id]
	if owned.level >= Companions.maxLevel then
		return false, "max"
	end
	count = math.min(count, Companions.maxFeedPerRequest)
	if profile.locked[key] or (profile.backpack[key] or 0) < count then
		return false, "gems"
	end
	local gem = Config.Gems.byId[info.gemId]
	local xp = LevelService.xpFor(key, info.cave or (if gem then gem.cave else 1)) * count
	local before = owned.level
	local changes = {}
	DataService.update(player, function(data)
		local left = data.backpack[key] - count
		data.backpack[key] = (if left > 0 then left else nil) :: any
		local kept = math.min(data.keep[key] or 0, left)
		data.keep[key] = (if kept > 0 then kept else nil) :: any
		changes[key] = left
		local entry = data.companions[id]
		entry.level, entry.xp = CompanionOdds.addXP(entry.level, entry.xp, xp)
	end)
	InventoryService.sendChanges(player, changes)
	changed(player, isEquipped(profile, id) and profile.companions[id].level ~= before)
	return true
end

-- Rainbow fusion: a maxed companion plus 4 spare maxed copies.
function CompanionService.fuse(player: Player, id: string): (boolean, string?)
	local profile = DataService.get(player)
	local owned = profile and profile.companions[id]
	if not (profile and owned) or id == "Earl" then
		return false, "unknown"
	end
	if owned.rainbow then
		return false, "owned"
	end
	if owned.level < Companions.maxLevel or owned.spares < Companions.rainbowCopies - 1 then
		return false, "copies"
	end
	DataService.update(player, function(data)
		local entry = data.companions[id]
		entry.spares -= Companions.rainbowCopies - 1
		entry.rainbow = true
		local index: { [string]: boolean? } = data.companionIndex[id] or {} :: any
		index.rainbow = true
		data.companionIndex[id] = index :: any
	end)
	Net.fire("Hatched", player, "Rainbow", { id = id, rainbow = true, celebration = 4 })
	changed(player, isEquipped(profile, id))
	return true
end

---------------------------------------------------------------- workers

local function tickWorkers()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local bonuses = StatService.companions(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not (bonuses and root and #bonuses.workers > 0) then
			workerClock[player] = nil
			continue
		end
		local clocks = workerClock[player] or {}
		workerClock[player] = clocks
		local swing = StatService.get(player, "swingSeconds") or Config.Economy.swingSeconds
		for _, worker in bonuses.workers do
			local due = clocks[worker.id]
			if not due then
				clocks[worker.id] = now + swing / worker.share
			elseif now >= due then
				clocks[worker.id] = now + swing / worker.share
				local nodeId = NodeService.nearest(player, root.Position, Companions.workerRangeStuds)
				if nodeId then
					local crit = if worker.crit then rng:NextNumber() < Companions.workerCrit.chance else false
					NodeService.workerHit(player, nodeId, crit)
				end
			end
		end
	end
end

---------------------------------------------------------------- expeditions

function CompanionService.startExpedition(
	player: Player,
	id: string,
	cave: number,
	lengthId: string
): (boolean, string?)
	local profile = DataService.get(player)
	local length = Expeditions.byId[lengthId]
	if not (profile and length and profile.companions[id]) then
		return false, "unknown"
	end
	local entry = profile.caves[tostring(cave)]
	if not (entry and entry.owned) then
		return false, "locked"
	end
	if isEquipped(profile, id) then
		return false, "equipped"
	end
	if onExpedition(profile, id) then
		return false, "away"
	end
	if #profile.expeditions >= CompanionService.expeditionSlots(profile) then
		return false, "slots"
	end
	DataService.update(player, function(data)
		table.insert(data.expeditions, {
			companion = id,
			cave = cave,
			length = lengthId,
			endsAt = os.time() + length.seconds,
		})
	end)
	changed(player, false)
	return true
end

-- Pure: how many gem rolls a companion brings back from a trip of `length`.
function CompanionService.expeditionRolls(owned: CompanionOdds.Owned, length: ExpeditionsConfig.Length): number
	local companion = Companions.byId[owned.id]
	local mult = Expeditions.rarityMultiplier[companion.rarity] * CompanionOdds.levelMultiplier(owned.level)
	return math.floor(length.rolls * mult + 0.5)
end

-- Collects a finished expedition. Answers (ok, reason?, rewards).
function CompanionService.claimExpedition(player: Player, index: number): (boolean, string?, { [string]: any }?)
	local profile = DataService.get(player)
	local trip = profile and profile.expeditions[index]
	if not (profile and trip) then
		return false, "unknown", nil
	end
	if os.time() < trip.endsAt then
		return false, "away", nil
	end
	local length = Expeditions.byId[trip.length]
	local owned = profile.companions[trip.companion]
	DataService.update(player, function(data)
		table.remove(data.expeditions, index)
		data.currency.dust += length.dust
	end)
	if announced[player] then
		announced[player] = {} -- indexes moved; announce again only for trips still out
	end
	local rewards = {
		companion = trip.companion,
		cave = trip.cave,
		gems = {} :: { [string]: number },
		gemCount = 0,
		value = 0,
		dust = length.dust,
		geodes = length.geodes,
		roll = nil :: string?,
		find = nil :: string?,
	}
	for _ = 1, CompanionService.expeditionRolls(owned, length) do
		local find = RollService.rollBreak(player, {
			cave = trip.cave,
			layer = 1,
			sparkle = false,
			source = "expedition",
		})
		if find then
			Finds.collect(player, find, trip.cave, 1)
			rewards.gems[find.key] = (rewards.gems[find.key] or 0) + 1
			rewards.gemCount += 1
			rewards.value += find.value
		end
	end
	if length.geodes > 0 then
		GeodeService.add(player, trip.cave, length.geodes)
	end
	if length.rollKind and rng:NextNumber() < length.rollChance then
		rewards.roll = length.rollKind
	end
	if rng:NextNumber() < length.findChance then
		local find = Expeditions.finds[rng:NextInteger(1, #Expeditions.finds)]
		rewards.find = find
		DataService.update(player, function(data)
			data.decor[find] = (data.decor[find] or 0) + 1
		end)
	end
	changed(player, false)
	if rewards.roll then
		CompanionService.grantRoll(player, rewards.roll, 1)
	end
	return true, nil, rewards
end

-- Tells players once when an expedition comes home while they are online.
local function checkExpeditions()
	local now = os.time()
	for _, player in Players:GetPlayers() do
		local profile = DataService.get(player)
		if profile then
			local seen = announced[player] or {}
			announced[player] = seen
			for i, trip in profile.expeditions do
				if trip.endsAt <= now and not seen[i] then
					seen[i] = true
					Net.fire("ExpeditionHome", player, trip.companion)
				end
			end
		end
	end
end

function CompanionService.start()
	NodeService.onBreak(CompanionService.onBreak)
	-- The first find of each mutation earns a companion roll (docs/gdd/06-variants-and-mutations.md).
	BookService.onNewMutation(function(player, count)
		CompanionService.grantRoll(player, Config.Collection.firstMutationRoll, count)
	end)
	Net.handle("GetCompanions", function(player)
		local profile = DataService.get(player)
		return if profile then CompanionService.snapshot(profile) else nil
	end)
	Net.handle("HatchRoll", CompanionService.hatch)
	Net.handle("SetAutoHatch", CompanionService.setAutoHatch)
	Net.handle("EquipCompanions", CompanionService.equip)
	Net.handle("FeedCompanion", CompanionService.feed)
	Net.handle("FuseCompanion", CompanionService.fuse)
	Net.handle("StartExpedition", CompanionService.startExpedition)
	Net.handle("ClaimExpedition", CompanionService.claimExpedition)
	DataService.onLoaded(function(player, data)
		showFollowers(player, data)
		Net.fire("CompanionsChanged", player, CompanionService.snapshot(data))
		Net.fire("RollProgress", player, data.rolls.progress, data.rolls.banked)
	end)
	local sinceCheck = 0
	RunService.Heartbeat:Connect(function(dt)
		tickWorkers()
		sinceCheck += dt
		if sinceCheck >= 5 then
			sinceCheck = 0
			checkExpeditions()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		workerClock[player] = nil
		announced[player] = nil
	end)
end

return CompanionService
