--!strict
-- Spread 1 of the tome: the contents page (Continue, New Journey, Settings, Credits / Help) and the ink plate. The
-- right page also holds the New Journey warning and the credits, so nothing ever opens over the book.
local Players = game:GetService("Players")

local Icons = require(script.Parent.Parent.Parent.Icons)
local MapArt = require(script.Parent.Parent.Parent.MapArt)
local Page = require(script.Parent.Page)
local Plate = require(script.Parent.Plate)
local SettingsPanel = require(script.Parent.Parent.SettingsPanel)
local Theme = require(script.Parent.Parent.Parent.Theme)

local HELP = table.concat({
	"<b>Find your way</b>",
	"The Waystones carry you between places you have already found. The guide and the map show where the story goes next.",
	"",
	"<b>Your bloodline</b>",
	"Each of the six bloodlines gives a small passive. Roll it here or at the Bloodline Shrine in town. A locked bloodline can never be rolled over.",
	"",
	"<b>Credits</b>",
	"Aevrathos: The Unwritten Era, by jackon-jn and omivie.",
	`{Icons.CREDIT}. Hair and faces by Roblox. Sound effects from the Creator Store.`,
}, "\n")

return function(left: Frame, right: Frame, ctx: Page.Context)
	local player = Players.LocalPlayer
	local compact = ctx.compact
	local seen = player:GetAttribute("IntroSeen") == true

	Page.list(left, if compact then 2 else 10, Enum.VerticalAlignment.Center)
	local title = Page.text(
		left,
		"AEVRATHOS",
		if compact then 34 else 72,
		{ size = 64, title = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center }
	)
	title.LayoutOrder = 1
	if not compact then
		Page.text(left, "The Unwritten Era", 28, { size = 22, title = true, alignX = Enum.TextXAlignment.Center }).LayoutOrder =
			2
		local rule = Page.box(left, "Rule", UDim2.new(1, 0, 0, 36))
		rule.LayoutOrder = 3
		MapArt.divider(rule, 220).Position = UDim2.fromScale(0.5, 0.5)
	end

	local plate: Frame? = nil
	local function showPlate()
		right:ClearAllChildren()
		plate = Plate(right, if compact then 24 else 40)
	end

	local function showText(heading: string, body: string): Frame
		right:ClearAllChildren()
		plate = nil
		local head = Page.text(
			right,
			heading,
			if compact then 26 else 44,
			{ size = 32, title = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center }
		)
		local scroll = Instance.new("ScrollingFrame")
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.Position = UDim2.fromOffset(0, head.Size.Y.Offset + 4)
		scroll.Size = UDim2.new(1, 0, 1, -(head.Size.Y.Offset + 4 + Page.ROW + 6))
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.CanvasSize = UDim2.new()
		scroll.ScrollBarThickness = 5
		scroll.ScrollBarImageColor3 = Theme.INK_MUTED
		scroll.Parent = right
		local text = Theme.label(
			scroll,
			body,
			{ size = if compact then Theme.TEXT_SMALL else 18, alignY = Enum.TextYAlignment.Top }
		)
		text.RichText = true
		text.AutomaticSize = Enum.AutomaticSize.Y
		text.Position = UDim2.fromOffset(14, 0)
		text.Size = UDim2.new(1, -32, 0, 0) -- clear of the page edge and the scroll bar
		local row = Page.box(right, "Row", UDim2.new(1, 0, 0, Page.ROW))
		row.AnchorPoint = Vector2.new(0, 1)
		row.Position = UDim2.fromScale(0, 1)
		return row
	end

	-- Everything below needs to know whether there is a save to continue.
	if not ctx.state.loaded then
		Page.text(
			left,
			"Opening your page...",
			40,
			{ size = 20, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center }
		).LayoutOrder =
			4
		showPlate()
		return
	end

	local order = 4
	local function entry(text: string, onPress: () -> ()): TextButton
		local button = Page.entry(left, text, if compact then Page.ROW else 58, if compact then 22 else 32)
		button.LayoutOrder = order
		order += 1
		button.Activated:Connect(onPress)
		return button
	end

	local first: TextButton
	if seen then
		first = entry("Continue", function()
			if not plate then
				showPlate()
			end
			ctx.enter(plate :: Frame)
		end)
	end
	local fresh: TextButton
	fresh = entry("New Journey", function()
		if not seen then
			ctx.turn("Hero", false)
			return
		end
		local row = showText(
			"Begin a new journey?",
			"You will choose a new look and may roll your bloodline again.\n\nYour gold, items, story and island stay as they are. Your bloodline changes only if you roll it."
		)
		local keep = Theme.button(row, "Not now", 18)
		keep.Size = UDim2.new(0.42, -4, 1, 0)
		keep.Activated:Connect(function()
			showPlate()
			Page.focus(fresh)
		end)
		local go = Theme.button(row, "New journey", 18)
		go.Position = UDim2.new(0.42, 4, 0, 0)
		go.Size = UDim2.new(0.58, -4, 1, 0)
		Page.setPrimary(go, true)
		go.Activated:Connect(function()
			ctx.turn("Hero", false)
		end)
		Page.focus(keep)
	end)
	if not seen then
		first = fresh
	end
	entry("Settings", function()
		SettingsPanel.toggle()
	end)
	local help: TextButton
	help = entry("Credits / Help", function()
		local row = showText("Credits and help", HELP)
		local close = Theme.button(row, "Close", 18)
		close.Size = UDim2.fromScale(1, 1)
		close.Activated:Connect(function()
			showPlate()
			Page.focus(help)
		end)
		Page.focus(close)
	end)
	showPlate()
	Page.focus(first)
end
