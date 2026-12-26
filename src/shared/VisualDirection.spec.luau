--!strict
-- Headless spec for the VisualDirection numbers (`lune run test`).
local VisualDirection = require(script.Parent.VisualDirection)

return function()
	local V = VisualDirection
	local T = V.TIERS
	assert(V.blades(T.Ultra, false) and V.blades(T.Ultra, true), "High draws the blades everywhere")
	assert(V.blades(T.Balanced, false) and not V.blades(T.Balanced, true), "Balanced: no blades on touch")
	assert(not V.blades(T.Performance, false) and not V.blades(T.Performance, true), "Low: no blades")
	assert(V.treeCull(T.Ultra, true) == nil, "High keeps every tree")
	assert(V.treeCull(T.Balanced, false) == nil and V.treeCull(T.Balanced, true) == V.TREE_CULL, "Balanced: touch only")
	assert(V.treeCull(T.Performance, false) == V.TREE_CULL and V.TREE_CULL >= 250, "Low hides far trees")
	assert(V.isTrim(4, 0, false) and not V.isTrim(V.TRIM_SIZE, 0, false), "walls and roofs stay")
	assert(not V.isTrim(4, 0.5, false) and not V.isTrim(4, 0, true), "glass and lamps stay")
	assert(V.fade(100, nil) == 0 and V.fade(400, 400) == 0 and V.fade(400 + V.CULL_FADE, 400) == 1, "fade ends")
	assert(V.fade(400 + V.CULL_FADE / 2, 400) == 0.5, "half way")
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
		assert(tier.weather > 0 and tier.weather <= 1, `{name}.weather`)
		assert(tier.sway > 0 and tier.sway <= 600, `{name}.sway`)
	end
	assert(V.TIERS.Ultra.dof and not V.TIERS.Balanced.dof and not V.TIERS.Performance.dof, "DoF only on Ultra")

	local above = V.TIERS.Ultra
	for _, id in V.TIER_ORDER do
		local tier = V.TIERS[id]
		assert(V.TIER_NAMES[id], `{id} has a name on screen`)
		assert((tier.cull or math.huge) <= (above.cull or math.huge), `{id} culls no farther than the tier above`)
		assert((tier.cull or math.huge) >= 250, `{id} never hides anything inside 250 studs`)
		above = tier
	end

	local F = V.FIRE
	assert(F.REF_SIZE > 0, "fire reference size")
	for _, texture in { F.FLAME_TEXTURE, F.SMOKE_TEXTURE } do
		assert(string.match(texture, "^rbxassetid://%d+$"), "fire textures are asset ids")
	end
	for name, layer in { core = F.core, flame = F.flame, smoke = F.smoke } :: { [string]: any } do
		assert(#layer.size >= 2 and #layer.alpha >= 2, `{name} has size and alpha curves`)
		assert(layer.life[1] > 0 and layer.life[1] <= layer.life[2], `{name} lifetime range`)
		assert(layer.speed[1] >= 0 and layer.speed[1] <= layer.speed[2], `{name} speed range`)
		assert(layer.rate > 0 and layer.rate <= 40, `{name} rate stays far under the mobile cap (100/s)`)
		assert(layer.emission >= 0 and layer.emission <= 1, `{name} LightEmission in 0..1`)
		assert(layer.alpha[#layer.alpha] == 1, `{name} fades out`)
		assert(layer.spread >= 0 and layer.spread <= 45, `{name} spread stays a column, not a burst`)
	end
	assert(F.core.zOffset > F.flame.zOffset and F.flame.zOffset > F.smoke.zOffset, "core in front, smoke behind")
	assert(F.smoke.emission == 0, "smoke does not glow")
	assert(F.CAMPFIRE > 0 and F.CAMPFIRE <= F.REF_SIZE, "campfire flame size")

	local L = V.FILL_LIGHT
	assert(L.CORE_RANGE < 1 and L.CORE_BRIGHTNESS > 1, "the core gets shorter and brighter")
	assert(L.FILL_RANGE > 1 and L.FILL_BRIGHTNESS < 0.5, "the fill spills wider and dimmer")
	assert(L.MAX_RANGE > 0 and L.MAX_RANGE <= 60, "PointLight range cap")

	local Hall = V.HALL
	assert(Hall.SCREEN_W < 44 - 2 * 8, "the hall screen leaves an 8-stud aisle each side of a 44-wide hall")
	assert(Hall.SCONCE_RANGE <= 60 and Hall.SCONCE_BRIGHTNESS > 0, "sconce light in range")
	assert(Hall.FLAME > 0, "hall brazier flame size")
end
