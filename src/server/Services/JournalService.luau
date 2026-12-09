--!strict
-- The Explorer's Journal (docs/gdd/08-caves.md). Every cave has 25 discoveries (Config.Journal):
-- zones and hidden areas are found by walking into them, Lost Miner's Notes, Golden Ducks and
-- easter eggs by using them, and the challenge by reaching its finish in time. Discoveries
-- survive rebirth. Rewards:
--   zone: 25 Prisms, and its teleport shrine (Waystone with Fast Travel can go there)
--   hidden area: a chest of 3 rolls on the cave's table at x1.25 Gem Luck; the first hidden area
--     of Caves 4 to 11 also holds that cave's charm (Config.Charms source "cave<N>...")
--   note: 10 Prisms; all 60: the "Lore Keeper" title and the Miner's Lantern
--   duck: a duck trophy; all 12: the "Duck Hunter" title and the Golden Duck companion
--   egg: an achievement; challenge: a title, and the best time is kept
--   a fully discovered cave: +1% Gem Luck (StatService.journalCaves)
--
-- World (tools/studio/build_caves.luau), all under workspace.World.Caves:
--   parts named "Zone" or "Hidden" with a "Discovery" attribute: invisible boxes
--   parts tagged "JournalItem" with a "Discovery" attribute and a ProximityPrompt
--   parts named "ChallengeStart" (with a ProximityPrompt) and "ChallengeFinish", each with a
--   "Discovery" attribute; optional parts named "ChallengeFail" with the same attribute end a
--   run when touched (Cave 3's glowing Shard Bridge tiles: "Cross the Shard Bridge clean")
--
-- API: JournalService.record(player, id), JournalService.placeOf(player) -> hidden area id?,
--      JournalService.shrine(player, id)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local RollService = require(script.Parent.RollService)
local Finds = require(script.Parent.Finds)
local CompanionService = require(script.Parent.CompanionService)
local TravelService = require(script.Parent.TravelService)

local Journal = Config.Journal
local ITEM_TAG = "JournalItem"
local FINISH_REACH = 3 -- studs past the finish box that still count

type Box = { part: BasePart, id: string }
type Challenge = { id: string, startedAt: number, endsAt: number }

local JournalService = {}

local boxes: { Box } = {} -- zones and hidden areas
local finishes: { [string]: BasePart } = {}
local shrines: { [string]: BasePart } = {} -- zone id -> its box
local challenges: { [Player]: Challenge } = {}
local places: { [Player]: string } = {} -- the hidden area each player stands in

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function contains(part: BasePart, position: Vector3, margin: number): boolean
	local localPos = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2 + Vector3.one * margin
	return math.abs(localPos.X) <= half.X and math.abs(localPos.Y) <= half.Y and math.abs(localPos.Z) <= half.Z
end

local function near(player: Player, part: BasePart): boolean
	local root = rootOf(player)
	return root ~= nil and contains(part, root.Position, Config.Exploration.rangeStuds)
end

local function owns(player: Player, cave: number): boolean
	local profile = DataService.get(player)
	local entry = profile and profile.caves[tostring(cave)]
	return entry ~= nil and entry.owned
end

-- True when every discovery of a cave is in the profile.
local function caveDone(journal: { [string]: boolean }, cave: number): boolean
	local list = Journal.byCave[cave]
	if not list then
		return false
	end
	for _, d in list do
		if not journal[d.id] then
			return false
		end
	end
	return true
end

local function countKind(journal: { [string]: boolean }, kind: string): number
	local n = 0
	for _, d in Journal.list do
		if d.kind == kind and journal[d.id] then
			n += 1
		end
	end
	return n
end

-- The charm a cave's first hidden area holds (EmberHeart for Cave 4, ...), if any.
local function caveCharm(cave: number): string?
	for _, charm in Config.Charms.list do
		if string.match(charm.source, "^cave(%d+)") == tostring(cave) then
			return charm.id
		end
	end
	return nil
end

-- A hidden area's chest: bonus rolls on the cave's table, kept like any find.
local function openChest(player: Player, cave: number, layer: number): { any }
	local finds = {}
	for _ = 1, Journal.rewards.hiddenRolls do
		local find = RollService.rollBreak(player, {
			cave = cave,
			layer = layer,
			sparkle = false,
			source = "chest",
			luckMultiplier = Journal.rewards.hiddenLuck,
		})
		if find then
			Finds.collect(player, find, cave, layer)
			table.insert(finds, { key = find.key, tier = find.tier, level = find.level, value = find.value })
		end
	end
	return finds
end

-- Records a discovery once and pays its reward. Returns false if it was already found or
-- unknown.
function JournalService.record(player: Player, id: string, seconds: number?): boolean
	local discovery = Journal.byId[id]
	local profile = DataService.get(player)
	if not (discovery and profile) then
		return false
	end
	if profile.journal[id] then
		return false
	end
	local detail: { [string]: any } = { kind = discovery.kind, name = discovery.name, cave = discovery.cave }
	local charm = if discovery.kind == "hidden" and discovery.index == 1 then caveCharm(discovery.cave) else nil
	DataService.update(player, function(data)
		data.journal[id] = true
		if discovery.kind == "zone" then
			data.currency.prisms += Journal.rewards.zonePrisms
			detail.prisms = Journal.rewards.zonePrisms
		elseif discovery.kind == "note" then
			data.currency.prisms += Journal.rewards.notePrisms
			detail.prisms = Journal.rewards.notePrisms
			detail.text = discovery.text
			if countKind(data.journal, "note") == #Journal.byCave * 5 then
				data.cosmetics.titles[Journal.rewards.notesTitle] = true
				data.cosmetics.outfits[Journal.rewards.notesOutfit] = true
				detail.reward = `Title: {Journal.rewards.notesTitle} and the Miner's Lantern`
			end
		elseif discovery.kind == "duck" then
			data.decor[Journal.rewards.duckTrophy] = (data.decor[Journal.rewards.duckTrophy] or 0) + 1
			if countKind(data.journal, "duck") == #Journal.byCave then
				data.cosmetics.titles[Journal.rewards.duckHunterTitle] = true
				detail.reward = `Title: {Journal.rewards.duckHunterTitle} and the Golden Duck`
				detail.duckHunter = true
			end
		elseif discovery.kind == "egg" then
			data.achievements[id] = true
			detail.text = discovery.text
		elseif discovery.kind == "challenge" then
			data.cosmetics.titles[`{discovery.name} Champion`] = true
			detail.reward = `Title: {discovery.name} Champion`
		end
		if charm and not data.charms.owned[charm] then
			data.charms.owned[charm] = 1
			local slots = Config.Charms.baseSlots + (StatService.get(player, "charmSlots") or 0)
			if #data.charms.equipped < slots then
				table.insert(data.charms.equipped, charm)
			end
			detail.charm = Config.Charms.byId[charm].name
		end
		if seconds then
			local best = data.exploration.challengeBest[id]
			if not best or seconds < best then
				data.exploration.challengeBest[id] = seconds
			end
		end
	end)
	if discovery.kind == "hidden" then
		detail.finds = openChest(player, discovery.cave, discovery.layer)
	end
	if detail.duckHunter then
		CompanionService.give(player, Journal.rewards.duckCompanion)
	end
	local after = DataService.get(player)
	if after and caveDone(after.journal, discovery.cave) then
		detail.fullCave = true
	end
	if detail.fullCave or charm then
		StatService.recompute(player)
	end
	Net.fire("JournalFound", player, id, detail)
	return true
end

-- The hidden area (discovery id) the player stands in right now, if any.
function JournalService.placeOf(player: Player): string?
	return places[player]
end

-- Teleports to a found zone's shrine. Needs Waystone and Fast Travel. Answers (ok, reason?).
function JournalService.shrine(player: Player, id: string): (boolean, string?)
	local profile = DataService.get(player)
	local discovery = Journal.byId[id]
	local box = shrines[id]
	if not (profile and discovery and box) then
		return false, "unknown"
	end
	if (profile.perks.Waystone or 0) < 1 or (profile.perks.FastTravel or 0) < 1 then
		return false, "perk"
	end
	if not profile.journal[id] or not owns(player, discovery.cave) then
		return false, "locked"
	end
	TravelService.teleport(player, box.Position - Vector3.new(0, box.Size.Y / 2, 0))
	return true
end

local function startChallenge(player: Player, id: string)
	local discovery = Journal.byId[id]
	if not (discovery and finishes[id] and owns(player, discovery.cave)) then
		return
	end
	local now = os.clock()
	challenges[player] = { id = id, startedAt = now, endsAt = now + Journal.challengeSeconds }
	Net.fire("ChallengeState", player, id, workspace:GetServerTimeNow() + Journal.challengeSeconds)
end

local function hookItem(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local id = part:GetAttribute("Discovery")
	local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
	if type(id) ~= "string" or not Journal.byId[id] or not prompt then
		warn(`[JournalService] {part:GetFullName()} needs a known Discovery attribute and a ProximityPrompt`)
		return
	end
	prompt.Triggered:Connect(function(player)
		if near(player, part) and owns(player, Journal.byId[id].cave) then
			JournalService.record(player, id)
		end
	end)
end

local function loadWorld()
	local caves = workspace:WaitForChild("World"):WaitForChild("Caves")
	for _, part in caves:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local id = part:GetAttribute("Discovery")
		if type(id) ~= "string" or not Journal.byId[id] then
			continue
		end
		if part.Name == "Zone" or part.Name == "Hidden" then
			table.insert(boxes, { part = part, id = id })
			if part.Name == "Zone" and not shrines[id] then
				shrines[id] = part
			end
		elseif part.Name == "ChallengeFinish" then
			finishes[id] = part
		elseif part.Name == "ChallengeFail" then
			part.Touched:Connect(function(hit)
				local player = Players:GetPlayerFromCharacter(hit.Parent)
				local challenge = player and challenges[player]
				if player and challenge and challenge.id == id then
					challenges[player] = nil
					Net.fire("ChallengeState", player, id, nil, -1) -- -1: failed, not out of time
				end
			end)
		elseif part.Name == "ChallengeStart" then
			local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt then
				prompt.Triggered:Connect(function(player)
					if near(player, part) then
						startChallenge(player, id)
					end
				end)
			end
		end
	end
	for _, item in CollectionService:GetTagged(ITEM_TAG) do
		hookItem(item)
	end
	CollectionService:GetInstanceAddedSignal(ITEM_TAG):Connect(hookItem)
end

local function checkPlayer(player: Player)
	local root = rootOf(player)
	local profile = DataService.get(player)
	if not (root and profile) then
		places[player] = nil
		return
	end
	local position = root.Position
	local place = nil
	for _, box in boxes do
		if contains(box.part, position, 0) then
			local discovery = Journal.byId[box.id]
			if discovery.kind == "hidden" then
				place = box.id
			end
			if not profile.journal[box.id] and owns(player, discovery.cave) then
				JournalService.record(player, box.id)
			end
		end
	end
	places[player] = place
	local challenge = challenges[player]
	if challenge then
		local now = os.clock()
		local finish = finishes[challenge.id]
		if now > challenge.endsAt then
			challenges[player] = nil
			Net.fire("ChallengeState", player, challenge.id, nil, nil)
		elseif finish and contains(finish, position, FINISH_REACH) then
			challenges[player] = nil
			local seconds = math.floor((now - challenge.startedAt) * 10) / 10
			if not JournalService.record(player, challenge.id, seconds) then
				-- Already found: keep the best time.
				DataService.update(player, function(data)
					local best = data.exploration.challengeBest[challenge.id]
					if not best or seconds < best then
						data.exploration.challengeBest[challenge.id] = seconds
					end
				end)
			end
			Net.fire("ChallengeState", player, challenge.id, nil, seconds)
		end
	end
end

function JournalService.start()
	loadWorld()
	Net.handle("GetJournal", function(player)
		local profile = DataService.get(player)
		if not profile then
			return nil
		end
		return {
			found = profile.journal,
			best = profile.exploration.challengeBest,
			mimicShards = profile.exploration.mimicShards,
		}
	end)
	Net.handle("Shrine", JournalService.shrine)
	task.spawn(function()
		while true do
			task.wait(Config.Exploration.tickSeconds)
			for _, player in Players:GetPlayers() do
				checkPlayer(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		challenges[player] = nil
		places[player] = nil
	end)
end

return JournalService
