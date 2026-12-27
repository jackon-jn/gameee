--!strict
-- UI tokens (colours, fonts, sizes) and small builders every client screen is made from. The look (2026-12-24) is a
-- grimoire of dark glass: deep green see-through panels with one quiet edge, light serif text, bright gold kept for what
-- is selected, and one red wax seal to close a window. Only a window has a frame: two thin lines of old gold and a
-- diamond on each corner (Theme.ornaments). Rarity colours are not here: FishData.RARITIES is their one source. Paper
-- is for what is paper in the world (the held map and book, the intro's tome) and for dialogue, narrator lines and
-- readables (Theme.paper): those pages carry the "Paper" attribute, and Theme.label inks itself on them.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Icons = require(script.Parent.Icons)
local Sounds = require(script.Parent.Sounds)

local Theme = {}

Theme.INK = Color3.fromRGB(28, 21, 16) -- dark walnut: HUD discs and dark strips over the world
Theme.INK_ALPHA = 0.25 -- BackgroundTransparency of a dark strip
Theme.PARCHMENT = Color3.fromRGB(232, 222, 196)
Theme.GOLD = Color3.fromRGB(212, 175, 55)
Theme.EMBER = Color3.fromRGB(224, 106, 60) -- a warning; like every colour here, never without a word or a shape
Theme.HEALTH = Color3.fromRGB(220, 52, 66) -- the three gauges, all 3:1 or better on glass
Theme.STAMINA = Color3.fromRGB(232, 168, 56)
Theme.MANA = Color3.fromRGB(91, 155, 255)
Theme.TEXT = Color3.fromRGB(240, 235, 222)
Theme.MUTED = Color3.fromRGB(188, 184, 172) -- still 4.5:1 on glass with a white sky behind it
Theme.SHADOW = Color3.fromRGB(0, 0, 0)

Theme.GLASS = Color3.fromRGB(20, 32, 27) -- panels
Theme.GLASS_ALPHA = 0.18
Theme.GLASS_LIFT = Color3.fromRGB(36, 52, 45) -- what stands out on a panel: buttons, rows, cells, tabs
Theme.GAIN = Color3.fromRGB(126, 206, 110) -- a stat going up, on glass
Theme.LOSS = Color3.fromRGB(250, 158, 144) -- a stat going down, or a price out of reach, on glass
Theme.SEAL = "rbxassetid://137195540844694" -- the red wax seal

-- Paper, wood and ink: for the pages that stay paper and for props, never for a panel.
Theme.PAPER = Color3.fromRGB(240, 228, 198)
Theme.PAPER_ALPHA = 0 -- opaque: the world must not show through paper
Theme.PAPER_SHADE = Color3.fromRGB(222, 204, 166) -- the paper's lower edge, as a gradient
Theme.WOOD_DARK = Color3.fromRGB(64, 42, 26)
Theme.LEATHER = Color3.fromRGB(96, 58, 36)
Theme.INK_TEXT = Color3.fromRGB(56, 38, 24) -- text on paper
Theme.INK_MUTED = Color3.fromRGB(118, 92, 66)
-- The HUD's small buttons, bars and dividers: the same glass, with its line icons in pale gold. Older names, kept
-- because many screens use them.
Theme.BROWN = Theme.GLASS
Theme.BROWN_ALPHA = Theme.GLASS_ALPHA
Theme.TAN = Color3.fromRGB(190, 158, 72)
Theme.TAN_LIGHT = Color3.fromRGB(236, 220, 176)
Theme.INK_GOLD = Color3.fromRGB(114, 78, 22) -- gold that still reads on paper
Theme.WAX = Color3.fromRGB(152, 36, 30)
Theme.INK_GAIN = Color3.fromRGB(52, 104, 44) -- on paper: a stat going up, a finished bar; WAX is a stat going down
Theme.CLOTH = Color3.fromRGB(40, 60, 50) -- deep green cloth: the tome's panels and its main buttons
Theme.TILE = Color3.fromRGB(242, 226, 190) -- a parchment tile on parchment
Theme.LINE = Color3.fromRGB(190, 142, 62) -- old gold: the thin lines around a tile and around a window

local titleFamily = Font.fromEnum(Enum.Font.Garamond).Family
local bodyFamily = Font.fromEnum(Enum.Font.Merriweather).Family
Theme.TITLE_FONT = Font.new(titleFamily, Enum.FontWeight.SemiBold)
Theme.BODY_FONT = Font.new(bodyFamily, Enum.FontWeight.Regular)
Theme.BODY_BOLD_FONT = Font.new(bodyFamily, Enum.FontWeight.Bold)

-- Five text sizes. A phone shows the same five: nothing under TEXT_CAPTION. Above TEXT_TITLE is a display number.
Theme.TEXT_CAPTION = 12
Theme.TEXT_SMALL = 14
Theme.TEXT_BODY = 16
Theme.TEXT_HEADING = 20
Theme.TEXT_TITLE = 26
Theme.SPACE = { xs = 4, s = 8, m = 12, l = 16, xl = 24 } -- px between and around things
Theme.EDGE = Color3.fromRGB(150, 170, 158) -- the quiet edge of glass; gold is for what is selected
Theme.EDGE_ALPHA = 0.7
Theme.SHADE_ALPHA = 0.35 -- the soft shade behind light text, in place of an outline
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
-- A second call on the same frame (a screen restyling its Theme.panel rim) changes the first stroke, the outer one.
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

-- A 1080p screen sits further from the eyes than a phone: spoken and narrated lines go one size up there.
function Theme.bigScreen(height: number, touch: boolean): boolean
	return not touch and height >= 900
end

-- A new size for a label made by Theme.label (its constraint would clamp TextSize alone).
function Theme.resize(label: TextLabel, size: number)
	label.TextSize = size
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = size
	end
end

-- Darkens a glass face towards its lower edge.
local function shadeDown(face: GuiObject)
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.7, 0.7, 0.7))
	shade.Rotation = 90
	shade.Parent = face
