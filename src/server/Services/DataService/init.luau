--!strict
-- Loads, saves and versions player profiles with ProfileStore.
-- Session locking stops two servers from editing one profile; autosave runs every 60 seconds,
-- and profiles save when a player leaves and when the server shuts down (ProfileStore binds
-- to game:BindToClose itself).
--
-- API: DataService.get(player), DataService.update(player, fn), DataService.onLoaded(fn),
--      DataService.onChanged(fn)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)
local Types = require(ReplicatedStorage.Shared.Types)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Template = require(script.Template)
local Migrations = require(script.Migrations)

type Profile = Types.Profile
type Listener = (Player, Profile) -> ()

local STORE_NAME = "PlayerData"
-- In Studio, every cash change prints a ledger line naming the code that made it.
local CASH_LEDGER = RunService:IsStudio()

local DataService = {}

local store: any
local sessions: { [Player]: any } = {}
local loadedListeners: { Listener } = {}
local changedListeners: { Listener } = {}

local function notify(listeners: { Listener }, player: Player, data: Profile)
	for _, listener in listeners do
		task.spawn(listener, player, data)
	end
end

local function profileKey(player: Player): string
	return `Player_{player.UserId}`
end

local function load(player: Player)
	local session = store:StartSessionAsync(profileKey(player), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if session == nil then
		-- Another server holds the lock and would not release it, or the player left.
		player:Kick("Your data could not be loaded. Please rejoin.")
		return
	end

	local ok, err = pcall(Migrations.migrate, session.Data)
	if not ok then
		warn(`[DataService] {player.Name}: {err}`)
		session:EndSession()
		player:Kick("This server is out of date. Please rejoin.")
		return
	end
	session:AddUserId(player.UserId) -- GDPR: lets Roblox erase the data on request
	session:Reconcile()

	session.OnSessionEnd:Connect(function()
		sessions[player] = nil
		player:Kick("Your data was opened on another server. Please rejoin.")
	end)

	if player.Parent ~= Players then
		session:EndSession() -- left while loading
		return
	end
	sessions[player] = session
	notify(loadedListeners, player, session.Data)
end

local function unload(player: Player)
	local session = sessions[player]
	if session then
		session.Data.lastLogout = os.time()
		session:EndSession()
	end
end

-- The player's live profile, or nil if it has not loaded (or the player left).
function DataService.get(player: Player): Profile?
	local session = sessions[player]
	return if session then session.Data else nil
end

-- Changes a profile and tells listeners. Returns false if the profile is not loaded.
-- fn must not yield: it runs between ProfileStore saves. The owner gets CurrencyChanged
-- only when a currency actually changed.
function DataService.update(player: Player, fn: (Profile) -> ()): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	local before = table.clone(data.currency)
	fn(data)
	if CASH_LEDGER and data.currency.cash ~= before.cash then
		local source, line = debug.info(2, "sl")
		local delta = data.currency.cash - before.cash
		print(
			`[Cash] {player.Name} {if delta > 0 then "+" else ""}{delta} -> {data.currency.cash} ({string.match(
				source,
				"[^%.]+$"
			) or source}:{line})`
		)
	end
	for name, amount in data.currency do
		if (before :: any)[name] ~= amount then
			Net.fire("CurrencyChanged", player, table.clone(data.currency))
			break
		end
	end
	notify(changedListeners, player, data)
	return true
end

-- Runs fn for each profile as it loads (and for any already loaded).
function DataService.onLoaded(fn: Listener)
	table.insert(loadedListeners, fn)
	for player, session in sessions do
		task.spawn(fn, player, session.Data)
	end
end

function DataService.onChanged(fn: Listener)
	table.insert(changedListeners, fn)
end

-- A copy of the profile that is safe to send to its owner.
local function snapshot(data: Profile): { [string]: any }
	local copy = table.clone(data) :: any
	copy.receipts = nil
	return copy
end

function DataService.start()
	ProfileStore.SetConstant("AUTO_SAVE_PERIOD", Config.Economy.autosaveSeconds)
	store = ProfileStore.New(STORE_NAME, Template.new())

	Net.handle("GetProfile", function(player: Player)
		local data = DataService.get(player)
		return if data then snapshot(data) else nil
	end)

	Players.PlayerAdded:Connect(load)
	Players.PlayerRemoving:Connect(unload)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
end

return DataService
