--!strict
-- Studio-only test hooks, used by Claude Code through the Studio MCP to check milestones.
-- Never runs in a live server: start() returns at once unless RunService:IsStudio().
--
-- ServerStorage.DevCommands (BindableFunction): Invoke(command, userId, ...)
--   "grantCash", userId, amount -> new cash
--   "getCash", userId           -> cash, or nil if the profile is not loaded
--   "stats", userId             -> the player's derived stats
--   "grantGem", userId, gemId, count -> adds Normal Standard copies to the backpack
--   "progress", userId          -> caves, pickaxes, gear, unlocks, level, xp, perk points, dust
--   "addXP", userId, amount     -> new level
--   "rolls", userId, cave, layer, n -> runs n real break rolls (no rock) and returns
--                                  { shattered, kept, dust, sample } (changes pity and Dust)
--   "goto", userId, cave, layer? -> teleports to that cave's camp, or in front of a gate
--   "gemRush", userId           -> starts a Gem Rush in this server now
--   "event", userId             -> { event, endsIn, rush, spotlight = { [cave] = gemId } }
--   "breaks", userId, n, source? -> runs n roll-bar steps ("hand" or "worker") and returns
--                                  { progress, earned = { [kind] = n }, hatched = n }
--   "grantRoll", userId, kind, n -> banks (and auto-hatches) n rolls
--   "companions", userId        -> the companion snapshot plus derived stats and workers
--   "giveCompanion", userId, id, level?, shiny? -> owns a companion outright
--   "unlock", userId, id        -> sets profile.unlocks[id] (autoSwing, autoMiner)
--   "geodes", userId, cave, n   -> adds n closed geodes from that cave
--   "offline", userId, seconds, incomePerHour? -> pretends the player was away and pays it
--   "drones", userId            -> the drone view after a catch-up
--   "finishExpeditions", userId -> every expedition out ends now
--   "nodes", userId             -> { total, geodes, sparkles } of the player's rocks
--   "autoMode", userId          -> the Auto-Miner mode the server has for this player
--   "fillVault", userId, cave, plot, key, n -> puts n gems in a drone plot's vault (adds a drone)
--   "collectDrone", userId, cave, plot -> AutomationService.collect (stand at the bay)
--   "book", userId, gemId       -> { entry, prisms, banked, mutationsFound = { id }, backpack }
--   "perkPoints", userId, n     -> sets unspent perk points
--   "perk", userId, action, arg? -> PerkService action ("buy", id | "respec" | "save", slot |
--                                  "load", slot), returning (ok, reason, perk snapshot)
--   "rebirth", userId, action, arg? -> RebirthService action ("rebirth" | "ascend" |
--                                  "token", id | "preview"), returning (ok, reason, summary)
--   "setRebirths", userId, n, ascensions? -> sets rebirths since the last Ascension
--   "caves", userId, upTo       -> owns Caves 1 to upTo
--   "at", userId, tag           -> stands the player beside the first part with that tag
--   Milestone 8:
--   "buyCave", userId, cave     -> stands at the cave's gate and buys it (ProgressionService)
--   "buyLayer", userId, cave, layer -> stands at the layer's gate and buys it
--   "setTotalRebirths", userId, n -> sets the all-time rebirth count (Cave 12 needs 10)
--   "teleport", userId, x, y, z -> stands the player at a point
--   "where", userId             -> { cave, layer, mechanics = MechanicService.forRoll, place }
--   "journal", userId           -> { found = n, ids = { id }, shards, best, luck }
--   "ping", userId              -> NodeService.ping marks, or (nil, reason)
--   "hitPocket", userId, cave, layer, index, n -> swings n times at a pocket wall (waits a swing
--                                  between), returning the last refusal and the pocket view
--   "explore", userId           -> NodeService.debug: veins, pockets, mimics, specials, glimmers
--   "glimmer", userId           -> makes a nearby rock glimmer, returning its id
--   "dropRocks", userId, cave, layer, n -> drops n meteor rocks there
--   "hit", userId, nodeId       -> NodeService.hit (stand within range first)
--   "makeSpecial", userId, nodeId, specialId, hp? -> turns one of the player's rocks into that special node
--   "makeMimic", userId, nodeId, golden? -> turns one of the player's rocks into a Mimic
--   "use", userId, tag          -> uses the nearest part with that tag (Minecart, LuckMushroom)
--   "record", userId, discoveryId -> JournalService.record (skips walking there)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemKey = require(ReplicatedStorage.Shared.Util.GemKey)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local InventoryService = require(script.Parent.InventoryService)
local LevelService = require(script.Parent.LevelService)
local RollService = require(script.Parent.RollService)
local TravelService = require(script.Parent.TravelService)
local ProgressionService = require(script.Parent.ProgressionService)
local EventService = require(script.Parent.EventService)
local CompanionService = require(script.Parent.CompanionService)
local AutomationService = require(script.Parent.AutomationService)
local GeodeService = require(script.Parent.GeodeService)
local NodeService = require(script.Parent.NodeService)
local PerkService = require(script.Parent.PerkService)
local RebirthService = require(script.Parent.RebirthService)
local MechanicService = require(script.Parent.MechanicService)
local JournalService = require(script.Parent.JournalService)
local CompanionOdds = require(ReplicatedStorage.Shared.Odds.Companions)

