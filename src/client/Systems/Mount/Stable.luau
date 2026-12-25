--!strict
-- The stable's window: every mount with its price, or its coats once it is owned. The server opens it, checks each tap
-- and answers with the save's mounts. Also shows one prompt at the stable: the story's while its step is there, else
-- this window's.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Parent.Parent.Theme)

local TAG = "MountStable"
local STORY_STEP = 4 -- claims the first mount here
local HEAD, PICK = 40, 44 -- pixels: a row's title line and its buttons

local player = Players.LocalPlayer

local Stable = {}

local gui: ScreenGui? = nil
local list: ScrollingFrame? = nil
local answer: TextLabel? = nil
local leaving: RBXScriptConnection? = nil

local function close()
	if leaving then
		leaving:Disconnect()
		leaving = nil
	end
	if gui then
		gui:Destroy()
	end
	gui, list, answer = nil, nil, nil
end

local function sortedKeys(rows: { [string]: any }): { string }
	local keys = {}
	for key in rows do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

local function choiceButton(parent: Instance, text: string, on: boolean, run: () -> ())
	local button = Theme.button(parent, text, 14)
	button.TextColor3 = if on then Theme.GOLD else Theme.PARCHMENT
	Theme.stroke(button, Theme.GOLD, if on then 2 else 1, if on then 0 else 0.35)
	button.Activated:Connect(run)
end

local function addRow(parent: Instance, order: number, id: string, saved: MountConfig.Saved, chosen: string?)
	local row = MountConfig.MOUNTS[id]
	local owned = MountConfig.owns(saved, id, function(attribute)
		return player:GetAttribute(attribute) == true
	end)
	local line = Theme.panel(parent, "Row")
	line.LayoutOrder = order
	line.Size = UDim2.new(1, -6, 0, HEAD + PICK + 8)
	local title = Theme.label(line, row.name, { size = 16, title = true, color = Theme.PARCHMENT })
	title.Position = UDim2.fromOffset(8, 0)
	title.Size = UDim2.new(1, -16, 0, HEAD)

	local picks = Instance.new("Frame")
	picks.BackgroundTransparency = 1
	picks.Position = UDim2.fromOffset(6, HEAD)
	picks.Size = UDim2.new(1, -12, 0, PICK)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	layout.Padding = UDim.new(0, 6)
	layout.Parent = picks
	picks.Parent = line

	if owned then
		local worn = if row.skins[saved.skins[id]] then saved.skins[id] else row.skin
		for _, skin in sortedKeys(row.skins) do
			choiceButton(picks, skin, (id == chosen or row.kind == "Water") and skin == worn, function()
				Net.fireServer("Mount.Choose", id, skin)
			end)
		end
	elseif row.price then
		choiceButton(picks, `Buy for {row.price} gold`, false, function()
			Net.fireServer("Mount.Buy", id)
		end)
	else
		local note = Theme.label(
			picks,
			if row.kind == "Water" then "In a sea chest" else "Earned in the story",
			{ size = 14, color = Theme.MUTED }
		)
		note.Size = UDim2.fromScale(1, 1)
	end
	for _, child in picks:GetChildren() do
		if child:IsA("GuiObject") then
			child.Size = UDim2.fromScale(0, 1)
		end
	end
end

local function build()
	Theme.claimPanel(close)
	local screen = Theme.screen("MountStable", 21)
	gui = screen
	local panel = Theme.panel(screen, "Window")
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.92, 0.8)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(440, 330)
	limit.Parent = panel
	local title = Theme.label(panel, "Mount Stable", { size = 24, title = true, color = Theme.PARCHMENT })
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -70, 0, 30)
	local told = Theme.label(panel, "", { size = 14, color = Theme.GOLD })
	told.Position = UDim2.fromOffset(12, 40)
	told.Size = UDim2.new(1, -24, 0, 18)
	answer = told
	Theme.sealButton(panel).Activated:Connect(close)
	Theme.ornaments(panel)

	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(12, 62)
	scroll.Size = UDim2.new(1, -24, 1, -74)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Theme.GOLD
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	Theme.rowInset(scroll)
	scroll.Parent = panel
	list = scroll
	leaving = player:GetAttributeChangedSignal("Riding"):Connect(close)
end

local function show(saved: MountConfig.Saved, told: string, opens: boolean)
	if opens and not gui then
		build()
	end
	local rows, label = list, answer
	if not rows or not label then
		return
	end
	label.Text = if told ~= "" then told else `You have {player:GetAttribute("Gold") or 0} gold.`
	for _, child in rows:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local chosen = MountConfig.chosen(saved, function(attribute)
		return player:GetAttribute(attribute) == true
	end, false)
	for order, id in sortedKeys(MountConfig.MOUNTS) do
		addRow(rows, order, id, saved, chosen)
	end
end

local function pickPrompts()
	local claiming = player:GetAttribute("StoryStep") == STORY_STEP and player:GetAttribute("MountUnlocked") ~= true
	for _, inst in CollectionService:GetTagged(TAG) do
		for _, prompt in inst:GetDescendants() do
			if prompt.Name == "MountPrompt" and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = claiming
			elseif prompt.Name == "StablePrompt" and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = not claiming
			end
		end
	end
end

function Stable.start()
	Net.onClient("Mount.Stable", show)
	local function watch(inst: Instance) -- a prompt streams in after its part
		inst.DescendantAdded:Connect(function(child)
			if child:IsA("ProximityPrompt") then
				pickPrompts()
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(inst)
		watch(inst)
		pickPrompts()
	end)
	for _, inst in CollectionService:GetTagged(TAG) do
		watch(inst)
	end
	pickPrompts()
	player:GetAttributeChangedSignal("StoryStep"):Connect(pickPrompts)
	player:GetAttributeChangedSignal("MountUnlocked"):Connect(pickPrompts)
end

return Stable
