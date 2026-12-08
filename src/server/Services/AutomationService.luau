--!strict
-- Automation (docs/gdd/04-mining-gameplay.md, From hand mining to full automation; drones in
-- docs/gdd/10-equipment.md):
--   * Auto-Miner: bought at the Forge (ProgressionService). While it runs, the client walks the
--     character to rocks by the chosen targeting mode and swings; the server checks those swings
--     at 70% speed. Value per Second and Collector need the Smart Targeting perk (milestone 7).
--   * Drones: each owned cave has 2 plots at its drone bay (a part tagged "DroneBay" with a Cave
--     attribute). A drone rolls its cave's table capped one tier below the top, every few
--     seconds, at x(drone luck) of your Gem Luck, burning one Common gem per 5 rolls, into its
--     own vault until full. Drones keep rolling while you are offline at 50% efficiency.
--   * Offline earnings: on joining, 5% of your recent active income per hour away (up to 2
--     hours), plus drone rolls and any expeditions that came home. Paid at once (so a crash never
--     loses it) and shown on the welcome-back screen. Under 5 minutes away pays nothing.
--   * Recent active income: cash from selling per hour played, each session weighing half.
--
-- API: AutomationService.setAutoMiner(player, mode?), .buyDrone(player, cave, plot, droneId),
--      .fuel(player, cave, plot), .collect(player, cave, plot), .catchUp(player, efficiency?),
--      .payOffline(player, now?), .dronesView(profile)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local NodeService = require(script.Parent.NodeService)
local RollService = require(script.Parent.RollService)
local Finds = require(script.Parent.Finds)
local TravelService = require(script.Parent.TravelService)

type Profile = Types.Profile
type Plot = Types.DronePlot

local BAY_TAG = "DroneBay"
local Drones = Config.Drones
local DronesConfig = require(ReplicatedStorage.Shared.Config.Drones)
type Drone = DronesConfig.Drone
local Offline = Config.Economy.offline

local AutomationService = {}

local autoMode: { [Player]: string } = {}
-- Per session: when it started, the cash earned and income remembered at that moment, and the
-- offline summary waiting for the welcome-back screen.
type Session = { startedAt: number, startCash: number, startIncome: number }
local sessions: { [Player]: Session } = {}
local pendingSummary: { [Player]: { [string]: any } } = {}

---------------------------------------------------------------- Auto-Miner

-- Turns the Auto-Miner on in `mode`, or off with nil. Answers (ok, reason?).
function AutomationService.setAutoMiner(player: Player, mode: string?): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	if mode == nil then
		autoMode[player] = nil
		NodeService.setSwingScale(player, 1)
		return true
	end
	if not profile.unlocks.autoMiner then
		return false, "locked"
	end
	local perk = Config.Economy.autoMiner.perkModes[mode]
	if perk and (profile.perks[perk] or 0) < 1 then
		return false, "perk"
	end
	autoMode[player] = mode
	NodeService.setSwingScale(player, 1 / Config.Economy.autoMiner.swingSpeed)
	DataService.update(player, function(data)
		data.settings.autoMinerMode = mode
	end)
	return true
end

function AutomationService.autoMinerMode(player: Player): string?
	return autoMode[player]
end

---------------------------------------------------------------- drones

local function plotsIn(profile: Profile, cave: number): { Plot }
	local plots = profile.drones[tostring(cave)] or {}
	for i = #plots + 1, Drones.plotsPerCave do
		plots[i] = { fuel = 0, vault = {}, stored = 0, at = os.time() }
	end
	return plots
end

-- Pure: the fuel tank size of a drone, in rolls.
function AutomationService.tankRolls(drone: Drone): number
	return drone.vaultSize * Drones.tankPerVault * Drones.rollsPerCommon
end

-- What the drone screens show: per owned cave, each plot's drone, fuel, tank and vault.
function AutomationService.dronesView(profile: Profile): { [string]: any }
	local out = {}
	for caveKey, entry in profile.caves do
		if entry.owned then
			local plots = {}
			for i, plot in plotsIn(profile, tonumber(caveKey) :: number) do
				local drone = plot.drone and Drones.byId[plot.drone]
				plots[i] = {
					drone = plot.drone,
					fuel = plot.fuel,
					tank = if drone then AutomationService.tankRolls(drone) else 0,
					stored = plot.stored,
					vaultSize = if drone then drone.vaultSize else 0,
				}
			end
			out[caveKey] = plots
		end
	end
	return out