local DevService = {}

local commands: { [string]: (Player, ...any) -> any } = {
	grantCash = function(player, amount: number)
		local cash
		DataService.update(player, function(data)
			data.currency.cash += amount
			cash = data.currency.cash
		end)
		return cash
	end,
	getCash = function(player)
		local data = DataService.get(player)
		return if data then data.currency.cash else nil
	end,
	stats = function(player)
		return StatService.recompute(player)
	end,
	grantGem = function(player, gemId: string, count: number)
		InventoryService.add(player, GemKey.encode(gemId, Config.Sizes.default, Config.Qualities.default), count)
		return count
	end,
	progress = function(player)
		local data = DataService.get(player)
		if not data then
			return nil
		end
		local out = ProgressionService.snapshot(data)
		out.dust = data.currency.dust
		out.cash = data.currency.cash
		out.book = data.book
		return out
	end,
	addXP = function(player, amount: number)
		LevelService.addXP(player, amount)
		local data = DataService.get(player)
		return data and data.level
	end,
	rolls = function(player, cave: number, layer: number, n: number)
		local out = { shattered = 0, kept = 0, dust = 0, sample = {} :: { any } }
		for _ = 1, n do
			local find = RollService.rollBreak(player, { cave = cave, layer = layer, sparkle = false })
			if find then
				if find.shattered then
					out.shattered += 1
					out.dust += find.dust
					if #out.sample < 5 then
						table.insert(out.sample, find)
					end
				else
					out.kept += 1
				end
			end
		end
		return out
	end,
	gemRush = function()
		EventService.startGemRush()
		return true
	end,
	event = function()
		local now = EventService.now()
		local spotlight = {}
		for cave = 1, 3 do
			spotlight[cave] = EventService.spotlight(cave)
		end
		return {
			event = now.event.id,
			endsIn = now.endsAt - os.time(),
			rush = EventService.gemRushActive(),
			spotlight = spotlight,
		}
	end,
	breaks = function(player, n: number, source: string?)
		local data = DataService.get(player)
		if not data then
			return nil
		end
		local start = data.rolls.progress
		local weight = if source == "worker" then Config.Companions.workerBreakWeight else 1
		local earned = CompanionOdds.earned(start, start + n * weight)
		local before = 0
		for _, entry in data.companions do
			before += entry.level + entry.spares
		end
		for _ = 1, n do
			-- The same path a real break takes after its roll.
			CompanionService.onBreak(player, { cave = 1, layer = 1, source = source or "hand" })
		end
		local after = 0
		for _, entry in (DataService.get(player) :: any).companions do
			after += entry.level + entry.spares
		end
		return { progress = (DataService.get(player) :: any).rolls.progress, earned = earned, hatched = after - before }
	end,
	grantRoll = function(player, kind: string, n: number)
		CompanionService.grantRoll(player, kind, n)
		return (DataService.get(player) :: any).rolls.banked
	end,
	companions = function(player)
		local data = DataService.get(player)
		if not data then
			return nil
		end
		local out = CompanionService.snapshot(data)
		out.stats = StatService.recompute(player)
		out.workers = (StatService.companions(player) :: any).workers
		return out
	end,
	giveCompanion = function(player, id: string, level: number?, shiny: boolean?)
		DataService.update(player, function(data)
			data.companions[id] = {
				id = id,
				level = level or 1,
				xp = 0,
				shiny = shiny == true,
				rainbow = false,
				spares = 0,
			}
			data.companionIndex[id] = { normal = true, shiny = shiny == true or nil }
		end)
		return true
	end,
	unlock = function(player, id: string)
		DataService.update(player, function(data)
			data.unlocks[id] = true
		end)
		Net.fire("ProgressChanged", player, ProgressionService.snapshot(DataService.get(player) :: any))
		return true
	end,
	geodes = function(player, cave: number, n: number)
		GeodeService.add(player, cave, n)
		return (DataService.get(player) :: any).geodes
	end,
	offline = function(player, seconds: number, incomePerHour: number?)
		DataService.update(player, function(data)
			data.lastLogout = os.time() - seconds
			if incomePerHour then
				data.stats.incomePerHour = incomePerHour
			end
		end)
		local summary = AutomationService.payOffline(player)
		if summary then
			Net.fire("OfflineEarnings", player, summary)
		end
		return summary
	end,
	drones = function(player)
		AutomationService.catchUp(player)
		return AutomationService.dronesView(DataService.get(player) :: any)
	end,
	finishExpeditions = function(player)
		DataService.update(player, function(data)
			for _, trip in data.expeditions do
				trip.endsAt = os.time() - 1
			end
		end)
		return #(DataService.get(player) :: any).expeditions
	end,
	nodes = function(player)
		local out = { total = 0, geodes = 0, sparkles = 0 }
		for _, node in NodeService.nodesOf(player) do
			out.total += 1
			out.geodes += if node.geode then 1 else 0
			out.sparkles += if node.sparkle then 1 else 0
		end
		return out
	end,
	autoMode = function(player)
		return AutomationService.autoMinerMode(player)
	end,
	fillVault = function(player, cave: number, index: number, key: string, n: number)
		DataService.update(player, function(data)
			local plots = data.drones[tostring(cave)] or {}
			data.drones[tostring(cave)] = plots
			local plot = plots[index] or { fuel = 0, vault = {}, stored = 0, at = os.time() }
			plots[index] = plot
			plot.drone = plot.drone or Config.Drones.list[1].id
			plot.vault[key] = (plot.vault[key] or 0) + n
			plot.stored += n
		end)
		return true
	end,
	collectDrone = function(player, cave: number, index: number)
		return AutomationService.collect(player, cave, index)
	end,
	book = function(player, gemId: string)
		local profile = DataService.get(player) :: any
		local mutations = {}
		for id in profile.collection.mutations do
			table.insert(mutations, id)
		end
		return {
			entry = profile.book[gemId],
			prisms = profile.currency.prisms,
			banked = profile.rolls.banked,
			mutationsFound = mutations,
			backpack = profile.backpack,
		}
	end,
	perkPoints = function(player, n: number)
		DataService.update(player, function(profile)
			profile.perkPoints = n
		end)
		return n
	end,
	perk = function(player, action: string, arg: any)
		local ok, reason
		if action == "buy" then
			ok, reason = PerkService.buyRank(player, arg)
		elseif action == "respec" then
			ok, reason = PerkService.respec(player)
		elseif action == "save" then
			ok, reason = PerkService.saveLoadout(player, arg)
		elseif action == "load" then
			ok, reason = PerkService.loadLoadout(player, arg)
		end
		local profile = DataService.get(player)
		return ok, reason, profile and PerkService.snapshot(profile)
	end,
	rebirth = function(player, action: string, arg: any)
		local ok, reason
		if action == "rebirth" then
			ok, reason = RebirthService.rebirth(player)
		elseif action == "ascend" then
			ok, reason = RebirthService.ascend(player)
		elseif action == "token" then
			ok, reason = RebirthService.buyToken(player, arg)
		end
		local profile = DataService.get(player) :: any
		return ok,
			reason,
			profile and {
				preview = RebirthService.preview(profile),
				rebirths = profile.rebirths,
				ascensions = profile.ascensions,
				cash = profile.currency.cash,
				tokens = profile.currency.rebirthTokens,
				pickaxe = profile.pickaxes.equipped,
				perkPoints = profile.perkPoints,
				tokenShop = profile.tokenShop,
				gemLuck = StatService.get(player, "gemLuck"),
			}
	end,
	setRebirths = function(player, n: number, ascensions: number?)
		DataService.update(player, function(profile)
			profile.rebirths = n
			profile.ascensions = ascensions or profile.ascensions
		end)
		StatService.recompute(player)
		return true
	end,
	caves = function(player, upTo: number)
		DataService.update(player, function(profile)
			for cave = 1, upTo do
				local entry = profile.caves[tostring(cave)]
				profile.caves[tostring(cave)] = { owned = true, layers = if entry then entry.layers else 1 }
			end
		end)
		ProgressionService.send(player)
		return true
	end,
	at = function(player, tag: string)
		local part = game:GetService("CollectionService"):GetTagged(tag)[1]
		if part and player.Character then
			player.Character:PivotTo(part.CFrame * CFrame.new(0, 1, part.Size.Z / 2 + 3))
		end
		return part ~= nil
	end,
	buyCave = function(player, cave: number)
		local gate = TravelService.gate(cave, 1)
		if gate and player.Character then
			player.Character:PivotTo(gate.CFrame * CFrame.new(0, 0, gate.Size.Z / 2 + 4))
		end
		return ProgressionService.buyCave(player, cave)
	end,
	buyLayer = function(player, cave: number, layer: number)
		local gate = TravelService.gate(cave, layer)
		if gate and player.Character then
			player.Character:PivotTo(gate.CFrame * CFrame.new(0, 0, gate.Size.Z / 2 + 4))
		end
		return ProgressionService.buyLayer(player, cave, layer)
	end,
	setTotalRebirths = function(player, n: number)
		DataService.update(player, function(profile)
			profile.stats.totalRebirths = n
		end)
		return true
	end,
	teleport = function(player, x: number, y: number, z: number)
		TravelService.teleport(player, Vector3.new(x, y, z))
		return true
	end,
	where = function(player)
		local cave, layer = MechanicService.where(player)
		return {
			cave = cave,
			layer = layer,
			mechanics = if cave then MechanicService.forRoll(player, cave) else nil,
			place = JournalService.placeOf(player),
			stats = { hazardSlow = StatService.get(player, "hazardSlow"), gemLuck = StatService.get(player, "gemLuck") },
		}
	end,
	journal = function(player)
		local profile = DataService.get(player)
		if not profile then
			return nil
		end
		local ids = {}
		for id in profile.journal do
			table.insert(ids, id)
		end
		table.sort(ids)
		return {
			found = #ids,
			ids = ids,
			shards = profile.exploration.mimicShards,
			best = profile.exploration.challengeBest,
			luck = StatService.get(player, "journalLuck"),
			prisms = profile.currency.prisms,
		}
	end,
	ping = function(player)
		return NodeService.ping(player)
	end,
	hitPocket = function(player, cave: number, layer: number, index: number, n: number)
		local last
		for _ = 1, n do
			last = NodeService.hitPocket(player, cave, layer, index)
			task.wait((StatService.get(player, "swingSeconds") or 0.5) + 0.02)
		end
		return last, NodeService.debug(player).pockets
	end,
	explore = function(player)
		return NodeService.debug(player)
	end,
	glimmer = function(player)
		return NodeService.glimmer(player)
	end,
	dropRocks = function(player, cave: number, layer: number, n: number)
		NodeService.dropRocks(player, cave, layer, n, 120)
		return true
	end,
	hit = function(player, nodeId: number)
		return NodeService.hit(player, nodeId)
	end,
	makeSpecial = function(player, nodeId: number, id: string, hp: number?)
		return NodeService.makeSpecial(player, nodeId, id, hp)
	end,
	makeMimic = function(player, nodeId: number, golden: boolean?)
		return NodeService.makeMimic(player, nodeId, golden == true)
	end,
	use = function(player, tag: string)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local best, bestD = nil, math.huge
		for _, part in game:GetService("CollectionService"):GetTagged(tag) do
			if part:IsA("BasePart") then
				local d = if root and root:IsA("BasePart") then (part.Position - root.Position).Magnitude else 0
				if d < bestD then
					best, bestD = part, d
				end
			end
		end
		if best then
			MechanicService.use(player, tag, best)
		end
		return best ~= nil, bestD
	end,
	record = function(player, id: string)
		return JournalService.record(player, id)
	end,
	["goto"] = function(player, cave: number, layer: number?)
		local gate = TravelService.gate(cave, layer or 1)
		if layer == nil then
			TravelService.toCamp(player, cave)
		elseif gate and player.Character then
			player.Character:PivotTo(gate.CFrame * CFrame.new(0, 0, gate.Size.Z / 2 + 4))
		end
		return true
	end,
}

function DevService.start()
	if not RunService:IsStudio() then
		return
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevCommands"
	bindable.OnInvoke = function(command: string, userId: number, ...: any)
		local player = Players:GetPlayerByUserId(userId)
		local handler = commands[command]
		assert(handler, `unknown dev command "{command}"`)
		assert(player, `no player with id {userId} in this server`)
		return handler(player, ...)
	end
	bindable.Parent = ServerStorage
end

return DevService
