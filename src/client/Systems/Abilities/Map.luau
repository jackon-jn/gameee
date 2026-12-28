--!strict
-- The ability map: every ability by type; pick four for the keys. Opens with K or the "Powers" button.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local MapLayout = require(ReplicatedStorage.Shared.Abilities.MapLayout)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local HEAD, FOOT, GAP = 48, 52, 8
local RING_WIDTH, MEDAL = 420, 52
local TOUCH_SLOT = 7 -- Theme.touchRowPosition: 0-6 are Map, Book, Guide, Beacon, Dash, Surf, Stag

local Map = {}

local player = Players.LocalPlayer
local loadout: { string } = Abilities.loadout(nil)
local send: (names: { string }) -> () = function(_names) end
local open = false
local kind = Abilities.TYPES[1]
local style: string? = nil -- the style filter; nil shows all
local selected: string? = nil -- the ability whose full text is shown
local picked = false -- chosen from a card: the next key slot takes it

local gui: ScreenGui? = nil
local closeContext: InputContext? = nil
local medals: { [string]: TextButton } = {}
local chips: { [string]: TextButton } = {}
local cards: { [string]: TextButton } = {}
local slotButtons: { TextButton } = {}
local centre: TextLabel? = nil
local list: ScrollingFrame
local grid: Frame
local detail: ScrollingFrame
local setButton: TextButton
local lines: { TextLabel } = {} -- rule, weakness, same-type bonus

local function colorOf(name: string): Color3
	return Abilities.BY_TYPE[name].color
end

-- Dark or light text, whichever reads on `back`.
local function paint(button: TextButton, back: Color3)
	local dark = back.R * 0.3 + back.G * 0.6 + back.B * 0.1 > 0.5
	button.BackgroundColor3 = back
	button.TextColor3 = if dark then Theme.INK_TEXT else Theme.PARCHMENT
	button.TextStrokeTransparency = if dark then 1 else 0.6
end

local function outline(button: TextButton, on: boolean, color: Color3?)
	Theme.stroke(button, if on then Theme.INK_TEXT else color or Theme.GOLD, if on then 3 elseif color then 2 else 1, 0)
end

local function fit(button: TextButton)
	button.TextScaled = true
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 4), UDim.new(0, 4)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 3), UDim.new(0, 3)
	pad.Parent = button
end

