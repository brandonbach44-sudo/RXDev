--!strict
-- The client's copy of what the server has told it: currencies, backpack, stats and progress
-- (caves, pickaxes, gear, unlocks, level and XP).
-- Screens read from here and listen to `changed`; only the server changes the real values.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local State = {
	cash = 0,
	dust = 0,
	level = 1,
	xp = 0,
	perkPoints = 0,
	-- { caves, pickaxes = { owned, equipped, levels }, gear, unlocks }; nil until loaded
	progress = nil :: { [string]: any }?,
	bag = {} :: { [string]: number },
	used = 0,
	capacity = 0,
	stats = {} :: { [string]: any },
	pickaxe = nil :: string?, -- equipped pickaxe id (colours the hit sparks)
	-- Fires with the part that changed: "cash", "dust", "bag", "stats", "progress" or "xp".
	changed = Signal.new() :: Signal.Signal<string>,
}

function State.ownsCave(cave: number): boolean
	local caves = State.progress and State.progress.caves
	local entry = caves and caves[tostring(cave)]
	return entry ~= nil and entry.owned == true
end

-- Layers open in the cave (0 if the cave is not owned).
function State.layersOpen(cave: number): number
	local caves = State.progress and State.progress.caves
	local entry = caves and caves[tostring(cave)]
	return if entry and entry.owned then entry.layers else 0
end

local function applyProgress(progress: { [string]: any })
	State.progress = progress
	State.pickaxe = progress.pickaxes.equipped
	State.level, State.xp, State.perkPoints = progress.level, progress.xp, progress.perkPoints
	State.changed:Fire("progress")
	State.changed:Fire("xp")
end

function State.isFull(): boolean
	return State.capacity > 0 and State.used >= State.capacity
end

function State.swingSeconds(): number
	return State.stats.swingSeconds or Config.Economy.swingSeconds
end

local function applyBag(changes: { [string]: number }, used: number, capacity: number)
	for key, count in changes do
		if count > 0 then
			State.bag[key] = count
		else
			State.bag[key] = nil
		end
	end
	State.used, State.capacity = used, capacity
	State.changed:Fire("bag")
end

function State.start()
	Net.listen("CurrencyChanged", function(currency)
		if currency.cash ~= State.cash then
			State.cash = currency.cash
			State.changed:Fire("cash")
		end
		if currency.dust ~= State.dust then
			State.dust = currency.dust
			State.changed:Fire("dust")
		end
	end)
	Net.listen("ProgressChanged", applyProgress)
	Net.listen("XPChanged", function(level: number, xp: number, perkPoints: number)
		State.level, State.xp, State.perkPoints = level, xp, perkPoints
		State.changed:Fire("xp")
	end)
	Net.listen("StatsChanged", function(stats)
		State.stats = stats
		State.changed:Fire("stats")
	end)
	Net.listen("InventoryChanged", applyBag)

	-- The profile loads a moment after joining; ask until the server has it.
	task.spawn(function()
		for _ = 1, 30 do
			local profile = Net.invoke("GetProfile")
			if profile then
				State.cash = profile.currency.cash
				State.dust = profile.currency.dust
				State.changed:Fire("cash")
				State.changed:Fire("dust")
				if not State.progress then
					applyProgress({
						caves = profile.caves,
						pickaxes = profile.pickaxes,
						gear = profile.gear,
						unlocks = profile.unlocks or {},
						level = profile.level,
						xp = profile.xp,
						perkPoints = profile.perkPoints,
						rebirths = profile.rebirths,
					})
				end
				local bag, used, capacity = Net.invoke("GetBag")
				if bag then
					State.bag = {}
					applyBag(bag, used, capacity)
				end
				return
			end
			task.wait(1)
		end
		warn("[State] profile did not load")
	end)
end

return State
