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
local Objective = require(script.Parent.Parent.Objective)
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

-- No menu opens in a camera shot: the row and the "More" list can still be pressed while the HUD fades out for one. The
-- Bag, the map and the Book look for themselves.
local function toggleSettings()
	if not player:GetAttribute("Cinematic") then
		SettingsPanel.toggle()
	end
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
		press = toggleSettings,
		code = Enum.KeyCode.Tab,
	},
}

local Menu = {}

local MORE_WIDTH = 140

local bar: Frame
local more: TextButton
local moreList: Frame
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
				if
					player:GetAttribute("IntroDone") ~= true
					or player:GetAttribute("Cinematic") -- HudFade would show the menu when the shot ends
					or UserInputService:GetFocusedTextBox()
				then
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

-- Touch: what does not stand on the screen waits behind "More". An entry whose system has no such function yet, or
-- still draws its own button, is left out, so nothing is listed twice.
local function moreItems(): { { name: string, press: () -> () } }
	local items = { { name = "Journal", press = MemoryBook.toggle } }
	local guide = (Objective :: any).guide
	if guide then
		table.insert(items, { name = "Guide", press = guide })
	end
	table.insert(items, { name = "Drop pin", press = Minimap.dropBeacon })
	if (AbilityMap :: any).inMenu then
		table.insert(items, {
			name = "Powers",
			press = function()
				AbilityMap.setOpen(not AbilityMap.isOpen())
			end,
		})
	end
	table.insert(items, { name = "Settings", press = toggleSettings })
	return items
end

local function buildMore()
	local button = Instance.new("TextButton")
	button.Name = "More"
	button.Text = ""
	button.AutoButtonColor = false
	button.LayoutOrder = #ENTRIES + 1
	Theme.corner(button)
	Theme.brown(button)
	button.Parent = bar
	Icons.hud(button, "Dots", Theme.TAN_LIGHT).Size = UDim2.fromScale(0.6, 0.6)
	Theme.hover(button)
	more = button

	local items = moreItems()
	local holder = Instance.new("Frame")
	holder.Name = "MoreList"
	holder.AnchorPoint = Vector2.new(1, 0)
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(MORE_WIDTH, #items * (MENU.touchSize + MENU.gap))
	holder.Visible = false
	holder.Parent = bar.Parent
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, MENU.gap)
	list.Parent = holder
	for order, item in items do
		local row = Theme.button(holder, item.name, 14)
		row.Name = item.name
		row.LayoutOrder = order
		row.Size = UDim2.new(1, 0, 0, MENU.touchSize)
		row.Activated:Connect(function()
			holder.Visible = false
			item.press()
		end)
	end
	moreList = holder
	button.Activated:Connect(function()
		holder.Visible = not holder.Visible
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if not holder.Visible or (kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1) then
			return
		end
		local playerGui = holder:FindFirstAncestorOfClass("PlayerGui")
		if playerGui then
			for _, hit in playerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y) do
				if hit == button or hit == holder or hit:IsDescendantOf(holder) then
					return
				end
			end
		end
		holder.Visible = false
	end)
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
	buildMore()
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
	more.Visible = touch
	more.Size = UDim2.fromOffset(size, size)
	shown += if touch then 1 else 0
	moreList.Visible = moreList.Visible and touch
	local width = shown * size + (shown - 1) * MENU.gap
	bar.Size = UDim2.fromOffset(width, size)
	if touch then
		bar.AnchorPoint = Vector2.new(1, 0)
		bar.Position = UDim2.new(1, -Minimap.menuInset(), 0, Minimap.MARGIN)
		moreList.Position = bar.Position + UDim2.fromOffset(0, size + MENU.gap)
	else
		local centre, top = Minimap.underSpot()
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Position = UDim2.new(1, math.min(centre, -Minimap.MARGIN - width / 2), 0, top)
	end
end

return Menu
