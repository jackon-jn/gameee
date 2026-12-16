--!strict
-- Headless spec for WorldEraConfig (`lune run test`).
local WorldEraConfig = require(script.Parent.WorldEraConfig)

return function()
	assert(#WorldEraConfig.WEEKS == 4, "four weeks")
	assert(WorldEraConfig.rateFor(1) == 0 and WorldEraConfig.rateFor(2) == 0.10, "weeks 1 and 2")
	assert(WorldEraConfig.rateFor(3) == 0.25 and WorldEraConfig.rateFor(4) == 0.50, "weeks 3 and 4")
	assert(WorldEraConfig.rateFor(0) == 0 and WorldEraConfig.rateFor(-5) == 0, "below 1 clamps to week 1")
	assert(WorldEraConfig.rateFor(9) == 0.50, "above 4 clamps to week 4")
	assert(WorldEraConfig.cyberChance(0.4, 0.1) == 0.1, "the world rate caps a high marker")
	assert(WorldEraConfig.cyberChance(0.05, 0.5) == 0.05, "a low marker stays low")
	assert(WorldEraConfig.cyberChance(0.3, 0) == 0, "week 1 spawns none")
end
