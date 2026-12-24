--!strict
-- Step 4 of the hero panel, Finalize: first and last name from lists (arrows, a list, one dice for both), the full name
-- big, and a summary of the bloodline. Begin Journey is the panel's Next button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Looks = require(ReplicatedStorage.Shared.Looks)
local Page = require(script.Parent.Page)
local Picker = require(script.Parent.Picker)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local center = Enum.TextXAlignment.Center

-- The names of `kind` without the blank entry old saves have.
local function namesOf(kind: string): { Looks.Option }
	local options = {}
	for _, option in Looks.LISTS[kind] do
		if option.id ~= "" then
			table.insert(options, option)
		end
	end
	return options
end

return function(page: ScrollingFrame, ctx: Page.Context, stage: Picker.Stage, go: (step: number) -> ()): Picker.Step
	local player = Players.LocalPlayer
	local state = ctx.state
	local picker = Picker.new(ctx, stage)

	local preview = Page.text(page, "", if ctx.compact then 34 else 48, { size = 36, title = true, alignX = center })
	preview.LayoutOrder = 1
	Picker.fit(preview, 36)
	local function drawPreview()
		local full = Looks.fullName(state.look)
		preview.Text = if full ~= "" then full else "Choose a name"
	end

	local dice = Page.button(page, "Random name", 18)
	dice.LayoutOrder = 2
	dice.Size = UDim2.new(1, -6, 0, 44)
	Picker.fit(dice, 20)
	local function randomName(only: { string })
		local picks = {}
		for _, kind in only do
			local options = namesOf(kind)
			picks[kind] = options[math.random(#options)].id
		end
		picker.apply(picks)
		picker.sync()
	end
	dice.Activated:Connect(function()
		randomName({ "first", "last" })
	end)

	-- A box with the picked name between two arrows, over a scrolling list of all of them.
	local function nameBox(kind: string, caption: string, order: number)
		local options = namesOf(kind)
		local body = picker.section(page, caption, order)
		Page.list(body, 6)
		local row = Page.box(body, "Pick", UDim2.new(1, 0, 0, 44))
		row.LayoutOrder = 1
		local function turn(direction: number)
			local at = table.find(options, Looks.find(kind, (state.look :: any)[kind]))
				or (if direction > 0 then 0 else 1)
			picker.apply({ [kind] = options[(at + direction - 1) % #options + 1].id })
			picker.sync()
		end
		for i, arrow in { "‹", "›" } do
			local button = Page.button(row, arrow, 28)
			button.AnchorPoint = Vector2.new(i - 1, 0)
			button.Position = UDim2.fromScale(i - 1, 0)
			button.Size = UDim2.fromOffset(44, 44)
			Picker.fit(button, 28)
			button.Activated:Connect(function()
				turn(if i == 1 then -1 else 1)
			end)
		end
		local box = Page.box(row, "Name", UDim2.new(1, -100, 1, 0))
		box.BackgroundColor3 = TomeArt.TILE
		box.BackgroundTransparency = 0
		box.Position = UDim2.fromOffset(50, 0)
		box:SetAttribute("Paper", true)
		Theme.stroke(box, TomeArt.LINE, 1, 0)
		local shown = Page.text(box, "", 44, { size = 22, title = true, alignX = center })
		shown.Size = UDim2.fromScale(1, 1)
		Picker.fit(shown, 22)

		local list = Instance.new("ScrollingFrame")
		list.Name = "List"
		list.AutomaticCanvasSize = Enum.AutomaticSize.Y
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.CanvasSize = UDim2.new()
		list.LayoutOrder = 2
		list.ScrollBarImageColor3 = TomeArt.LINE
		list.ScrollBarThickness = 3
		list.ScrollingDirection = Enum.ScrollingDirection.Y
		list.Size = UDim2.new(1, 0, 0, if ctx.compact then 104 else 140)
		list.VerticalScrollBarInset = Enum.ScrollBarInset.Always
		list.Parent = body
		local grid = Instance.new("UIGridLayout")
		grid.CellPadding = UDim2.fromOffset(6, 6)
		grid.CellSize = UDim2.new(1 / 3, -6, 0, 44)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = list
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 4)
		pad.PaddingTop = UDim.new(0, 4)
		pad.Parent = list
		local buttons: { [string]: TextButton } = {}
		for i, option in options do
			local button = Page.button(list, option.name, 16)
			button.LayoutOrder = i
			Picker.fit(button, 16)
			button.Activated:Connect(function()
				picker.apply({ [kind] = option.id })
			end)
			buttons[option.id] = button
		end
		picker.watch({
			kind = kind,
			mark = function()
				local id = (state.look :: any)[kind]
				shown.Text = if buttons[id] then buttons[id].Text else "Choose"
				for key, button in buttons do
					Page.setPrimary(button, key == id)
				end
				drawPreview()
			end,
			centre = function()
				local at = table.find(options, Looks.find(kind, (state.look :: any)[kind])) or 1
				local y = (26 + (at - 1) // 3 * 50) * ctx.scale - list.AbsoluteSize.Y / 2 -- 44 high, 6 apart, 4 down
				list.CanvasPosition = Vector2.new(0, math.max(y, 0))
			end,
		})
	end
	nameBox("first", "First name", 3)
	nameBox("last", "Last name", 4)

	-- The bloodline in its rarity's ink, its passive and what it gives.
	local summary = Page.box(page, "Summary", UDim2.fromScale(1, 0))
	summary.AutomaticSize = Enum.AutomaticSize.Y
	summary.BackgroundColor3 = TomeArt.TILE
	summary.BackgroundTransparency = 0
	summary.LayoutOrder = 5
	summary:SetAttribute("Paper", true)
	Theme.stroke(summary, TomeArt.LINE, 1, 0)
	local pad = Instance.new("UIPadding")
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 8)
	pad.Parent = summary
	Page.list(summary, 4)
	local title = Page.text(summary, "", 30, { size = 26, title = true, alignX = center })
	local passive = Page.text(summary, "", 22, { size = 17, bold = true, alignX = center })
	local effect = Page.text(summary, "", 22, { size = 17, alignX = center })
	for i, label in { title, passive, effect } do
		label.LayoutOrder = i
	end
	Picker.fit(title, 26)
	Picker.fit(passive, 17)
	Picker.fit(effect, 17)
	local roll = Page.button(summary, "Roll bloodline", 18)
	roll.LayoutOrder = 4
	roll.Size = UDim2.new(1, 0, 0, 44)
	Picker.fit(roll, 20)
	roll.Activated:Connect(function()
		go(3)
	end)
	local function drawSummary()
		local entry = Bloodlines.get(player:GetAttribute("Bloodline"))
		title.Text = if entry then entry.name else "No bloodline yet"
		title.TextColor3 = if entry then Bloodlines.RARITIES[entry.rarity].color else Theme.INK_MUTED
		passive.Text = if entry then `{entry.rarity} · {entry.passive}` else ""
		effect.Text = if entry then Bloodlines.effect(entry) else "Roll one before you begin."
		passive.Visible = entry ~= nil
		roll.Visible = entry == nil
	end
	local connection = player:GetAttributeChangedSignal("Bloodline"):Connect(drawSummary)
	ctx.onClose(function()
		connection:Disconnect()
	end)
	drawSummary()

	return {
		open = function()
			-- A new player gets a name to start from. One who left theirs blank before keeps it blank.
			local missing = {}
			for _, kind in { "first", "last" } do
				if player:GetAttribute("IntroSeen") == false and (state.look :: any)[kind] == "" then
					table.insert(missing, kind)
				end
			end
			if #missing > 0 then
				randomName(missing)
			end
			picker.sync()
			drawSummary()
		end,
		first = dice,
	}
end
