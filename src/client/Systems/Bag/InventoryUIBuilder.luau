--!strict
-- Builds the Bag's screen once and lays it out for any size: diamond equipment slots around the character, a glass
-- panel (tabs, a scrolling 6-column grid of cells) on the right, a slim stats bar at the bottom, the item card left
-- of the panel and dark edges. Bag/init.luau fills it; numbers are in InventoryConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InventoryConfig = require(ReplicatedStorage.Shared.InventoryConfig)
local Icons = require(script.Parent.Parent.Parent.Icons)
local Theme = require(script.Parent.Parent.Parent.Theme)
local InventoryAnimator = require(script.Parent.InventoryAnimator)

local GRID = InventoryConfig.GRID
local CARD_WIDTH = 220
local EDGE = 3 -- px kept free around the cells inside the scrolling frame, for their borders
local BAR = 4 -- px, the scroll bar
local STATS = { "Health", "Attack", "Defense", "Mana", "Stamina", "Speed" }

export type Cell = {
	button: TextButton,
	icon: ImageLabel,
	count: TextLabel,
	badge: TextLabel,
	stroke: UIStroke,
	glow: UIGradient,
	scale: UIScale,
	locked: ImageLabel,
	rank: TextLabel, -- the rarity's first letter, for who cannot tell its colour
}
export type SlotView = {
	frame: TextButton,
	icon: ImageLabel,
	label: TextLabel,
	line: Frame,
	stroke: UIStroke,
	glow: UIStroke, -- the rarity of a worn piece
	wear: Frame, -- the durability bar, only on a worn piece
	wearFill: Frame,
}
export type View = {
	gui: ScreenGui,
	outside: TextButton,
	panel: Frame,
	gold: TextLabel,
	sort: TextButton,
	close: ImageButton,
	tabs: { TextButton },
	shade: ScreenGui, -- holds parts.shades
	grid: ScrollingFrame,
	cells: { Cell }, -- made as the bag grows (InventoryUIBuilder.fit)
	empty: TextLabel,
	slots: { [string]: SlotView },
	stats: { [string]: TextLabel },
	card: Frame,
	cardName: TextLabel,
	cardKind: TextLabel,
	cardText: TextLabel,
	cardCompare: TextLabel,
	cardHint: TextLabel,
	cardActions: Frame,
	cardUse: TextButton,
	cardUseFill: Frame, -- how far a hold on Use has come
	cardSlot: TextButton,
	cardDrop: TextButton,
	cardLock: TextButton,
	parts: InventoryAnimator.Parts,
	short: boolean, -- the phone layout
	rows: number, -- in view without scrolling
	cell: number, -- px
	fraction: number, -- where across the view the character stands
	dock: { x: number, bottom: number, width: number }, -- the hotbar's place while open
}

local InventoryUIBuilder = { EMPTY_SLOT = 0.45 } -- icon transparency of a slot with nothing in it

local function icon(parent: Instance, name: string, color: Color3): ImageLabel
	local image = Icons.image(parent, "", color)
	Icons.setBag(image, name)
	return image
end

