--!strict
-- Title screen on every join, before the opening cinematic: the logo, the player's bloodline and the free first roll
-- (docs/MVP-SPEC.md "Title screen and first bloodline roll"). The server rolls; this only asks and shows the result.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)

local LOAD_LIMIT = 15 -- seconds to wait for the save before Begin is offered anyway (the shrine rolls free too)
local ROLL_LIMIT = 6 -- seconds to wait for the server's roll before the Roll button comes back
local FLICK_MIN = 1.2 -- seconds the names flick before the result lands
local FLICK_STEP = 0.06 -- seconds per name at the start; it slows as the roll goes on

local Title = {}

-- Hides every other enabled ScreenGui, any made while the title is up, and the tool hotbar (it sits on Begin on phones);
-- returns the function that shows them again.
local function hideOthers(keep: { Instance }): () -> ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hidden: { ScreenGui } = {}
	local function hide(child: Instance)
		if child:IsA("ScreenGui") and child.Enabled and not table.find(keep, child) then
			child.Enabled = false
			table.insert(hidden, child)
		end
	end
	for _, child in playerGui:GetChildren() do
		hide(child)
	end
	local conn = playerGui.ChildAdded:Connect(hide)
	local backpack = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Backpack)
	if backpack then
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
	end
	return function()
		conn:Disconnect()
		for _, gui in hidden do
			if gui.Parent == playerGui then
				gui.Enabled = true
			end
		end
		if backpack then
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, true)
		end
	end
end

local function setLive(button: TextButton, on: boolean)
	button.Active = on
	button.AutoButtonColor = on
	button.TextTransparency = if on then 0 else 0.55
end

-- The one button to press next is gold; on a gamepad it also takes the selection.
local function setPrimary(button: TextButton, on: boolean)
	button.BackgroundColor3 = if on then Theme.GOLD else Theme.INK
	button.TextColor3 = if on then Theme.INK else Theme.PARCHMENT
	if on and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = button
	end
end

