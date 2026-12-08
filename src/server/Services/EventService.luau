--!strict
-- World events (docs/gdd/06-variants-and-mutations.md, World events): one of four events always
-- runs, changing every 15 minutes on the shared UTC clock (Shared.WorldClock), so every server
-- runs the same one. Each event is one x2 bonus; Spotlight gems are twice as likely within their
-- tier. On top, Gem Rush doubles Gem Luck for 3 minutes about once an hour, decided by each
-- server on its own. Clients read the Gem Rush end time from ReplicatedStorage's "GemRushUntil"
-- attribute and are told about changes with EventChanged.
--
-- API: EventService.now() -> WorldClock.Now, EventService.multipliers() -> Multipliers,
--      EventService.gemRushActive(), EventService.spotlight(cave), EventService.onChanged(fn)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Net = require(ReplicatedStorage.Shared.Net)

local RUSH_ATTRIBUTE = "GemRushUntil"

export type Multipliers = {
	gemLuck: number, -- E: the event's and Gem Rush's, multiplied
	sizeLuck: number,
	qualityLuck: number,
	mutationChance: number,
	swingSpeed: number,
	xp: number,
}

local EventService = {}

local rng = Random.new()
local rushUntil = 0
local listeners: { (WorldClock.Now) -> () } = {}

function EventService.now(): WorldClock.Now
	return WorldClock.at(os.time())
end

function EventService.gemRushActive(): boolean
	return os.time() < rushUntil
end

-- This slot's Spotlight gem in a cave (the same on every server).
function EventService.spotlight(caveId: number): string?
	return WorldClock.spotlight(caveId, os.time())
end

function EventService.multipliers(): Multipliers
	local event = EventService.now().event
	local rush = if EventService.gemRushActive() then Config.Events.gemRush.gemLuck else 1
	return {
		gemLuck = (event.gemLuck or 1) * rush,
		sizeLuck = event.sizeLuck or 1,
		qualityLuck = event.qualityLuck or 1,
		mutationChance = event.mutationChance or 1,
		swingSpeed = event.swingSpeed or 1,
		xp = event.xp or 1,
	}
end

-- Runs fn whenever the world event changes (StatService refreshes swing speed, NodeService
-- moves event nodes).
function EventService.onChanged(fn: (WorldClock.Now) -> ())
	table.insert(listeners, fn)
end

local function announce()
	local now = EventService.now()
	for _, fn in listeners do
		task.spawn(fn, now)
	end
	Net.fireAll("EventChanged", now.index, rushUntil)
end

-- Starts a Gem Rush now (also used by DevService for testing).
function EventService.startGemRush()
	rushUntil = os.time() + Config.Events.gemRush.seconds
	ReplicatedStorage:SetAttribute(RUSH_ATTRIBUTE, rushUntil)
	announce()
	task.delay(Config.Events.gemRush.seconds, function()
		if os.time() >= rushUntil then
			announce()
		end
	end)
end

function EventService.start()
	ReplicatedStorage:SetAttribute(RUSH_ATTRIBUTE, 0)
	-- The event loop: wake at each slot boundary.
	task.spawn(function()
		while true do
			local now = EventService.now()
			task.wait(math.max(now.endsAt - os.time(), 0) + 0.5)
			announce()
		end
	end)
	-- Gem Rush: a random gap around the average (half to one and a half times), then 3 minutes.
	task.spawn(function()
		local gap = Config.Events.gemRush.averageGapSeconds
		while true do
			task.wait(rng:NextNumber(0.5 * gap, 1.5 * gap))
			EventService.startGemRush()
			task.wait(Config.Events.gemRush.seconds)
		end
	end)
	-- A player who joins gets the current state at once.
	Players.PlayerAdded:Connect(function(player)
		Net.fire("EventChanged", player, EventService.now().index, rushUntil)
	end)
end

return EventService
