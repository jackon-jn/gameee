--!strict
-- Spread 2 of the tome: the hero. Left: a row of picture tabs (four of looks, one for the bloodline). Right: the live
-- portrait, which becomes the way into the world. Begin Journey / Back sit under the tabs' content, on phones under the
-- portrait. A changed look is sent once, when the journey begins.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BloodlineTab = require(script.Parent.BloodlineTab)
local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Looks = require(ReplicatedStorage.Shared.Looks)
local Net = require(ReplicatedStorage.Shared.Net)
local Page = require(script.Parent.Page)
local Portrait = require(script.Parent.Portrait)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local KIND_NAMES = { skin = "Skin", face = "Face", hair = "Hair", outfit = "Outfit" }
local COLUMNS, ROWS = 4, 2

-- A round picture in the middle of a tile.
local function disc(parent: Instance, color: Color3, size: number): Frame
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = color
	dot.BorderSizePixel = 0
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromScale(size, size)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = dot
	dot.Parent = parent
	Theme.stroke(dot, TomeArt.MUTED, 1, 0.3)
	return dot
end

-- What an option looks like, drawn on its tile.
local function drawOption(tile: TextButton, kind: string, option: any, look: { [string]: string })
	if kind == "skin" then
		disc(tile, option.color, 0.64)
	elseif kind == "face" then
		local skin = Looks.find("skin", look.skin)
		TomeArt.picture(disc(tile, if skin then skin.color else TomeArt.PAPER, 0.8), option.image)
	elseif kind == "hair" then
		if option.asset then
			TomeArt.picture(tile, `rbxthumb://type=Asset&id={option.asset}&w=150&h=150`)
		else
			tile.Text = "None"
			tile.TextSize = 18
		end
	else
		local function piece(color: Color3, x: number, y: number, w: number, h: number)
			local frame = Instance.new("Frame")
			frame.BackgroundColor3 = color
			frame.BorderSizePixel = 0
			frame.Position = UDim2.fromScale(x, y)
			frame.Size = UDim2.fromScale(w, h)
			frame.Parent = tile
		end
		piece(option.trousers, 0.34, 0.58, 0.145, 0.32)
		piece(option.trousers, 0.515, 0.58, 0.145, 0.32)
		local shirt = TomeArt.sprite(tile, "outfit")
		shirt.ImageColor3 = option.shirt
		shirt.Position = UDim2.fromScale(0.14, 0.02)
		shirt.Size = UDim2.fromScale(0.72, 0.72)
		piece(option.trim, 0.34, 0.54, 0.32, 0.06)
	end
end

-- Returns the function that shows the options of `state.kind`.
local function buildAppearance(pane: Frame, ctx: Page.Context, onChange: () -> ()): () -> ()
	local compact = ctx.compact
	local state = ctx.state
	local still = GuiService.ReducedMotionEnabled
	local captionHeight = if compact then 0 else 30
	local grid = Page.box(pane, "Swatches", UDim2.new(if compact then 1 else 0.86, -8, 1, -captionHeight - 8))
	grid.AnchorPoint = Vector2.new(0.5, 0)
	grid.Position = UDim2.new(0.5, 0, 0, 4)
	local shape = Instance.new("UIAspectRatioConstraint")
	shape.AspectRatio = COLUMNS / ROWS
	shape.Parent = grid
	local caption = Page.text(
		pane,
		"",
		captionHeight,
		{ size = 18, title = true, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center }
	)
	caption.AnchorPoint = Vector2.new(0, 1)
	caption.FontFace = Page.ITALIC
	caption.Position = UDim2.fromScale(0, 1)
	caption.Visible = not compact

	-- Hair shows white until its texture arrives, so all of it starts loading with the page.
	task.spawn(function()
		local textures: { any } = {}
		for _, option in Looks.hair do
			if option.texture ~= "" then
				table.insert(textures, option.texture)
			end
		end
		ContentProvider:PreloadAsync(textures)
	end)

	return function()
		for _, old in grid:GetChildren() do
			if old:IsA("GuiObject") then
				old:Destroy()
			end
		end
		local kind = state.kind
		local look: { [string]: string } = state.look :: any
		local options: { any } = (Looks :: any)[kind]
		local tiles: { [string]: TextButton } = {}
		local function mark()
			for id, tile in tiles do
				Page.setPrimary(tile, look[kind] == id)
			end
			caption.Text = `{KIND_NAMES[kind]} · {look[kind]}`
		end
		for i, option in options do
			local tile = Page.tile(grid, option.id)
			tile.AnchorPoint = Vector2.new(0.5, 0.5)
			tile.Position =
				UDim2.fromScale(((i - 1) % COLUMNS + 0.5) / COLUMNS, (math.floor((i - 1) / COLUMNS) + 0.5) / ROWS)
			local size = UDim2.new(1 / COLUMNS, -8, 1 / ROWS, -8)
			tile.Size = size
			drawOption(tile, kind, option, look)
			tiles[option.id] = tile
			if not still then
				tile.Size = UDim2.fromScale(0.6 / COLUMNS, 0.6 / ROWS)
				TweenService:Create(
					tile,
					TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, (i - 1) * 0.02),
					{ Size = size }
				):Play()
			end
			tile.Activated:Connect(function()
				look[kind] = option.id
				state.picks[kind] = option.id
				mark()
				onChange()
			end)
		end
		mark()
	end
