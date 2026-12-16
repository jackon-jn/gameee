--!strict
-- Headless spec for Memory Shards and ink-stains (`lune run test`).
local Exploration = require(script.Parent.Exploration)

return function()
	assert(Exploration.forEntry("boss:StoneGolem") == 25, "a boss gives 25")
	assert(Exploration.forEntry("island:first") == 0, "an unlisted kind gives none")
	assert(Exploration.forEntry("nonsense") == 0, "an id without a kind gives none")
	assert(Exploration.spill(10) == 2, "25% of 10, rounded down")
	assert(Exploration.spill(3) == 0, "a small purse spills nothing")
	assert(Exploration.spill(-5) == 0, "never negative")
end
