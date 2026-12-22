--!strict
-- What the tome's spreads share: the context they are built with and a few inked controls made from Theme.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Looks = require(game:GetService("ReplicatedStorage").Shared.Looks)
local MapArt = require(script.Parent.Parent.Parent.MapArt)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)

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
	enter: (portal: Frame, push: ((seconds: number) -> ())?) -> (), -- zooms into the frame and starts the game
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

Page.ROW = 44 -- px; the smallest thumb target, and the height of a row on phones

function Page.text(parent: Instance, text: string, height: number, options: Theme.LabelOptions): TextLabel
	local label = Theme.label(parent, text, options)
	label.Size = UDim2.new(1, 0, 0, height)
	label.TextScaled = true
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

-- A line of the contents page: ink on paper, with a compass mark and a gold wash while it is pointed at.
function Page.entry(parent: Instance, text: string, height: number, size: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = text
	button.AutoButtonColor = false
	button.BackgroundColor3 = Theme.GOLD
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.FontFace = Theme.TITLE_FONT
	button.Size = UDim2.new(1, 0, 0, height)
	button.Text = text
	button.TextColor3 = Theme.INK_TEXT
	button.TextSize = size
	Theme.corner(button)
	button.Parent = parent
	local mark = MapArt.image(button, "compass", math.floor(height * 0.6))
	mark.Position = UDim2.new(0, math.floor(height * 0.5), 0.5, 0)
	mark.Visible = false
	local function lit(on: boolean)
		button.BackgroundTransparency = if on then 0.72 else 1
		button.TextColor3 = if on then Theme.WAX else Theme.INK_TEXT
		mark.Visible = on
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

function Page.setLive(button: TextButton, on: boolean)
	button.Active = on
	button.Selectable = on
	button.AutoButtonColor = on
	button.TextTransparency = if on then 0 else 0.45
end

-- The button to press next (or the open tab) is gold.
function Page.setPrimary(button: TextButton, on: boolean)
	button.BackgroundColor3 = if on then Theme.GOLD else Theme.WOOD
	button.TextColor3 = if on then Theme.INK else Theme.PARCHMENT
	button.TextStrokeTransparency = if on then 1 else 0.7
end

-- On a gamepad, puts the selection on `button`.
function Page.focus(button: GuiObject)
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Gamepad or input == Enum.PreferredInput.MicroGamepad then
		GuiService.SelectedObject = button
	end
end

return Page