end

local function sendDrones(player: Player)
	local profile = DataService.get(player)
	if profile then
		Net.fire("DronesChanged", player, AutomationService.dronesView(profile))
	end
end

-- Pure: how many rolls a drone makes from `plot.at` to `now` at `efficiency`, limited by fuel
-- and vault space, and the new `at` (time not used carries over unless the drone stopped).
function AutomationService.rollsDue(plot: Plot, drone: Drone, now: number, efficiency: number): (number, number)
	local elapsed = math.max(0, now - plot.at)
	local due = math.floor(elapsed * efficiency / drone.rollSeconds)
	local rolls = math.min(due, math.floor(plot.fuel), math.max(0, drone.vaultSize - plot.stored))
	if rolls < due then
		return rolls, now -- stopped (out of fuel or full): no backlog builds up
	end
	return rolls, plot.at + rolls * drone.rollSeconds / efficiency
end

-- Catches every drone up to now. Returns gems made: { [gemKey] = count } and their count.
function AutomationService.catchUp(player: Player, efficiency: number?): ({ [string]: number }, number)
	local profile = DataService.get(player)
	local made: { [string]: number } = {}
	local total = 0
	if not profile then
		return made, 0
	end
	local now = os.time()
	-- Roll outside the profile update (rolls read stats), then write everything in one update.
	local plans: { { cave: string, index: number, rolls: number, at: number, keys: { string } } } = {}
	for caveKey, plots in profile.drones do
		for index, plot in plots do
			local drone = plot.drone and Drones.byId[plot.drone]
			if drone then
				local rolls, at = AutomationService.rollsDue(plot, drone, now, efficiency or 1)
				local keys = {}
				for _ = 1, rolls do
					local key = RollService.rollDrone(player, tonumber(caveKey) :: number, drone.luck)
					if key then
						table.insert(keys, key)
					end
				end
				table.insert(plans, { cave = caveKey, index = index, rolls = rolls, at = at, keys = keys })
			end
		end
	end
	if #plans == 0 then
		return made, 0
	end
	DataService.update(player, function(data)
		for _, plan in plans do
			local plot = data.drones[plan.cave][plan.index]
			plot.at = plan.at
			plot.fuel = math.max(0, plot.fuel - plan.rolls)
			for _, key in plan.keys do
				plot.vault[key] = (plot.vault[key] or 0) + 1
				plot.stored += 1
				made[key] = (made[key] or 0) + 1
				total += 1
			end
		end
	end)
	return made, total
end

local function nearBay(player: Player, cave: number): boolean
	for _, bay in CollectionService:GetTagged(BAY_TAG) do
		if bay:IsA("BasePart") and bay:GetAttribute("Cave") == cave and TravelService.near(player, bay) then
			return true
		end
	end
	return false
end

-- Shared checks for drone actions: profile, cave owned, plot exists, standing at the bay.
local function plotAction(player: Player, cave: number, index: number): (Profile?, string?)
	local profile = DataService.get(player)
	if not profile then
		return nil, "unknown"
	end
	local entry = profile.caves[tostring(cave)]
	if not (entry and entry.owned) then
		return nil, "locked"
	end
	if index < 1 or index > Drones.plotsPerCave then
		return nil, "unknown"
	end
	if not nearBay(player, cave) then
		return nil, "far"
	end
	return profile, nil
end

-- Buys a drone onto a plot (replacing a weaker one; its fuel and vault stay).
function AutomationService.buyDrone(player: Player, cave: number, index: number, droneId: string): (boolean, string?)
	local drone = Drones.byId[droneId]
	local profile, reason = plotAction(player, cave, index)
	if not (profile and drone) then
		return false, reason or "unknown"
	end
	local unlock = profile.caves[tostring(drone.unlockCave)]
	if not (unlock and unlock.owned) then
		return false, "locked"
	end
	local current = plotsIn(profile, cave)[index]
	local old = current.drone and Drones.byId[current.drone]
	if old and old.price >= drone.price then
		return false, "owned"
	end
	if profile.currency.cash < drone.price then
		return false, "cash"
	end
	AutomationService.catchUp(player)
	DataService.update(player, function(data)
		data.currency.cash -= drone.price
		local plots = plotsIn(data, cave)
		data.drones[tostring(cave)] = plots
		plots[index].drone = droneId
		plots[index].at = os.time()
	end)
	Net.fire("Purchased", player, "drone", droneId, cave)
	sendDrones(player)
	return true
