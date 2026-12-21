--!strict
-- UI tokens (colours, fonts, sizes) and small builders every client screen is made from. The look (2026-12-21) is
-- parchment: cream paper panels in a dark wood frame, dark ink text on paper, wood buttons with a thin gold edge,
-- serif type. Theme.label inks itself on paper, so a screen built from these needs no colours of its own.
local Players = game:GetService("Players")

local Sounds = require(script.Parent.Sounds)

local Theme = {}

Theme.INK = Color3.fromRGB(28, 21, 16) -- dark walnut: HUD discs and dark strips over the world
Theme.INK_ALPHA = 0.25 -- BackgroundTransparency of a dark strip
Theme.PARCHMENT = Color3.fromRGB(232, 222, 196)
Theme.GOLD = Color3.fromRGB(201, 164, 92)
Theme.EMBER = Color3.fromRGB(224, 106, 60)
Theme.TEXT = Color3.fromRGB(240, 235, 222)
Theme.MUTED = Color3.fromRGB(160, 156, 146)
Theme.SHADOW = Color3.fromRGB(0, 0, 0)

Theme.PAPER = Color3.fromRGB(240, 228, 198) -- panel paper
Theme.PAPER_ALPHA = 0 -- opaque: the world must not show through paper
Theme.PAPER_SHADE = Color3.fromRGB(222, 204, 166) -- the paper's lower edge, as a gradient
Theme.WOOD = Color3.fromRGB(116, 78, 46) -- buttons
Theme.WOOD_DARK = Color3.fromRGB(64, 42, 26) -- panel frames
Theme.LEATHER = Color3.fromRGB(96, 58, 36)
Theme.INK_TEXT = Color3.fromRGB(56, 38, 24) -- text on paper
Theme.INK_MUTED = Color3.fromRGB(118, 92, 66)
Theme.INK_GOLD = Color3.fromRGB(146, 102, 34) -- gold that still reads on paper
Theme.WAX = Color3.fromRGB(152, 36, 30)

local titleFamily = Font.fromEnum(Enum.Font.Garamond).Family
local bodyFamily = Font.fromEnum(Enum.Font.Merriweather).Family
Theme.TITLE_FONT = Font.new(titleFamily, Enum.FontWeight.SemiBold)
Theme.BODY_FONT = Font.new(bodyFamily, Enum.FontWeight.Regular)
Theme.BODY_BOLD_FONT = Font.new(bodyFamily, Enum.FontWeight.Bold)

Theme.TEXT_SMALL = 14
Theme.TEXT_BODY = 16
Theme.TEXT_TITLE = 26
Theme.PADDING = 10
Theme.RADIUS = 4 -- px; buttons and panels stay nearly square

local function playerGui(): PlayerGui
	return Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
end

-- A ScreenGui that survives respawn. Remember to Destroy it if it is temporary.
function Theme.screen(name: string, displayOrder: number?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = displayOrder or 1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui()
	return gui
end

-- Thin outline; used for the gold accents.
-- A frame has one border stroke: a second call (a screen restyling its Theme.panel rim) changes the first.
function Theme.stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local stroke = parent:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	stroke.Color = color or Theme.GOLD
	stroke.Thickness = thickness or 1
	stroke.Transparency = transparency or 0.3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function Theme.corner(parent: Instance, radius: number?): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or Theme.RADIUS)
	corner.Parent = parent
	return corner
end

-- Cream paper panel in a dark wood frame, lighter at the top. Labels made inside it are inked (see Theme.label).
function Theme.panel(parent: Instance, name: string?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name or "Panel"
	frame.BackgroundColor3 = Theme.PAPER
	frame.BackgroundTransparency = Theme.PAPER_ALPHA
	frame.BorderSizePixel = 0
	frame:SetAttribute("Paper", true)
	Theme.corner(frame)
	Theme.stroke(frame, Theme.WOOD_DARK, 2, 0)
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Theme.PAPER_SHADE:Lerp(Color3.new(1, 1, 1), 0.3))
	shade.Rotation = 90
	shade.Parent = frame
	frame.Parent = parent
	return frame
end

