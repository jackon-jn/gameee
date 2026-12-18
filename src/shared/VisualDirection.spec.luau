--!strict
-- Headless spec for the VisualDirection numbers (`lune run test`).
local VisualDirection = require(script.Parent.VisualDirection)

return function()
	local V = VisualDirection
	assert(V.ENV_DIFFUSE > 0 and V.ENV_DIFFUSE <= 1, "diffuse scale in 0..1")
	assert(V.ENV_SPECULAR > 0 and V.ENV_SPECULAR <= 1, "specular scale in 0..1")
	assert(V.AMBIENT_SCALE > 0.3 and V.AMBIENT_SCALE <= 1, "ambient scale keeps some fill")
	assert(V.SHADOW_SOFTNESS >= 0 and V.SHADOW_SOFTNESS <= 1, "shadow softness in 0..1")
	assert(V.BLOOM.intensity >= 0 and V.BLOOM.intensity <= 0.5, "bloom stays subtle")
	assert(V.BLOOM.threshold > 1 and V.BLOOM.size > 0 and V.BLOOM.size <= 56, "bloom threshold and size")
	assert(V.SHADOW_MIN_SIZE > 0 and V.SHADOW_MIN_SIZE <= 8, "shadow size cut-off in range")
	assert(#V.NO_SHADOW_GROUPS >= 1, "ground cover listed")
	assert(#V.AMBER_FOLIAGE >= 2, "several foliage tones")
	for i, col in V.AMBER_FOLIAGE do
		assert(col.R > col.G and col.G > col.B and col.R / col.G < 1.4, `foliage tone {i} is ochre, not rust`)
	end
	assert(V.AMBER_SHADE > 0.4 and V.AMBER_SHADE < 1, "shade tone is darker")
	for name, col in
		{ terracotta = V.ROOF_TERRACOTTA, slate = V.ROOF_SLATE, tint = V.ROOF_TILE_TINT } :: { [string]: Color3 }
	do
		local hi, lo = math.max(col.R, col.G, col.B), math.min(col.R, col.G, col.B)
		assert((hi - lo) / hi < 0.55, `{name} roof colour is muted`)
	end
	for suffix, look in V.FOLIAGE_TEXTURE do
		assert(string.sub(look.variant, 1, 4) == "Aev_", `{suffix} uses an Aev_ photo variant`)
		assert(#look.tones >= 1, `{suffix} has a tone`)
		for _, col in look.tones do
			assert(math.min(col.R, col.G, col.B) >= 0.4, `{suffix} tone is light (it multiplies the photo)`)
		end
	end
	assert(#V.LEAF_VARIANTS_MATTE >= 1, "leaf variants listed")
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
