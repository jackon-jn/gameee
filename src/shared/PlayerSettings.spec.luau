--!strict
-- Headless spec for PlayerSettings (`lune run test`).
local PlayerSettings = require(script.Parent.PlayerSettings)

return function()
	for key, range in PlayerSettings.RANGES do
		assert(range.low < range.high, `{key} range ordered`)
		assert(range.default >= range.low and range.default <= range.high, `{key} default inside its range`)
		assert(PlayerSettings.valid(key, range.default), `{key} default is valid`)
	end
	for _, key in { "MasterVolume", "SfxVolume", "UiVolume", "AmbienceVolume", "MusicVolume" } do
		local range = PlayerSettings.RANGES[key]
		assert(range.low == 0 and range.high == 100 and range.default == 100, `{key} is 0..100, default 100`)
		assert(PlayerSettings.valid(key, 0) and PlayerSettings.valid(key, 100), `{key} takes both ends`)
		assert(not PlayerSettings.valid(key, 101) and not PlayerSettings.valid(key, -1), `{key} refuses outside 0..100`)
		assert(not PlayerSettings.valid(key, 50.5), `{key} refuses a fraction`)
	end
	for _, key in { "QualityPc", "QualityPhone" } do
		local range = PlayerSettings.RANGES[key]
		assert(range.low == 0 and range.high == 3 and range.default == 0, `{key} is 0..3, default Auto`)
		for _, bad in { 0 / 0, 1.5, -1, 99 } do
			assert(not PlayerSettings.valid(key, bad), `{key} refuses {bad}`)
		end
	end
	assert(not PlayerSettings.valid("Nope", 5), "an unknown key is refused")
	assert(not PlayerSettings.valid("MasterVolume", "5"), "a non-number is refused")
	assert(not PlayerSettings.valid("MasterVolume", 0 / 0), "NaN is refused")
end