end

-- The helpers draw every text in one of the five sizes, so a screen that asks for 13 or 17 px still looks like the rest.
local function textSize(size: number?): number
	local asked = size or Theme.TEXT_BODY
	if asked > 30 then
		return asked
	elseif asked <= 12 then
		return Theme.TEXT_CAPTION
	elseif asked <= 14 then
		return Theme.TEXT_SMALL
	elseif asked <= 17 then
		return Theme.TEXT_BODY
	elseif asked <= 22 then
		return Theme.TEXT_HEADING
	end
	return Theme.TEXT_TITLE
end
Theme.textSize = textSize -- for text that is not made by Theme.label

-- A blurred dark shade that follows the letters, and fades with them.
local function softShade(text: TextLabel)
	local shade = Instance.new("UIShadow")
	shade.Name = "Shade"
	shade.Mode = Enum.ApplyShadowMode.Text
	shade.Color = Theme.SHADOW
	shade.BlurRadius = UDim.new(0, 3)
	shade.Offset = UDim2.fromOffset(0, 1)
	shade.Transparency = Theme.SHADE_ALPHA
	shade.Parent = text
	text:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		shade.Transparency = 1 - (1 - Theme.SHADE_ALPHA) * (1 - text.TextTransparency)
	end)
end

-- Dark glass panel with one quiet edge.
function Theme.panel(parent: Instance, name: string?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name or "Panel"
	frame.BackgroundColor3 = Theme.GLASS
	frame.BackgroundTransparency = Theme.GLASS_ALPHA
	frame.BorderSizePixel = 0
	Theme.corner(frame)
	Theme.stroke(frame, Theme.EDGE, 1, Theme.EDGE_ALPHA)
	shadeDown(frame)
	frame.Parent = parent
	return frame
end

-- A sheet of cream paper: dialogue, narrator lines and readables. Theme.label inks itself on it.
function Theme.paper(parent: Instance, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient gives the colour
	frame.BackgroundTransparency = Theme.PAPER_ALPHA
	frame.BorderSizePixel = 0
	frame:SetAttribute("Paper", true)
	Theme.corner(frame)
	local tone = Instance.new("UIGradient")
	tone.Color = ColorSequence.new(Theme.PAPER, Theme.PAPER_SHADE)
	tone.Rotation = 90
	tone.Parent = frame
	frame.Parent = parent
	return frame
end

-- A small gold diamond centred on a point of the parent's edge (scale). Not for a parent with a UIPadding or a list layout.
function Theme.gem(parent: GuiObject, x: number, y: number, size: number)
	local gem = Instance.new("Frame")
	gem.Name = "Gem"
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Position = UDim2.fromScale(x, y)
	gem.Size = UDim2.fromOffset(size, size)
	gem.Rotation = 45
	gem.BackgroundColor3 = Theme.GOLD
	gem.BorderSizePixel = 0
	gem.ZIndex = 5
	gem.Parent = parent
end

-- A big window settles into place each time it opens, unless the player asked for less motion.
local function popsOpen(window: GuiObject)
	if window:FindFirstChildOfClass("UIScale") then
		return
	end
	local scale = Instance.new("UIScale")
	scale.Parent = window
	local function pop()
		if window.Visible and not GuiService.ReducedMotionEnabled then
			scale.Scale = 0.96
			TweenService:Create(scale, Theme.MOTION.quick, { Scale = 1 }):Play()
		end
	end
	window:GetPropertyChangedSignal("Visible"):Connect(pop)
	local gui = window:FindFirstAncestorOfClass("ScreenGui")
	if gui then
		local shown = gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if gui.Enabled then
				pop()
			end
		end)
		window.Destroying:Once(function() -- the gui outlives windows that are rebuilt on every open
			shown:Disconnect()
		end)
	end
	pop()
end

-- Two thin lines of old gold around a window or a sheet beside it. The first is the window's own edge.
function Theme.goldLines(window: GuiObject)
	Theme.stroke(window, Theme.LINE, 1, 0.2)
	local inner = Instance.new("UIStroke")
	inner.Name = "InnerLine"
	inner.Color = Theme.LINE
	inner.Transparency = 0.6
	inner.BorderOffset = UDim.new(0, -4)
	inner.Parent = window
end

-- A big window: gold lines, a diamond on each corner, and it settles into place as it opens.
function Theme.ornaments(window: GuiObject)
	popsOpen(window)
	Theme.goldLines(window)
	for _, at in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		Theme.gem(window, at.X, at.Y, 8)
	end
end

-- One motion language for the HUD, the map and the Bag.
Theme.MOTION = {
	quick = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), -- hover, a bar's fill
	settle = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), -- a piece moving into place
	fade = TweenInfo.new(0.35), -- a piece coming up or going away
	drain = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), -- the pale part of a lost bar
}

