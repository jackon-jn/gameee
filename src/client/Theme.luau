--!strict
-- UI tokens (colours, fonts, sizes) and small builders every client screen is made from.
local Players = game:GetService("Players")

local Sounds = require(script.Parent.Sounds)

local Theme = {}

Theme.INK = Color3.fromRGB(14, 16, 22)
Theme.INK_ALPHA = 0.25 -- BackgroundTransparency of a panel
Theme.PARCHMENT = Color3.fromRGB(232, 222, 196)
Theme.GOLD = Color3.fromRGB(201, 164, 92)
Theme.EMBER = Color3.fromRGB(224, 106, 60)
Theme.TEXT = Color3.fromRGB(240, 235, 222)
Theme.MUTED = Color3.fromRGB(160, 156, 146)
Theme.SHADOW = Color3.fromRGB(0, 0, 0)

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
function Theme.stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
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

-- Dark translucent ink panel with a thin gold edge.
function Theme.panel(parent: Instance, name: string?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name or "Panel"
	frame.BackgroundColor3 = Theme.INK
	frame.BackgroundTransparency = Theme.INK_ALPHA
	frame.BorderSizePixel = 0
	Theme.corner(frame)
	Theme.stroke(frame, Theme.GOLD, 1, 0.45)
	frame.Parent = parent
	return frame
end

export type LabelOptions = {
	size: number?,
	color: Color3?,
	title: boolean?,
	bold: boolean?,
	alignX: Enum.TextXAlignment?,
	alignY: Enum.TextYAlignment?,
}

-- Light text with a soft dark shadow (a faint text stroke). Text scales down on small screens.
function Theme.label(parent: Instance, text: string, options: LabelOptions?): TextLabel
	local opts: LabelOptions = options or {}
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = text
	label.FontFace = if opts.title then Theme.TITLE_FONT elseif opts.bold then Theme.BODY_BOLD_FONT else Theme.BODY_FONT
	label.TextColor3 = opts.color or Theme.TEXT
	label.TextSize = opts.size or Theme.TEXT_BODY
	label.TextStrokeColor3 = Theme.SHADOW
	label.TextStrokeTransparency = 0.65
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

-- Square-ish button with a thin gold edge. Use Activated (touch, mouse and gamepad).
function Theme.button(parent: Instance, text: string, size: number?): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = true
	button.BackgroundColor3 = Theme.INK
	button.BackgroundTransparency = 0.1
	button.BorderSizePixel = 0
	button.FontFace = Theme.TITLE_FONT
	button.Text = text
	button.TextColor3 = Theme.PARCHMENT
	button.TextSize = size or Theme.TEXT_BODY
	button.TextStrokeColor3 = Theme.SHADOW
	button.TextStrokeTransparency = 0.7
	Theme.corner(button)
	Theme.stroke(button, Theme.GOLD, 1, 0.1)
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

-- Full-screen panels (map, book) open one at a time: claiming one runs the close function of the one claimed before.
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