local function place(object: GuiObject, x: number, y: number, width: number, height: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
end

local function makeCell(parent: Instance, index: number): Cell
	local button = Instance.new("TextButton")
	button.Name = `Cell{index}`
	button.Text = ""
	button.AutoButtonColor = false
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.BackgroundColor3 = Theme.GLASS_LIFT
	button.BorderSizePixel = 0
	button.Parent = parent
	Theme.corner(button)
	local image = icon(button, "Blade", Theme.TAN_LIGHT)
	image.Size = UDim2.fromScale(0.66, 0.66)
	local count = Theme.label(button, "", { size = 12, bold = true, alignX = Enum.TextXAlignment.Right })
	count.AnchorPoint = Vector2.new(1, 1)
	count.Position = UDim2.new(1, -2, 1, -1)
	count.Size = UDim2.new(1, -2, 0, 12) -- one line: at 20 px "Fishing Rod" wraps over the icon
	count.TextYAlignment = Enum.TextYAlignment.Bottom
	count.TextWrapped = false
	count.TextTruncate = Enum.TextTruncate.AtEnd -- a long tool name is cut, never set under 12 px
	local badge = Theme.label(button, "New", {
		size = 11,
		bold = true,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	badge.Name = "New"
	badge.BackgroundColor3 = Theme.WAX
	badge.BackgroundTransparency = 0
	badge.Position = UDim2.fromOffset(-1, -1)
	badge.Size = UDim2.fromOffset(28, 14)
	badge.Visible = false
	Theme.corner(badge)
	local rank = Theme.label(button, "", { size = 12, bold = true })
	rank.Name = "Rank"
	rank.AnchorPoint = Vector2.new(0, 1)
	rank.Position = UDim2.new(0, 3, 1, -13) -- between the "New" badge and the count
	rank.Size = UDim2.fromOffset(14, 14)
	rank.Visible = false
	local locked = icon(button, "Lock", Theme.GOLD)
	locked.Name = "Locked"
	locked.AnchorPoint = Vector2.new(1, 0)
	locked.Position = UDim2.new(1, -2, 0, 2)
	locked.Size = UDim2.fromOffset(14, 14)
	locked.Visible = false
	local glow = Instance.new("UIGradient") -- the rarity's colour rising from the cell's lower edge
	glow.Rotation = 90
	glow.Parent = button
	local scale = Instance.new("UIScale")
	scale.Parent = button
	Theme.hover(button)
	return {
		button = button,
		icon = image,
		count = count,
		badge = badge,
		locked = locked,
		rank = rank,
		glow = glow,
		stroke = Theme.stroke(button, Theme.EDGE, 1, Theme.EDGE_ALPHA),
		scale = scale,
	}
end

local function makeSlot(parent: Instance, slot: InventoryConfig.Slot): (SlotView, UIScale)
	local frame = Instance.new("TextButton")
	frame.Name = slot.id
	frame.Text = ""
	frame.AutoButtonColor = false
	frame.Active = true
	frame.Selectable = slot.open and slot.id ~= "MainHand" -- for that one the grid does the same job on a gamepad
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1 -- only what a finger hits; the diamond is drawn by `face`
	frame.Parent = parent
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Rotation = 45
	face.Size = UDim2.fromScale(0.707, 0.707) -- its corners touch the button's edges
	face.BackgroundColor3 = Theme.GLASS
	face.BackgroundTransparency = Theme.GLASS_ALPHA
	face.BorderSizePixel = 0
	face.Parent = frame
	local stroke = Theme.stroke(face, Theme.EDGE, 2, Theme.EDGE_ALPHA)
	local glow = Instance.new("UIStroke")
	glow.Name = "Glow"
	glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	glow.Thickness = 6
	glow.Transparency = 0.65
	glow.ZIndex = 0 -- under the trim
	glow.Enabled = false
	glow.Parent = face
	local image = icon(frame, if slot.open then "Blade" else slot.id, Theme.PARCHMENT)
	image.Size = UDim2.fromScale(0.54, 0.54)
	image.ImageTransparency = InventoryUIBuilder.EMPTY_SLOT
	if not slot.open then -- a slot the game does not use yet: a bar across it, not the padlock of a locked item
		local shut = Instance.new("Frame")
		shut.Name = "Closed"
		shut.AnchorPoint = Vector2.new(0.5, 0.5)
		shut.Position = UDim2.fromScale(0.5, 0.5)
		shut.Rotation = -45
		shut.Size = UDim2.new(0.5, 0, 0, 2)
		shut.BackgroundColor3 = Theme.TAN
		shut.BorderSizePixel = 0
		shut.ZIndex = 2
		shut.Parent = frame
	end
	local wear = Instance.new("Frame")
	wear.Name = "Wear"
	wear.AnchorPoint = Vector2.new(0.5, 0.5)
	wear.Position = UDim2.fromScale(0.5, 0.81)
	wear.Size = UDim2.new(0.5, 0, 0, 5)
	wear.BackgroundColor3 = Theme.INK
	wear.BorderSizePixel = 0
	wear.Visible = false
	wear.Parent = frame
	local wearFill = Instance.new("Frame")
	wearFill.Name = "Fill"
	wearFill.BackgroundColor3 = Theme.GOLD
	wearFill.BorderSizePixel = 0
	wearFill.Parent = wear
	local label = Theme.label(frame, slot.label, { size = 12, bold = true, alignX = Enum.TextXAlignment.Center })
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 1, 3)
	label.Size = UDim2.new(1, 40, 0, 15)
	local line = Instance.new("Frame") -- a thin lead towards the character
	line.Name = "Lead"
	line.AnchorPoint = Vector2.new(if slot.side < 0 then 0 else 1, 0.5)
	line.Position = UDim2.new(if slot.side < 0 then 1 else 0, slot.side * -4, 0.5, 0)
	line.BackgroundColor3 = Theme.PARCHMENT
	line.BackgroundTransparency = 0.5
	line.BorderSizePixel = 0
	line.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	return {
		frame = frame,
		icon = image,
		label = label,
		line = line,
		stroke = stroke,
		glow = glow,
		wear = wear,
		wearFill = wearFill,
	},
		scale
end

-- Two dark sheets over the world, each almost clear in the middle: together they dim it and darken its edges. In a gui of
-- their own under the HUD, so the Bag's screen insets do not cut them.
local function makeShades(): (ScreenGui, { Frame })
	local gui = Theme.screen("BagShade", 1)
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	local shades: { Frame } = {}
	for i, rotation in { 0, 90 } do
		local shade = Instance.new("Frame")
		shade.Name = `Shade{i}`
		shade.Size = UDim2.fromScale(1, 1)
		shade.BackgroundColor3 = Theme.INK
		shade.BackgroundTransparency = 1
		shade.BorderSizePixel = 0
		local clear = Instance.new("UIGradient")
		clear.Rotation = rotation
		clear.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(0.35, 0.9),
			NumberSequenceKeypoint.new(0.65, 0.9),
			NumberSequenceKeypoint.new(1, 0.3),
		})
		clear.Parent = shade
		shade.Parent = gui
		shades[i] = shade
	end
	return gui, shades
