--!strict
-- Runs every spec under ServerStorage.Tests.Cases during a Studio Play session.
-- From the Studio MCP (Server data model):
--   return require(game.ServerStorage.Tests.RunTests)()          -- all specs
--   return require(game.ServerStorage.Tests.RunTests)("Config")  -- specs whose name contains "Config"
-- Each spec module returns function(t) and registers cases with t.test(name, fn).
-- Results print as [PASS] / [FAIL] lines and a [SUMMARY]; the totals table is returned.

export type Expect = {
	equal: (actual: any, expected: any) -> (),
	truthy: (value: any) -> (),
	falsy: (value: any) -> (),
	near: (actual: number, expected: number, tolerance: number?) -> (),
	throws: (fn: () -> ()) -> string,
}
export type T = { test: (name: string, fn: () -> ()) -> (), expect: Expect }

local function show(v: any): string
	return if type(v) == "string" then string.format("%q", v) else tostring(v)
end

local expect: Expect = {
	equal = function(actual, expected)
		if actual ~= expected then
			error(`expected {show(expected)}, got {show(actual)}`, 2)
		end
	end,
	truthy = function(value)
		if not value then
			error(`expected truthy, got {show(value)}`, 2)
		end
	end,
	falsy = function(value)
		if value then
			error(`expected falsy, got {show(value)}`, 2)
		end
	end,
	near = function(actual, expected, tolerance)
		local tol = tolerance or 1e-6
		if type(actual) ~= "number" or math.abs(actual - expected) > tol then
			error(`expected {show(expected)} within {tol}, got {show(actual)}`, 2)
		end
	end,
	throws = function(fn)
		local ok, err = pcall(fn :: any)
		if ok then
			error("expected the function to throw", 2)
		end
		return tostring(err)
	end,
}

return function(filter: string?)
	local totals = { run = 0, passed = 0, failed = 0, failures = {} :: { string } }
	local started = os.clock()

	local function fail(line: string)
		totals.failed += 1
		table.insert(totals.failures, line)
		warn(line)
	end

	for _, module in script.Parent.Cases:GetChildren() do
		if module:IsA("ModuleScript") and (filter == nil or string.find(module.Name, filter, 1, true)) then
			local loaded, spec = pcall(require, module)
			if not loaded or type(spec) ~= "function" then
				totals.run += 1
				fail(`[FAIL] {module.Name} | did not load: {spec}`)
				continue
			end
			local t: T = {
				expect = expect,
				test = function(name, fn)
					totals.run += 1
					local ok, err = pcall(fn :: any)
					if ok then
						totals.passed += 1
						print(`[PASS] {module.Name} > {name}`)
					else
						fail(`[FAIL] {module.Name} > {name} | {err}`)
					end
				end,
			}
			local ok, err = pcall(spec :: any, t)
			if not ok then
				totals.run += 1
				fail(`[FAIL] {module.Name} | error building cases: {err}`)
			end
		end
	end

	print(
		string.format(
			"[SUMMARY] %d run, %d passed, %d failed, %.2fs",
			totals.run,
			totals.passed,
			totals.failed,
			os.clock() - started
		)
	)
	return totals
end
