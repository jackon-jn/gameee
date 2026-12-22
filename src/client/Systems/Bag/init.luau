--!strict
-- The Bag: a parchment panel with the player's gold and every item they carry, grouped by kind, with a Use button on
-- potions and food (Hotbar.use). Opened with I or the menu's Bag button; one full-screen panel at a time
-- (Theme.claimPanel). Contract: docs/MVP-SPEC.md "Hotbar and Bag".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Consumables = require(ReplicatedStorage.Shared.Consumables)
local Items = require(ReplicatedStorage.Shared.Items)
local Theme = require(script.Parent.Parent.Theme)
local Hotbar = require(script.Parent.Hotbar)
local Fishing = require(script.Parent.Fishing)

local KIND_ORDER = { Potion = 1, Food = 2, Remedy = 3, Material = 4, Blade = 5, Trophy = 6 }
local KIND_NAME = {
	Potion = "Potion",
	Food = "Food",
	Remedy = "First aid",
	Material = "Material",
	Blade = "Forged blade",
	Trophy = "Trophy",
}
local CELL = Vector2.new(168, 58)
local WIDTH, HEIGHT = 580, 430

local player = Players.LocalPlayer

local Bag = {}

local screen: ScreenGui? = nil
local panel: Frame
local grid: ScrollingFrame
local gold: TextLabel
local empty: TextLabel
local fishLine: TextLabel
local isOpen = false

local function setOpen(open: boolean)
	if open == isOpen or (open and player:GetAttribute("IntroDone") ~= true) then
		return
	end
	if open then
		-- Claim first: claimPanel runs the last closer, which may be this panel's own from its previous open.
		Theme.claimPanel(function()
			setOpen(false)
		end)
	end
	isOpen = open
	if screen then
		screen.Enabled = open
	end
end

local function fill()
	for _, child in grid:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local ids: { string } = {}
	for id, n in Hotbar.counts() do
		if n > 0 and (Items :: any)[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local ia, ib = (Items :: any)[a], (Items :: any)[b]
		local ka, kb = KIND_ORDER[ia.kind] or 9, KIND_ORDER[ib.kind] or 9
		return if ka ~= kb then ka < kb else ia.name < ib.name
	end)
	for i, id in ids do
		local item = (Items :: any)[id]
		local cell = Instance.new("Frame")
		cell.Name = id
		cell.LayoutOrder = i
		cell.BackgroundColor3 = Theme.PAPER_SHADE
		cell.BackgroundTransparency = 0.35
		cell.BorderSizePixel = 0
		cell:SetAttribute("Paper", true)
		Theme.corner(cell)
		Theme.stroke(cell, Theme.WOOD, 1, 0.4)
		cell.Parent = grid
		local name = Theme.label(cell, item.name, { size = 14, bold = true })
		name.Position = UDim2.fromOffset(8, 4)
		name.Size = UDim2.new(1, -16, 0, 20)
		local kind = Theme.label(cell, KIND_NAME[item.kind] or item.kind, { size = 11, color = Theme.MUTED })
		kind.Position = UDim2.fromOffset(8, 26)
		kind.Size = UDim2.new(1, -70, 0, 14)
		local count = Theme.label(cell, `x{Hotbar.counts()[id]}`, { size = 14, bold = true, color = Theme.GOLD })
		count.AnchorPoint = Vector2.new(1, 0)
		count.Position = UDim2.new(1, -8, 0, 4)
		count.Size = UDim2.fromOffset(56, 20)
		count.TextXAlignment = Enum.TextXAlignment.Right
		if Consumables.EFFECTS[id] then
			local use = Theme.button(cell, "Use", 12)
			use.AnchorPoint = Vector2.new(1, 1)
			use.Position = UDim2.new(1, -6, 1, -6)
			use.Size = UDim2.fromOffset(48, 22)
			use.Activated:Connect(function()
				Hotbar.use(id)
			end)
		end
	end
	empty.Visible = #ids == 0
	gold.Text = `{player:GetAttribute("Gold") or 0} gold`
	fishLine.Text = `Fish: {#Fishing.creel()}, worth {Fishing.worth()} gold`
end

local function build(): ScreenGui
	local gui = Theme.screen("Bag", 21) -- above the Banners clock chip (20), which covers its close button on a phone
	gui.Enabled = false
	panel = Theme.panel(gui, "BagPanel")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	local size = Instance.new("UISizeConstraint") -- phones: never wider or taller than the screen allows
	size.MaxSize = Vector2.new(WIDTH, HEIGHT)
	size.Parent = panel
	panel.Size = UDim2.fromScale(0.92, 0.84)

	local title = Theme.label(panel, "Bag", { size = Theme.TEXT_TITLE, title = true })
	title.Position = UDim2.fromOffset(16, 8)
	title.Size = UDim2.new(1, -120, 0, 32)
	gold = Theme.label(panel, "", { size = 15, bold = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Right })
	gold.AnchorPoint = Vector2.new(1, 0)
	gold.Position = UDim2.new(1, -56, 0, 14)
	gold.Size = UDim2.fromOffset(160, 20)
	fishLine = Theme.label(panel, "", { size = 13, color = Theme.MUTED })
	fishLine.Position = UDim2.fromOffset(72, 14)
	fishLine.Size = UDim2.new(1, -300, 0, 20)
	local close = Theme.button(panel, "X", 16)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 10)
	close.Size = UDim2.fromOffset(30, 30)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	local rule = Instance.new("Frame")
	rule.BackgroundColor3 = Theme.WOOD
	rule.BackgroundTransparency = 0.5
	rule.BorderSizePixel = 0
	rule.Position = UDim2.fromOffset(16, 46)
	rule.Size = UDim2.new(1, -32, 0, 1)
	rule.Parent = panel

	grid = Instance.new("ScrollingFrame")
	grid.Name = "Items"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(16, 56)
	grid.Size = UDim2.new(1, -32, 1, -72)
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.ScrollBarThickness = 6
	grid.ScrollBarImageColor3 = Theme.WOOD
	grid.Parent = panel
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CELL.X, CELL.Y)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	empty = Theme.label(
		panel,
		"Your bag is empty. Herbs, ore and fish wait out in the wilds.",
		{ size = 14, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center }
	)
	empty.Position = UDim2.new(0, 32, 0.4, 0)
	empty.Size = UDim2.new(1, -64, 0, 60)
	return gui
end

function Bag.toggle()
	setOpen(not isOpen)
end

function Bag.start()
	screen = build()
	fill()
	Hotbar.changed:Connect(fill)
	Fishing.changed:Connect(fill)
	player:GetAttributeChangedSignal("Gold"):Connect(fill)

	local context = Instance.new("InputContext")
	context.Name = "Bag"
	context.Priority = 2000 -- above the default camera's context, so I opens the Bag without also zooming in
	context.Sink = true
	local action = Instance.new("InputAction")
	action.Name = "ToggleBag"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.KeyCode = Enum.KeyCode.I
	binding.Parent = action
	context.Parent = ReplicatedStorage
	action.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil then
			Bag.toggle()
		end
	end)
end

return Bag
