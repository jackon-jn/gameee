--!strict
-- Readables client: shows the page of a triggered Readable prompt as a parchment panel with a Close button.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Data = require(ReplicatedStorage.Shared.Readables)
local Theme = require(script.Parent.Parent.Theme)

local Readables = {}

local CLOSE_DISTANCE = 16

local gui: ScreenGui? = nil
local open: { frame: Frame, conn: RBXScriptConnection }? = nil

local function close()
	local current = open
	if not current then
		return
	end
	open = nil
	current.conn:Disconnect()
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(current.frame) then
		GuiService.SelectedObject = nil
	end
	current.frame:Destroy()
end

local function openPage(part: BasePart, page: Data.Page)
	close()
	if not (gui and gui.Parent) then
		gui = Theme.screen("Readables", 15)
	end
	local panel = Theme.panel(gui :: ScreenGui, "Page")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Size = UDim2.fromScale(0.7, 0)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(280, 0)
	limit.MaxSize = Vector2.new(460, 420)
	limit.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, Theme.PADDING + 4)
	pad.PaddingBottom = UDim.new(0, Theme.PADDING + 4)
	pad.PaddingLeft = UDim.new(0, Theme.PADDING + 4)
	pad.PaddingRight = UDim.new(0, Theme.PADDING + 4)
	pad.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = panel

	local title = Theme.label(panel, page.title, { size = Theme.TEXT_TITLE, title = true, color = Theme.PARCHMENT })
	title.AutomaticSize = Enum.AutomaticSize.Y
	title.Size = UDim2.fromScale(1, 0)
	title.TextWrapped = true
	title.LayoutOrder = 1
	for i, text in page.lines do
		local line =
			Theme.label(panel, text, { size = Theme.TEXT_BODY, color = Theme.TEXT, alignY = Enum.TextYAlignment.Top })
		line.AutomaticSize = Enum.AutomaticSize.Y
		line.Size = UDim2.fromScale(1, 0)
		line.TextWrapped = true
		line.LayoutOrder = 1 + i
	end
	local closeButton = Theme.button(panel, "Close", 16)
	closeButton.Size = UDim2.new(1, 0, 0, 44)
	closeButton.LayoutOrder = 100
	closeButton.Selectable = true
	closeButton.Activated:Connect(close)

	local conn = RunService.Heartbeat:Connect(function()
		local character = Players.LocalPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not (root and root:IsA("BasePart")) or (root.Position - part.Position).Magnitude > CLOSE_DISTANCE then
			close()
		end
	end)
	open = { frame = panel, conn = conn }
	GuiService.SelectedObject = closeButton
end

function Readables.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local part = prompt.Parent
		if player ~= Players.LocalPlayer or not (part and part:IsA("BasePart")) then
			return
		end
		if not CollectionService:HasTag(part, "Readable") then
			return
		end
		local id = part:GetAttribute("Page")
		local page = if type(id) == "string" then Data.PAGES[id] else nil
		if page then
			openPage(part, page)
		end
	end)
end

return Readables
