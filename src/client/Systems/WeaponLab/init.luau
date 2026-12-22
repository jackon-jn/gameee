--!strict
-- TEMPORARY test tool (remove before release): an on-screen button that opens a page of the recipe-tree weapons, sorted
-- by weapon type; a tap puts one in your hands (server half gives it). The page opens again on the type you left.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Theme = require(script.Parent.Parent.Theme)

local WeaponLab = {}

local KINDS = {
	"Sword",
	"Greatsword",
	"Katana",
	"Daggers",
	"Axe",
	"Warhammer",
	"Spear",
	"Scythe",
	"Bow",
	"Staff",
	"Book",
	"Gauntlets",
}
local SIDE = 246 -- px, the two columns of types
local HEAD = 52 -- px, the title row

local function scroller(parent: Instance): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Theme.WOOD
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	local pad = Instance.new("UIPadding") -- room for the borders, which the frame would cut
	pad.PaddingTop, pad.PaddingLeft = UDim.new(0, 3), UDim.new(0, 3)
	pad.PaddingBottom, pad.PaddingRight = UDim.new(0, 3), UDim.new(0, 10)
	pad.Parent = list
	list.Parent = parent
	return list
end

-- One weapon: name, type and tier, passives, and the power with its hit count.
local function card(parent: Instance, id: string): TextButton
	local style, powers = WeaponStyles.DATA[id], WeaponPowers.DATA[id]
	local button = Theme.button(parent, "")
	Theme.stroke(button, style.glow, 2, 0.1)
	local names = {}
	for _, passive in powers.passives do
		table.insert(names, passive.name)
	end
	local function line(y: number, height: number, text: string, options: Theme.LabelOptions)
		local label = Theme.label(button, text, options)
		label.Position = UDim2.fromOffset(12, y)
		label.Size = UDim2.new(1, -24, 0, height)
		label.TextTruncate = Enum.TextTruncate.AtEnd
	end
	line(6, 22, style.name, { size = 17, title = true })
	line(28, 18, `{style.kind}, tier {style.tier}`, { size = 14, color = Theme.GOLD, bold = true })
	line(48, 18, `Always: {table.concat(names, ", ")}`, { size = 14 })
	line(68, 18, `Every {powers.burst.every} hits: {powers.burst.name}`, { size = 14 })
	return button
end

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
	panel.Active = true -- a click on the paper is not an attack
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.92, 0.88)
	panel.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(940, 580)
	limit.Parent = panel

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

	local title = Theme.label(panel, "Test weapons", { size = 24, title = true })
	title.Position = UDim2.fromOffset(14, 6)
	title.Size = UDim2.new(1, -200, 0, 40)
	local shut = Theme.button(panel, "X", 16)
	shut.AnchorPoint = Vector2.new(1, 0)
	shut.Position = UDim2.new(1, -6, 0, 4)
	shut.Size = UDim2.fromOffset(44, 44)
	shut.Activated:Connect(close)

	local away = Theme.button(panel, "Put away", 15)
	away.AnchorPoint = Vector2.new(1, 0)
	away.Position = UDim2.new(1, -58, 0, 4)
	away.Size = UDim2.fromOffset(100, 44)
	away.Activated:Connect(function()
		Net.fireServer("WeaponLab.Pick", "")
		close()
	end)

	local types = scroller(panel)
	types.Position = UDim2.fromOffset(8, HEAD)
	types.Size = UDim2.new(0, SIDE, 1, -HEAD - 8)
	local column = Instance.new("UIGridLayout")
	column.CellSize = UDim2.new(0.5, -3, 0, 46)
	column.CellPadding = UDim2.fromOffset(6, 6)
	column.SortOrder = Enum.SortOrder.LayoutOrder
	column.Parent = types

	local list = scroller(panel)
	list.Position = UDim2.fromOffset(SIDE + 14, HEAD)
	list.Size = UDim2.new(1, -SIDE - 22, 1, -HEAD - 8)
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list
	local function fit() -- one column on a phone, so the texts are not cut
		grid.CellSize = if list.AbsoluteSize.X < 560 then UDim2.new(1, 0, 0, 94) else UDim2.new(0.5, -4, 0, 94)
	end
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- the strongest first
	local cards: { [string]: TextButton } = {}
	local counts: { [string]: number } = { All = #WeaponStyles.ORDER }
	for i, id in WeaponStyles.ORDER do
		local kind = WeaponStyles.DATA[id].kind
		counts[kind] = (counts[kind] or 0) + 1
		local button = card(list, id)
		button.LayoutOrder = -i
		button.Activated:Connect(function()
			Net.fireServer("WeaponLab.Pick", id)
			close()
		end)
		cards[id] = button
	end

	local tabs: { [string]: TextButton } = {}
	local function choose(kind: string)
		for name, tab in tabs do
			tab.BackgroundColor3 = if name == kind then Theme.WAX else Theme.WOOD
		end
		for id, button in cards do
			button.Visible = kind == "All" or WeaponStyles.DATA[id].kind == kind
		end
		list.CanvasPosition = Vector2.zero
	end
	for order, kind in { "All", table.unpack(KINDS) } do
		local tab = Theme.button(types, `{kind} ({counts[kind] or 0})`, 14)
		tab.LayoutOrder = order
		tab.Activated:Connect(function()
			choose(kind)
		end)
		tabs[kind] = tab
	end
	choose("All")
end

return WeaponLab