-- Whether the pointer or the selection is still on a button that has something to press and can be seen. A window closed
-- by a key sends its buttons no MouseLeave, so a lit button asks this itself.
local function hovered(button: GuiButton): boolean
	if
		not button.Active
		or not button.Selectable
		or (button.GuiState == Enum.GuiState.Idle and GuiService.SelectedObject ~= button)
	then
		return false
	end
	local node: Instance? = button
	while node and node ~= game do
		if (node:IsA("GuiObject") and not node.Visible) or (node:IsA("LayerCollector") and not node.Enabled) then
			return false
		end
		node = node.Parent
	end
	return node == game
end

-- A faint gold glow and a rustle of paper while the pointer or a gamepad's selection rests on a button, and a short
-- flash of the same glow when it is pressed. The glow is a shadow of its own, so a screen can still restyle the button's
-- stroke. A finger does not hover: it only gets the flash. A button that is not `Selectable` (an empty Bag cell, a tab
-- that is off) has nothing to press and stays dark and silent.
local lastRustle = 0
function Theme.hover(button: GuiButton)
	local glow: UIShadow? = nil
	local lit = false
	local function makeGlow(): UIShadow
		local shadow = Instance.new("UIShadow")
		shadow.Name = "Glow"
		shadow.Color = Theme.GOLD
		shadow.BlurRadius = UDim.new(0, 10)
		shadow.ShowBehindParent = false
		shadow.Transparency = 1
		shadow.Parent = button
		glow = shadow
		return shadow
	end
	local function show(on: boolean)
		if
			on
			and (
				not button.Active
				or not button.Selectable
				or UserInputService.PreferredInput == Enum.PreferredInput.Touch
			)
		then
			return
		end
		if not on and not glow then
			return
		end
		lit = on
		local shadow = glow or makeGlow()
		TweenService:Create(shadow, Theme.MOTION.quick, { Transparency = if on then 0.45 else 1 }):Play()
		if on and os.clock() - lastRustle > 0.08 then
			lastRustle = os.clock()
			Sounds.play("PaperRustle", nil, 0.12)
		end
	end
	local function enter()
		show(true)
		while lit do
			task.wait(0.2)
			if lit and not hovered(button) then
				show(false)
				if button.Interactable then -- the engine keeps the darker Hover face too, until it is reset
					button.Interactable = false
					button.Interactable = true
				end
			end
		end
	end
	local function leave()
		show(false)
	end
	button.MouseEnter:Connect(enter)
	button.SelectionGained:Connect(enter)
	button.MouseLeave:Connect(leave)
	button.SelectionLost:Connect(leave)
	button.Activated:Connect(function()
		if not button.Selectable then
			return
		end
		local shadow = glow or makeGlow()
		shadow.Transparency = 0.1
		TweenService:Create(shadow, Theme.MOTION.settle, { Transparency = if lit then 0.45 else 1 }):Play()
	end)
