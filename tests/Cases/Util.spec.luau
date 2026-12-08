--!strict
-- Util: number formatting, gem keys, weighted picks and UTC time keys.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Util = ReplicatedStorage.Shared.Util
local Format = require(Util.Format)
local GemKey = require(Util.GemKey)
local WeightedRandom = require(Util.WeightedRandom)
local Time = require(Util.Time)

local RunTests = require(script.Parent.Parent.RunTests)

return function(t: RunTests.T)
	local expect = t.expect

	-- Short numbers: whole below 1,000, then K/M/B/T with up to 3 significant digits.
	t.test("Format.short abbreviates large numbers", function()
		expect.equal(Format.short(0), "0")
		expect.equal(Format.short(999), "999")
		expect.equal(Format.short(1000), "1K")
		expect.equal(Format.short(1500), "1.5K")
		expect.equal(Format.short(1_500_000), "1.5M")
		expect.equal(Format.short(12_345_678), "12.3M")
		expect.equal(Format.short(150_000_000_000_000), "150T")
		expect.equal(Format.short(-2500), "-2.5K")
		expect.equal(Format.short(0.5), "0.5")
	end)

	-- Rounding that reaches 1,000 moves up a suffix instead of showing "1000K".
	t.test("Format.short carries rounding to the next suffix", function()
		expect.equal(Format.short(999_960), "1M")
	end)

	t.test("Format.commas groups thousands", function()
		expect.equal(Format.commas(0), "0")
		expect.equal(Format.commas(123), "123")
		expect.equal(Format.commas(123_456), "123,456")
		expect.equal(Format.commas(1_234_567), "1,234,567")
		expect.equal(Format.commas(-1000), "-1,000")
	end)

	t.test("Format.odds reads as 1 in X", function()
		expect.equal(Format.odds(0.0001), "1 in 10,000")
		expect.equal(Format.odds(1 / 15), "1 in 15")
		expect.equal(Format.odds(0), "never")
		expect.equal(Format.odds(1), "always")
	end)

	t.test("Format.duration shows m:ss or h:mm:ss", function()
		expect.equal(Format.duration(75), "1:15")
		expect.equal(Format.duration(3725), "1:02:05")
		expect.equal(Format.duration(-5), "0:00")
	end)

	-- Keys: "gemId|size|quality|mutation", mutations sorted so one gem has one key.
	t.test("GemKey encodes a plain gem with mutation none", function()
		expect.equal(GemKey.encode("Ruby", "Huge", "Radiant"), "Ruby|Huge|Radiant|none")
	end)

	t.test("GemKey sorts two mutations so order does not matter", function()
		local a = GemKey.encode("Ruby", "Normal", "Standard", { "Molten", "Gilded" })
		local b = GemKey.encode("Ruby", "Normal", "Standard", { "Gilded", "Molten" })
		expect.equal(a, "Ruby|Normal|Standard|Gilded+Molten")
		expect.equal(a, b)
	end)

	t.test("GemKey decodes what it encodes", function()
		local parts = GemKey.decode("Ruby|Huge|Radiant|Gilded+Molten")
		expect.truthy(parts)
		local p = parts :: GemKey.Parts
		expect.equal(p.gemId, "Ruby")
		expect.equal(p.size, "Huge")
		expect.equal(p.quality, "Radiant")
		expect.equal(#p.mutations, 2)
		expect.equal(#(GemKey.decode("Ruby|Normal|Standard|none") :: GemKey.Parts).mutations, 0)
	end)

	t.test("GemKey rejects malformed keys and parts", function()
		expect.falsy(GemKey.decode("Ruby|Normal|Standard"))
		expect.falsy(GemKey.decode("Ruby|Normal|Standard|a+b+c"))
		expect.falsy(GemKey.decode("Ru+by|Normal|Standard|none"))
		expect.throws(function()
			GemKey.encode("Ru|by", "Normal", "Standard")
		end)
		expect.throws(function()
			GemKey.encode("Ruby", "Normal", "Standard", { "A", "B", "C" })
		end)
	end)

	-- Weighted picks follow their weights and never pick a zero weight.
	t.test("WeightedRandom.pickIndex follows weights and skips zeros", function()
		local rng = Random.new(42)
		local counts = { 0, 0, 0 }
		for _ = 1, 20_000 do
			local i = WeightedRandom.pickIndex({ 1, 0, 3 }, rng)
			counts[i] += 1
		end
		expect.equal(counts[2], 0)
		expect.near(counts[3] / 20_000, 0.75, 0.02)
	end)

	t.test("WeightedRandom.pickIndex errors with no positive weights", function()
		expect.throws(function()
			WeightedRandom.pickIndex({ 0, 0 }, Random.new(1))
		end)
	end)

	-- w' = w * (1 + (L - 1) * s): luck 1 changes nothing; luck 2 doubles a fully sensitive outcome.
	t.test("WeightedRandom.luckWeights applies sensitivities", function()
		local w = WeightedRandom.luckWeights({ 10, 4 }, { 0, 1 }, 1)
		expect.near(w[1], 10)
		expect.near(w[2], 4)
		w = WeightedRandom.luckWeights({ 10, 4 }, { 0, 0.5 }, 3)
		expect.near(w[1], 10)
		expect.near(w[2], 8)
	end)

	t.test("WeightedRandom.normalize sums to 1", function()
		local p = WeightedRandom.normalize({ 1, 3 })
		expect.near(p[1], 0.25)
		expect.near(p[2], 0.75)
	end)

	-- 2026-12-07 is a Monday; its week key is itself, and Sunday 2026-12-13 maps back to it.
	t.test("Time.dayKey and weekKey use UTC days and Monday weeks", function()
		local monday = 1_796_601_600 -- 2026-12-07 00:00 UTC
		expect.equal(Time.dayKey(monday), "2026-12-07")
		expect.equal(Time.dayKey(monday - 1), "2026-12-06")
		expect.equal(Time.weekKey(monday), "2026-12-07")
		expect.equal(Time.weekKey(monday + 6 * 86_400 + 86_399), "2026-12-07")
		expect.equal(Time.weekKey(monday - 1), "2026-11-30")
	end)

	t.test("Time slots split time into fixed windows", function()
		expect.equal(Time.slot(1799, 900), 1)
		expect.equal(Time.slot(1800, 900), 2)
		expect.equal(Time.secondsLeftInSlot(1800, 900), 900)
		expect.equal(Time.secondsLeftInSlot(1799, 900), 1)
		expect.equal(Time.secondsToNextDay(86_400 - 10), 10)
	end)
end
