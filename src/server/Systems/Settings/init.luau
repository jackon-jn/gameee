--!strict
-- Saves the Settings panel values (Shared.PlayerSettings) per player and mirrors each to "Setting_<key>".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local PlayerData = require(script.Parent.PlayerData)

PlayerData.register("Settings", {
	MinimapSize = PlayerSettings.RANGES.MinimapSize.default,
	MasterVolume = PlayerSettings.RANGES.MasterVolume.default,
	SfxVolume = PlayerSettings.RANGES.SfxVolume.default,
	UiVolume = PlayerSettings.RANGES.UiVolume.default,
	AmbienceVolume = PlayerSettings.RANGES.AmbienceVolume.default,
	MusicVolume = PlayerSettings.RANGES.MusicVolume.default,
	QualityPc = PlayerSettings.RANGES.QualityPc.default,
	QualityPhone = PlayerSettings.RANGES.QualityPhone.default,
})

local function saved(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if type(data.Settings) ~= "table" then
		data.Settings = {}
	end
	return data.Settings
end

local Settings = {}

function Settings.start()
	Net.on("Settings.Set", {
		perSecond = 4,
		check = function(_, key, value)
			return PlayerSettings.valid(key, value)
		end,
	}, function(player: Player, key: string, value: number)
		local values = saved(player)
		if values then
			values[key] = value
			player:SetAttribute("Setting_" .. key, value)
		end
	end)
	PlayerData.onLoaded(function(player: Player)
		local values = saved(player)
		if values then
			for key in PlayerSettings.RANGES do
				if PlayerSettings.valid(key, values[key]) then
					player:SetAttribute("Setting_" .. key, values[key])
				else
					values[key] = nil -- a stale or bad save falls back to the default
				end
			end
		end
	end)
end

return Settings
