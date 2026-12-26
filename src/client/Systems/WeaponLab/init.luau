--!strict
-- TEMPORARY test tool (remove before release): one "Weapons" button that opens a list of all weapons. A tap puts that
-- one in your hands, or takes it away again (server half does it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Theme = require(script.Parent.Parent.Theme)

local WeaponLab = {}

local WIDE, ROW, GAP = 210, 44, 6

function WeaponLab.start()
	local player = Players.LocalPlayer
	local gui = Theme.screen("WeaponLab", 101)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.AnchorPoint = Vector2.new(0, 1)
	list.Position = UDim2.new(0, 16, 0.66, -GAP)
	list.Size = UDim2.new(0, WIDE + 12, 0.5, 0)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 6
	list.Visible = false
	list.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local open = Theme.button(gui, "Weapons", 18)
	open.Position = UDim2.new(0, 16, 0.66, 0)
	open.Size = UDim2.fromOffset(120, ROW)
	open.Activated:Connect(function()
		list.Visible = not list.Visible
	end)

	for i, id in WeaponStyles.ORDER do
		local style = WeaponStyles.DATA[id]
		local button = Theme.button(list, `{style.name}  ({style.class or style.kind})`, 15)
		button.Name = id
		button.LayoutOrder = i
		button.Size = UDim2.fromOffset(WIDE, ROW)
		button.Activated:Connect(function()
			local character = player.Character
			local tool = character and character:FindFirstChildOfClass("Tool")
			Net.fireServer("WeaponLab.Pick", if tool and tool:GetAttribute("Style") == id then "" else id)
			list.Visible = false
		end)
	end
	local function show()
		gui.Enabled = player:GetAttribute("IntroDone") == true
	end
	player:GetAttributeChangedSignal("IntroDone"):Connect(show)
	show()
end

return WeaponLab