local function place(object: GuiObject, x: number, y: number, width: number, height: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
end

local function scroller(parent: Instance): ScrollingFrame
	local frame = Instance.new("ScrollingFrame")
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.CanvasSize = UDim2.new()
	frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	frame.ScrollingDirection = Enum.ScrollingDirection.Y
	frame.ScrollBarThickness = 6
	frame.ScrollBarImageColor3 = Theme.WOOD_DARK
	frame.Selectable = false
	frame.Parent = parent
	return frame
end

local function stack(parent: Instance)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = parent
end

-- A wrapped line that takes the height its text needs.
local function line(parent: Instance, order: number, text: string, size: number, bold: boolean?): TextLabel
	local label = Theme.label(parent, text, { size = size, bold = bold, alignY = Enum.TextYAlignment.Top })
	label.LayoutOrder = order
	label.Size = UDim2.new(1, -10, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	return label
end

local function keyName(slot: number): string
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	for _, def in CombatUIConfig.SLOTS do
		if def.id == `Ability{slot}` then
			local key = if gamepad then def.pad else def.key
			return if slot > Abilities.KEYS then `{if gamepad then "L3" else "V"} {key}` else key
		end
	end
	return tostring(slot)
end

local function showSlots()
	for slot, button in slotButtons do
		local ability = Abilities.BY_NAME[loadout[slot]]
		button.Text = `{keyName(slot)}: {loadout[slot] or "empty"}`
		outline(button, false, if ability then colorOf(ability.type) else nil)
	end
end

local function showDetail()
	for _, child in detail:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	detail.CanvasPosition = Vector2.zero
	for name, card in cards do
		outline(card, name == selected)
	end
	local ability = if selected then Abilities.BY_NAME[selected] else nil
	if not ability then
		line(detail, 1, "Pick an ability to read about it. Then pick a key below to use it.", 15)
		return
	end
	line(detail, 1, ability.name, 22, true)
	line(detail, 2, `{ability.type}, {ability.style}. Wait {ability.cooldown} s. Mana {ability.mana}.`, 13, true)
	if picked then
		line(detail, 3, "Now pick a key below.", 14, true).TextColor3 = Theme.WAX
	end
	line(detail, 4, ability.text, 15)
	line(detail, 5, `Against players: {ability.versus}`, 14)
	if ability.myth ~= "" then
		line(detail, 6, `Myth: {ability.myth}`, 14)
	end
	line(detail, 7, `How to earn it: {ability.earn}`, 14)
end

-- Cards exist only for the chosen type and style.
local function showCards()
	for _, card in cards do
		card:Destroy()
	end
	table.clear(cards)
	list.CanvasPosition = Vector2.zero
	for i, ability in Abilities.BY_TYPE[kind].abilities do
		if style and ability.style ~= style then
			continue
		end
		local text = `{ability.name}\n{ability.style}, {ability.cooldown} s, {ability.mana} mana`
		local card = Theme.button(grid, text, 15)
		card.LayoutOrder = i
		fit(card)
		card.Activated:Connect(function()
			selected, picked = ability.name, true
			showDetail()
		end)
		cards[ability.name] = card
	end
	for name, chip in chips do
		outline(chip, name == (style or "All"))
	end
	setButton.Text = if style then `Try a {style} set` else "Pick a style for a set"
	setButton.TextTransparency = if style then 0 else 0.45
end

local function showType()
	local data = Abilities.BY_TYPE[kind]
	for name, medal in medals do
		outline(medal, name == kind, Theme.WOOD_DARK)
	end
	if centre then
		centre.Text = kind
	end
	lines[1].Text = `{kind} rule: {data.rule}`
	lines[2].Text = `Weak at: {data.weakness}`
	lines[3].Text = `Same type: {data.same}`
	showCards()
end

local function chooseSlot(slot: number)
	local name = selected
	if picked and name then
		picked = false
		send(MapLayout.assign(loadout, slot, name))
		showDetail()
		return
	end
	local ability = Abilities.BY_NAME[loadout[slot]]
	if ability then -- nothing picked: show what the key holds
		kind, style, selected = ability.type, nil, ability.name
		showType()
		showDetail()
	end
end

local function build()
	local screen = Theme.screen("AbilityMap", 22)
	screen.Enabled = false
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local dim = Instance.new("TextButton") -- swallows clicks and taps meant for the world
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.Selectable = false
	dim.BorderSizePixel = 0
	dim.BackgroundColor3 = Theme.SHADOW
	dim.BackgroundTransparency = 0.45
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = screen

	local room = screen.AbsoluteSize
	if room.X == 0 then
		room = workspace.CurrentCamera.ViewportSize
	end
	local width, height = math.min(room.X - 8, 1240), math.min(room.Y - 8, 720)
	local wide = width >= 1000 and height >= 540

	local panel = Theme.panel(screen, "AbilityPanel")
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(width, height)

	local close = Theme.button(panel, "Close", 16)
	place(close, width - 80 - GAP, 2, 80, 44)
	close.Activated:Connect(function()
		Map.setOpen(false)
	end)

	-- The 21 types: a ring on the left when there is room, else a strip that scrolls sideways along the top.
	local left, top = GAP, HEAD
	local bottom = height - FOOT - GAP
	local strip: ScrollingFrame? = nil
	if wide then
		local title = Theme.label(panel, "Powers", { size = 28, title = true })
		place(title, GAP * 2, 6, 300, 36)
		left = RING_WIDTH + GAP * 2
		local middle = Theme.label(panel, "", { size = 30, title = true, alignX = Enum.TextXAlignment.Center })
		middle.AnchorPoint = Vector2.new(0.5, 0.5)
		place(middle, GAP + RING_WIDTH / 2, (top + bottom) / 2, 200, 40)
		centre = middle
	else
		top = GAP
		local frame = scroller(panel)
		frame.ScrollingDirection = Enum.ScrollingDirection.X
		frame.AutomaticCanvasSize = Enum.AutomaticSize.None
		frame.CanvasSize = UDim2.fromOffset(#Abilities.TYPES * (MEDAL + 6), 0)
		frame.ScrollBarThickness = 3
		place(frame, GAP, 0, width - 80 - GAP * 3, MEDAL + 6)
		strip = frame
		centre = nil
	end
	table.clear(medals)
	for i, name in Abilities.TYPES do
		local medal = Theme.button(strip or panel, name, 13)
		local corner = medal:FindFirstChildOfClass("UICorner") :: UICorner
		corner.CornerRadius = UDim.new(0.5, 0)
		fit(medal)
		paint(medal, colorOf(name))
		if strip then
			place(medal, (i - 1) * (MEDAL + 6) + 2, 2, MEDAL, MEDAL - 4)
		else
			local angle = (i - 1) / #Abilities.TYPES * math.pi * 2 - math.pi / 2
			local rx, ry = (RING_WIDTH - MEDAL) / 2, (bottom - top - MEDAL) / 2
			local mid = (top + bottom) / 2
			medal.AnchorPoint = Vector2.new(0.5, 0.5)
			place(medal, GAP + RING_WIDTH / 2 + math.cos(angle) * rx, mid + math.sin(angle) * ry, MEDAL, MEDAL)
		end
		medal.Activated:Connect(function()
			kind, selected, picked = name, Abilities.BY_TYPE[name].abilities[1].name, false
			showType()
			showDetail()
		end)
		medals[name] = medal
	end
	if not wide then
		top = MEDAL + 10
	end

	local rest = width - left - GAP
	local side = math.floor(math.clamp(rest * 0.4, 220, 340))
	local middle = rest - side - GAP

	-- style filters
	table.clear(chips)
	local names = { "All", table.unpack(Abilities.STYLES) }
	local chipWidth = (middle - (#names - 1) * 4) / #names
	for i, name in names do
		local chip = Theme.button(panel, name, 14)
		fit(chip)
		place(chip, left + (i - 1) * (chipWidth + 4), top, chipWidth, 40)
		chip.Activated:Connect(function()
			style = if name == "All" then nil else name
			showCards()
			showDetail()
		end)
		chips[name] = chip
	end

	list = scroller(panel)
	place(list, left, top + 46, middle, bottom - top - 46)
	stack(list)
	for order = 1, 3 do
		lines[order] = line(list, order, "", 13)
	end
	grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.LayoutOrder = 4
	grid.Size = UDim2.new(1, -10, 0, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.Parent = list
	local columns = math.max(1, math.floor(middle / 190))
	local cells = Instance.new("UIGridLayout")
	cells.SortOrder = Enum.SortOrder.LayoutOrder
	cells.CellPadding = UDim2.fromOffset(6, 6)
	cells.CellSize = UDim2.fromOffset(math.floor((middle - 16 - (columns - 1) * 6) / columns), 52)
	cells.Parent = grid
	local edge = Instance.new("UIPadding") -- room for the selected card's outline
	edge.PaddingLeft, edge.PaddingTop, edge.PaddingBottom = UDim.new(0, 3), UDim.new(0, 3), UDim.new(0, 3)
	edge.Parent = grid

	detail = scroller(panel)
	place(detail, left + middle + GAP, top, side, bottom - top)
	stack(detail)

	-- both sets of keys, then the ready set
	local setWidth = 150
	local slotWidth = (width - GAP * 2 - setWidth - Abilities.SLOTS * 6) / Abilities.SLOTS
	table.clear(slotButtons)
	for slot = 1, Abilities.SLOTS do
		local button = Theme.button(panel, "", 16)
		fit(button)
		place(button, GAP + (slot - 1) * (slotWidth + 6), height - FOOT - 2, slotWidth, FOOT - 6)
		button.Activated:Connect(function()
			chooseSlot(slot)
		end)
		slotButtons[slot] = button
	end
	setButton = Theme.button(panel, "", 15)
	fit(setButton)
	place(setButton, width - GAP - setWidth, height - FOOT - 2, setWidth, FOOT - 6)
	setButton.Activated:Connect(function()
		if style then
			picked = false
			send(MapLayout.styleSet(Abilities.BY_TYPE[kind].abilities :: any, style, Abilities.SLOTS))
			showDetail()
		end
	end)

	table.clear(cards)
	gui = screen
	showType()
	showDetail()
	showSlots()
end

function Map.isOpen(): boolean
	return open
end

function Map.setOpen(want: boolean)
	if want == open or (want and (player:GetAttribute("KeysTaken") or not player:GetAttribute("IntroDone"))) then
		return
	end
	if want then
		Theme.claimPanel(function()
			Map.setOpen(false)
		end)
		if not gui then
			build()
		end
	end
	open = want
	picked = false
	local screen = gui :: ScreenGui
	screen.Enabled = want
	if closeContext then
		closeContext.Enabled = want
	end
	if want then
		selected = selected or Abilities.BY_TYPE[kind].abilities[1].name
		showDetail()
		showSlots()
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = medals[kind]
		end
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(screen) then
		GuiService.SelectedObject = nil
	end
end

function Map.setLoadout(names: { string })
	loadout = names
	if gui then
		showSlots()
	end
end

-- The screen size or input changed: build again for it.
local function rebuild()
	local old = gui
	if not old then
		return
	end
	local was = open
	Map.setOpen(false)
	gui = nil
	old:Destroy()
	Map.setOpen(was)
end

local function inputContext(name: string, codes: { Enum.KeyCode }, pressed: () -> ()): InputContext
	local context = Instance.new("InputContext")
	context.Name = name
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	for _, code in codes do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
	end
	context.Parent = ReplicatedStorage
	action.Pressed:Connect(pressed)
	return context
end

-- Touch only: keyboard has K, and every screen has the Powers button in the CombatHud menu.
local function makeButton()
	local screen = Theme.screen("PowersButton", 4)
	local button = Theme.button(screen, "Powers", 16)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Size = UDim2.fromOffset(56, 56)
	button.Activated:Connect(function()
		Map.setOpen(not open)
	end)
	local function show()
		button.Position = Theme.touchRowPosition(TOUCH_SLOT)
		screen.Enabled = player:GetAttribute("IntroDone") == true
			and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	show()
	player:GetAttributeChangedSignal("IntroDone"):Connect(show)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		show()
		rebuild()
	end)
	local sized = 0
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		show()
		sized += 1
		local mine = sized
		task.delay(0.2, function()
			if mine == sized then -- once, when the window stops changing
				rebuild()
			end
		end)
	end)
end

function Map.start(equip: (names: { string }) -> ())
	send = equip
	inputContext("AbilityMapOpen", { Enum.KeyCode.K }, function()
		if UserInputService:GetFocusedTextBox() == nil then
			Map.setOpen(not open)
		end
	end)
	local shut = inputContext("AbilityMapClose", { Enum.KeyCode.Escape, Enum.KeyCode.ButtonB }, function()
		Map.setOpen(false)
	end)
	shut.Priority = 3000 -- above the dash on B
	shut.Sink = true
	shut.Enabled = false
	closeContext = shut
	player:GetAttributeChangedSignal("KeysTaken"):Connect(function()
		if player:GetAttribute("KeysTaken") then
			Map.setOpen(false)
		end
	end)
	makeButton()
end

return Map
