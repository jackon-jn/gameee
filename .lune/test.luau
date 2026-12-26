--!strict
-- Headless test runner: `lune run test`. Runs src/shared/**/*.spec.luau without Studio.
-- A spec returns a function that errors on failure (same contract as the Studio command bar).
-- ponytail: shared modules are pure by architecture; other specs need services (Players, DataStore
-- mocks) and are listed as SKIP for a Studio run. Add a `game` shim when a server spec must run in CI.
local process = require("@lune/process")
local headless = require("../scripts/headless")
local load, specs = headless.load, headless.specs

local ran, failed = 0, 0
for _, spec in specs do
	if not string.match(spec, "^src/shared/") then
		print(`SKIP  {spec} (needs Studio services; run it in a Studio playtest)`)
		continue
	end
	ran += 1
	local ok, err = pcall(function()
		local run = load(spec)
		if type(run) == "function" then
			run()
		end
	end)
	print(`{if ok then "PASS" else "FAIL"}  {spec}{if ok then "" else `\n      {err}`}`)
	failed += if ok then 0 else 1
end
assert(ran > 0 or #specs == 0, "no src/shared/**/*.spec.luau ran - the runner is broken, not green")
print(`{ran - failed}/{ran} headless specs passed`)
process.exit(if failed > 0 then 1 else 0)
