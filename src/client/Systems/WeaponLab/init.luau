--!strict
-- TEMPORARY test tool (remove before release): an on-screen button for each drawn weapon that puts it in your hands, or
-- takes it away again (server half does it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Theme = require(script.Parent.Parent.Theme)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

local WeaponLab = {}

local IDS = { "SoulSword", "SunSpear" }

function WeaponLab.start()
	local player = Players.LocalPlayer
	local gui = Theme.screen("WeaponLab", 101)
	for i, id in IDS do
		task.spawn(WeaponModels.load, id) -- there at the first tap
		local button = Theme.button(gui, WeaponStyles.DATA[id].name, 18)
		button.Position = UDim2.new(0, 16, 0.66, (i - 1) * 52)
		button.Size = UDim2.fromOffset(120, 44)
		button.Activated:Connect(function()
			local character = player.Character
			local tool = character and character:FindFirstChildOfClass("Tool")
			Net.fireServer("WeaponLab.Pick", if tool and tool:GetAttribute("Style") == id then "" else id)
		end)
	end
	local function show()
		gui.Enabled = player:GetAttribute("IntroDone") == true
	end
	player:GetAttributeChangedSignal("IntroDone"):Connect(show)
	show()
end

return WeaponLab
