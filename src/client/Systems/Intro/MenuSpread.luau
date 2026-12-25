--!strict
-- Spread 1 of the tome: the contents page (Continue, New Journey, Settings, Credits / Help) and the ink plate. The
-- right page also holds the New Journey warning and the credits, so nothing ever opens over the book.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Icons = require(script.Parent.Parent.Parent.Icons)
local Looks = require(ReplicatedStorage.Shared.Looks)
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

	local center = Enum.TextXAlignment.Center
	Page.list(left, if compact then 0 else 4, Enum.VerticalAlignment.Center)
	if not compact then -- on a phone it would lie on the page's printed frame
		Page.text(left, "AEVRATHOS", 20, { size = 15, title = true, color = Theme.MUTED, alignX = center })
	end
	Page.text(
		left,
		"Main Menu",
		if compact then 34 else 52,
		{ size = if compact then 30 else 44, title = true, alignX = center }
	)
	local under = Page.text(
		left,
		"The Unwritten Era",
		if compact then 18 else 26,
		{ size = if compact then 15 else 19, title = true, color = Theme.MUTED, alignX = center }
	)
	under.FontFace = Page.ITALIC
	Page.rule(left, 180)
	Page.box(left, "Space", UDim2.fromOffset(0, if compact then 6 else 14))

	local plate: Frame
	local function showPlate(inked: boolean?)
		right:ClearAllChildren()
		plate = Plate(right, compact, inked)
	end
	-- Turns back from the warning or the credits to the picture; `from` is the button that opened them.
	local function turnBack(from: TextButton)
		ctx.flip(true, function()
			showPlate(true)
			Page.focus(from)
		end)
	end

	local function showText(heading: string, body: string): Frame
		right:ClearAllChildren()
		local head = Page.text(right, heading, if compact then 26 else 44, { size = 32, title = true, alignX = center })
		local scroll = Instance.new("ScrollingFrame")
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.Position = UDim2.fromOffset(0, head.Size.Y.Offset + 4)
		scroll.Size = UDim2.new(1, 0, 1, -(head.Size.Y.Offset + 4 + Page.ROW + 20))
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
		-- Narrower than the page and a little up, so the ivy in the corner does not cover a button.
		local row = Page.box(right, "Row", UDim2.new(0.76, 0, 0, Page.ROW + 3)) -- its buttons are 3 px less
		row.AnchorPoint = Vector2.new(0.5, 1)
		row.Position = UDim2.new(0.5, 0, 1, -14)
		return row
	end

	-- Everything below needs to know whether there is a save to continue.
	if not ctx.state.loaded then
		Page.text(left, "Opening your page...", 40, { size = 20, color = Theme.MUTED, alignX = center })
		showPlate()
		return
	end

	local function entry(text: string, onPress: () -> ()): TextButton
		local button = Page.entry(left, text, if compact then Page.ROW else 52, if compact then 22 else 28)
		button.Activated:Connect(onPress)
		return button
	end
	-- The way on: larger than the rest.
	local function primary(text: string, onPress: () -> ()): TextButton
		local button = Page.primary(left, text, if compact then 24 else 32)
		button.Size = UDim2.new(0.8, 0, 0, if compact then 52 else 68)
		button.Activated:Connect(onPress)
		return button
	end

	local first: TextButton
	if seen then
		first = primary("Continue", function()
			ctx.enter(function()
				if plate.Parent ~= right then
					showPlate() -- the credits or the warning is open: the picture comes back first
				end
				return plate
			end, first)
		end)
		-- A quiet line under it: who is waiting.
		local parts: { string } = {}
		local name = Looks.fullName(Page.look({}))
		if name ~= "" then
			table.insert(parts, name)
		end
		local blood = Bloodlines.get(player:GetAttribute("Bloodline"))
		if blood then
			table.insert(parts, blood.name)
		end
		if #parts > 0 then
			local line = Page.text(
				left,
				table.concat(parts, ", "),
				if compact then 18 else 24,
				{ size = 17, color = Theme.MUTED, alignX = center }
			)
			line.FontFace = Page.ITALIC
		end
	end
	local fresh: TextButton
	local function journey(text: string, press: () -> ()): TextButton
		return if seen then entry(text, press) else primary(text, press)
	end
	fresh = journey("New Journey", function()
		if not seen then
			ctx.hero()
			return
		end
		ctx.flip(false, function()
			local row = showText(
				"Begin a new journey?",
				"You will choose a new look and may roll your bloodline again.\n\nYour gold, items, story and island stay as they are. Your bloodline changes only if you roll it."
			)
			local keep = Page.button(row, "Not now", 18)
			keep.Position = UDim2.fromOffset(3, 1)
			keep.Size = UDim2.new(0.42, -9, 1, -3)
			keep.Activated:Connect(function()
				turnBack(fresh)
			end)
			local go = Page.button(row, "New journey", 18)
			go.Position = UDim2.new(0.42, 3, 0, 1)
			go.Size = UDim2.new(0.58, -6, 1, -3)
			Page.setPrimary(go, true)
			go.Activated:Connect(function()
				ctx.hero()
			end)
			Page.focus(keep)
		end)
	end)
	if not seen then
		first = fresh
	end
	entry("Settings", function()
		SettingsPanel.toggle()
	end)
	local help: TextButton
	help = entry("Credits / Help", function()
		ctx.flip(false, function()
			local row = showText("Credits and help", HELP)
			local close = Page.button(row, "Close", 18)
			close.AnchorPoint = Vector2.new(0.5, 0)
			close.Position = UDim2.new(0.5, 0, 0, 1)
			close.Size = UDim2.new(0.5, 0, 1, -3)
			close.Activated:Connect(function()
				turnBack(help)
			end)
			Page.focus(close)
		end)
	end)
	if not compact then
		Page.rule(left, 140)
		local chapter =
			Page.text(left, "~ Chapter I ~", 34, { size = 15, title = true, color = Theme.MUTED, alignX = center })
		chapter.FontFace = Page.ITALIC
		chapter.TextYAlignment = Enum.TextYAlignment.Bottom
	end
	showPlate()
	Page.focus(first)
end
