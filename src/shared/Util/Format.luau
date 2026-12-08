--!strict
-- Number formatting for the UI: 1500000 -> "1.5M", 10000 -> "1 in 10,000".

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

-- Short form with up to 3 significant digits: 999 -> "999", 1500 -> "1.5K", 12345678 -> "12.3M".
function Format.short(n: number): string
	if n ~= n then
		return "NaN"
	end
	local sign = if n < 0 then "-" else ""
	local value = math.abs(n)
	if value < 1000 then
		-- Whole numbers stay whole; fractions keep up to 2 decimals.
		if value == math.floor(value) then
			return sign .. tostring(value)
		end
		return sign .. (string.gsub(string.format("%.2f", value), "%.?0+$", ""))
	end
	local tier = math.min(math.floor(math.log10(value) / 3), #SUFFIXES - 1)
	local scaled = value / 10 ^ (tier * 3)
	-- Rounding can carry over (999.96K -> 1000K); step up a suffix when it does.
	if tonumber(string.format("%.3g", scaled)) :: number >= 1000 and tier < #SUFFIXES - 1 then
		tier += 1
		scaled = value / 10 ^ (tier * 3)
	end
	local digits = if scaled >= 100 then 0 elseif scaled >= 10 then 1 else 2
	local text = string.format("%." .. digits .. "f", scaled)
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "%.?0+$", "")
	end
	return sign .. text .. SUFFIXES[tier + 1]
end

-- Whole number with thousands separators: 1234567 -> "1,234,567".
function Format.commas(n: number): string
	local sign = if n < 0 then "-" else ""
	local whole = tostring(math.floor(math.abs(n) + 0.5))
	local out = string.reverse((string.gsub(string.reverse(whole), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return sign .. out
end

-- Odds as shown to players: 0.0001 -> "1 in 10,000".
function Format.odds(probability: number): string
	if probability <= 0 then
		return "never"
	end
	if probability >= 1 then
		return "always"
	end
	return "1 in " .. Format.commas(1 / probability)
end

-- Seconds as a countdown: 75 -> "1:15", 3725 -> "1:02:05".
function Format.duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h, m = s // 3600, (s % 3600) // 60
	s %= 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

return Format
