--!strict
-- CombatHud system menu: wood buttons for the Bag, the Memory Book (journal), the World Map, the powers map, the
-- graphics tier and Settings, with key captions, plus a ping and FPS readout refreshed twice a second. Desktop: a column down the right
-- edge under the Banners time chip. Touch: a row left of the chip (Book, Map and Powers live in the thumb row there).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)
local AbilityMap = require(script.Parent.Parent.Abilities.Map)
local Bag = require(script.Parent.Parent.Bag)
local MemoryBook = require(script.Parent.Parent.MemoryBook)
local Quality = require(script.Parent.Parent.Quality)
local SettingsPanel = require(script.Parent.Parent.SettingsPanel)
local WorldMap = require(script.Parent.Parent.WorldMap)

local CHIP_TOP, CHIP_WIDTH = 16, 240 -- the Banners time chip, top-right
local CHIP_BOTTOM = CHIP_TOP + 76 + 6 -- its bottom edge plus a gap
local GAP = 6
local CAPTION = 14
local MIN_SIZE = 28 -- smallest button a short window shrinks the column to
local STATS_TICK = 0.5

local player = Players.LocalPlayer

local Menu = {}

local bar: Frame
local list: UIListLayout
local buttons: { TextButton } = {}
local thumbRow: { [TextButton]: boolean } = {} -- shown in the touch thumb row instead of here
local stats: TextLabel

local function addButton(text: string, caption: string, order: number, onPress: () -> ()): TextButton
	local slot = Instance.new("Frame")
	slot.BackgroundTransparency = 1
	slot.LayoutOrder = order
	slot.Parent = bar
	local button = Theme.button(slot, text, 12)
	button.Size = UDim2.new(1, 0, 1, -CAPTION)
	button.TextScaled = true -- "Settings" is wider than a 40 px button at the shared text size
	local label = Theme.label(slot, caption, { size = 11, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center })
	label.AnchorPoint = Vector2.new(0, 1)
	label.Position = UDim2.fromScale(0, 1)
	label.Size = UDim2.new(1, 0, 0, CAPTION)
	button.Activated:Connect(onPress)
	table.insert(buttons, button)
	return button
end

function Menu.build(screen: ScreenGui)
	bar = Instance.new("Frame")
	bar.Name = "SystemMenu"
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.BackgroundTransparency = 1
	bar.Parent = screen
	list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, GAP)
	list.Parent = bar

	addButton("Bag", "I", 1, Bag.toggle)
	thumbRow[addButton("Book", "J", 2, MemoryBook.toggle)] = true
	thumbRow[addButton("Map", "M", 3, WorldMap.toggle)] = true
	thumbRow[addButton("Powers", "K", 4, function()
		AbilityMap.setOpen(not AbilityMap.isOpen())
	end)] = true
	local gfx: TextButton
	gfx = addButton("Gfx", "Auto", 5, function()
		local caption = gfx.Parent and gfx.Parent:FindFirstChildOfClass("TextLabel")
		local tier = Quality.cycle()
		if caption then
			caption.Text = tier
		end
	end)
	addButton("Settings", "", 6, SettingsPanel.toggle)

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

-- `floor`: how far up from the bottom the column must stop (the top of the skill cluster); a short window shrinks the
-- buttons rather than overlap it.
function Menu.layout(touch: boolean, small: boolean, floor: number)
	local shown = 0
	for _, button in buttons do
		local visible = not (touch and thumbRow[button]);
		(button.Parent :: Frame).Visible = visible
		shown += if visible then 1 else 0
	end
	local size = if touch then 36 else CombatUIConfig.SIZES.menu
	if touch then
		list.FillDirection = Enum.FillDirection.Horizontal
		bar.Size = UDim2.fromOffset(shown * size + (shown - 1) * GAP, size + CAPTION)
		bar.Position = UDim2.new(1, -8 - CHIP_WIDTH - GAP, 0, CHIP_TOP)
		stats.Position = UDim2.new(1, -8 - CHIP_WIDTH - GAP, 0, CHIP_TOP + size + CAPTION + 2)
		stats.Visible = not small
	else
		list.FillDirection = Enum.FillDirection.Vertical
		local room = (bar.Parent :: ScreenGui).AbsoluteSize.Y - CHIP_BOTTOM - 18 - floor
		local fit = math.floor((room - (shown - 1) * GAP) / shown - CAPTION)
		size = math.clamp(fit, MIN_SIZE, size)
		bar.Size = UDim2.fromOffset(size, shown * (size + CAPTION) + (shown - 1) * GAP)
		bar.Position = UDim2.new(1, -8, 0, CHIP_BOTTOM + 18)
		stats.Position = UDim2.new(1, -8, 0, CHIP_BOTTOM)
		stats.Visible = true
	end
	for _, button in buttons do
		(button.Parent :: Frame).Size = UDim2.fromOffset(size, size + CAPTION)
	end
end

return Menu
