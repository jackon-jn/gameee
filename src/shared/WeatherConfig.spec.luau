--!strict
-- Checks the weather numbers: particle caps on PC and phone, where snow falls, and calm wind in clear air.
local GoldenValeConfig = require(script.Parent.GoldenValeConfig)
local Kingdoms = require(script.Parent.Kingdoms)
local VisualDirection = require(script.Parent.VisualDirection)
local WeatherConfig = require(script.Parent.WeatherConfig)

return function()
	for name, id in WeatherConfig.TEXTURES do
		assert(string.match(id :: string, "^rbxassetid://%d+$"), `{name} is an asset id`)
	end

	assert(Kingdoms.BY_ID.RealmDraconic, "Ambience reads this realm's weight as the heat that stops snow")
	local realmMost = 0
	for _, kingdom in Kingdoms.BY_ID do
		realmMost = math.max(realmMost, kingdom.fx.rate)
	end
	local function total(rain: number, storm: number, snow: number, scale: number): number
		local r = WeatherConfig.rates(rain, storm, snow, scale)
		return r.drops + r.flakes + r.splashes + r.mist + realmMost * scale + GoldenValeConfig.LEAVES.runRate
	end
	for _, look in { { 1, 0, 0 }, { 0, 1, 0 }, { 1, 0, 1 }, { 0, 1, 1 }, { 0, 1, 0.5 } } do
		local ultra = VisualDirection.TIERS.Ultra.weather
		local pc = total(look[1], look[2], look[3], WeatherConfig.particleScale(ultra, false))
		local phone = total(look[1], look[2], look[3], WeatherConfig.particleScale(ultra, true))
		assert(pc < WeatherConfig.MAX_PC, `PC particles {pc}`)
		assert(phone < WeatherConfig.MAX_PHONE, `phone particles {phone}`)
	end
	assert(VisualDirection.TIERS.Performance.weather <= WeatherConfig.TOUCH_SCALE, "Performance is as light as a phone")
	local clear = WeatherConfig.rates(0, 0, 1, 1)
	assert(clear.drops + clear.flakes + clear.splashes + clear.mist == 0, "clear sky emits nothing")

	assert(WeatherConfig.snowShare(100, 0) == 0, "rain in the meadows")
	assert(WeatherConfig.snowShare(400, 0) == 1, "snow on the ridge")
	assert(WeatherConfig.snowShare(400, 1) == 0, "no snow on the volcano")
	assert(WeatherConfig.snowShare(4000, 0) == 0, "no snow on the sky isles")

	for t = 0, 60 do
		local calm, storm = WeatherConfig.gust(0, 0, t), WeatherConfig.gust(0, 1, t)
		assert(calm > 0.85 and calm < 1.15, "a clear day is a breeze")
		assert(storm > 1.5 and storm < 3.5, "a storm always blows harder")
		local lean, speed = WeatherConfig.sway(storm)
		assert(lean > 1 and lean <= 2.2 and speed > 1 and speed <= 1.8, "sway stays capped")
	end
	local function beds(rain: number, storm: number, snow: number, shelter: number): { number }
		return { WeatherConfig.bedSounds(rain, storm, snow, shelter) }
	end
	local function only(heard: { number }, at: number, what: string)
		for i, loudness in heard do
			assert((loudness > 0) == (i == at), what)
		end
	end
	only(beds(0, 0, 0, 0), 0, "clear weather has no weather bed")
	only(beds(1, 0, 0, 0), 1, "rain is the drizzle")
	only(beds(0, 1, 0, 0), 2, "a storm is the downpour")
	only(beds(1, 0, 1, 0), 3, "snow weather is the snow wind")
	only(beds(0, 1, 1, 0), 4, "a storm on snow is the blizzard")
	assert(beds(0, 1, 0, 0)[2] > beds(1, 0, 0, 0)[1], "a storm is louder than rain")
	assert(beds(0, 1, 0, 1)[2] < beds(0, 1, 0, 0)[2], "a roof muffles rain")
	local calm, pitch = WeatherConfig.windSound(0, 0, 0, 0)
	assert(calm == 1 and pitch == 1, "clear weather leaves the wind bed as it was")
	local howl, high = WeatherConfig.windSound(0, 1, 1, 0)
	assert(howl > 2 and howl <= 2.5 and high <= 1.2, "a blizzard howls, within reason")
	assert(WeatherConfig.soak(0, 0, 0, 0, 1) == 0, "dry ground stays dry in clear weather")
	assert(WeatherConfig.soak(0, 1, 0, 0, 60) == 1, "rain soaks the ground, never past 1")
	assert(WeatherConfig.soak(0, 1, 0, 1, 60) == 0, "snow does not wet it")
	local drying = WeatherConfig.soak(1, 0, 0, 0, 1)
	assert(drying < 1 and 1 - drying < WeatherConfig.soak(0, 1, 0, 0, 1), "it dries slower than it soaks")
end