end

function InventoryUIBuilder.build(): View
	local gui = Theme.screen("Bag", 21) -- above the Banners clock chip (20), which covers its close button on a phone
	gui.Enabled = false

	-- Everything beside the panel: a click or tap there closes the Bag instead of swinging the sword. Modal frees the
	-- mouse under shift lock and in first person.
	local outside = Instance.new("TextButton")
	outside.Name = "Outside"
	outside.Text = ""
	outside.AutoButtonColor = false
	outside.BackgroundTransparency = 1
	outside.Modal = true
	outside.Visible = false -- only while the Bag is open: it would cover the whole HUD
	outside.Selectable = false
	outside.Size = UDim2.fromScale(1, 1)
	outside.Parent = gui

	local slotGroup = Instance.new("CanvasGroup")
	slotGroup.Name = "Equipment"
	slotGroup.BackgroundTransparency = 1
	slotGroup.GroupTransparency = 1
	slotGroup.SelectionGroup = true -- a gamepad comes here from the panel's left edge and goes back to the right
	slotGroup.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	slotGroup.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	slotGroup.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	slotGroup.Parent = gui
	local slots: { [string]: SlotView } = {}
	local slotScales: { UIScale } = {}
	for _, slot in InventoryConfig.SLOTS do
		local view, scale = makeSlot(slotGroup, slot)
		slots[slot.id] = view
		table.insert(slotScales, scale)
	end

	local panel = Theme.panel(gui, "Panel")
	panel.Active = true
	panel.SelectionGroup = true
	panel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	Theme.ornaments(panel)

	local title = Theme.label(panel, "Bag", { size = Theme.TEXT_TITLE, title = true, color = Theme.PARCHMENT })
	title.Name = "Title"
	title.TextWrapped = false
	local purse = icon(panel, "Gold", Theme.GOLD)
	purse.Name = "Purse"
	local gold = Theme.label(panel, "0", { size = 15, bold = true, color = Theme.GOLD })
	gold.Name = "Gold"
	gold.TextWrapped = false
	local sort = Theme.button(panel, "", 14)
	sort.Name = "Sort"
	local close = Theme.sealButton(panel)
	close.AnchorPoint = Vector2.zero -- fit places it by its top-left corner, as the rest of the head row

	local tabs: { TextButton } = {}
	for i, tab in InventoryConfig.TABS do
		local button = Theme.tab(panel, tab.id, 14)
		button.LayoutOrder = i
		tabs[i] = button
	end
	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Selectable = false
	grid.ScrollBarThickness = BAR
	grid.ScrollBarImageColor3 = Theme.GOLD
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = panel
	local empty = Theme.label(panel, "", {
		size = 15,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	empty.Name = "Empty"
	empty.ZIndex = 3

	local sheet = Theme.panel(gui, "Stats")
	Theme.stroke(sheet, Theme.LINE, 1, 0.2) -- the window's outer line; there is no room for the inner one
	sheet.Active = true
	local stats: { [string]: TextLabel } = {}
	for _, stat in STATS do
		local cell = Instance.new("Frame")
		cell.Name = stat
		cell.BackgroundTransparency = 1
		cell.Parent = sheet
		local image = icon(cell, stat, Theme.TAN_LIGHT)
		image.AnchorPoint = Vector2.zero
		local name = Theme.label(cell, stat, { size = 11, color = Theme.MUTED })
		name.Name = "Label"
		name.TextWrapped = false
		local value = Theme.label(cell, "", { size = 15, bold = true })
		value.Name = "Value"
		value.TextWrapped = false
		value.RichText = true -- the change is coloured; only our own numbers go in
		stats[stat] = value
	end

	local card = Theme.panel(gui, "Card")
	Theme.stroke(card, Theme.LINE, 1, 0.2)
	card.Visible = false
	card.ZIndex = 5
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Size = UDim2.fromOffset(CARD_WIDTH, 0)
	card.Active = true
	card.SelectionGroup = true
	card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = card
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, Theme.SPACE.xs)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = card
	local function line(order: number, options: Theme.LabelOptions): TextLabel
		local label = Theme.label(card, "", options)
		label.LayoutOrder = order
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.Size = UDim2.fromScale(1, 0)
		return label
	end
	local shade, shades = makeShades()
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.LayoutOrder = 6
	actions.Parent = card
	local actionRow = Instance.new("UIListLayout")
	actionRow.FillDirection = Enum.FillDirection.Horizontal
	actionRow.HorizontalFlex = Enum.UIFlexAlignment.Fill -- the ones shown share the row
	actionRow.Padding = UDim.new(0, 4)
	actionRow.SortOrder = Enum.SortOrder.LayoutOrder
	actionRow.Parent = actions
	local function action(name: string, order: number): TextButton
		local button = Theme.button(actions, name, 13)
		button.Name = name
		button.LayoutOrder = order
		button.Size = UDim2.new(0, if name == "Slot" then 30 else 10, 1, 0) -- "Quick slot" is the longest
		return button
	end
	local use = action("Use", 1)
	local hold = Instance.new("Frame")
	hold.Name = "Hold"
	hold.BackgroundColor3 = Theme.GOLD
	hold.BackgroundTransparency = 0.6
	hold.BorderSizePixel = 0
	hold.Size = UDim2.fromScale(0, 1)
	hold.Parent = use
	local lock = Theme.button(card, "Lock", 14) -- its own row: four do not fit across the card
	lock.Name = "Lock"
	lock.LayoutOrder = 7
	lock.Size = UDim2.new(1, 0, 0, 30)
	local compare = line(4, { size = 13, bold = true })
	compare.RichText = true -- as the stats' values

	return {
		gui = gui,
		outside = outside,
		panel = panel,
		gold = gold,
		sort = sort,
		close = close,
		tabs = tabs,
		cells = {},
		shade = shade,
		grid = grid,
		empty = empty,
		slots = slots,
		stats = stats,
		card = card,
		cardName = line(1, { size = 18, title = true }),
		cardKind = line(2, { size = 12, bold = true }),
		cardText = line(3, { size = 13 }),
		cardCompare = compare,
		cardHint = line(5, { size = 12, bold = true, color = Theme.GOLD }),
		cardActions = actions,
		cardUse = use,
		cardUseFill = hold,
		cardSlot = action("Slot", 2),
		cardDrop = action("Drop", 3),
		cardLock = lock,
		parts = {
			slots = slotGroup,
			slotScales = slotScales,
			sliders = {
				{ frame = panel, shown = UDim2.new(), hidden = UDim2.new() },
				{ frame = sheet, shown = UDim2.new(), hidden = UDim2.new() },
			},
			shades = shades,
		},
		short = false,
		rows = GRID.rows,
		cell = GRID.cellMin,
		fraction = 0.3,
		dock = { x = 0, bottom = 0, width = 0 },
	}
end

-- Makes, places and shows the cells for `count` entries, never fewer than fill the view. The caller wires new ones.
function InventoryUIBuilder.fit(view: View, count: number)
	local rows = math.max(view.rows, math.ceil(count / GRID.columns))
	local step = view.cell + GRID.gap
	for i = #view.cells + 1, rows * GRID.columns do
		view.cells[i] = makeCell(view.grid, i)
	end
	for i, made in view.cells do
		local column, row = (i - 1) % GRID.columns, (i - 1) // GRID.columns
		made.button.Visible = row < rows
		made.button.Size = UDim2.fromOffset(view.cell, view.cell)
		made.button.Position = UDim2.fromOffset(EDGE + column * step + view.cell / 2, EDGE + row * step + view.cell / 2)
	end
	view.grid.CanvasSize = UDim2.fromOffset(0, rows * step - GRID.gap + EDGE * 2)
end

-- Sizes and places everything but the cells (InventoryUIBuilder.fit) for the gui's current size. The caller settles or animates the sliders afterwards.
function InventoryUIBuilder.layout(view: View)
	local size = view.gui.AbsoluteSize
	local short = size.Y < InventoryConfig.SHORT_SCREEN or size.X < InventoryConfig.NARROW_SCREEN
	local cell = if short
		then GRID.cellMin
		else math.clamp(math.floor(size.Y * GRID.cellShare), GRID.cellWide, GRID.cellMax)
	local gap, pad = GRID.gap, if short then 10 else 18
	local head = 44
	local tabHeight, seam = if short then 44 else 36, if short then 4 else 8
	local inner = GRID.columns * cell + (GRID.columns - 1) * gap
	local width = inner + pad * 2
	local frame = pad + head + 4 + tabHeight + seam + pad / 2 -- the panel without its grid
	local barSpace = if short then 48 else 92
	-- As many rows as fit above the docked hotbar: a very low phone (Galaxy A06) loses one.
	local fits = (size.Y - barSpace - frame + gap) // (cell + gap)
	local rows = math.clamp(fits, 2, GRID.rows)
	local gridHeight = rows * cell + (rows - 1) * gap
	local height = frame + gridHeight
	local margin = if short then 6 else 24
	local panelX = size.X - margin - width
	local panelY = math.max(2, math.floor((size.Y - barSpace - height) / 2))

	view.short, view.rows, view.cell = short, rows, cell
	place(view.panel, panelX, panelY, width, height)
	local title, purse =
		view.panel:FindFirstChild("Title") :: TextLabel, view.panel:FindFirstChild("Purse") :: ImageLabel
	place(title, pad, pad / 2, 60, head)
	purse.AnchorPoint = Vector2.new(0, 0.5)
	purse.Position = UDim2.fromOffset(pad + 58, pad / 2 + head / 2)
	purse.Size = UDim2.fromOffset(18, 18)
	place(view.close, width - pad - head, pad / 2, head, head)
	place(view.sort, width - pad - head - 6 - 96, pad / 2, 96, head)
	place(view.gold, pad + 80, pad / 2, width - pad * 2 - head - 102 - 84, head)

	local x, y = pad, pad / 2 + head + 6
	for i, tab in InventoryConfig.TABS do
		local tabWidth = (inner - 3 * 4) * tab.weight
		place(view.tabs[i], math.floor(x), y, math.floor(tabWidth), tabHeight)
		x += tabWidth + 4
	end
	y += tabHeight + seam
	place(view.grid, pad - EDGE, y - EDGE, inner + EDGE * 2 + BAR, gridHeight + EDGE * 2)
	place(view.empty, pad + 20, y, inner - 40, gridHeight)
	view.cardActions.Size = UDim2.new(1, 0, 0, if short then 44 else 32)

	-- The character stands in the middle of what is left of the panel and, on a wide screen, of the item card.
	local centre = (panelX - (if short then 0 else CARD_WIDTH + 10)) / 2
	view.fraction = (view.gui.AbsolutePosition.X + centre) / math.max(1, workspace.CurrentCamera.ViewportSize.X)
	view.dock = { x = panelX + width / 2, bottom = if short then 4 else 24, width = width }

	local top, step = size.Y * (if short then 0.13 else 0.18), size.Y * (if short then 0.195 else 0.15)
	local slotSize = if short then math.min(60, math.floor(step - 6)) else math.clamp(math.floor(step - 18), 56, 84) -- 18: its name
	local slotX = math.min(centre - slotSize / 2 - 22, size.Y * 0.27 + slotSize / 2)
	local group = view.parts.slots
	place(group, 0, 0, panelX, size.Y)
	group.Visible = slotX > slotSize -- a very narrow window has no room beside the panel
	for _, slot in InventoryConfig.SLOTS do
		local made = view.slots[slot.id]
		made.frame.Size = UDim2.fromOffset(slotSize, slotSize)
		made.frame.Visible = slot.open or not short
		made.label.Visible = not short -- four rows leave no room for names: the glyph says which slot, a tap shows the card
		local row = if short then slot.shortRow or slot.row else slot.row
		made.frame.Position = UDim2.fromOffset(centre + slot.side * slotX, top + (row - 1) * step)
		made.line.Size = UDim2.fromOffset(math.max(0, slotX * 0.3), 1)
	end

	local sheet = view.parts.sliders[2].frame
	local edge = if short then 6 else 12
	local barWidth = math.min(panelX - edge * 2, if short then 330 else 660)
	sheet.Visible = barWidth > 120
	place(
		sheet,
		math.clamp(centre - barWidth / 2, edge, math.max(edge, panelX - edge - barWidth)),
		size.Y - (if short then 46 else 60),
		barWidth,
		if short then 42 else 44
	)
	local left = 0
	for _, stat in STATS do
		local box = sheet:FindFirstChild(stat) :: Frame
		local image, label = box:FindFirstChild("Icon") :: ImageLabel, box:FindFirstChild("Label") :: TextLabel
		local value = view.stats[stat]
		label.Visible = not short
		local share = (if stat == "Health" then 1.5 else 1) / (#STATS + 0.5) -- "100 / 100" is the longest
		box.Position, box.Size = UDim2.fromScale(left, 0), UDim2.fromScale(share, 1)
		left += share
		if short then
			image.AnchorPoint = Vector2.new(0.5, 0)
			image.Position, image.Size = UDim2.new(0.5, 0, 0, 3), UDim2.fromOffset(18, 18)
			value.Position, value.Size = UDim2.fromOffset(0, 22), UDim2.new(1, 0, 0, 17)
			value.TextXAlignment = Enum.TextXAlignment.Center
			value.TextSize = 12
		else
			image.AnchorPoint = Vector2.new(0, 0.5)
			image.Position, image.Size = UDim2.new(0, 10, 0.5, 0), UDim2.fromOffset(22, 22)
			label.Position, label.Size = UDim2.fromOffset(38, 5), UDim2.new(1, -38, 0, 14)
			value.Position, value.Size = UDim2.fromOffset(38, 19), UDim2.new(1, -38, 0, 19)
			value.TextXAlignment = Enum.TextXAlignment.Left
			value.TextSize = 14
		end
	end

	local sliders = view.parts.sliders
	sliders[1].shown = view.panel.Position
	sliders[2].shown = sheet.Position
	-- By scale: on the first frame after the gui is turned on, `size` can still be the old, smaller one.
	sliders[1].hidden = UDim2.new(1, 40, 0, panelY)
	sliders[2].hidden = UDim2.new(0, sheet.Position.X.Offset, 1, 60)
end

-- Docks the item card out of the grid: left of the panel, level with `beside` and above the stats bar. Kept on the
-- screen whatever its height, so call it again when the card's size changes.
function InventoryUIBuilder.placeCard(view: View, beside: GuiObject?)
	local panel, bar = view.parts.sliders[1].shown, view.parts.sliders[2].shown
	local y = if beside then beside.AbsolutePosition.Y - view.gui.AbsolutePosition.Y else 0
	local lowest = bar.Y.Offset - 4 - view.card.AbsoluteSize.Y
	view.card.Position =
		UDim2.fromOffset(math.max(2, panel.X.Offset - 6 - CARD_WIDTH), math.max(2, math.min(y, lowest)))
end

-- True when a point is on the panel, the stats bar or the open card. The button behind them (`outside`) is told of
-- those clicks too: a Frame does not keep a click from a button under it, Active or not.
function InventoryUIBuilder.onPaper(view: View, x: number, y: number): boolean
	local papers: { GuiObject } = { view.panel, view.parts.sliders[2].frame, view.card }
	for _, paper in papers do
		local from, size = paper.AbsolutePosition, paper.AbsoluteSize
		if paper.Visible and x >= from.X and y >= from.Y and x <= from.X + size.X and y <= from.Y + size.Y then
			return true
		end
	end
	return false
end

return InventoryUIBuilder
