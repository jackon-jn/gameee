--!strict
-- CombatHud system menu: small glass buttons for the Bag (B), the character view (P), the World Map (M), the Memory
-- Book (J), the powers map (K) and Settings (Tab). With a mouse or gamepad they stand in a row under the minimap; on
-- touch the Bag and Settings sit in a small row along the top (Book, Map and Powers live in the thumb row there).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Icons = require(script.Parent.Parent.Parent.Icons)
local Theme = require(script.Parent.Parent.Parent.Theme)
local AbilityMap = require(script.Parent.Parent.Abilities.Map)
local Bag = require(script.Parent.Parent.Bag)
local MemoryBook = require(script.Parent.Parent.MemoryBook)
local Minimap = require(script.Parent.Parent.Minimap)
local SettingsPanel = require(script.Parent.Parent.SettingsPanel)
local WorldMap = require(script.Parent.Parent.WorldMap)

local MENU = CombatUIConfig.MENU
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
	{ name = "Book", icon = "Scroll", key = "J", press = MemoryBook.toggle },
	{
		name = "Powers",
		icon = "Compass",
		key = "K",
		press = function()
			AbilityMap.setOpen(not AbilityMap.isOpen())
		end,
	},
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
	icon.Position = UDim2.fromScale(0.5, 0.6)
	icon.Size = UDim2.fromScale(0.6, 0.6)
	local key = Theme.label(button, entry.key, { size = 11, bold = true, color = Theme.TAN_LIGHT })
	key.Position = UDim2.fromOffset(4, 1)
	key.Size = UDim2.new(1, -4, 0, 12)
	Theme.hover(button)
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
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, MENU.gap)
	list.Parent = bar
	for order, entry in ENTRIES do
		addButton(entry, order)
	end
	makeInput()
end

function Menu.layout(touch: boolean)
	local size, shown = if touch then MENU.touchSize else MENU.size, 0
	for _, item in buttons do
		local visible = not touch or item.entry.touch == true
		item.button.Visible = visible
		item.button.Size = UDim2.fromOffset(size, size)
		item.key.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		shown += if visible then 1 else 0
	end
	local width = shown * size + (shown - 1) * MENU.gap
	bar.Size = UDim2.fromOffset(width, size)
	if touch then
		bar.AnchorPoint = Vector2.new(1, 0)
		bar.Position = UDim2.new(1, -Minimap.menuInset(), 0, Minimap.MARGIN)
	else
		local centre, top = Minimap.underSpot()
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Position = UDim2.new(1, math.min(centre, -Minimap.MARGIN - width / 2), 0, top)
	end
end

return Menu
