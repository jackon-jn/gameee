--!strict
-- What the tome's spreads share: the context they are built with and a few inked controls made from Theme.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Looks = require(game:GetService("ReplicatedStorage").Shared.Looks)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

-- What survives when a spread is built again (a page turn, a resized window).
export type State = {
	look: Looks.Look, -- the saved look with the picks over it; made again with every spread
	picks: { [string]: string }, -- what the player chose here, by kind
	kind: string, -- the open appearance list, one of Looks.KINDS
	tab: string, -- "Appearance" or "Bloodline"
	loaded: boolean, -- the save arrived, or the wait for it is over
}
export type Context = {
	state: State,
	compact: boolean, -- phone-sized pages
	turn: (spread: string, back: boolean) -> (),
	-- pulls the player into the picture and starts the game; `from` is the pressed button
	enter: (portal: Frame, push: ((seconds: number) -> ())?, from: GuiObject) -> (),
	onClose: (fn: () -> ()) -> (), -- runs when the spread goes away
}

local Page = {}

-- The saved look (the default until the save arrives) with `picks` over it.
function Page.look(picks: { [string]: string }): Looks.Look
	local look: { [string]: string } = {}
	for _, kind in Looks.KINDS do
		local id = picks[kind] or Players.LocalPlayer:GetAttribute(`Look_{kind}`)
		look[kind] = if Looks.find(kind, id) then id :: string else (Looks.DEFAULT :: any)[kind]
	end
	return look :: any
end

Page.ITALIC = Font.new(Theme.TITLE_FONT.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
Page.ROW = 44 -- px; the smallest thumb target, and the height of a row on phones

function Page.text(parent: Instance, text: string, height: number, options: Theme.LabelOptions): TextLabel
	local label = Theme.label(parent, text, options)
	label.Size = UDim2.new(1, 0, 0, height)
	label.TextScaled = true
	if options.color == Theme.MUTED then
		label.TextColor3 = TomeArt.MUTED -- the tome's paper is darker than the panels'
	end
	return label
end

function Page.list(parent: Instance, gap: number, align: Enum.VerticalAlignment?): UIListLayout
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = align or Enum.VerticalAlignment.Top
	list.Padding = UDim.new(0, gap)
	list.Parent = parent
	return list
end

function Page.box(parent: Instance, name: string, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = size
	frame.Parent = parent
	return frame
end

function Page.diamond(parent: Instance, x: number, y: number, size: number, color: Color3?): Frame
	local mark = Instance.new("Frame")
	mark.Name = "Diamond"
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.BackgroundColor3 = color or TomeArt.LINE
	mark.BorderSizePixel = 0
	mark.Position = UDim2.fromScale(x, y)
	mark.Rotation = 45
	mark.Size = UDim2.fromOffset(size, size)
	mark.Parent = parent
	return mark
end

-- A line, a diamond, a line.
function Page.rule(parent: Instance, width: number): Frame
	local rule = Page.box(parent, "Rule", UDim2.fromOffset(width, 12))
	for _, side in { 0, 1 } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(side, 0.5)
		line.BackgroundColor3 = TomeArt.LINE
		line.BorderSizePixel = 0
		line.Position = UDim2.fromScale(side, 0.5)
		line.Size = UDim2.new(0.5, -12, 0, 1)
		line.Parent = rule
	end
	Page.diamond(rule, 0.5, 0.5, 6)
	return rule
end

local function onPointed(button: GuiButton, lit: (boolean) -> ())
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
end

-- A line of plain ink that can be pressed; it turns teal between two gold diamonds while it is pointed at.
function Page.entry(parent: Instance, text: string, height: number, size: number, color: Color3?): TextButton
	local ink = color or Theme.INK_TEXT
	local button = Instance.new("TextButton")
	button.Name = text
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.FontFace = Theme.TITLE_FONT
	button.Size = UDim2.new(0.72, 0, 0, height)
	button.Text = text
	button.TextColor3 = ink
	button.TextSize = size
	button.Parent = parent
	local marks = { Page.diamond(button, 0.04, 0.5, 6), Page.diamond(button, 0.96, 0.5, 6) }
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.BackgroundColor3 = TomeArt.LINE
	line.BackgroundTransparency = 0.4
	line.BorderSizePixel = 0
	line.Position = UDim2.new(0.5, 0, 1, -4)
	line.Size = UDim2.new(0.45, 0, 0, 1)
	line.Parent = button
	table.insert(marks, line)
	local function lit(on: boolean)
		button.TextColor3 = if on then TomeArt.TEAL else ink
		for _, mark in marks do
			mark.Visible = on
		end
	end
	lit(false)
	onPointed(button, lit)
	return button
end

-- A cream tile with a gold edge and a diamond on each corner. `Page.setPrimary` marks it as picked.
function Page.tile(parent: Instance, name: string): TextButton
	local tile = Instance.new("TextButton")
	tile.Name = name
	tile.AutoButtonColor = true
	tile.BackgroundColor3 = TomeArt.TILE
	tile.BorderSizePixel = 0
	tile.FontFace = Theme.TITLE_FONT
	tile.Text = ""
	tile.TextColor3 = Theme.INK_TEXT
	Theme.stroke(tile, TomeArt.LINE, 2, 0)
	tile.Parent = parent
	for _, x in { 0, 1 } do
		for _, y in { 0, 1 } do
			Page.diamond(tile, x, y, 6).ZIndex = 3
		end
	end
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(1, 0)
	dot.BackgroundColor3 = TomeArt.TEAL
	dot.BorderSizePixel = 0
	dot.Position = UDim2.new(1, -4, 0, 4)
	dot.Size = UDim2.fromOffset(9, 9)
	dot.Visible = false
	dot.ZIndex = 3
	Theme.corner(dot, 5)
	dot.Parent = tile
	onPointed(tile, function(on)
		tile.BackgroundColor3 = if on then TomeArt.TILE:Lerp(Color3.new(1, 1, 1), 0.5) else TomeArt.TILE
	end)
	return tile
end

function Page.button(parent: Instance, text: string, size: number): TextButton
	local button = Page.tile(parent, text)
	button.Text = text
	button.TextSize = size
	return button
end

function Page.setLive(button: TextButton, on: boolean)
	button.Active = on
	button.Selectable = on
	button.AutoButtonColor = on
	button.TextTransparency = if on then 0 else 0.45
end

-- The button to press next (or the picked tile) is teal; a picked picture also gets a dot.
function Page.setPrimary(button: TextButton, on: boolean)
	local color = if on then TomeArt.TEAL else TomeArt.LINE
	Theme.stroke(button, color, 2, 0)
	button.TextColor3 = if on then TomeArt.TEAL else Theme.INK_TEXT
	for _, item in button:GetChildren() do
		if item.Name == "Diamond" then
			(item :: Frame).BackgroundColor3 = color
		elseif item.Name == "Dot" then
			(item :: Frame).Visible = on and button.Text == ""
		end
	end
end

-- On a gamepad, puts the selection on `button`.
function Page.focus(button: GuiObject)
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Gamepad or input == Enum.PreferredInput.MicroGamepad then
		GuiService.SelectedObject = button
	end
end

return Page
