--!strict
-- Market client: a "Browse" prompt on every stall and a catalogue panel (display only, no gold yet).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MarketData = require(ReplicatedStorage.Shared.Market)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Theme = require(script.Parent.Parent.Theme)

local Market = {}

local PROMPT_DISTANCE = 9
local CLOSE_DISTANCE = 14
local ROW_HEIGHT = 66

local gui: ScreenGui? = nil
local open: { frame: Frame, stall: BasePart, conn: RBXScriptConnection }? = nil

local function close()
	local current = open
	if not current then
		return
	end
	open = nil
	current.conn:Disconnect()
	current.frame:Destroy()
end

-- One catalogue row: name, line of text, and a right-hand cell filled by `fill`.
local function row(list: Instance, name: string, nameColor: Color3, text: string, order: number): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, -6, 0, ROW_HEIGHT)
	local title = Theme.label(frame, name, { size = 18, title = true, color = nameColor })
	title.Size = UDim2.fromScale(0.62, 0.4)
	local line = Theme.label(frame, text, { size = 13, color = Theme.MUTED, alignY = Enum.TextYAlignment.Top })
	line.Position = UDim2.fromScale(0, 0.42)
	line.Size = UDim2.fromScale(0.62, 0.58)
	local divider = Instance.new("Frame")
	divider.AnchorPoint = Vector2.new(0, 1)
	divider.BackgroundColor3 = Theme.GOLD
	divider.BackgroundTransparency = 0.75
	divider.BorderSizePixel = 0
	divider.Position = UDim2.fromScale(0, 1)
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.Parent = frame
	frame.Parent = list
	return frame
end

local function priceCell(parent: Frame, price: number)
	local cell = Instance.new("Frame")
	cell.AnchorPoint = Vector2.new(1, 0)
	cell.BackgroundTransparency = 1
	cell.Position = UDim2.fromScale(1, 0.05)
	cell.Size = UDim2.fromScale(0.34, 0.4)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = cell
	local label =
		Theme.label(cell, tostring(price), { size = 18, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Right })
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.LayoutOrder = 1
	local coin = Instance.new("Frame")
	coin.BackgroundColor3 = Theme.GOLD
	coin.BorderSizePixel = 0
	coin.LayoutOrder = 2
	coin.Size = UDim2.fromOffset(12, 12)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = coin
	Theme.stroke(coin, Theme.PARCHMENT, 1, 0.4)
	coin.Parent = cell
	cell.Parent = parent
end

local function openStall(stall: BasePart)
	close()
	local id = stall:GetAttribute("StallId")
	local data = if type(id) == "string" then MarketData.STALLS[id] else nil
	if not data then
		return
	end
	if not (gui and gui.Parent) then
		gui = Theme.screen("Market", 15)
	end
	local panel = Theme.panel(gui :: ScreenGui, "Stall")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.56, 0.8)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(300, 200)
	limit.MaxSize = Vector2.new(500, 380)
	limit.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, Theme.PADDING)
	pad.PaddingBottom = UDim.new(0, Theme.PADDING)
	pad.PaddingLeft = UDim.new(0, Theme.PADDING + 4)
	pad.PaddingRight = UDim.new(0, Theme.PADDING + 4)
	pad.Parent = panel

	local title = Theme.label(panel, data.title, { size = Theme.TEXT_TITLE, title = true, color = Theme.PARCHMENT })
	title.Size = UDim2.fromScale(0.7, 0.14)
	local keeper = Theme.label(panel, data.keeper, { size = 13, color = Theme.MUTED, alignY = Enum.TextYAlignment.Top })
	keeper.Position = UDim2.fromScale(0, 0.14)
	keeper.Size = UDim2.fromScale(0.7, 0.09)
	local closeButton = Theme.button(panel, "Close", 15)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.fromScale(1, 0)
	closeButton.Size = UDim2.fromScale(0.22, 0.13)
	closeButton.Activated:Connect(close)

	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromScale(0, 0.26)
	list.Size = UDim2.fromScale(1, 0.74)
	list.ScrollBarThickness = 3
	list.ScrollBarImageColor3 = Theme.GOLD
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = panel

	if id == "Curio" then
		for i, mutation in Mutations.LIST do
			local entry = row(list, mutation.id, mutation.color, `Forge during {mutation.condition}`, i)
			local chance = Theme.label(
				entry,
				string.format("%d%%", math.round(mutation.chance * 100)),
				{ size = 20, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Right }
			)
			chance.AnchorPoint = Vector2.new(1, 0)
			chance.Position = UDim2.fromScale(1, 0.05)
			chance.Size = UDim2.fromScale(0.3, 0.4)
		end
	else
		for i, item in data.items do
			local entry = row(list, item.name, Theme.TEXT, item.text, i)
			priceCell(entry, item.price)
			local soon = Theme.button(entry, "Soon", 14)
			Theme.disable(soon)
			soon.AnchorPoint = Vector2.new(1, 1)
			soon.Position = UDim2.new(1, 0, 1, -6)
			soon.Size = UDim2.fromScale(0.26, 0.38)
		end
	end

	local conn = RunService.Heartbeat:Connect(function()
		local character = Players.LocalPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not (root and root:IsA("BasePart")) or (root.Position - stall.Position).Magnitude > CLOSE_DISTANCE then
			close()
		end
	end)
	open = { frame = panel, stall = stall, conn = conn }
end

local function addPrompt(stall: Instance)
	if not stall:IsA("BasePart") then
		return
	end
	local id = stall:GetAttribute("StallId")
	local data = if type(id) == "string" then MarketData.STALLS[id] else nil
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Browse"
	prompt.ObjectText = if data then data.title else ""
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function()
		openStall(stall)
	end)
	prompt.Parent = stall
end

function Market.start()
	for _, stall in CollectionService:GetTagged("MarketStall") do
		addPrompt(stall)
	end
	CollectionService:GetInstanceAddedSignal("MarketStall"):Connect(addPrompt)
end

return Market
