--!strict
-- Clocks every server shares (docs/gdd/01-build-plan.md, Clocks that every server shares).
-- Everything here is a pure function of UTC time, so every server and every client shows the
-- same world event and the same Spotlight gems at the same moment without talking to each
-- other. Gem Rush is per server and lives in EventService.
local Shared = script.Parent
local Events = require(Shared.Config.Events)
local Gems = require(Shared.Config.Gems)

local WorldClock = {}

export type Now = {
	event: Events.WorldEvent,
	index: number, -- 1..#loop
	slot: number, -- which 15-minute slot since the epoch
	startsAt: number,
	endsAt: number,
	nextEvent: Events.WorldEvent,
}

-- The world event at UTC time `t` (os.time()).
function WorldClock.at(t: number): Now
	local slot = t // Events.slotSeconds
	local index = slot % #Events.loop + 1
	return {
		event = Events.loop[index],
		index = index,
		slot = slot,
		startsAt = slot * Events.slotSeconds,
		endsAt = (slot + 1) * Events.slotSeconds,
		nextEvent = Events.loop[index % #Events.loop + 1],
	}
end

-- This slot's Spotlight gem in a cave: one of the cave's own gems, picked with a random seeded
-- by the slot and cave, so every server picks the same one. Twice as likely within its tier.
function WorldClock.spotlight(caveId: number, t: number): string?
	local ids = {}
	for _, gem in Gems.list do
		if gem.cave == caveId then
			table.insert(ids, gem.id)
		end
	end
	if #ids == 0 then
		return nil
	end
	table.sort(ids)
	local slot = t // Events.slotSeconds
	local rng = Random.new(slot * 100 + caveId)
	return ids[rng:NextInteger(1, #ids)]
end

return WorldClock
