--!strict
-- Player settings shown in the Settings panel: each key is a whole number in [low, high]. The server saves them
-- (Server.Systems.Settings) and mirrors each to the player attribute "Setting_<key>". Add a key here, then a row in
-- Client.Systems.SettingsPanel.
local PlayerSettings = {}

export type Range = { low: number, high: number, default: number }

PlayerSettings.RANGES = {
	MinimapSize = { low = 140, high = 400, default = 250 }, -- px on desktop; touch draws it at TOUCH_SCALE
	MasterVolume = { low = 0, high = 100, default = 100 }, -- percent of the AudioMix bus
	SfxVolume = { low = 0, high = 100, default = 100 },
	UiVolume = { low = 0, high = 100, default = 100 },
	AmbienceVolume = { low = 0, high = 100, default = 100 },
	MusicVolume = { low = 0, high = 100, default = 100 },
	QualityPc = { low = 0, high = 3, default = 0 }, -- 0 Auto, 1 High, 2 Balanced, 3 Low
	QualityPhone = { low = 0, high = 3, default = 0 }, -- the same, chosen on a touch screen
} :: { [string]: Range }

PlayerSettings.TOUCH_SCALE = 0.7

function PlayerSettings.valid(key: any, value: any): boolean
	local range = if type(key) == "string" then PlayerSettings.RANGES[key] else nil
	return range ~= nil
		and type(value) == "number"
		and value == value
		and value % 1 == 0
		and value >= range.low
		and value <= range.high
end

return PlayerSettings