local function build(guis: { Instance }, isDone: () -> boolean, finish: () -> ())
	local player = Players.LocalPlayer

	-- Dark on the left behind the text, clear on the right where the town shows.
	local shadeGui = Theme.screen("TitleShade", 59)
	shadeGui.ScreenInsets = Enum.ScreenInsets.None
	table.insert(guis, shadeGui)
	local shade = Instance.new("Frame")
	shade.BackgroundColor3 = Theme.INK
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = shadeGui
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12),
		NumberSequenceKeypoint.new(0.5, 0.5),
		NumberSequenceKeypoint.new(1, 0.95),
	})
	fade.Parent = shade

	local screen = Theme.screen("Title", 60)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	table.insert(guis, screen)
	local column = Instance.new("Frame")
	column.Name = "Column"
	column.BackgroundTransparency = 1
	column.Position = UDim2.fromScale(0.06, 0.05)
	column.Size = UDim2.fromScale(0.42, 0.9)
	column.Parent = screen
	local width = Instance.new("UISizeConstraint")
	width.MinSize = Vector2.new(300, 0)
	width.MaxSize = Vector2.new(520, math.huge)
	width.Parent = column
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.Parent = column

	-- A label that shrinks to fit on phones and stops growing at maxHeight on big screens.
	local function line(text: string, order: number, height: number, maxHeight: number, options: Theme.LabelOptions)
		local label = Theme.label(column, text, options)
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(1, height)
		label.TextScaled = true
		local cap = Instance.new("UISizeConstraint")
		cap.MaxSize = Vector2.new(math.huge, maxHeight)
		cap.Parent = label
		return label
	end
	line("AEVRATHOS", 1, 0.17, 80, { size = 64, title = true, color = Theme.GOLD })
	line("The Unwritten Era", 2, 0.07, 30, { size = 22, color = Theme.PARCHMENT })

	local card = Theme.panel(column, "Card")
	card.LayoutOrder = 3
	card.Size = UDim2.fromScale(1, 0.33)
	local cardCap = Instance.new("UISizeConstraint")
	cardCap.MaxSize = Vector2.new(math.huge, 200)
	cardCap.Parent = card
	local edge = Theme.stroke(card, Theme.GOLD, 2, 0.1)
	local pop = Instance.new("UIScale")
	pop.Parent = card
	local head = Theme.label(
		card,
		"YOUR BLOODLINE",
		{ size = 14, bold = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center }
	)
	head.Position = UDim2.fromScale(0.05, 0.06)
	head.Size = UDim2.fromScale(0.9, 0.16)
	head.TextScaled = true
	local name = Theme.label(card, "...", { size = 46, title = true, alignX = Enum.TextXAlignment.Center })
	name.Position = UDim2.fromScale(0.05, 0.22)
	name.Size = UDim2.fromScale(0.9, 0.38)
	name.TextScaled = true
	local lore = Theme.label(card, "", { size = 16, alignX = Enum.TextXAlignment.Center })
	lore.Position = UDim2.fromScale(0.07, 0.62)
	lore.Size = UDim2.fromScale(0.86, 0.32)
	lore.TextScaled = true

	local note = line("Opening your page...", 4, 0.12, 48, { size = 15, color = Theme.MUTED })

	local row = Instance.new("Frame")
	row.Name = "Buttons"
	row.BackgroundTransparency = 1
	row.LayoutOrder = 5
	row.Size = UDim2.new(1, 0, 0, 48) -- 48 px: a thumb-sized target on phones
	row.Parent = column
	local rowList = Instance.new("UIListLayout")
	rowList.FillDirection = Enum.FillDirection.Horizontal
	rowList.SortOrder = Enum.SortOrder.LayoutOrder
	rowList.Padding = UDim.new(0, 10)
	rowList.Parent = row
	local roll = Theme.button(row, "Roll your bloodline", 20)
	roll.Name = "Roll"
	roll.LayoutOrder = 1
	roll.Size = UDim2.new(0.6, -5, 1, 0)
	local begin = Theme.button(row, "Begin", 20)
	begin.Name = "Begin"
	begin.LayoutOrder = 2
	begin.Size = UDim2.new(0.4, -5, 1, 0)
	setLive(roll, false)
	setLive(begin, false)

	local function showLine(id: string?)
		local entry = if id then Bloodlines.get(id) else nil
		name.Text = if entry then entry.name else "?"
		name.TextColor3 = if entry then entry.color else Theme.MUTED
		edge.Color = if entry then entry.color else Theme.GOLD
		lore.Text = if entry then entry.lore else "Your blood has not woken yet."
	end

	local function offerBegin(text: string)
		note.Text = text
		setLive(begin, true)
		setPrimary(begin, true)
	end

	-- Lays the screen out from the `Bloodline` attribute; false while the save is still loading.
	local function settle(justRolled: boolean): boolean
		local id = player:GetAttribute("Bloodline")
		if type(id) ~= "string" then
			return false
		end
		local has = Bloodlines.get(id) ~= nil
		showLine(if has then id else nil)
		roll.Visible = not has
		begin.Size = if has then roll.Size else UDim2.new(0.4, -5, 1, 0)
		if has then
			offerBegin(
				if justRolled
					then `Your blood has woken. Rerolls cost {Bloodlines.REROLL_COST} gold at the Bloodline Shrine.`
					else `Reroll at the Bloodline Shrine for {Bloodlines.REROLL_COST} gold.`
			)
		else
			note.Text = `One free roll. Later rerolls cost {Bloodlines.REROLL_COST} gold at the Bloodline Shrine.`
			setLive(roll, true)
			setPrimary(roll, true)
			setLive(begin, false)
			setPrimary(begin, false)
		end
		return true
	end

	local rolling = false
	local conn = player:GetAttributeChangedSignal("Bloodline"):Connect(function()
		if not rolling and not isDone() then
			settle(false)
		end
	end)
	table.insert(guis, conn :: any) -- cleaned up with the guis
	settle(false)
	task.delay(LOAD_LIMIT, function()
		if not isDone() and type(player:GetAttribute("Bloodline")) ~= "string" then
			offerBegin("Your page is still loading. You can begin; the Bloodline Shrine is in town.")
		end
	end)

	roll.Activated:Connect(function()
		if rolling or not roll.Active then
			return
		end
		rolling = true
		setLive(roll, false)
		note.Text = "The ink stirs..."
		Sounds.play("PageTurn", nil, 0.5)
		local started = os.clock()
		task.spawn(function()
			local i = 0
			while not isDone() do
				local waited = os.clock() - started
				if waited >= FLICK_MIN and Bloodlines.get(player:GetAttribute("Bloodline") :: any) then
					settle(true)
					pop.Scale = 1.08
					TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
					Sounds.play("Reveal", nil, 0.6)
					break
				elseif waited > ROLL_LIMIT then
					showLine(nil)
					setLive(roll, true)
					offerBegin("The ink did not take. Roll again, or begin and visit the Bloodline Shrine.")
					break
				end
				i = i % #Bloodlines.LIST + 1
				local entry = Bloodlines.LIST[i]
				name.Text = entry.name
				name.TextColor3 = entry.color
				edge.Color = entry.color
				task.wait(FLICK_STEP + waited * 0.05)
			end
			rolling = false
		end)
		Net.fireServer("Bloodline.Roll") -- after the loop starts, so a missing remote still times out
	end)
	begin.Activated:Connect(function()
		if begin.Active and not rolling then
			finish()
		end
	end)
end

-- Shows the title and yields until the player presses Begin. Always cleans up, even if building it fails.
function Title.show()
	local guis: { Instance } = {}
	local done = false
	local restore: (() -> ())? = nil
	local ok, err = pcall(function()
		build(guis, function()
			return done
		end, function()
			done = true
		end)
		restore = hideOthers(guis)
		while not done do
			task.wait()
		end
	end)
	if restore then
		restore()
	end
	for _, item in guis do
		if typeof(item) == "RBXScriptConnection" then
			(item :: any):Disconnect()
		else
			item:Destroy()
		end
	end
	if GuiService.SelectedObject and not GuiService.SelectedObject:IsDescendantOf(game) then
		GuiService.SelectedObject = nil
	end
	if not ok then
		warn(`[Title] {err}`)
	end
end

return Title
