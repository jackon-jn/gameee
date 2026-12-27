--!strict
-- For loops that last the whole session: an error ends the step it happens in, not the loop, and is told once.
local Steady = {}

local told: { [string]: boolean } = {}

function Steady.step(name: string, step: () -> ())
	local ok, problem = xpcall(step :: any, debug.traceback)
	if not ok and not told[name] then
		told[name] = true
		warn(`[{name}] {problem}`)
	end
end

return Steady
