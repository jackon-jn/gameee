--!strict
-- What the character steps of the hero panel share: section headers, colour swatches, rows of picture tiles and text
-- buttons. Every pick goes through `apply`: it updates the state, dresses the stage and redraws only the groups it touched.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Looks = require(ReplicatedStorage.Shared.Looks)
local Page = require(script.Parent.Page)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local MIN_TEXT = 12 -- px; smaller text is unreadable on a phone

export type Step = { open: () -> (), first: GuiObject }
type Group = { kind: string, tint: string?, mark: () -> (), paint: (() -> ())?, centre: (() -> ())? }
export type Stage = { show: (Looks.Look, Bloodlines.Bloodline?) -> (), flourish: () -> () }

local Picker = {}

-- Scales a label's text to its box, never under MIN_TEXT.
function Picker.fit(label: Instance, max: number)
	(label :: any).TextScaled = true
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
	limit.MinTextSize = MIN_TEXT
	limit.MaxTextSize = max
	limit.Parent = label
end

-- A small button with only a thin edge, in `ink`.
function Picker.quiet(parent: Instance, text: string, ink: Color3, height: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = text
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.FontFace = Theme.TITLE_FONT
	button.Size = UDim2.new(1, 0, 0, height)
	button.Text = text
	button.TextColor3 = ink
	button.Parent = parent
	Picker.fit(button, 18)
	local edge = Theme.stroke(button, ink, 1, 0.6)
	local function lit(on: boolean)
		edge.Transparency = if on then 0.1 else 0.6
	end
	button.MouseEnter:Connect(function()
		lit(true)
	end)
	button.MouseLeave:Connect(function()
		lit(false)
	end)
	button.SelectionGained:Connect(function()
		lit(true)
	end)
	button.SelectionLost:Connect(function()
		lit(false)
	end)
	button.Activated:Connect(function()
		Sounds.play("UiClick")
	end)
	return button
end

local function gridOf(parent: Instance, cell: UDim2, gap: number): UIGridLayout
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = cell
	grid.CellPadding = UDim2.fromOffset(gap, gap)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = parent
	return grid
end

function Picker.new(ctx: Page.Context, stage: Stage)
	local player = Players.LocalPlayer
	local state = ctx.state
	local compact = ctx.compact
	local groups: { Group } = {}
	local self = {}

	local function current(kind: string): string
		return (state.look :: any)[kind]
	end
	local function name(kind: string): string
		local option = Looks.find(kind, current(kind))
		return if option then option.name else ""
	end

	function self.apply(changes: { [string]: string })
		for kind, id in changes do
			state.picks[kind] = id
		end
		state.look = Page.look(state.picks)
		stage.show(state.look, Bloodlines.get(player:GetAttribute("Bloodline")))
		stage.flourish()
		for _, group in groups do
			if changes[group.kind] then
				group.mark()
			end
			if group.paint and group.tint and changes[group.tint] then
				group.paint()
			end
		end
	end

	function self.watch(group: Group)
		table.insert(groups, group)
		group.mark()
	end

	-- Marks every group again and scrolls the rows to their picked tile: the step has just opened.
	function self.sync()
		for _, group in groups do
			group.mark()
			if group.centre then
				task.defer(group.centre)
			end
		end
	end

	-- Small diamond, caption in caps, the picked name on the right, a fading rule. Returns the body and the name label.
	function self.section(parent: Instance, caption: string, order: number): (Frame, TextLabel)
		local box = Page.box(parent, caption, UDim2.fromScale(1, 0))
		box.AutomaticSize = Enum.AutomaticSize.Y
		box.LayoutOrder = order
		Page.list(box, 6)
		local head = Page.box(box, "Head", UDim2.new(1, 0, 0, 22))
		head.LayoutOrder = 1
		Page.diamond(head, 0, 0.5, 7, Theme.INK_GOLD).Position = UDim2.new(0, 5, 0.5, 0)
		local title = Theme.label(head, string.upper(caption), { size = 15, title = true, color = Theme.INK_GOLD })
		title.Position = UDim2.fromOffset(16, 0)
		title.Size = UDim2.new(0.6, -16, 1, 0)
		Picker.fit(title, 15)
		local value = Theme.label(head, "", { size = 15, color = Theme.INK_MUTED, alignX = Enum.TextXAlignment.Right })
		value.AnchorPoint = Vector2.new(1, 0)
		value.FontFace = Page.ITALIC
		value.Position = UDim2.fromScale(1, 0)
		value.Size = UDim2.fromScale(0.4, 1)
		Picker.fit(value, 15)
		local rule = Instance.new("Frame")
		rule.BackgroundColor3 = TomeArt.LINE
		rule.BorderSizePixel = 0
		rule.Position = UDim2.new(0, 0, 1, -1)
		rule.Size = UDim2.new(1, 0, 0, 1)
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new(0.1, 1)
		fade.Parent = rule
		rule.Parent = head
		local body = Page.box(box, "Body", UDim2.fromScale(1, 0))
		body.AutomaticSize = Enum.AutomaticSize.Y
		body.LayoutOrder = 2
		return body, value
	end

	-- A wrapping grid of square swatches; the picked one has a gold edge and a small diamond.
	function self.colors(parent: Instance, kind: string, caption: string, order: number): TextButton
		local body, value = self.section(parent, caption, order)
		local side = if compact then 44 else 40
		gridOf(body, UDim2.fromOffset(side, side), 6)
		local pad = Instance.new("UIPadding")
		pad.PaddingBottom = UDim.new(0, 3)
		pad.PaddingLeft = UDim.new(0, 3)
		pad.PaddingTop = UDim.new(0, 3)
		pad.Parent = body
		local swatches: { [string]: TextButton } = {}
		for i, option in Looks.LISTS[kind] do
			local swatch = Instance.new("TextButton")
			swatch.Name = option.id
			swatch.AutoButtonColor = false
			swatch.BackgroundColor3 = option.color or TomeArt.PAPER
			swatch.BorderSizePixel = 0
			swatch.FontFace = Theme.TITLE_FONT
			swatch.LayoutOrder = i
			swatch.Text = if option.color then "" else "Own" -- hair that keeps its own colour
			swatch.TextColor3 = Theme.INK_TEXT
			Picker.fit(swatch, 16)
			Theme.stroke(swatch, Theme.INK, 1, 0.35)
			local check = Page.diamond(swatch, 0.78, 0.22, 10, TomeArt.LINE)
			check.ZIndex = 3
			Theme.stroke(check, Theme.INK, 1, 0)
			swatch.Parent = body
			swatch.Activated:Connect(function()
				Sounds.play("UiClick")
				self.apply({ [kind] = option.id })
			end)
			swatches[option.id] = swatch
		end
		self.watch({
			kind = kind,
			mark = function()
				for id, swatch in swatches do
					local on = id == current(kind)
					Theme.stroke(
						swatch,
						if on then TomeArt.LINE else Theme.INK,
						if on then 3 else 1,
						if on then 0 else 0.35
					)
					local check = swatch:FindFirstChild("Diamond") :: Frame
					check.Visible = on
				end
				value.Text = name(kind)
			end,
		})
		return swatches[Looks.LISTS[kind][1].id]
	end

	-- One scrolling row of tiles. `draw(tile, art, option)` paints an option (it may set the tile's text); `tint` is a
	-- kind whose change paints the tiles again (the skin under a face).
	function self.pictures(
		parent: Instance,
		kind: string,
		caption: string,
		order: number,
		size: number,
		draw: (TextButton, Frame, Looks.Option) -> (),
		tint: string?
	)
		local body, value = self.section(parent, caption, order)
		local row = Instance.new("ScrollingFrame")
		row.Name = "Row"
		row.AutomaticCanvasSize = Enum.AutomaticSize.X
		row.BackgroundTransparency = 1
		row.BorderSizePixel = 0
		row.CanvasSize = UDim2.new()
		row.HorizontalScrollBarInset = Enum.ScrollBarInset.Always
		row.ScrollBarImageColor3 = TomeArt.LINE
		row.ScrollBarThickness = 3
		row.ScrollingDirection = Enum.ScrollingDirection.X
		row.Size = UDim2.new(1, 0, 0, size + 14)
		row.Parent = body
		local gap = 6
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.Padding = UDim.new(0, gap)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = row
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 4)
		pad.PaddingRight = UDim.new(0, 4)
		pad.PaddingTop = UDim.new(0, 5)
		pad.Parent = row
		local tiles: { [string]: TextButton } = {}
		local arts: { [string]: Frame } = {}
		local options: { Looks.Option } = Looks.LISTS[kind]
		for i, option in options do
			local tile = Page.tile(row, option.id)
			tile.LayoutOrder = i
			tile.Size = UDim2.fromOffset(size, size)
			local art = Page.box(tile, "Art", UDim2.fromScale(1, 1))
			draw(tile, art, option)
			tile.Activated:Connect(function()
				self.apply({ [kind] = option.id })
			end)
			tiles[option.id] = tile
			arts[option.id] = art
		end
		self.watch({
			kind = kind,
			tint = tint,
			mark = function()
				for id, tile in tiles do
					Page.setPrimary(tile, id == current(kind))
				end
				value.Text = name(kind)
			end,
			paint = function()
				for _, option in options do
					arts[option.id]:ClearAllChildren()
					draw(tiles[option.id], arts[option.id], option)
				end
			end,
			centre = function()
				local at = table.find(options, Looks.find(kind, current(kind))) or 1
				local x = 4 + (at - 1) * (size + gap) - (row.AbsoluteSize.X - size) / 2
				row.CanvasPosition = Vector2.new(math.max(x, 0), 0)
			end,
		})
		return tiles
	end

	-- A wrapping grid of text buttons; returns the function that marks one as picked.
	function self.buttons(
		parent: Instance,
		caption: string,
		order: number,
		entries: { Looks.Option },
		columns: number,
		onPick: (string) -> ()
	): (string) -> ()
		local body = self.section(parent, caption, order)
		gridOf(body, UDim2.new(1 / columns, -6, 0, 44), 6)
		local buttons: { [string]: TextButton } = {}
		for i, entry in entries do
			local button = Page.button(body, entry.name, 17)
			button.LayoutOrder = i
			Picker.fit(button, 17)
			button.Activated:Connect(function()
				onPick(entry.id)
			end)
			buttons[entry.id] = button
		end
		return function(id: string)
			for key, button in buttons do
				Page.setPrimary(button, key == id)
			end
		end
	end

	-- Picks a random option of each of `kinds` at once.
	function self.surprise(parent: Instance, kinds: { string }, order: number): TextButton
		local holder = Page.box(parent, "Surprise", UDim2.new(1, 0, 0, 44))
		holder.LayoutOrder = order
		local button = Picker.quiet(holder, "Surprise me", Theme.INK_MUTED, 40)
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.fromScale(0.5, 0.5)
		button.Size = UDim2.new(0.6, 0, 0, 40)
		button.Activated:Connect(function()
			local picks = {}
			for _, kind in kinds do
				local options = Looks.LISTS[kind]
				picks[kind] = options[math.random(#options)].id
			end
			self.apply(picks)
		end)
		return button
	end

	return self
end

return Picker