end

-- An empty square of dark glass with a fine inner line: a hotbar slot.
function Theme.slot(parent: Instance, name: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.BackgroundColor3 = Theme.GLASS
	button.BackgroundTransparency = Theme.GLASS_ALPHA
	button.BorderSizePixel = 0
	Theme.corner(button, 6)
	Theme.stroke(button, Theme.EDGE, 1, Theme.EDGE_ALPHA - 0.2)
	shadeDown(button)
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -6, 1, -6)
	inner.BackgroundTransparency = 1
	Theme.corner(inner)
	Theme.stroke(inner, Theme.EDGE, 1, 0.85)
	inner.Parent = button
	Theme.hover(button)
	button.Parent = parent
	return button
end

-- Gives a frame the HUD's glass face and quiet edge.
function Theme.brown(frame: GuiObject)
	frame.BackgroundColor3 = Theme.BROWN
	frame.BackgroundTransparency = Theme.BROWN_ALPHA
	frame.BorderSizePixel = 0
	Theme.stroke(frame, Theme.EDGE, 1, Theme.EDGE_ALPHA)
end

-- A glass strip with a gold bar down its left edge and no border, for the quest cards on the HUD.
function Theme.strip(parent: Instance, name: string): Frame
	local strip = Instance.new("Frame")
	strip.Name = name
	strip.BackgroundColor3 = Theme.GLASS
	strip.BackgroundTransparency = Theme.GLASS_ALPHA
	strip.BorderSizePixel = 0
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BackgroundColor3 = Theme.GOLD
	bar.BorderSizePixel = 0
	bar.Size = UDim2.new(0, 3, 1, 0)
	bar.Parent = strip
	strip.Parent = parent
	return strip
end

-- True when `parent` sits on a page marked "Paper" with no opaque frame of another colour in between.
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

-- On paper: the ink colour for a light theme colour (text, muted, gold); any other colour is kept.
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

