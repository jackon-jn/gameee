--!strict
-- World era numbers (pure data): the story weeks, their cyberisation rate, the sky tint and the enemy chance.
local WorldEraConfig = {}

export type Week = { name: string, rate: number }

WorldEraConfig.WEEKS = {
	{ name = "Pure Myth", rate = 0 },
	{ name = "Cyber Infiltration", rate = 0.10 },
	{ name = "Convergence", rate = 0.25 },
	{ name = "The Unwritten Era", rate = 0.50 },
} :: { Week }

WorldEraConfig.CYBER_TINT = Color3.fromRGB(150, 220, 255)
WorldEraConfig.TINT_AT_MAX = 0.35 -- grade tint strength at rate 0.5

function WorldEraConfig.rateFor(week: number): number
	return WorldEraConfig.WEEKS[math.clamp(math.floor(week), 1, #WorldEraConfig.WEEKS)].rate
end

function WorldEraConfig.cyberChance(markerStage: number, worldRate: number): number
	return math.min(markerStage, worldRate)
end

return WorldEraConfig