end

-- Fills a drone's tank with Common gems from the backpack (cheapest first, never locked ones).
function AutomationService.fuel(player: Player, cave: number, index: number): (boolean, string?)
	local profile, reason = plotAction(player, cave, index)
	if not profile then
		return false, reason
	end
	local plot = plotsIn(profile, cave)[index]
	local drone = plot.drone and Drones.byId[plot.drone]
	if not drone then
		return false, "empty"
	end
	local space = math.floor((AutomationService.tankRolls(drone) - plot.fuel) / Drones.rollsPerCommon)
	if space <= 0 then
		return false, "max"
	end
	local commons = {}
	for key, count in profile.backpack do
		local info = GemInfo.describe(key)
		if info and info.tier.id == "Common" and not profile.locked[key] then
			table.insert(commons, { key = key, count = count, value = info.value })
		end
	end
	if #commons == 0 then
		return false, "gems"
	end
	table.sort(commons, function(a, b)
		return a.value < b.value
	end)
	AutomationService.catchUp(player)
	local changes = {}
	DataService.update(player, function(data)
		local target = plotsIn(data, cave)
		data.drones[tostring(cave)] = target
		for _, item in commons do
			if space <= 0 then
				break
			end
			local n = math.min(space, item.count)
			space -= n
			local left = data.backpack[item.key] - n
			data.backpack[item.key] = (if left > 0 then left else nil) :: any
			local kept = math.min(data.keep[item.key] or 0, left)
			data.keep[item.key] = (if kept > 0 then kept else nil) :: any
			changes[item.key] = left
			target[index].fuel += n * Drones.rollsPerCommon
		end
	end)
	InventoryService.sendChanges(player, changes)
	sendDrones(player)
	return true
end

-- Pure: takes as many gems from a drone plot's vault as fit in `free` backpack slots, best gems
-- first, and returns them by key with the total count. Changes `plot`.
function AutomationService.takeFromVault(plot: Plot, free: number): ({ [string]: number }, number)
	local keys = {}
	for key in plot.vault do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		local va = (GemInfo.describe(a) :: any).value or 0
		local vb = (GemInfo.describe(b) :: any).value or 0
		return if va ~= vb then va > vb else a < b
	end)
	local moved: { [string]: number } = {}
	local count = 0
	for _, key in keys do
		local slots = math.max(GemInfo.slotsUsed({ [key] = 1 }), 1)
		local n = math.min(plot.vault[key], math.floor(free / slots))
		if n > 0 then
			free -= n * slots
			plot.vault[key] -= n
			if plot.vault[key] <= 0 then
				plot.vault[key] = nil :: any
			end
			plot.stored -= n
			moved[key] = n
			count += n
		end
	end
	return moved, count
end

-- Moves a drone's vault into the backpack, as much as fits (best gems first). Every gem is
-- recorded in the collection book like any other find (Finds.collectCopies).
function AutomationService.collect(player: Player, cave: number, index: number): (boolean, string?, number?)
	local profile, reason = plotAction(player, cave, index)
	if not profile then
		return false, reason, nil
	end
	AutomationService.catchUp(player)
	local plot = plotsIn(profile, cave)[index]
	if plot.stored <= 0 then
		return false, "empty", nil
	end
	local free = InventoryService.capacity(player) - InventoryService.used(player)
	if free <= 0 then
		return false, "bag", nil
	end
	local drone = plot.drone and Drones.byId[plot.drone]
	local luck = if drone then drone.luck else 1
	local moved: { [string]: number } = {}
	local count = 0
	DataService.update(player, function(data)
		moved, count = AutomationService.takeFromVault(plotsIn(data, cave)[index], free)
	end)
	for key, n in moved do
		Finds.collectCopies(player, key, n, {
			cave = cave,
			layer = 1,
			oneIn = RollService.oneInFor(player, cave, key, luck),
		})
	end
	sendDrones(player)
	return true, nil, count
end

---------------------------------------------------------------- offline earnings