-- Light text with a soft dark shade behind the letters; on a page marked "Paper", dark ink with no shadow (light
-- theme colours turn into their ink, Theme.ink). The size is rounded to one of the five.
function Theme.label(parent: Instance, text: string, options: LabelOptions?): TextLabel
	local opts: LabelOptions = options or {}
	local paper = onPaper(parent)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = text
	label.FontFace = if opts.title then Theme.TITLE_FONT elseif opts.bold then Theme.BODY_BOLD_FONT else Theme.BODY_FONT
	local color = opts.color or Theme.TEXT
	label.TextColor3 = if paper then Theme.ink(color) else color
	label.TextSize = textSize(opts.size)
	label.TextStrokeColor3 = Theme.SHADOW
	label.TextStrokeTransparency = 1 -- no outline; a screen over the bright world may still turn one on
	label.TextXAlignment = opts.alignX or Enum.TextXAlignment.Left
	label.TextYAlignment = opts.alignY or Enum.TextYAlignment.Center
	label.TextWrapped = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = textSize(opts.size)
	limit.MinTextSize = Theme.TEXT_CAPTION
	limit.Parent = label
	local ink = label.TextColor3
	if not paper and ink.R + ink.G + ink.B > 1 then -- dark text on a chip would only get a dirty halo
		softShade(label)
	end
	label.Parent = parent
	return label
end

-- Square-ish dark button with cream serif text and a quiet edge. Use Activated (touch, mouse and gamepad).
function Theme.button(parent: Instance, text: string, size: number?): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = true
	button.BackgroundColor3 = Theme.GLASS_LIFT
	button.BackgroundTransparency = 0
	button.BorderSizePixel = 0
	button.FontFace = Theme.TITLE_FONT
	button.Text = text
	button.TextColor3 = Theme.PARCHMENT
	button.TextSize = textSize(size)
	button.TextStrokeColor3 = Theme.SHADOW
	button.TextStrokeTransparency = 1
	Theme.corner(button)
	Theme.stroke(button, Theme.EDGE, 1, Theme.EDGE_ALPHA - 0.2)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = textSize(size)
	limit.MinTextSize = Theme.TEXT_CAPTION
	limit.Parent = button
	Theme.hover(button)
	button.Parent = parent
	button.Activated:Connect(function()
		Sounds.play("UiClick")
	end)
	return button
end

-- A tab of an underline row: plain text, with a gold line under the open one (`Theme.openTab`) and a faint one under
-- the pointer. On paper: ink text and an ink-gold line.
function Theme.tab(parent: Instance, text: string, size: number?): TextButton
	local paper = onPaper(parent)
	local button = Instance.new("TextButton")
	button.Name = `Tab{text}`
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.FontFace = Theme.TITLE_FONT
	button.Text = text
	button.TextColor3 = if paper then Theme.INK_TEXT else Theme.PARCHMENT
	button.TextSize = textSize(size)
	button.Parent = parent
	local line = Instance.new("Frame")
	line.Name = "Underline"
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.fromScale(0.5, 1)
	line.Size = UDim2.new(1, -8, 0, 2)
	line.BackgroundColor3 = if paper then Theme.INK_GOLD else Theme.GOLD
	line.BackgroundTransparency = 1
	line.BorderSizePixel = 0
	line.Parent = button
	local function hover(on: boolean)
		if line.BackgroundTransparency ~= 0 then -- the open tab stays as it is
			line.BackgroundTransparency = if on then 0.6 else 1
		end
	end
	button.MouseEnter:Connect(function()
		hover(true)
	end)
	button.SelectionGained:Connect(function()
		hover(true)
	end)
	button.MouseLeave:Connect(function()
		hover(false)
	end)
	button.SelectionLost:Connect(function()
		hover(false)
	end)
	button.Activated:Connect(function()
		Sounds.play("UiClick")
	end)
	return button
end

