--!strict
-- Headless spec for the VisualDirection numbers (`lune run test`).
local VisualDirection = require(script.Parent.VisualDirection)

return function()
	local V = VisualDirection
	assert(V.ENV_DIFFUSE > 0 and V.ENV_DIFFUSE <= 1, "diffuse scale in 0..1")
	assert(V.ENV_SPECULAR > 0 and V.ENV_SPECULAR <= 1, "specular scale in 0..1")
	assert(V.GRADE_SATURATION >= -1 and V.GRADE_SATURATION < 0, "grade saturation is a mild desaturation")
	assert(V.GRADE_CONTRAST > 0 and V.GRADE_CONTRAST <= 1, "grade contrast in 0..1")
	local floor = V.AMBIENT_FLOOR
	assert(floor.R > 0 and floor.R < 0.3 and floor.G < 0.3 and floor.B < 0.3, "ambient floor is small but not black")
	assert(V.GRASS_LENGTH >= 0.1 and V.GRASS_LENGTH <= 1, "grass length in range")
	assert(V.CULL_DISTANCE >= 100 and V.CULL_DISTANCE <= 1000, "cull distance in range")
	assert(V.STEP_DOWN_FRAME > V.STEP_UP_FRAME, "step down at a slower frame time than step up (hysteresis)")
	assert(V.STEP_DOWN_SECONDS > 0 and V.STEP_UP_SECONDS > V.STEP_DOWN_SECONDS, "up is slower than down")
	assert(#V.TIER_ORDER == 3, "three tiers")
	for _, name in V.TIER_ORDER do
		local tier = V.TIERS[name]
		assert(tier, `tier {name} missing`)
		assert(tier.godRays == "all" or tier.godRays == "half" or tier.godRays == "none", `{name}.godRays`)
		assert(type(tier.mist) == "boolean" and type(tier.dof) == "boolean", `{name} flags`)
		assert(tier.motes >= 0 and tier.motes <= 1, `{name}.motes`)
	end
	assert(V.TIERS.Ultra.dof and not V.TIERS.Balanced.dof and not V.TIERS.Performance.dof, "DoF only on Ultra")
end
