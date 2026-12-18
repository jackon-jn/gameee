--!strict
-- CombatHud top-right system menu under the Banners time chip: Memory Book, Map, Character and Settings icon buttons
-- with key captions, plus a ping and FPS readout refreshed twice a second.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)
local MemoryBook = require(script.Parent.Parent.MemoryBook)
local Quality = require(script.Parent.Parent.Quality)
local SettingsPanel = require(script.Parent.Parent.SettingsPanel)
local WorldMap = require(script.Parent.Parent.WorldMap)

local CHIP_TOP, CHIP_WIDTH = 16, 240 -- the Banners time chip, top-right
local CHIP_BOTTOM = CHIP_TOP + 76 + 6 -- its bottom edge plus a gap
local GAP = 6
local STATS_TICK = 0.5

local player = Players.LocalPlayer

local Menu = {}

local row: Frame
local buttons: { TextButton } = {}
local stats: TextLabel

local function addButton(text: string, caption: string, order: number, onPress: (() -> ())?): TextButton
	local slot = Instance.new("Frame")
	slot.BackgroundTransparency = 1
	slot.LayoutOrder = order
	slot.Parent = row
	local button = Theme.button(slot, text, 12)
	button.Size = UDim2.new(1, 0, 1, -14)
	local label = Theme.label(slot, caption, { size = 11, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center })
	label.AnchorPoint = Vector2.new(0, 1)
	label.Position = UDim2.fromScale(0, 1)
	label.Size = UDim2.new(1, 0, 0, 14)
	if onPress then
		button.Activated:Connect(onPress)
	else
		Theme.disable(button)
	end
	table.insert(buttons, button)
	return button
end

function Menu.build(screen: ScreenGui)
	row = Instance.new("Frame")
	row.Name = "SystemMenu"
	row.AnchorPoint = Vector2.new(1, 0)
	row.BackgroundTransparency = 1
	row.Parent = screen
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, GAP)
	list.Parent = row

	addButton("Book", "T", 1, MemoryBook.toggle)
	addButton("Map", "M", 2, WorldMap.toggle)
	addButton("Hero", "Soon", 3, nil) -- no Character panel exists yet
	local settings: TextButton
	settings = addButton("Gfx", "Auto", 4, function()
		local caption = settings.Parent and settings.Parent:FindFirstChildOfClass("TextLabel")
		local tier = Quality.cycle()
		if caption then
			caption.Text = tier
		end
	end)
	local options = addButton("Settings", "", 5, SettingsPanel.toggle)
	options.TextScaled = true -- "Settings" is wider than the 40 px button at the shared text size

	stats = Theme.label(screen, "", { size = 12, color = Theme.MUTED, alignX = Enum.TextXAlignment.Right })
	stats.Name = "Stats"
	stats.AnchorPoint = Vector2.new(1, 0)
	stats.Size = UDim2.fromOffset(160, 14)
	stats.TextWrapped = false

	task.spawn(function()
		while stats.Parent do
			local dt = RunService.RenderStepped:Wait() -- one frame sampled every STATS_TICK, no per-frame work
			stats.Text =
				`{math.floor(1 / math.max(dt, 1e-3) + 0.5)} FPS  {math.floor(player:GetNetworkPing() * 1000 + 0.5)} ms`
			task.wait(STATS_TICK)
		end
	end)
end

-- Returns the bottom edge of what sits under the time chip, where the Bookmarks column may start. Touch puts the row
-- left of the chip, since the skill cluster takes the right edge under it; small phones drop the readout.
function Menu.layout(touch: boolean, small: boolean): number
	local size = if touch then 36 else CombatUIConfig.SIZES.menu
	local shown = 0
	for i, button in buttons do
		local slot = button.Parent :: Frame
		slot.Size = UDim2.fromOffset(size, size + 14)
		slot.Visible = not (touch and i <= 2) -- touch keeps Book and Map in its thumb row (Theme.touchRowPosition)
		shown += if slot.Visible then 1 else 0
	end
	row.Size = UDim2.fromOffset(shown * size + (shown - 1) * GAP, size + 14)
	local right, y = if touch then -8 - CHIP_WIDTH - GAP else -8, if touch then CHIP_TOP else CHIP_BOTTOM
	row.Position = UDim2.new(1, right, 0, y)
	stats.Position = UDim2.new(1, right, 0, y + size + 14 + 2)
	stats.Visible = not (touch and small)
	return if touch then CHIP_BOTTOM else CHIP_BOTTOM + size + 14 + 2 + 14
end

return Menu
