--!strict
-- The client's copy of what the server has told it: cash, backpack and stats.
-- Screens read from here and listen to `changed`; only the server changes the real values.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local State = {
	cash = 0,
	bag = {} :: { [string]: number },
	used = 0,
	capacity = 0,
	stats = {} :: { [string]: any },
	pickaxe = nil :: string?, -- equipped pickaxe id (colours the hit sparks)
	-- Fires with the part that changed: "cash", "bag" or "stats".
	changed = Signal.new() :: Signal.Signal<string>,
}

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
		State.cash = currency.cash
		State.changed:Fire("cash")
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
				State.pickaxe = profile.pickaxes.equipped
				State.changed:Fire("cash")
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
