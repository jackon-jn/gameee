--!strict
-- Photo mode at each PhotoSpot: hides the UI, shows a book-page border and a caption (docs/MVP-SPEC.md, Photo spot).
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local MenuKeys = require(script.Parent.Parent.MenuKeys)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local MOVE_LIMIT = 2 -- studs the character may move before the photo ends
local PROMPT_DISTANCE = 8
local EDGE = 0.03 -- border thickness, as a share of the screen

local player = Players.LocalPlayer
local active = false

local function addPrompt(spot: Instance)
	if not spot:IsA("BasePart") or spot:FindFirstChild("PhotoPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = "PhotoPrompt"
	prompt.ActionText = "Take a photo"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
end

local function captionFor(spot: BasePart): string
	local cycleStart = workspace:GetAttribute("CycleStart")
	local day = if type(cycleStart) == "number"
		then math.floor((workspace:GetServerTimeNow() - cycleStart) / WorldClock.CYCLE) + 1
		else 1
	local id = workspace:GetAttribute("Weather")
	local weather = if type(id) == "string" then WorldClock.WEATHER[id] else nil
	local label = spot:GetAttribute("Label")
	local text = `Day {day} · {if weather then weather.name else "Clear skies"}`
	return if type(label) == "string" and label ~= "" then `{text} · {label}` else text
end

-- Two ScreenGuis: the border ignores the safe inset, the caption and close button stay inside it.
local function buildOverlay(caption: string, close: () -> ()): { ScreenGui }
	local border = Theme.screen("PhotoBorder", 100)
	border.ScreenInsets = Enum.ScreenInsets.None
	local function edge(position: UDim2, size: UDim2)
		local frame = Instance.new("Frame")
		frame.BackgroundColor3 = Theme.PARCHMENT
		frame.BorderSizePixel = 0
		frame.Position = position
		frame.Size = size
		frame.Parent = border
	end
	edge(UDim2.fromScale(0, 0), UDim2.fromScale(1, EDGE * 1.4))
	edge(UDim2.fromScale(0, 1 - EDGE * 1.4), UDim2.fromScale(1, EDGE * 1.4))
	edge(UDim2.fromScale(0, 0), UDim2.fromScale(EDGE, 1))
	edge(UDim2.fromScale(1 - EDGE, 0), UDim2.fromScale(EDGE, 1))
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Position = UDim2.fromScale(EDGE, EDGE * 1.4)
	inner.Size = UDim2.fromScale(1 - EDGE * 2, 1 - EDGE * 2.8)
	Theme.stroke(inner, Theme.EDGE, 2, 0.2)
	inner.Parent = border

	local content = Theme.screen("PhotoCaption", 101)
	local panel = Theme.panel(content, "Caption")
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.fromScale(0.5, 0.94)
	panel.Size = UDim2.fromScale(0.8, 0.09)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(0, 34)
	limit.MaxSize = Vector2.new(520, 56)
	limit.Parent = panel
	local text = Theme.label(panel, caption, {
		size = Theme.TEXT_TITLE,
		title = true,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	text.TextScaled = true
	text.Size = UDim2.fromScale(1, 1)
	local button = Theme.sealButton(content)
	button.Position = UDim2.new(1, -12, 0, 12)
	MenuKeys.window(button, close)
	GuiService.SelectedObject = nil -- the stick must walk here: walking away ends the photo, and B closes it
	return { border, content }
end

local function enter(spot: BasePart)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if active or not root or not root:IsA("BasePart") or player:GetAttribute("Cinematic") then -- not in a camera shot
		return
	end
	local close: () -> ()
	-- M or J inside photo mode ends it first. Claimed before `active` is set, so an earlier session's close does
	-- nothing, and before prompts are read, so whatever this closes has given them back.
	Theme.claimPanel(function()
		close()
	end)
	active = true

	-- Hide everything else, remembering exactly what was on.
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local hiddenGuis: { ScreenGui } = {}
	local function hide(gui: Instance)
		if gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			table.insert(hiddenGuis, gui)
		end
	end
	for _, gui in playerGui:GetChildren() do
		hide(gui)
	end
	local promptsWereOn = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false -- prompt UI is not a CoreGui
	local hiddenCore: { Enum.CoreGuiType } = {}
	for _, kind in Enum.CoreGuiType:GetEnumItems() do
		if kind ~= Enum.CoreGuiType.All and StarterGui:GetCoreGuiEnabled(kind) then
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false) then
				table.insert(hiddenCore, kind)
			end
		end
	end

	local startPosition = root.Position
	local overlay: { ScreenGui } = {}
	local watch: RBXScriptConnection? = nil
	local added: RBXScriptConnection? = nil
	function close()
		if not active then
			return
		end
		active = false
		if watch then
			watch:Disconnect()
		end
		if added then
			added:Disconnect()
		end
		for _, gui in overlay do
			gui:Destroy()
		end
		for _, gui in hiddenGuis do
			if gui.Parent == playerGui then
				gui.Enabled = true
			end
		end
		ProximityPromptService.Enabled = promptsWereOn
		for _, kind in hiddenCore do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, true)
		end
	end
	overlay = buildOverlay(captionFor(spot), close)
	added = playerGui.ChildAdded:Connect(hide) -- a toast made during the photo stays hidden too
	Sounds.play("Shutter")
	watch = RunService.Heartbeat:Connect(function()
		if not root.Parent or (root.Position - startPosition).Magnitude > MOVE_LIMIT then
			close()
		end
	end)
end

local PhotoSpot = {}

function PhotoSpot.start()
	local function setup(spot: Instance)
		addPrompt(spot)
		local prompt = spot:FindFirstChild("PhotoPrompt")
		if prompt and prompt:IsA("ProximityPrompt") and spot:IsA("BasePart") then
			prompt.Triggered:Connect(function(who)
				if who == player then
					enter(spot)
				end
			end)
		end
	end
	for _, spot in CollectionService:GetTagged("PhotoSpot") do
		setup(spot)
	end
	CollectionService:GetInstanceAddedSignal("PhotoSpot"):Connect(setup)
end

return PhotoSpot
