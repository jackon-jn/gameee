--!strict
-- TEMPORARY test tool (remove before release): an on-screen button with a list of the recipe-tree weapons; a tap puts
-- one in your hands (server half gives it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Theme = require(script.Parent.Parent.Theme)

local WeaponLab = {}

local ROW = 56

function WeaponLab.start()
	local player = Players.LocalPlayer
	local gui = Theme.screen("WeaponLab", 101) -- over the other dev buttons
	gui.Enabled = player:GetAttribute("IntroDone") == true
	player:GetAttributeChangedSignal("IntroDone"):Connect(function()
		gui.Enabled = player:GetAttribute("IntroDone") == true
	end)

	local open = Theme.button(gui, "Test weapons", 15)
	open.AnchorPoint = Vector2.new(0, 0.5)
	open.Position = UDim2.new(0, 16, 0.66, 0)
	open.Size = UDim2.fromOffset(120, 44)

	local panel = Theme.panel(gui, "Weapons")
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 12, 0.5, 0)
	panel.Size = UDim2.new(0, 300, 0.62, 0)
	panel.Visible = false

	local function show(on: boolean)
		panel.Visible = on
		open.Visible = not on
	end
	local function close()
		show(false)
	end
	open.Activated:Connect(function()
		Theme.claimPanel(close)
		show(true)
	end)

	local title = Theme.label(panel, "Test weapons", { size = 18, title = true })
	title.Position = UDim2.fromOffset(12, 6)
	title.Size = UDim2.new(1, -64, 0, 36)
	local shut = Theme.button(panel, "X", 16)
	shut.AnchorPoint = Vector2.new(1, 0)
	shut.Position = UDim2.new(1, -6, 0, 4)
	shut.Size = UDim2.fromOffset(40, 40)
	shut.Activated:Connect(close)

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(8, 50)
	list.Size = UDim2.new(1, -16, 1, -58)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Theme.WOOD
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local function row(order: number, text: string, id: string, color: Color3?)
		local button = Theme.button(list, text, 14)
		button.LayoutOrder = order
		button.Size = UDim2.new(1, -10, 0, ROW)
		button.TextXAlignment = Enum.TextXAlignment.Left
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 12)
		pad.Parent = button
		if color then
			Theme.stroke(button, color, 2, 0.1)
		end
		button.Activated:Connect(function()
			Net.fireServer("WeaponLab.Pick", id)
			close()
		end)
	end
	-- the strongest first
	for i, id in WeaponStyles.ORDER do
		local style, burst = WeaponStyles.DATA[id], WeaponPowers.DATA[id].burst
		row(
			#WeaponStyles.ORDER - i,
			`T{style.tier}  {style.name}  ({style.kind})\n{burst.every} hits: {burst.name}`,
			id,
			style.glow
		)
	end
	row(100, "Put away", "")
end

return WeaponLab