-- True when `parent` sits on a Theme.panel with no opaque frame of another colour in between.
local function onPaper(parent: Instance): boolean
	local node: Instance? = parent
	while node and not node:IsA("LayerCollector") do
		if node:GetAttribute("Paper") == true then
			return true
		elseif node:IsA("GuiObject") and node.BackgroundTransparency < 0.5 then
			return false
		end
		node = node.Parent
	end
	return false
end

-- The ink colour for a light theme colour (text, muted, gold); any other colour is kept.
function Theme.ink(color: Color3): Color3
	if color == Theme.TEXT or color == Theme.PARCHMENT then
		return Theme.INK_TEXT
	elseif color == Theme.MUTED then
		return Theme.INK_MUTED
	elseif color == Theme.GOLD then
		return Theme.INK_GOLD
	end
	return color
end

export type LabelOptions = {
	size: number?,
	color: Color3?,
	title: boolean?,
	bold: boolean?,
	alignX: Enum.TextXAlignment?,
	alignY: Enum.TextYAlignment?,
}

-- Light text with a soft dark shadow (a faint text stroke) over the world; on a paper panel, dark ink with no shadow
-- (light theme colours turn into their ink, Theme.ink). Text scales down on small screens.
function Theme.label(parent: Instance, text: string, options: LabelOptions?): TextLabel
	local opts: LabelOptions = options or {}
	local paper = onPaper(parent)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = text
	label.FontFace = if opts.title then Theme.TITLE_FONT elseif opts.bold then Theme.BODY_BOLD_FONT else Theme.BODY_FONT
	local color = opts.color or Theme.TEXT
	label.TextColor3 = if paper then Theme.ink(color) else color
	label.TextSize = opts.size or Theme.TEXT_BODY
	label.TextStrokeColor3 = Theme.SHADOW
	label.TextStrokeTransparency = if paper then 1 else 0.65
	label.TextXAlignment = opts.alignX or Enum.TextXAlignment.Left
	label.TextYAlignment = opts.alignY or Enum.TextYAlignment.Center
	label.TextWrapped = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = opts.size or Theme.TEXT_BODY
	limit.MinTextSize = 8
	limit.Parent = label
	label.Parent = parent
	return label
end

-- Square-ish wood button with cream serif text and a thin gold edge. Use Activated (touch, mouse and gamepad).
function Theme.button(parent: Instance, text: string, size: number?): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = true
	button.BackgroundColor3 = Theme.WOOD
	button.BackgroundTransparency = 0
	button.BorderSizePixel = 0
	button.FontFace = Theme.TITLE_FONT
	button.Text = text
	button.TextColor3 = Theme.PARCHMENT
	button.TextSize = size or Theme.TEXT_BODY
	button.TextStrokeColor3 = Theme.SHADOW
	button.TextStrokeTransparency = 0.7
	Theme.corner(button)
	Theme.stroke(button, Theme.GOLD, 1, 0.35)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size or Theme.TEXT_BODY
	limit.MinTextSize = 8
	limit.Parent = button
	button.Parent = parent
	button.Activated:Connect(function()
		Sounds.play("UiClick")
	end)
	return button
end

-- Touch screens: a 56 px button in the bottom row just left of Roblox's jump button (70 px on screens whose short
-- side is 500 or less, 120 px otherwise), clear of the top-right chips. Slot 0 sits next to the jump button.
function Theme.touchRowPosition(slot: number): UDim2
	local viewport = workspace.CurrentCamera.ViewportSize
	local jumpLeft = if math.min(viewport.X, viewport.Y) <= 500 then 95 else 170
	return UDim2.new(1, -(jumpLeft + 10 + slot * 64), 1, -20)
end

-- Panels (map, book, bag, settings) open one at a time: claiming one runs the close function of the one claimed before.
local closeOpenPanel: (() -> ())? = nil
function Theme.claimPanel(close: () -> ())
	local previous = closeOpenPanel
	closeOpenPanel = close
	if previous then
		previous()
	end
end

-- Greys a button out and makes it inert (e.g. "Soon").
function Theme.disable(button: TextButton)
	button.Active = false
	button.AutoButtonColor = false
	button.TextTransparency = 0.55
end

return Theme
