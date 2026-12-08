--!strict
-- Net: argument checks and the per-player rate limiter.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local RunTests = require(script.Parent.Parent.RunTests)

return function(t: RunTests.T)
	local expect = t.expect

	-- A temporary remote definition for checking validation rules.
	local function withDefinition(args: { Net.Check }, fn: () -> ())
		local definitions: any = Net.definitions
		definitions.__Test = { kind = "event", toServer = true, args = args }
		local ok, err = pcall(fn :: any)
		definitions.__Test = nil
		if not ok then
			error(err, 0)
		end
	end

	t.test("accepts arguments that match their checks", function()
		withDefinition({ "string", "integer", "boolean?" }, function()
			expect.truthy(Net.validate("__Test", { "Ruby", 3, true }, 3))
			expect.truthy(Net.validate("__Test", { "Ruby", 3 }, 2))
		end)
	end)

	t.test("rejects wrong types, NaN, infinity and fractions for integers", function()
		withDefinition({ "number" }, function()
			expect.falsy(Net.validate("__Test", { "5" }, 1))
			expect.falsy(Net.validate("__Test", { 0 / 0 }, 1))
			expect.falsy(Net.validate("__Test", { math.huge }, 1))
		end)
		withDefinition({ "integer" }, function()
			expect.falsy(Net.validate("__Test", { 1.5 }, 1))
		end)
	end)

	t.test("rejects missing and extra arguments", function()
		withDefinition({ "string" }, function()
			expect.falsy(Net.validate("__Test", {}, 0))
			expect.falsy(Net.validate("__Test", { "a", "b" }, 2))
		end)
	end)

	t.test("rejects over-long strings", function()
		withDefinition({ "string" }, function()
			expect.falsy(Net.validate("__Test", { string.rep("x", 201) }, 1))
		end)
	end)

	t.test("custom check functions decide", function()
		withDefinition({
			function(v)
				return v == "Sell" or v == "Keep"
			end,
		}, function()
			expect.truthy(Net.validate("__Test", { "Sell" }, 1))
			expect.falsy(Net.validate("__Test", { "Steal" }, 1))
		end)
	end)

	t.test("server -> client and unknown remotes never validate", function()
		expect.falsy(Net.validate("CurrencyChanged", {}, 0))
		expect.falsy(Net.validate("NoSuchRemote", {}, 0))
	end)

	-- Token bucket with a fake clock: 3 at once, then 2 per second.
	t.test("rate limiter allows a burst then refills over time", function()
		local now = 0
		local limiter = Net.newRateLimiter(2, 3, function()
			return now
		end)
		expect.truthy(limiter:allow("p"))
		expect.truthy(limiter:allow("p"))
		expect.truthy(limiter:allow("p"))
		expect.falsy(limiter:allow("p"))
		now = 0.5 -- one token back
		expect.truthy(limiter:allow("p"))
		expect.falsy(limiter:allow("p"))
	end)

	t.test("rate limiter keeps players separate", function()
		local limiter = Net.newRateLimiter(1, 1, function()
			return 0
		end)
		expect.truthy(limiter:allow("a"))
		expect.falsy(limiter:allow("a"))
		expect.truthy(limiter:allow("b"))
	end)
end
