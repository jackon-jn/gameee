--!strict
-- Builds the Bag's screen once and lays it out for any size: six equipment slots around the character, a leather
-- panel (tabs, a 6-column grid of paper cells, pages) on the right, a paper stats sheet beside it (under the
-- character on a short screen) and the floating item card. Bag/init.luau fills it; numbers are in InventoryConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InventoryConfig = require(ReplicatedStorage.Shared.InventoryConfig)
local Icons = require(script.Parent.Parent.Parent.Icons)
local Theme = require(script.Parent.Parent.Parent.Theme)
local InventoryAnimator = require(script.Parent.InventoryAnimator)

local GRID = InventoryConfig.GRID
local CARD_WIDTH = 210
local STATS = { "Health", "Attack", "Defense", "Stamina", "Speed" }

export type Cell = { button: TextButton, icon: ImageLabel, count: TextLabel, stroke: UIStroke, scale: UIScale }
export type SlotView = { frame: TextButton, icon: ImageLabel, lock: ImageLabel, label: TextLabel, line: Frame }
export type View = {
	gui: ScreenGui,
	outside: TextButton,
	panel: Frame,
	gold: TextLabel,
	sort: TextButton,
	close: TextButton,
	tabs: { TextButton },
	cells: { Cell },
	previous: TextButton,
	next: TextButton,
	page: TextLabel,
	empty: TextLabel,
	slots: { [string]: SlotView },
	stats: { [string]: TextLabel },
	card: Frame,
	cardName: TextLabel,
	cardKind: TextLabel,
	cardText: TextLabel,
	cardHint: TextLabel,
	parts: InventoryAnimator.Parts,
	perPage: number,
	fraction: number, -- where across the view the character stands
	dock: { x: number, bottom: number, width: number }, -- the hotbar's place while open
}

local InventoryUIBuilder = {}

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
	button.BackgroundColor3 = Theme.PAPER_SHADE
	button.BorderSizePixel = 0
	button:SetAttribute("Paper", true)
	button.Parent = parent
	Theme.corner(button)
	local image = icon(button, "Blade", Theme.WOOD_DARK)
	image.Size = UDim2.fromScale(0.66, 0.66)
	local count = Theme.label(button, "", { size = 12, bold = true, alignX = Enum.TextXAlignment.Right })
	count.AnchorPoint = Vector2.new(1, 1)
	count.Position = UDim2.new(1, -4, 1, -1)
	count.Size = UDim2.new(1, -6, 0, 14)
	count.TextScaled = true -- a tool's name shrinks to fit
	local scale = Instance.new("UIScale")
	scale.Parent = button
	return {
		button = button,
		icon = image,
		count = count,
		stroke = Theme.stroke(button, Theme.WOOD_DARK, 2, 0),
		scale = scale,
	}
end