function Theme.openTab(button: TextButton, open: boolean)
	local line = button:FindFirstChild("Underline") :: Frame
	-- gold letters are too pale to read on paper: there the line alone shows the open tab
	button.TextColor3 = if onPaper(button) then Theme.INK_TEXT elseif open then Theme.GOLD else Theme.PARCHMENT
	line.BackgroundTransparency = if open then 0 else 1
end

-- The red wax seal with an X that closes a window: in its top-right corner, 44 px (a thumb's width) unless told otherwise.
function Theme.sealButton(parent: Instance, size: number?): ImageButton
	local side = size or 44
	local seal = Instance.new("ImageButton")
	seal.Name = "Close"
	seal.AnchorPoint = Vector2.new(1, 0)
	seal.Position = UDim2.new(1, -4, 0, 4)
	seal.Size = UDim2.fromOffset(side, side)
	seal.BackgroundTransparency = 1
	seal.Image = Theme.SEAL
	seal.ZIndex = 5
	Theme.corner(seal, side // 2) -- so the hover glow is round
	local mark = Theme.label(
		seal,
		"X",
		{ title = true, size = side // 2.4, color = Color3.fromRGB(250, 222, 196), alignX = Enum.TextXAlignment.Center }
	)
	mark.Size = UDim2.fromScale(1, 1)
	Theme.hover(seal)
	seal.Parent = parent
	seal.Activated:Connect(function()
		Sounds.play("UiClick")
	end)
	return seal
end

-- A button of the touch row: a glass square with a line icon (Icons.hud). Place it with Theme.touchRowPosition.
function Theme.touchButton(parent: Instance, name: string, icon: string): TextButton
	local button = Theme.button(parent, "")
	button.Name = name
	button.AnchorPoint = Vector2.new(1, 1)
	button.Size = UDim2.fromOffset(56, 56)
	button.BackgroundColor3 = Theme.BROWN
	button.BackgroundTransparency = Theme.BROWN_ALPHA
	Icons.hud(button, icon, Theme.TAN_LIGHT).Size = UDim2.fromScale(0.62, 0.62)
	return button
end

-- Touch screens: a 56 px button in the bottom row just left of Roblox's jump button (70 px on screens whose short
-- side is 500 or less, 120 px otherwise). Only movement stays in this row, so the callers' slot numbers 4 to 7 (dash
-- and board, surf, mount) are places 0 to 3; place 0 sits next to the jump button.
function Theme.touchRowPosition(slot: number): UDim2
	local viewport = workspace.CurrentCamera.ViewportSize
	local jumpLeft = if math.min(viewport.X, viewport.Y) <= 500 then 95 else 170
	return UDim2.new(1, -(jumpLeft + 10 + (if slot >= 4 then slot - 4 else slot) * 64), 1, -20)
end

-- Room for the rows' borders in a scrolling list: a ScrollingFrame cuts what sits on its edge.
function Theme.rowInset(list: ScrollingFrame)
	local edge = Instance.new("UIPadding")
	edge.PaddingTop, edge.PaddingBottom, edge.PaddingLeft = UDim.new(0, 2), UDim.new(0, 2), UDim.new(0, 2)
	edge.Parent = list
end

-- A window's scrolling list, as long as its rows.
function Theme.rowList(parent: Instance, position: UDim2, size: UDim2): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = "Rows"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = position
	list.Size = size
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = Theme.GOLD
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, Theme.SPACE.s)
	layout.Parent = list
	Theme.rowInset(list)
	list.Parent = parent
	return list
end

-- One raised strip of such a list, clear of its scroll bar.
function Theme.row(list: Instance, order: number, height: number): Frame
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -6, 0, height)
	row.BackgroundColor3 = Theme.GLASS_LIFT
	row.BackgroundTransparency = 0.35
	row.BorderSizePixel = 0
	Theme.corner(row)
	Theme.stroke(row, Theme.EDGE, 1, Theme.EDGE_ALPHA)
	row.Parent = list
	return row
end

-- Panels (map, book, bag, settings, every window) open one at a time: claiming one runs the close function of the one claimed before.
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
