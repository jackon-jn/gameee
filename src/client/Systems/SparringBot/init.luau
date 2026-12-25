--!strict
-- The panel of the sparring bot in the training yard: T at the bot opens it. Pick what it holds, what it casts and
-- whether it hurts, then Fight. The server half owns the bot; its attributes tell what is on it now.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local Net = require(ReplicatedStorage.Shared.Net)
local Rules = require(ReplicatedStorage.Shared.SparringBot)

local Theme = require(script.Parent.Parent.Theme)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

local SparringBot = {}

local HEAD, ROW, FOOT, GAP, PAD = 36, 38, 44, 8, 16

local gui: ScreenGui? = nil
local fightButton: TextButton
local list: ScrollingFrame
local weapon, ability, hurts = "", "", true
local kind = Abilities.TYPES[1]
local marks: { [TextButton]: () -> boolean } = {} -- buttons that glow while their choice is the picked one

local function refresh()
	for button, chosen in marks do
		if button.Parent then
			local on = chosen()
			Theme.stroke(button, Theme.GOLD, if on then 3 else 1, if on then 0 else 0.6)
			button.TextColor3 = if on then Theme.GOLD else Theme.PARCHMENT
		else
			marks[button] = nil
		end
	end
	local nothing = weapon == "" and ability == ""
	fightButton.Text = if nothing then "Pick a weapon or an ability" else "Fight me"
	fightButton.Active = not nothing
	fightButton.TextTransparency = if nothing then 0.5 else 0
end

local function choice(parent: Instance, order: number, text: string, chosen: () -> boolean, pick: () -> ()): TextButton
	local button = Theme.button(parent, text, 16)
	button.LayoutOrder = order
	button.TextScaled = true
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4)
	pad.Parent = button
	marks[button] = chosen
	button.Activated:Connect(function()
		pick()
		refresh()
	end)
	return button
end

local function area(parent: Instance, position: UDim2, size: UDim2, cell: UDim2, scrolls: boolean): GuiObject
	local frame: GuiObject = Instance.new(if scrolls then "ScrollingFrame" else "Frame") :: any
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Position, frame.Size = position, size
	frame.Parent = parent
	if frame:IsA("ScrollingFrame") then
		frame.CanvasSize = UDim2.new()
		frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
		frame.ScrollingDirection = Enum.ScrollingDirection.Y
		frame.ScrollBarThickness = 6
		frame.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
		frame.Selectable = false
		Theme.rowInset(frame)
	end
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(GAP, GAP)
	grid.CellSize = cell
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = frame
	return frame
end

local function showAbilities()
	for _, child in list:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for i, entry in Abilities.BY_TYPE[kind].abilities do
		choice(list, i, entry.name, function()
			return ability == entry.name
		end, function()
			ability = if ability == entry.name then "" else entry.name -- a second tap takes it off
		end)
	end
	list.CanvasPosition = Vector2.zero
end

local function close()
	if gui then
		gui.Enabled = false
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil -- else the gamepad keeps driving a hidden panel
		end
	end
end

local function send(newWeapon: string, newAbility: string)
	Net.fireServer("SparringBot.Set", newWeapon, newAbility, hurts)
	close()
end

local function build(): ScreenGui
	local screen = Theme.screen("SparringBot", 60)
	local window = Theme.panel(screen, "Window")
	window.AnchorPoint, window.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromScale(0.94, 0.94)
	local most = Instance.new("UISizeConstraint")
	most.MaxSize = Vector2.new(620, 500)
	most.Parent = window
	Theme.ornaments(window)
	local title = Theme.label(window, "Sparring Bot", { size = 24, title = true, color = Theme.GOLD })
	title.Position, title.Size = UDim2.fromOffset(PAD, 8), UDim2.new(0.34, -PAD, 0, HEAD)
	Theme.sealButton(window).Activated:Connect(close)

	local wide = UDim2.new(1, -PAD * 2, 0, ROW)
	local y = 8 + HEAD + GAP
	local count = #Rules.WEAPONS
	local weapons = area(window, UDim2.fromOffset(PAD, y), wide, UDim2.new(1 / count, -GAP, 1, 0), false)
	for i, entry in Rules.WEAPONS do
		choice(weapons, i, if entry.id == "" then "No weapon" else entry.name, function()
			return weapon == entry.id
		end, function()
			weapon = entry.id
		end)
	end
	y += ROW + GAP
	-- beside the title, so that a phone held sideways still has room for the lists
	local damage =
		area(window, UDim2.new(0.34, 0, 0, 8), UDim2.new(0.66, -PAD - 48, 0, HEAD), UDim2.new(0.5, -GAP, 1, 0), false)
	for i, on in { true, false } do
		choice(damage, i, if on then "Normal damage" else "No damage", function()
			return hurts == on
		end, function()
			hurts = on
		end)
	end
	local rest = UDim2.new(0.28, -PAD, 1, -y - FOOT - GAP * 2)
	local types = area(window, UDim2.fromOffset(PAD, y), rest, UDim2.new(1, -GAP, 0, 34), true)
	for i, name in Abilities.TYPES do
		choice(types, i, name, function()
			return kind == name
		end, function()
			kind = name
			showAbilities()
		end)
	end
	list = area(
		window,
		UDim2.new(0.28, GAP, 0, y),
		UDim2.new(0.72, -PAD - GAP, 1, -y - FOOT - GAP * 2),
		UDim2.new(0.5, -GAP, 0, 38),
		true
	) :: ScrollingFrame

	local stop = Theme.button(window, "Stop", 18)
	stop.AnchorPoint, stop.Position = Vector2.new(0, 1), UDim2.new(0, PAD, 1, -GAP)
	stop.Size = UDim2.new(0.28, -PAD, 0, FOOT)
	stop.Activated:Connect(function()
		send("", "")
	end)
	fightButton = Theme.button(window, "", 18)
	fightButton.AnchorPoint, fightButton.Position = Vector2.new(1, 1), UDim2.new(1, -PAD, 1, -GAP)
	fightButton.Size = UDim2.new(0.72, -PAD - GAP, 0, FOOT)
	fightButton.Activated:Connect(function()
		if weapon ~= "" or ability ~= "" then
			send(weapon, ability)
		end
	end)
	return screen
end

-- Opens with what the bot has on it now.
local function open(bot: Instance)
	Theme.claimPanel(close)
	local screen = gui or build()
	gui = screen
	weapon = bot:GetAttribute("SparWeapon") :: string? or ""
	ability = bot:GetAttribute("SparAbility") :: string? or ""
	hurts = bot:GetAttribute("SparHurts") ~= false
	local known = Abilities.BY_NAME[ability]
	kind = if known then known.type else kind
	showAbilities()
	refresh()
	screen.Enabled = true
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = fightButton
	end
end

function SparringBot.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		local bot = prompt:FindFirstAncestorOfClass("Model")
		if who == Players.LocalPlayer and prompt.Name == Rules.PROMPT and bot then
			open(bot)
		end
	end)
	for _, entry in Rules.WEAPONS do
		if entry.id ~= "" then
			task.spawn(WeaponModels.load, entry.id) -- there when the bot draws it
		end
	end
end

return SparringBot
