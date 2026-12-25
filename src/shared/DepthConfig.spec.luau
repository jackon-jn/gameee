--!strict
-- Headless spec for the depth rules (`lune run test`).
local Config = require(script.Parent.DepthConfig)
local SeaLayout = require(script.Parent.SeaLayout)
local WorldLayout = require(script.Parent.WorldLayout)

local function light(c: Color3): number
	return c.R + c.G + c.B
end

return function()
	assert(SeaLayout.SEA_Y - Config.MAX_DEPTH > WorldLayout.UNDER_Y / 2, "the deepest floor is not underground")
	assert(Config.READ_UP % 4 == 0 and Config.READ_UP >= Config.MAX_DEPTH, "the column reaches the surface")
	assert(Config.KEYS[1].depth == 0 and Config.BANDS[1].from == 0, "both tables start at the surface")
	assert(Config.KEYS[#Config.KEYS].depth < Config.MAX_DEPTH, "the abyss can be reached")

	for _, night in { 0, 1 } do
		local last = Config.at(0, night)
		for depth = 1, Config.MAX_DEPTH do
			local look = Config.at(depth, night)
			assert(light(look.ambient) <= light(last.ambient) + 1e-4, `ambient never rises at {depth}`)
			assert(light(look.color) <= light(last.color) + 1e-4, `water never gets lighter at {depth}`)
			assert(light(last.color) - light(look.color) < 0.05, `no jump at {depth}`)
			assert(light(look.water) <= light(last.water) + 1e-4, `the water's glow never rises at {depth}`)
			assert(math.abs(look.density - last.density) < 0.01, `no fog jump at {depth}`)
			last = look
		end
	end
	local top, deep = Config.at(0, 0), Config.at(Config.MAX_DEPTH, 0)
	assert(top.color.G > top.color.R * 2 and top.color.B > top.color.R * 2, "the shallows are teal")
	assert(light(deep.color) < 0.25 and light(deep.ambient) > 0.1, "the abyss is dark, never blank")
	assert(top.water == Color3.new(1, 1, 1), "the surface keeps the water's own colour")
	assert(light(Config.at(0, 1).color) < light(top.color), "night dims the shallows")
	assert(light(Config.at(250, 1).color) > light(deep.color) * 0.9, "night changes nothing in the abyss")

	local lit = Config.at(200, 0, true)
	assert(lit.density < Config.at(200, 0).density, "the lantern thins the dark")
	assert(light(lit.ambient) > light(Config.at(200, 0).ambient), "the lantern lifts the dark")
	assert(Config.at(10, 0, true).density == Config.at(10, 0).density, "no lantern help in the shallows")

	assert(Config.gloomAt(Vector3.new(0, 20, 0)) == 0, "daylight on land")
	assert(Config.gloomAt(Vector3.new(0, -20, 0)) == 0, "a low valley is not the sea")
	assert(Config.gloomAt(Vector3.new(0, -20, 5000)) == 0, "daylight in the shallows")
	assert(Config.gloomAt(Vector3.new(3050, -220, 5080)) == 1, "none over the abyss's floor")
	assert(Config.gloomAt(Vector3.new(-2100, -525, -2600)) == 1, "none in the underworld")
	assert(Config.gloomAt(Vector3.new(-120, -30, -895)) == 1, "none down in a cave")

	assert(Config.bandAt(0) == "Sunlit Shallows" and Config.bandAt(39.9) == "Sunlit Shallows", "first band")
	assert(Config.bandAt(40) == "Blue Water" and Config.bandAt(999) == "The Abyss", "band edges")

	assert(Config.surfaceOf({ 0, 1, 1 }, -40) == nil, "an air pocket is dry")
	assert(Config.surfaceOf({}, 0) == nil, "no column, no water")
	assert(Config.surfaceOf({ 1, 1, 0.5, 0 }, -40) == -30, "surface inside a half-full cell")
	assert(Config.surfaceOf({ 1, 0, 1, 0 }, -40) == -28, "rock in the water is looked through")
end
