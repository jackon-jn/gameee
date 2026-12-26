--!strict
-- Headless spec for LightingPresetConfig (`lune run test`).
local LightingPresetConfig = require(script.Parent.LightingPresetConfig)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local g = LightingPresetConfig.GOLDEN
	assert(LightingPresetConfig.HERO_CLOCK == 16.5, "hero clock")
	local from, to = LightingPresetConfig.GOLDEN_FROM, LightingPresetConfig.GOLDEN_TO
	assert(from <= 16.2 and to >= 16.8 and to < 18.5, "the golden look covers 16.2 to 16.8")
	assert(g.atmosphere.density >= 0.18 and g.atmosphere.density <= 0.36, "atmosphere density 0.18-0.36")
	local a, o = g.lighting.ambient, g.lighting.outdoor
	-- Cool shade against the warm sun (2026-12-27), also after the warm tint; never black and never washed out
	local tint = g.grade.tint
	for _, shade in { a, o } do
		assert(shade.B >= shade.R + 10 / 255 and shade.B * tint.B > shade.R * tint.R, "golden shade is violet-blue")
	end
	assert(a.R > 0.3 and a.R < 0.6 and o.R < 0.8, "and readable")
	assert(tint.R > tint.B and g.atmosphere.color.R > g.atmosphere.color.B, "the sunny side stays warm")
	assert(g.sky.cover >= 0.6 and g.sky.cover <= 0.7, "blue shows between the golden hour's clouds")
	assert(g.atmosphere.glare >= 0 and g.atmosphere.glare <= 1, "glare in range")
	assert(g.atmosphere.haze >= 0 and g.atmosphere.haze <= 10, "haze in range")
	assert(g.lighting.brightness > 0 and g.lighting.brightness <= 6, "brightness in range")
	assert(math.abs(g.lighting.exposure) <= 1, "exposure in range")
	assert(math.abs(g.grade.contrast) <= 1 and math.abs(g.grade.saturation) <= 1, "grade in range")
	assert(g.sunRays.intensity >= 0 and g.sunRays.intensity <= 1, "rays intensity in range")
	assert(
		g.sky.cover >= 0 and g.sky.cover <= 1 and g.sky.cloudDensity >= 0 and g.sky.cloudDensity <= 1,
		"sky in range"
	)
	for name, look in LightingPresetConfig.CAPITAL :: { [string]: any } do
		assert(look.brightness > 0 and look.brightness <= 3, name .. ": above 3 the sun washes the walls out")
		assert(look.density >= 0.18 and look.density < 0.4, name .. ": the next street stays readable")
		assert(look.haze >= 0 and look.haze <= 3 and math.abs(look.exposure) <= 1, name .. " haze and exposure")
		assert(math.abs(look.saturation) <= 1 and look.cover >= 0 and look.cover <= 1, name .. " grade and clouds")
	end
	local eclipse = LightingPresetConfig.ECLIPSE
	assert(eclipse.atmoColor.R > 3 * eclipse.atmoColor.B, "the eclipse sky is red")
	assert(eclipse.density < 0.4 and eclipse.brightness > 0, "the eclipse stays readable")
	local sunShift = LightingPresetConfig.ECLIPSE_SUN_SHIFT
	assert(math.max(sunShift.R, sunShift.G, sunShift.B) < 0.25, "the eclipse sun shift is a tint")
	assert(LightingPresetConfig.ECLIPSE_SECONDS > 0, "the eclipse eases")
	local dark = LightingPresetConfig.ECLIPSE_NIGHT_FLOOR
	assert(dark.R > 1.5 * dark.G and dark.G >= dark.B, "the night eclipse floor stays red")
	for _, own in { eclipse.ambient, eclipse.outdoor } do
		assert(dark.R >= own.R and dark.G >= own.G and dark.B >= own.B, "the night floor only lifts the eclipse")
	end
	assert(
		LightingPresetConfig.ECLIPSE_NIGHT_EXPOSURE >= LightingPresetConfig.NIGHT_EXPOSURE,
		"a night eclipse is no darker than the night floor's exposure"
	)
	assert(LightingPresetConfig.nightFloorShare(12) == 0, "a daytime eclipse keeps its measured look")
	local night = LightingPresetConfig.CAPITAL.night
	assert(night.ambient.B > night.ambient.R and night.outdoor.B > night.outdoor.R, "the capital's night shade is blue")
	local noon = LightingPresetConfig.noonShare
	assert(noon(9.5) == 1 and noon(12) == 1 and noon(15.2) > 0.999, "the capital's noon look is full at noon")
	assert(noon(0) == 0 and noon(7) == 0 and noon(LightingPresetConfig.HERO_CLOCK) == 0 and noon(22) == 0, "noon only")
	local dusk, share = LightingPresetConfig.CAPITAL.dusk, LightingPresetConfig.duskShare
	assert(dusk.ambient.B > dusk.ambient.R and dusk.outdoor.B > dusk.outdoor.R, "the rainy dusk shade is blue")
	assert(share(17) == 0 and share(17.8) == 1 and share(19) == 1 and share(20) == 0, "dusk rises and falls")
	assert(share(6) == 0 and share(12) == 0 and share(23) == 0, "no dawn or noon twin")
	local floorShare = LightingPresetConfig.nightFloorShare
	assert(floorShare(12) == 0 and floorShare(17.2) == 0 and floorShare(6.2) == 0, "no night floor by day")
	assert(
		floorShare(18) == 1 and floorShare(18.4) == 1 and floorShare(0) == 1 and floorShare(5.5) == 1,
		"full at night"
	)
	local duskFloor = LightingPresetConfig.duskFloorShare
	assert(duskFloor(17.6) == 0 and duskFloor(20) == 0 and duskFloor(0) == 0, "golden hour and night keep their light")
	assert(duskFloor(18.1) == 1 and duskFloor(18.4) == 1 and duskFloor(19.5) == 1, "full at dusk")
	assert(
		LightingPresetConfig.DUSK_FLOOR.G > LightingPresetConfig.NIGHT_FLOOR.G
			and LightingPresetConfig.DUSK_EXPOSURE > LightingPresetConfig.NIGHT_EXPOSURE,
		"dusk is lifted over the night floor"
	)
	local blue = LightingPresetConfig.NIGHT_FLOOR
	assert(blue.B > blue.G and blue.G > blue.R and blue.G > 0.4, "the night floor is blue and readable")
	local wet = LightingPresetConfig.WET_NIGHT_FLOOR
	assert(wet.B > wet.R and wet.G >= blue.G, "a wet night is blue-grey and no darker than a clear one")
	assert(LightingPresetConfig.WET_NIGHT_EXPOSURE >= LightingPresetConfig.DUSK_EXPOSURE, "a wet night stays readable")
	local floorFor = LightingPresetConfig.nightFloor
	local openColour, openExposure = floorFor(18.5, 1, 0, 0)
	assert(openColour == wet and openExposure == LightingPresetConfig.WET_NIGHT_EXPOSURE, "rain lifts the open land")
	openColour, openExposure = floorFor(19.5, 0, 0, 0)
	assert(openColour == LightingPresetConfig.DUSK_FLOOR, "dusk lifts the open land")
	assert(openExposure == LightingPresetConfig.DUSK_EXPOSURE, "dusk exposure in the open")
	local stormColour, stormExposure = floorFor(0, 1, 0, 1)
	assert(
		stormColour == wet and stormExposure < LightingPresetConfig.WET_NIGHT_EXPOSURE,
		"a night storm is darker than rain"
	)
	assert(stormExposure > LightingPresetConfig.NIGHT_EXPOSURE, "and still readable")
	assert(
		select(2, floorFor(18.5, 1, 0, 1)) == LightingPresetConfig.WET_NIGHT_EXPOSURE,
		"a dusk storm keeps the dusk light"
	)
	for _, case in { { 18.5, 1 }, { 19.5, 0 }, { 0, 1 } } do
		local colour, exposure = floorFor(case[1], case[2], 1, 0)
		assert(colour == blue, "a lantern town keeps its own dusk and rain")
		assert(exposure == LightingPresetConfig.NIGHT_EXPOSURE, "and its own exposure")
	end
	-- the same storm in a lantern town: it used to drop the town's night for the lighter open land
	local calm, lamps = LightingPresetConfig.townCalm, LightingPresetConfig.CAPITAL.night :: { [string]: any }
	assert(calm(0, 1, 0) == 0 and calm(1, 0, 1) == 0 and calm(1, 0, 0) == 1, "a day storm and fog look as outside")
	for _, clock in { 18, 18.3, 19, 0, 5.5 } do -- the floor is full before the night look comes (18.5) and after it goes
		local rainColour, rainExposure = floorFor(clock, 1, calm(floorShare(clock), 0, 0), 0)
		stormColour, stormExposure = floorFor(clock, 1, calm(floorShare(clock), 1, 0), 1)
		assert(
			stormColour.G <= rainColour.G and stormExposure <= rainExposure,
			`a town's storm at {clock} h gets no more light than its rain`
		)
	end
	for key, value in LightingPresetConfig.STORM_TOWN_NIGHT :: { [string]: any } do
		local storm, rain = value, lamps[key]
		if type(value) ~= "number" then
			storm, rain = value.R + value.G + value.B, rain.R + rain.G + rain.B
		end
		assert(
			storm < rain and storm > 0.8 * rain,
			key .. ": a stormy town night is a step darker than rain, never black"
		)
	end
	local zones = {}
	for _, zone in WorldLayout.ZONES do
		zones[zone.id] = true
	end
	for id in LightingPresetConfig.LANTERN_TOWNS :: { [string]: boolean } do
		assert(zones[id], id .. " is not a zone")
	end
	local shift = LightingPresetConfig.sunShift
	assert(shift(16.5).R > shift(16.5).B and shift(12).R > shift(12).B, "the sun is warm")
	assert(shift(0).B > shift(0).R and shift(24) == shift(0), "the moon is cold, with no jump at midnight")
	for hour = 0, 24, 0.5 do
		assert(math.max(shift(hour).R, shift(hour).G, shift(hour).B) < 0.25, "a tint, never a colour cast")
	end
end
