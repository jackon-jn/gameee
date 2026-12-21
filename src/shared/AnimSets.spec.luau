--!strict
-- Checks the animation set table and the slot lookup with its Default fallback.
local AnimSets = require(script.Parent.AnimSets)

local SLOTS =
	{ run = true, walk = true, idle = true, jump = true, fall = true, climb = true, swim = true, swimidle = true }

return function()
	assert(AnimSets.SETS[AnimSets.DEFAULT], "Default set exists")
	for name, set in AnimSets.SETS do
		for slot, id in set do
			assert(SLOTS[slot], `{name}: unknown Animate slot {slot}`)
			assert(id > 0 and id % 1 == 0, `{name}.{slot}: id is a positive integer`)
		end
	end
	assert(AnimSets.idFor(nil, "run") == AnimSets.SETS.Default.run, "no set uses Default")
	assert(AnimSets.idFor("NoSuchClass", "run") == AnimSets.SETS.Default.run, "unknown set falls back to Default")
	assert(AnimSets.idFor("Default", "sit") == nil, "slot not listed keeps Roblox's default")
end
