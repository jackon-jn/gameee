--!strict
-- Spread 2 of the tome: the hero. Left: Appearance and Bloodline tabs over Back / Begin Journey. Right: the live
-- portrait, which becomes the way into the world. A changed look is sent once, when the journey begins.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BloodlineTab = require(script.Parent.BloodlineTab)
local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Looks = require(ReplicatedStorage.Shared.Looks)
local Net = require(ReplicatedStorage.Shared.Net)
local Page = require(script.Parent.Page)
local Portrait = require(script.Parent.Portrait)
local Theme = require(script.Parent.Parent.Parent.Theme)

local KIND_NAMES = { skin = "Skin", face = "Face", hair = "Hair", outfit = "Outfit" }
local COLUMNS = 4

local function buildAppearance(pane: Frame, ctx: Page.Context, onChange: () -> ())
	local compact = ctx.compact
	local state = ctx.state
	local tabHeight = if compact then Page.ROW else 50
	local tabs = Page.box(pane, "Kinds", UDim2.new(1, 0, 0, tabHeight))
	local grid = Page.box(pane, "Swatches", UDim2.new(1, 0, 1, -(tabHeight + (if compact then 4 else 52))))
	grid.Position = UDim2.fromOffset(0, tabHeight + (if compact then 4 else 12))
	local caption = Page.text(pane, "", 30, { size = 20, title = true, alignX = Enum.TextXAlignment.Center })
	caption.AnchorPoint = Vector2.new(0, 1)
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

	local buttons: { [string]: TextButton } = {}
	local function fill()
		grid:ClearAllChildren()
		for kind, button in buttons do
			Page.setPrimary(button, kind == state.kind)
		end
		local look: { [string]: string } = state.look :: any
		local options: { any } = (Looks :: any)[state.kind]
		local rows = 2
		local rims: { [string]: UIStroke } = {}
		local function mark()
			for id, rim in rims do
				local on = look[state.kind] == id
				rim.Color = if on then Theme.WAX else Theme.WOOD_DARK
				rim.Thickness = if on then 3 else 1
			end
			caption.Text = look[state.kind]
		end
		for i, option in options do
			local cell = Instance.new("ImageButton")
			cell.Name = option.id
			cell.AutoButtonColor = true
			cell.BackgroundColor3 = Theme.PAPER_SHADE
			cell.BorderSizePixel = 0
			cell.ScaleType = Enum.ScaleType.Fit
			local column, line = (i - 1) % COLUMNS, math.floor((i - 1) / COLUMNS)
			cell.Position = UDim2.new(column / COLUMNS, 3, line / rows, 3)
			cell.Size = UDim2.new(1 / COLUMNS, -6, 1 / rows, -6)
			Theme.corner(cell)
			rims[option.id] = Theme.stroke(cell, Theme.WOOD_DARK, 1, 0)
			if state.kind == "skin" then
				cell.BackgroundColor3 = option.color
			elseif state.kind == "face" then
				local skin = Looks.find("skin", look.skin)
				cell.BackgroundColor3 = if skin then skin.color else Theme.PAPER_SHADE
				cell.Image = option.image
			elseif state.kind == "hair" then
				if option.asset then
					cell.Image = `rbxthumb://type=Asset&id={option.asset}&w=150&h=150`
				else
					local none =
						Theme.label(cell, "None", { size = 18, title = true, alignX = Enum.TextXAlignment.Center })
					none.TextColor3 = Theme.INK_TEXT
					none.TextStrokeTransparency = 1
					none.Size = UDim2.fromScale(1, 1)
				end
			else
				cell.BackgroundColor3 = option.shirt
				local lower = Instance.new("Frame")
				lower.BackgroundColor3 = option.trousers
				lower.BorderSizePixel = 0
				lower.Position = UDim2.fromScale(0, 0.6)
				lower.Size = UDim2.fromScale(1, 0.4)
				lower.Parent = cell
				local belt = Instance.new("Frame")
				belt.BackgroundColor3 = option.trim
				belt.BorderSizePixel = 0
				belt.Position = UDim2.fromScale(0, 0.55)
				belt.Size = UDim2.fromScale(1, 0.1)
				belt.Parent = cell
			end
			cell.Parent = grid
			cell.Activated:Connect(function()
				look[state.kind] = option.id
				state.picks[state.kind] = option.id
				mark()
				onChange()
			end)
		end
		mark()
	end
	for i, kind in Looks.KINDS do
		local button = Theme.button(tabs, KIND_NAMES[kind], if compact then 16 else 20)
		button.Position = UDim2.new((i - 1) / #Looks.KINDS, 2, 0, 0)
		button.Size = UDim2.new(1 / #Looks.KINDS, -4, 1, 0)
		buttons[kind] = button
		button.Activated:Connect(function()
			state.kind = kind
			fill()
		end)
	end
	fill()
end

return function(left: Frame, right: Frame, ctx: Page.Context)
	local player = Players.LocalPlayer
	local state = ctx.state
	local rowHeight = if ctx.compact then Page.ROW else 54
	local gap = if ctx.compact then 4 else 14

	local portrait = Portrait.new(right)
	ctx.onClose(portrait.destroy)
	local function redraw(entry: Bloodlines.Bloodline?)
		portrait.show(state.look, if entry then entry.color else nil)
	end
	redraw(Bloodlines.get(player:GetAttribute("Bloodline")))

	local tabs = Page.box(left, "Tabs", UDim2.new(1, 0, 0, rowHeight))
	local body = Page.box(left, "Body", UDim2.new(1, 0, 1, -(rowHeight + gap) * 2))
	body.Position = UDim2.fromOffset(0, rowHeight + gap)
	local appearance = Page.box(body, "Appearance", UDim2.fromScale(1, 1))
	local blood = Page.box(body, "Bloodline", UDim2.fromScale(1, 1))
	buildAppearance(appearance, ctx, function()
		redraw(Bloodlines.get(player:GetAttribute("Bloodline")))
	end)
	local tab = BloodlineTab(blood, ctx, redraw)

	local buttons: { [string]: TextButton } = {}
	local function open(name: string)
		state.tab = name
		appearance.Visible = name == "Appearance"
		blood.Visible = name == "Bloodline"
		for key, button in buttons do
			Page.setPrimary(button, key == name)
		end
	end
	for i, name in { "Appearance", "Bloodline" } do
		local button = Theme.button(tabs, name, if ctx.compact then 18 else 24)
		button.Position = UDim2.new((i - 1) / 2, 2, 0, 0)
		button.Size = UDim2.new(0.5, -4, 1, 0)
		buttons[name] = button
		button.Activated:Connect(function()
			if not tab.busy() then
				open(name)
			end
		end)
	end
	open(state.tab)

	local row = Page.box(left, "Row", UDim2.new(1, 0, 0, rowHeight))
	row.AnchorPoint = Vector2.new(0, 1)
	row.Position = UDim2.fromScale(0, 1)
	local back = Theme.button(row, "Back", if ctx.compact then 18 else 22)
	back.Position = UDim2.fromOffset(2, 0)
	back.Size = UDim2.new(0.36, -4, 1, 0)
	back.Activated:Connect(function()
		if not tab.busy() then
			ctx.turn("Menu", true)
		end
	end)
	local begin = Theme.button(row, "Begin Journey", if ctx.compact then 18 else 24)
	begin.Name = "Begin"
	begin.Position = UDim2.new(0.36, 2, 0, 0)
	begin.Size = UDim2.new(0.64, -4, 1, 0)
	Page.setPrimary(begin, true)
	begin.Activated:Connect(function()
		if tab.busy() then
			return
		end
		-- "" = loaded without a bloodline. nil = the save never came; do not trap the player (the shrine rolls free too).
		if player:GetAttribute("Bloodline") == "" then
			open("Bloodline")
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
		ctx.enter(portrait.frame, portrait.push)
	end)
	Page.focus(buttons[state.tab])
end