local function makeSlot(parent: Instance, slot: InventoryConfig.Slot): (SlotView, UIScale)
	local frame = Instance.new("TextButton")
	frame.Name = slot.id
	frame.Text = ""
	frame.AutoButtonColor = false
	frame.Active = true
	frame.Selectable = false -- on a gamepad the grid does the same job
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Theme.LEATHER
	frame.BackgroundTransparency = 0.1
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Theme.corner(frame)
	Theme.stroke(frame, Theme.WOOD_DARK, 2, 0)
	local image = icon(frame, if slot.open then "Blade" else slot.id, Theme.PARCHMENT)
	image.ImageTransparency = 0.65
	local lock = icon(frame, "Lock", Theme.GOLD)
	lock.Name = "Lock"
	lock.AnchorPoint = Vector2.new(1, 1)
	lock.Position = UDim2.new(1, -3, 1, -3)
	lock.Size = UDim2.fromScale(0.3, 0.3)
	lock.Visible = not slot.open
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
	return { frame = frame, icon = image, lock = lock, label = label, line = line }, scale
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
	slotGroup.Parent = gui
	local slots: { [string]: SlotView } = {}
	local slotScales: { UIScale } = {}
	for _, slot in InventoryConfig.SLOTS do
		local view, scale = makeSlot(slotGroup, slot)
		slots[slot.id] = view
		table.insert(slotScales, scale)
	end

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Active = true
	panel.BackgroundColor3 = Theme.LEATHER
	panel.BackgroundTransparency = 0.06
	panel.BorderSizePixel = 0
	panel.SelectionGroup = true
	panel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	panel.Parent = gui
	Theme.corner(panel, 6)
	Theme.stroke(panel, Theme.WOOD_DARK, 3, 0)
	local seam = Instance.new("Frame") -- a thin inner line, like a stitched edge
	seam.Name = "Seam"
	seam.BackgroundTransparency = 1
	seam.Position = UDim2.fromOffset(5, 5)
	seam.Size = UDim2.new(1, -10, 1, -10)
	seam.Parent = panel
	Theme.corner(seam)
	Theme.stroke(seam, Theme.GOLD, 1, 0.7)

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
	local close = Theme.button(panel, "X", 16)
	close.Name = "Close"

	local tabs: { TextButton } = {}
	for i, tab in InventoryConfig.TABS do
		local button = Theme.button(panel, tab.id, 14)
		button.Name = `Tab{tab.id}`
		button.LayoutOrder = i
		tabs[i] = button
	end
	local cells: { Cell } = {}
	for i = 1, GRID.columns * GRID.rows do
		cells[i] = makeCell(panel, i)
	end
	local previous = Theme.button(panel, "<", 18)
	previous.Name = "PreviousPage"
	local following = Theme.button(panel, ">", 18)
	following.Name = "NextPage"
	local page = Theme.label(panel, "1/1", {
		size = 15,
		bold = true,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	page.Name = "Page"
	local empty = Theme.label(panel, "", {
		size = 15,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	empty.Name = "Empty"
	empty.ZIndex = 3

	local sheet = Theme.panel(gui, "Stats")
	sheet.Active = true
	local stats: { [string]: TextLabel } = {}
	for _, stat in STATS do
		local cell = Instance.new("Frame")
		cell.Name = stat
		cell.BackgroundTransparency = 1
		cell.Parent = sheet
		local image = icon(cell, stat, Theme.WOOD)
		image.AnchorPoint = Vector2.zero
		local name = Theme.label(cell, stat, { size = 13, color = Theme.MUTED })
		name.Name = "Label"
		name.TextWrapped = false
		local value = Theme.label(cell, "", { size = 15, bold = true })
		value.Name = "Value"
		value.TextWrapped = false
		stats[stat] = value
	end

	local card = Theme.panel(gui, "Card")
	card.Visible = false
	card.ZIndex = 5
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Size = UDim2.fromOffset(CARD_WIDTH, 0)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = card
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 3)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = card
	local function line(order: number, options: Theme.LabelOptions): TextLabel
		local label = Theme.label(card, "", options)
		label.LayoutOrder = order
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.Size = UDim2.fromScale(1, 0)
		return label
	end

	return {
		gui = gui,
		outside = outside,
		panel = panel,
		gold = gold,
		sort = sort,
		close = close,
		tabs = tabs,
		cells = cells,
		previous = previous,
		next = following,
		page = page,
		empty = empty,
		slots = slots,
		stats = stats,
		card = card,
		cardName = line(1, { size = 18, title = true }),
		cardKind = line(2, { size = 12, bold = true }),
		cardText = line(3, { size = 13 }),
		cardHint = line(4, { size = 12, bold = true, color = Theme.GOLD }),
		parts = {
			slots = slotGroup,
			slotScales = slotScales,
			sliders = {
				{ frame = panel, shown = UDim2.new(), hidden = UDim2.new() },
				{ frame = sheet, shown = UDim2.new(), hidden = UDim2.new() },
			},
		},
		perPage = GRID.columns * GRID.rows,
		fraction = 0.3,
		dock = { x = 0, bottom = 0, width = 0 },
	}
end

-- Sizes and places everything for the gui's current size. The caller settles or animates the sliders afterwards.
function InventoryUIBuilder.layout(view: View)
	local size = view.gui.AbsoluteSize
	local short = size.Y < InventoryConfig.SHORT_SCREEN or size.X < InventoryConfig.NARROW_SCREEN
	local cell = math.clamp(math.floor(size.Y * GRID.cellShare), GRID.cellMin, GRID.cellMax)
	local gap, pad = GRID.gap, if short then 10 else 18
	local head, foot = if short then 36 else 44, if short then 32 else 36
	local tabHeight = if short then 34 else 36
	local inner = GRID.columns * cell + (GRID.columns - 1) * gap
	local width = inner + pad * 2
	local frame = pad + head + 4 + tabHeight + 8 + 6 + foot + pad / 2 -- the panel without its grid
	local barSpace = if short then 48 else 92
	-- As many rows as fit above the docked hotbar: a very low phone (Galaxy A06) loses one.
	local fits = (size.Y - barSpace - frame + gap) // (cell + gap)
	local rows = math.clamp(fits, 2, if short then GRID.shortRows else GRID.rows)
	local gridHeight = rows * cell + (rows - 1) * gap
	local height = frame + gridHeight
	local sheetWidth = if short then 0 else 176
	local margin = if short then 6 else 24
	local panelX = size.X - margin - width - (if short then 0 else sheetWidth + 10)
	local panelY = math.max(2, math.floor((size.Y - barSpace - height) / 2))

	view.perPage = GRID.columns * rows
	place(view.panel, panelX, panelY, width, height)
	local title, purse =
		view.panel:FindFirstChild("Title") :: TextLabel, view.panel:FindFirstChild("Purse") :: ImageLabel
	place(title, pad, pad / 2, 60, head)
	purse.AnchorPoint = Vector2.new(0, 0.5)
	purse.Position = UDim2.fromOffset(pad + 58, pad / 2 + head / 2)
	purse.Size = UDim2.fromOffset(18, 18)
	local buttons = head - 2
	place(view.close, width - pad - buttons, pad / 2 + 1, buttons, buttons)
	place(view.sort, width - pad - buttons - 6 - 96, pad / 2 + 1, 96, buttons)
	place(view.gold, pad + 80, pad / 2, width - pad * 2 - buttons - 102 - 84, head)

	local x, y = pad, pad / 2 + head + 6
	for i, tab in InventoryConfig.TABS do
		local tabWidth = (inner - 3 * 4) * tab.weight
		place(view.tabs[i], math.floor(x), y, math.floor(tabWidth), tabHeight)
		x += tabWidth + 4
	end
	y += tabHeight + 8
	for i, made in view.cells do
		local column, row = (i - 1) % GRID.columns, (i - 1) // GRID.columns
		made.button.Visible = row < rows
		made.button.Size = UDim2.fromOffset(cell, cell)
		made.button.Position =
			UDim2.fromOffset(pad + column * (cell + gap) + cell / 2, y + row * (cell + gap) + cell / 2)
	end
	place(view.empty, pad + 20, y, inner - 40, gridHeight)
	y += gridHeight + 6
	place(view.previous, pad, y, 52, foot)
	place(view.next, width - pad - 52, y, 52, foot)
	place(view.page, pad + 60, y, inner - 120, foot)

	-- The character stands in the middle of what is left of the panel.
	local centre = panelX / 2
	view.fraction = (view.gui.AbsolutePosition.X + centre) / math.max(1, workspace.CurrentCamera.ViewportSize.X)
	view.dock = { x = panelX + width / 2, bottom = if short then 4 else 24, width = width }

	local slotSize = if short then 44 else 58
	local slotX = math.min(centre - slotSize / 2 - 22, size.Y * 0.27 + slotSize / 2)
	local group = view.parts.slots
	place(group, 0, 0, panelX, size.Y)
	group.Visible = slotX > slotSize -- a very narrow window has no room beside the panel
	local top, step = size.Y * (if short then 0.16 else 0.24), size.Y * (if short then 0.24 else 0.2)
	for _, slot in InventoryConfig.SLOTS do
		local made = view.slots[slot.id]
		made.frame.Size = UDim2.fromOffset(slotSize, slotSize)
		made.frame.Position = UDim2.fromOffset(centre + slot.side * slotX, top + (slot.row - 1) * step)
		made.line.Size = UDim2.fromOffset(math.max(0, slotX * 0.3), 1)
	end

	local sheet = view.parts.sliders[2].frame
	local rowHeight = 50
	if short then
		local sheetW = math.min(panelX - 12, 300)
		sheet.Visible = sheetW > 120
		place(sheet, centre - sheetW / 2, size.Y - 46, sheetW, 42)
	else
		sheet.Visible = true
		place(sheet, panelX + width + 10, panelY, sheetWidth, #STATS * rowHeight + 16)
	end
	for i, stat in STATS do
		local box = sheet:FindFirstChild(stat) :: Frame
		local image, label = box:FindFirstChild("Icon") :: ImageLabel, box:FindFirstChild("Label") :: TextLabel
		local value = view.stats[stat]
		label.Visible = not short
		if short then
			box.Position, box.Size = UDim2.fromScale((i - 1) / #STATS, 0), UDim2.fromScale(1 / #STATS, 1)
			image.AnchorPoint = Vector2.new(0.5, 0)
			image.Position, image.Size = UDim2.new(0.5, 0, 0, 3), UDim2.fromOffset(18, 18)
			value.Position, value.Size = UDim2.fromOffset(0, 22), UDim2.new(1, 0, 0, 17)
			value.TextXAlignment = Enum.TextXAlignment.Center
			value.TextSize = 12
		else
			box.Position, box.Size = UDim2.fromOffset(12, 8 + (i - 1) * rowHeight), UDim2.new(1, -24, 0, rowHeight)
			image.AnchorPoint = Vector2.new(0, 0.5)
			image.Position, image.Size = UDim2.fromScale(0, 0.5), UDim2.fromOffset(28, 28)
			label.Position, label.Size = UDim2.fromOffset(40, 6), UDim2.new(1, -40, 0, 18)
			value.Position, value.Size = UDim2.fromOffset(40, 24), UDim2.new(1, -40, 0, 20)
			value.TextXAlignment = Enum.TextXAlignment.Left
			value.TextSize = 15
		end
	end

	local sliders = view.parts.sliders
	sliders[1].shown = view.panel.Position
	sliders[2].shown = sheet.Position
	-- By scale: on the first frame after the gui is turned on, `size` can still be the old, smaller one.
	sliders[1].hidden = UDim2.new(1, 40, 0, panelY)
	sliders[2].hidden = if short
		then UDim2.new(0, sheet.Position.X.Offset, 1, 60)
		else UDim2.new(1, 60 + width, 0, panelY)
end

-- Puts the item card beside a cell or slot: over the side with more room, growing up from the lower half.
function InventoryUIBuilder.showCard(view: View, beside: GuiObject)
	local origin, size = view.gui.AbsolutePosition, view.gui.AbsoluteSize
	local at, extent = beside.AbsolutePosition - origin, beside.AbsoluteSize
	local left = at.X > CARD_WIDTH + 12
	local low = at.Y + extent.Y / 2 > size.Y / 2
	view.card.AnchorPoint = Vector2.new(if left then 1 else 0, if low then 1 else 0)
	view.card.Position =
		UDim2.fromOffset(if left then at.X - 8 else at.X + extent.X + 8, if low then at.Y + extent.Y else at.Y)
	view.card.Visible = true
end

return InventoryUIBuilder
