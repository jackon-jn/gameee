--!strict
-- CombatHud system menu: dark wood icon buttons for the Bag (B), the character view (P), the World Map (M), the Memory
-- Book (T) and Settings (Tab). With a mouse or gamepad they continue the hotbar's row after a gold divider; on touch
-- the Bag and Settings sit in a small row along the top (Book and Map live in the thumb row there).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Icons = require(script.Parent.Parent.Parent.Icons)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Bag = require(script.Parent.Parent.Bag)
local MemoryBook = require(script.Parent.Parent.MemoryBook)
local Minimap = require(script.Parent.Parent.Minimap)
local SettingsPanel = require(script.Parent.Parent.SettingsPanel)
local WorldMap = require(script.Parent.Parent.WorldMap)

local TOUCH_SIZE, TOUCH_GAP = 44, 6
local covered, onTouch = false, false
local ISLAND_Y = 3000 -- the personal islands float above this; B is the build key there (PlayerIsland/Build)

local player = Players.LocalPlayer

type Entry = {
	name: string,
	icon: string,
	key: string,
	press: () -> (),
	touch: boolean?, -- shown in the touch row
	code: Enum.KeyCode?, -- bound here; the others bind their own key
}

local function onIsland(): boolean
	local root = player.Character and player.Character.PrimaryPart
	return root ~= nil and root.Position.Y > ISLAND_Y
end

-- The character view is the Bag's: a skills screen of its own can take P over later.
local ENTRIES: { Entry } = {
	{ name = "Bag", icon = "Satchel", key = "B", press = Bag.toggle, touch = true, code = Enum.KeyCode.B },
	{ name = "Character", icon = "Sword", key = "P", press = Bag.toggle, code = Enum.KeyCode.P },
	{ name = "Map", icon = "Map", key = "M", press = WorldMap.toggle },
	{ name = "Book", icon = "Scroll", key = "T", press = MemoryBook.toggle },
	{
		name = "Settings",
		icon = "Dots",
		key = "Tab",
		press = SettingsPanel.toggle,
		touch = true,
		code = Enum.KeyCode.Tab,
	},
}

local Menu = {}

local bar: Frame
local list: UIListLayout
local divider: Frame
local buttons: { { entry: Entry, button: TextButton, key: TextLabel } } = {}

local function addButton(entry: Entry, order: number)
	local button = Instance.new("TextButton")
	button.Name = entry.name
	button.Text = ""
	button.AutoButtonColor = false
	button.LayoutOrder = order
	Theme.corner(button)
	Theme.brown(button)
	button.Parent = bar
	local icon = Icons.hud(button, entry.icon, Theme.TAN_LIGHT)
	icon.Position = UDim2.fromScale(0.5, 0.55)
	icon.Size = UDim2.fromScale(0.66, 0.66)
	local key = Theme.label(button, entry.key, { size = 11, bold = true, color = Theme.TAN_LIGHT })
	key.Position = UDim2.fromOffset(5, 2)
	key.Size = UDim2.new(1, -6, 0, 13)
	local function hover(on: boolean)
		TweenService:Create(button, Theme.MOTION.quick, {
			BackgroundTransparency = if on then 0 else Theme.BROWN_ALPHA,
		}):Play()
	end
	button.MouseEnter:Connect(function()
		hover(true)
	end)
	button.MouseLeave:Connect(function()
		hover(false)
	end)
	button.Activated:Connect(entry.press)
	table.insert(buttons, { entry = entry, button = button, key = key })
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "SystemMenu"
	context.Priority = 1
	for _, entry in ENTRIES do
		if entry.code then
			local action = Instance.new("InputAction")
			action.Name = entry.name
			action.Type = Enum.InputActionType.Bool
			action.Parent = context
			local binding = Instance.new("InputBinding")
			binding.KeyCode = entry.code
			binding.Parent = action
			action.Pressed:Connect(function()
				if player:GetAttribute("IntroDone") ~= true or UserInputService:GetFocusedTextBox() then
					return
				end
				if entry.code == Enum.KeyCode.B and onIsland() then
					return
				end
				entry.press()
			end)
		end
	end
	context.Parent = ReplicatedStorage
end

function Menu.build(screen: ScreenGui)
	bar = Instance.new("Frame")
	bar.Name = "SystemMenu"
	bar.BackgroundTransparency = 1
	bar.Parent = screen
	list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = bar
	for order, entry in ENTRIES do
		addButton(entry, order)
	end
	divider = Theme.divider(screen)
	divider.Name = "MenuDivider"
	makeInput()
end

-- Hides the bottom row's half while something covers it (the island build bar); the touch row at the top stays.
function Menu.setCovered(on: boolean)
	covered = on
	bar.Visible = onTouch or not on
	divider.Visible = not onTouch and not on
end

function Menu.layout(touch: boolean)
	local width = (bar.Parent :: ScreenGui).AbsoluteSize.X
	local shown, size, gap = 0, TOUCH_SIZE, TOUCH_GAP
	local row = CombatUIConfig.HOTBAR
	local place = CombatUIConfig.bottomRow(width)
	if not touch then
		size, gap = CombatUIConfig.SIZES.menu * place.scale, row.gap * place.scale
	end
	for _, item in buttons do
		local visible = not touch or item.entry.touch == true
		item.button.Visible = visible
		item.button.Size = UDim2.fromOffset(size, size)
		item.key.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		shown += if visible then 1 else 0
	end
	list.Padding = UDim.new(0, gap)
	bar.Size = UDim2.fromOffset(shown * size + (shown - 1) * gap, size)
	onTouch = touch
	bar.Visible = touch or not covered
	divider.Visible = not touch and not covered
	if touch then
		bar.AnchorPoint = Vector2.new(1, 0)
		bar.Position = UDim2.new(1, -Minimap.menuInset(), 0, Minimap.MARGIN)
		return
	end
	local slot = row.slot * place.scale
	local middle = -(row.bottom + slot / 2)
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Position = UDim2.new(0.5, place.menu, 1, middle)
	divider.Position = UDim2.new(0.5, place.divider, 1, middle)
	divider.Size = UDim2.fromOffset(2, slot)
end

return Menu