end

return function(left: Frame, right: Frame, ctx: Page.Context)
	local player = Players.LocalPlayer
	local state = ctx.state
	local compact = ctx.compact
	local tabSize = if compact then Page.ROW else 54
	local top = if compact then 2 else 62 -- where the tabs start
	local gap = if compact then 4 else 12
	local footer = if compact then Page.ROW else 86

	-- A phone's left page is too low for the bloodline tab and the footer together.
	local under = if compact then footer + gap else 0
	local portrait = Portrait.new(Page.box(right, "Picture", UDim2.new(1, 0, 1, -under)))
	ctx.onClose(portrait.destroy)
	local function redraw(entry: Bloodlines.Bloodline?)
		portrait.show(state.look, if entry then entry.color else nil)
	end
	redraw(Bloodlines.get(player:GetAttribute("Bloodline")))

	if not compact then
		Page.text(left, "Your Hero", 44, { size = 36, title = true, alignX = Enum.TextXAlignment.Center })
		local rule = Page.rule(left, 150)
		rule.AnchorPoint = Vector2.new(0.5, 0)
		rule.Position = UDim2.new(0.5, 0, 0, 45)
	end
	local body =
		Page.box(left, "Body", UDim2.new(1, 0, 1, -(top + tabSize + gap + (if compact then 0 else gap + footer))))
	body.Position = UDim2.fromOffset(0, top + tabSize + gap)
	local appearance = Page.box(body, "Appearance", UDim2.fromScale(1, 1))
	local blood = Page.box(body, "Bloodline", UDim2.fromScale(1, 1))
	local fill = buildAppearance(appearance, ctx, function()
		redraw(Bloodlines.get(player:GetAttribute("Bloodline")))
	end)
	local tab = BloodlineTab(blood, ctx, redraw)

	local tabs: { [string]: TextButton } = {}
	local function open(name: string) -- one of Looks.KINDS, or "blood"
		state.tab = if name == "blood" then "Bloodline" else "Appearance"
		if name ~= "blood" then
			state.kind = name
			fill()
		end
		appearance.Visible = name ~= "blood"
		blood.Visible = name == "blood"
		for key, tile in tabs do
			local on = key == name
			Page.setPrimary(tile, on);
			(tile:FindFirstChild(key) :: ImageLabel).ImageColor3 = if on then TomeArt.TEAL else Theme.INK_TEXT
		end
	end
	local names = table.clone(Looks.KINDS) :: { string }
	table.insert(names, "blood")
	for i, name in names do
		local tile = Page.tile(left, name)
		tile.AnchorPoint = Vector2.new(0.5, 0)
		tile.Position = UDim2.new(0.5, (i - (#names + 1) / 2) * (tabSize + 9), 0, top)
		tile.Size = UDim2.fromOffset(tabSize, tabSize)
		local icon = TomeArt.sprite(tile, name)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.72, 0.72)
		tabs[name] = tile
		tile.Activated:Connect(function()
			if not tab.busy() then
				open(name)
			end
		end)
	end
	local first = if state.tab == "Bloodline" then "blood" else state.kind
	open(first)

	local row = Page.box(if compact then right else left, "Row", UDim2.new(1, 0, 0, footer))
	row.AnchorPoint = Vector2.new(0, 1)
	row.Position = UDim2.fromScale(0, 1)
	local begin = Page.entry(
		row,
		"Begin Journey  ›",
		if compact then Page.ROW else 46,
		if compact then 21 else 27,
		TomeArt.TEAL
	)
	begin.Name = "Begin"
	local back = Page.entry(row, "‹  Back", if compact then Page.ROW else 40, 18, TomeArt.BACK)
	back.Name = "Back"
	if compact then
		back.Size = UDim2.fromScale(0.32, 1)
		begin.Position = UDim2.fromScale(0.32, 0)
		begin.Size = UDim2.fromScale(0.68, 1)
	else
		begin.Position = UDim2.fromScale(0.14, 0)
		back.Position = UDim2.new(0.3, 0, 0, 46)
		back.Size = UDim2.new(0.4, 0, 0, 40)
	end
	back.Activated:Connect(function()
		if not tab.busy() then
			ctx.turn("Menu", true)
		end
	end)
	begin.Activated:Connect(function()
		if tab.busy() then
			return
		end
		-- "" = loaded without a bloodline. nil = the save never came; do not trap the player (the shrine rolls free too).
		if player:GetAttribute("Bloodline") == "" then
			open("blood")
			tab.remind()
			return
		end
		if next(state.picks) then
			-- Spawned: a save that is still on its way gets the picks when it lands, and keeps the rest of its look.
			task.spawn(function()
				for _, kind in Looks.KINDS do
					while player:GetAttribute(`Look_{kind}`) == nil do
						player:GetAttributeChangedSignal(`Look_{kind}`):Wait()
					end
				end
				local look = Page.look(state.picks)
				Net.fireServer("Appearance.Set", look.skin, look.face, look.hair, look.outfit)
			end)
		end
		ctx.enter(portrait.frame, portrait.push, begin)
	end)
	Page.focus(tabs[first])
end
