--!strict
-- The parchment dialogue box (docs/MVP-SPEC.md "Dialogue box"): a paper panel at the bottom centre, above the hotbar
-- and vitals, with the speaker's name on a wood tab at its top-left, the line inked in letter by letter (a click on the
-- box shows it all) and wood choice buttons at the bottom-right. ButtonB, a Goodbye choice or walking away from `anchor` closes
-- it. Dialogue.show replaces whatever it showed before.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local LETTERS_PER_SECOND = 70
local WIDTH, HEIGHT, TOUCH_HEIGHT = 680, 150, 128
local VITALS = 42 -- the vitals block's height (CombatHud Vitals)
local GAP = 10

local player = Players.LocalPlayer

export type Choice = { label: string, pick: () -> () }
export type Spec = {
	speaker: string,
	title: string?,
	text: string,
	choices: { Choice },
	anchor: BasePart?, -- closes when the player walks farther than `range` from it
	range: number?,
}

local Dialogue = {}

local screen: ScreenGui
local box: Frame
local nameLabel: TextLabel
local titleLabel: TextLabel
local line: TextLabel
local choiceRow: Frame
local closeContext: InputContext
local shown: Spec? = nil
local typing: RBXScriptConnection? = nil
local watching: RBXScriptConnection? = nil

local function stopTyping()
	if typing then
		typing:Disconnect()
		typing = nil
	end
	line.MaxVisibleGraphemes = -1
end

-- On touch a phone has no room above the hotbar and vitals, so the box takes their place (they hide while it is open).
local function setStackHidden(hidden: boolean)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local hotbar = gui and gui:FindFirstChild("Hotbar")
	if hotbar and hotbar:IsA("ScreenGui") then
		hotbar.Enabled = not hidden
	end
	local hud = gui and gui:FindFirstChild("CombatHud")
	local vitals = hud and hud:FindFirstChild("Vitals")
	if vitals and vitals:IsA("GuiObject") then
		vitals.Visible = not hidden
	end
end

function Dialogue.close()
	shown = nil
	stopTyping()
	if watching then
		watching:Disconnect()
		watching = nil
	end
	screen.Enabled = false
	closeContext.Enabled = false
	setStackHidden(false)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(screen) then
		GuiService.SelectedObject = nil
	end
end

function Dialogue.isOpen(): boolean
	return shown ~= nil
end

local function layout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local bar = CombatUIConfig.HOTBAR
	local below = if touch then bar.touchBottom else bar.bottom + bar.slot + bar.gap + VITALS + GAP
	box.Position = UDim2.new(0.5, 0, 1, -below)
	box.Size = UDim2.new(0.92, 0, 0, if touch then TOUCH_HEIGHT else HEIGHT)
	setStackHidden(touch)
end

function Dialogue.show(spec: Spec)
	shown = spec
	nameLabel.Text = spec.speaker
	titleLabel.Text = spec.title or ""
	titleLabel.Visible = spec.title ~= nil
	line.Text = spec.text

	for _, child in choiceRow:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local first: TextButton? = nil
	for i, choice in spec.choices do
		local button = Theme.button(choiceRow, choice.label, 15)
		button.LayoutOrder = i
		button.AutomaticSize = Enum.AutomaticSize.X
		button.Size = UDim2.fromOffset(96, 34)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
		pad.Parent = button
		button.Activated:Connect(function()
			if shown == spec then
				choice.pick()
			end
		end)
		first = first or button
	end

	layout()
	screen.Enabled = true
	closeContext.Enabled = true
	if first and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = first
	end

	stopTyping()
	line.MaxVisibleGraphemes = 0
	local started = os.clock()
	local total = utf8.len(spec.text) or #spec.text
	Sounds.play("PenScratch", nil, 0.35)
	typing = RunService.RenderStepped:Connect(function()
		local count = math.floor((os.clock() - started) * LETTERS_PER_SECOND)
		if count >= total then
			stopTyping()
		else
			line.MaxVisibleGraphemes = count
		end
	end)

	if watching then
		watching:Disconnect()
		watching = nil
	end
	local anchor, range = spec.anchor, spec.range
	if anchor and range then
		local next = 0
		watching = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			if now < next then
				return
			end
			next = now + 0.25
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if
				not anchor.Parent
				or not root
				or not root:IsA("BasePart")
				or (root.Position - anchor.Position).Magnitude > range
			then
				Dialogue.close()
			end
		end)
	end
