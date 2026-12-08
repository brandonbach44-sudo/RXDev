--!strict
-- UTC clock helpers. Every server computes the same answers from the same time, so daily
-- resets and the event loop line up everywhere without servers talking to each other.

local Time = {}

local DAY = 86_400

-- "2026-12-07" for the UTC day containing t.
function Time.dayKey(t: number): string
	return os.date("!%Y-%m-%d", math.floor(t)) :: string
end

-- Key for the UTC week containing t; weeks start Monday 00:00 UTC.
function Time.weekKey(t: number): string
	local day = math.floor(t / DAY)
	-- 1970-01-01 was a Thursday, so Monday is 3 days before day 0.
	local monday = day - (day + 3) % 7
	return Time.dayKey(monday * DAY)
end

-- Seconds until the next UTC midnight.
function Time.secondsToNextDay(t: number): number
	return DAY - math.floor(t) % DAY
end

-- Index of the fixed-length slot containing t (for example the 15-minute event loop).
function Time.slot(t: number, slotSeconds: number): number
	return math.floor(t / slotSeconds)
end

function Time.secondsLeftInSlot(t: number, slotSeconds: number): number
	return slotSeconds - math.floor(t) % slotSeconds
end

return Time
