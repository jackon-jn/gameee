--!strict
-- For loops that last the whole session: an error ends the step it happens in, not the loop, and is told once. So is a
-- second, different one.
local Steady = {}

local MOST = 5 -- different errors told per name: a text with a number in it would be a new one every frame

local told: { [string]: { string } } = {}

function Steady.step(name: string, step: () -> ())
	local ok, problem = xpcall(step :: any, debug.traceback)
	if ok then
		return
	end
	local seen = told[name] or {}
	told[name] = seen
	if #seen < MOST and not table.find(seen, problem :: any) then
		table.insert(seen, problem :: any)
		warn(`[{name}] {problem}`)
	end
end

return Steady
