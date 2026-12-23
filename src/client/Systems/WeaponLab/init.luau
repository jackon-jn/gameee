--!strict
-- TEMPORARY test tool (remove before release): an on-screen button that puts the soul sword in your hands, or takes it
-- away again (server half does it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Theme = require(script.Parent.Parent.Theme)

local WeaponLab = {}

local ID = "SoulSword"

function WeaponLab.start()
	local player = Players.LocalPlayer
	local gui = Theme.screen("WeaponLab", 101)
	local button = Theme.button(gui, "Soul Sword", 18)
	button.Position = UDim2.new(0, 16, 0.66, 0)
	button.Size = UDim2.fromOffset(120, 44)
	button.Activated:Connect(function()
		local character = player.Character
		local tool = character and character:FindFirstChildOfClass("Tool")
		Net.fireServer("WeaponLab.Pick", if tool and tool:GetAttribute("Style") == ID then "" else ID)
	end)
	local function show()
		gui.Enabled = player:GetAttribute("IntroDone") == true
	end
	player:GetAttributeChangedSignal("IntroDone"):Connect(show)
	show()
end

return WeaponLab