-- Pure: offline cash for `awaySeconds` away with remembered income per hour.
function AutomationService.offlineCash(incomePerHour: number, awaySeconds: number): number
	if awaySeconds < Offline.minAwaySeconds then
		return 0
	end
	local hours = math.min(awaySeconds / 3600, Offline.capHours)
	return math.floor(Offline.rate * incomePerHour * hours)
end

-- Pays what was earned since `profile.lastLogout` and returns the welcome-back summary (nil if
-- nothing to show). Sets lastLogout to now first, so it can never pay twice.
function AutomationService.payOffline(player: Player, now: number?): { [string]: any }?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	local t = now or os.time()
	local last = profile.lastLogout
	local away = if last > 0 then t - last else 0
	DataService.update(player, function(data)
		data.lastLogout = t
	end)
	if away < Offline.minAwaySeconds then
		return nil
	end
	local cash = AutomationService.offlineCash(profile.stats.incomePerHour, away)
	-- Drones: roll as if they ran for the capped time away, at offline efficiency.
	local droneSeconds = math.min(away, Offline.capHours * 3600)
	DataService.update(player, function(data)
		for _, plots in data.drones do
			for _, plot in plots do
				plot.at = math.max(plot.at, t - droneSeconds)
			end
		end
		data.currency.cash += cash
		data.stats.cashEarned += cash
	end)
	local _, droneGems = AutomationService.catchUp(player, Offline.droneEfficiency)
	local home = 0
	for _, trip in profile.expeditions do
		if trip.endsAt <= t then
			home += 1
		end
	end
	if cash <= 0 and droneGems <= 0 and home <= 0 then
		return nil
	end
	return {
		away = away,
		cappedHours = math.min(away / 3600, Offline.capHours),
		cash = cash,
		droneGems = droneGems,
		expeditions = home,
		rate = Offline.rate,
	}
end

-- Remembers this session's income per hour (each session weighs `incomeMemory`) and keeps
-- lastLogout fresh, so a server crash still knows when the player was last here.
local function remember(player: Player)
	local session = sessions[player]
	local profile = DataService.get(player)
	if not (session and profile) then
		return
	end
	local now = os.time()
	local seconds = now - session.startedAt
	DataService.update(player, function(data)
		data.lastLogout = now
		if seconds >= Offline.minSessionSeconds then
			local perHour = (data.stats.cashEarned - session.startCash) / (seconds / 3600)
			data.stats.incomePerHour = session.startIncome * (1 - Offline.incomeMemory) + perHour * Offline.incomeMemory
		end
	end)
end

local function onLoaded(player: Player, data: Profile)
	local summary = AutomationService.payOffline(player)
	sessions[player] =
		{ startedAt = os.time(), startCash = data.stats.cashEarned, startIncome = data.stats.incomePerHour }
	if data.settings.autoMinerMode then
		-- Remembered for the toggle; the Auto-Miner itself starts off each session.
		player:SetAttribute("AutoMinerMode", data.settings.autoMinerMode)
	end
	if summary then
		pendingSummary[player] = summary
		Net.fire("OfflineEarnings", player, summary)
	end
	sendDrones(player)
end

function AutomationService.start()
	Net.handle("SetAutoMiner", AutomationService.setAutoMiner)
	Net.handle("GetDrones", function(player)
		local profile = DataService.get(player)
		return if profile then AutomationService.dronesView(profile) else nil
	end)
	Net.handle("BuyDrone", AutomationService.buyDrone)
	Net.handle("FuelDrone", AutomationService.fuel)
	Net.handle("CollectDrone", AutomationService.collect)
	Net.handle("GetOfflineSummary", function(player)
		local summary = pendingSummary[player]
		pendingSummary[player] = nil
		return summary
	end)
	DataService.onLoaded(onLoaded)

	task.spawn(function()
		local sinceRemember = 0
		while true do
			task.wait(Drones.tickSeconds)
			sinceRemember += Drones.tickSeconds
			for _, player in Players:GetPlayers() do
				local _, made = AutomationService.catchUp(player)
				if made > 0 then
					sendDrones(player)
				end
				if sinceRemember >= Config.Economy.autosaveSeconds then
					remember(player)
				end
			end
			if sinceRemember >= Config.Economy.autosaveSeconds then
				sinceRemember = 0
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		remember(player)
		autoMode[player] = nil
		sessions[player] = nil
		pendingSummary[player] = nil
	end)
end

return AutomationService
