--!strict
-- Read and change player settings (Shared.PlayerSettings). set() applies at once on this client and saves once the
-- value stops changing for SAVE_DELAY, so dragging a slider sends one request.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)

local SAVE_DELAY = 0.5

local player = Players.LocalPlayer
local changedEvent = Instance.new("BindableEvent")
local mine: { [string]: number } = {} -- values set on this client; they win over the server echo
local ticket: { [string]: number } = {}

local Settings = {}

Settings.changed = changedEvent.Event -- (key: string)

function Settings.get(key: string): number
	local value = mine[key] or player:GetAttribute("Setting_" .. key)
	return if type(value) == "number" then value else PlayerSettings.RANGES[key].default
end

function Settings.set(key: string, value: number)
	local range = PlayerSettings.RANGES[key]
	value = math.clamp(math.round(value), range.low, range.high)
	if value == Settings.get(key) then
		return
	end
	mine[key] = value
	changedEvent:Fire(key)
	local id = (ticket[key] or 0) + 1
	ticket[key] = id
	task.delay(SAVE_DELAY, function()
		if ticket[key] == id then
			Net.fireServer("Settings.Set", key, value)
		end
	end)
end

for key in PlayerSettings.RANGES do
	player:GetAttributeChangedSignal("Setting_" .. key):Connect(function()
		if mine[key] == nil then -- the saved value arrived after load
			changedEvent:Fire(key)
		end
	end)
end

return Settings