end

function Dialogue.start()
	screen = Theme.screen("Dialogue", 21) -- above the Banners clock chip (20)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screen.Enabled = false

	box = Theme.panel(screen, "Box")
	box.AnchorPoint = Vector2.new(0.5, 1)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(WIDTH, math.huge)
	limit.Parent = box

	local tab = Instance.new("Frame") -- the name plate, half over the box's top edge
	tab.Name = "NameTab"
	tab.AnchorPoint = Vector2.new(0, 0.5)
	tab.Position = UDim2.fromOffset(18, 0)
	tab.Size = UDim2.fromOffset(0, 32)
	tab.AutomaticSize = Enum.AutomaticSize.X
	tab.BackgroundColor3 = Theme.GLASS_LIFT
	tab.BorderSizePixel = 0
	tab.ZIndex = 2
	tab.Parent = box
	Theme.corner(tab)
	Theme.stroke(tab, Theme.GOLD, 1, 0.35)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	pad.Parent = tab
	local tabList = Instance.new("UIListLayout")
	tabList.FillDirection = Enum.FillDirection.Horizontal
	tabList.VerticalAlignment = Enum.VerticalAlignment.Center
	tabList.Padding = UDim.new(0, 8)
	tabList.SortOrder = Enum.SortOrder.LayoutOrder
	tabList.Parent = tab
	nameLabel = Theme.label(tab, "", { size = 18, title = true, color = Theme.PARCHMENT })
	nameLabel.AutomaticSize = Enum.AutomaticSize.X
	nameLabel.Size = UDim2.fromOffset(0, 24)
	nameLabel.TextWrapped = false
	nameLabel.LayoutOrder = 1
	nameLabel.ZIndex = 2
	titleLabel = Theme.label(tab, "", { size = 13, color = Theme.MUTED })
	titleLabel.AutomaticSize = Enum.AutomaticSize.X
	titleLabel.Size = UDim2.fromOffset(0, 20)
	titleLabel.TextWrapped = false
	titleLabel.LayoutOrder = 2
	titleLabel.ZIndex = 2

	line = Theme.label(box, "", { size = 17, alignY = Enum.TextYAlignment.Top })
	line.TextScaled = true -- a long offer shrinks (Theme's size constraint keeps 8 to 17 px) instead of running under the choices
	line.Position = UDim2.fromOffset(20, 26)
	line.Size = UDim2.new(1, -40, 1, -76)

	choiceRow = Instance.new("Frame")
	choiceRow.Name = "Choices"
	choiceRow.BackgroundTransparency = 1
	choiceRow.AnchorPoint = Vector2.new(1, 1)
	choiceRow.Position = UDim2.new(1, -14, 1, -10)
	choiceRow.Size = UDim2.new(1, -28, 0, 34)
	choiceRow.Parent = box
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = choiceRow

	-- a click on the box shows the whole line at once
	box.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			stopTyping()
		end
	end)

	closeContext = Instance.new("InputContext")
	closeContext.Name = "DialogueClose"
	closeContext.Priority = 100
	closeContext.Sink = true
	closeContext.Enabled = false
	local shut = Instance.new("InputAction")
	shut.Name = "CloseDialogue"
	shut.Type = Enum.InputActionType.Bool
	shut.Parent = closeContext
	for _, code in { Enum.KeyCode.ButtonB } do -- Escape is Roblox's own menu; it cannot be taken
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = shut
	end
	closeContext.Parent = ReplicatedStorage
	shut.Pressed:Connect(Dialogue.close)

	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if shown then
			layout()
		end
	end)
end

return Dialogue
