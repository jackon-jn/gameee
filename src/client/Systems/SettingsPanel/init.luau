--!strict
-- Settings window, opened by the Settings button of the system menu (Tab) or on the tome menu, scrolling on short screens:
-- a slider per setting (Shared.PlayerSettings) that applies live, the graphics tier, who is on this server (it replaces
-- Roblox's player list, whose key was Tab), the key list for the current input device, and the frame rate and ping.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Settings = require(script.Parent.Parent.Settings)
local Theme = require(script.Parent.Parent.Theme)
local Controls = require(script.Parent.Controls)
local Quality = require(script.Parent.Quality)

local WIDTH, HEIGHT, ROW = 440, 520, 64
local LINE = 22 -- one line of a list
local STATS_TICK = 0.5
local ROWS = {
	{ key = "MinimapSize", title = "Minimap size", unit = " px" },
}

local SettingsPanel = {}

local screen: ScreenGui? = nil
local statsRun = 0

local function sliderRow(parent: GuiObject, row: { key: string, title: string, unit: string }, y: number)
	local range = PlayerSettings.RANGES[row.key]
	local name = Theme.label(parent, row.title, { size = 16, color = Theme.TEXT })
	name.Position = UDim2.fromOffset(20, y)
	name.Size = UDim2.fromOffset(200, 22)
	local value =
		Theme.label(parent, "", { size = 15, bold = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Right })
	value.Position = UDim2.new(1, -200, 0, y)
	value.Size = UDim2.fromOffset(100, 22)

	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(28, y + 36)
	track.Size = UDim2.new(1, -148, 0, 6)
	track.BackgroundColor3 = Theme.MUTED
	track.BackgroundTransparency = 0.5
	track.BorderSizePixel = 0
	Theme.corner(track, 3)
	track.Parent = parent
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Theme.GOLD
	fill.BorderSizePixel = 0
	Theme.corner(fill, 3)
	fill.Parent = track
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(18, 18)
	knob.BackgroundColor3 = Theme.PARCHMENT
	knob.ZIndex = 2
	Theme.corner(knob, 9)
	Theme.stroke(knob, Theme.GOLD, 2, 0)
	knob.Parent = track

	local reset = Theme.button(parent, "Reset", 14)
	reset.Position = UDim2.new(1, -96, 0, y + 24)
	reset.Size = UDim2.fromOffset(76, 30)
	reset.Activated:Connect(function()
		Settings.set(row.key, range.default)
	end)

	local function show()
		local v = Settings.get(row.key)
		local t = (v - range.low) / (range.high - range.low)
		fill.Size = UDim2.fromScale(t, 1)
		knob.Position = UDim2.fromScale(t, 0.5)
		value.Text = `{v}{row.unit}`
	end
	show()
	Settings.changed:Connect(function(key)
		if key == row.key then
			show()
		end
	end)

	local hit = Instance.new("TextButton") -- taller than the track, so it is easy to grab
	hit.AnchorPoint = Vector2.new(0, 0.5)
	hit.Position = UDim2.new(0, -10, 0.5, 0)
	hit.Size = UDim2.new(1, 20, 0, 32)
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.ZIndex = 3
	hit.Parent = track
	local dragging = false
	local function drag(x: number)
		local t = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		Settings.set(row.key, range.low + t * (range.high - range.low))
	end
	hit.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			drag(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			drag(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)
end

-- A headed block in the scrolling body; `height` is that of its content below the heading.
local function section(parent: Instance, order: number, text: string, height: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = text
	frame.BackgroundTransparency = 1
	frame:SetAttribute("Paper", true)
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, 30 + height)
	frame.Parent = parent
	local head = Theme.label(frame, text, { size = 18, title = true, color = Theme.GOLD })
	head.Position = UDim2.fromOffset(20, 2)
	head.Size = UDim2.new(1, -40, 0, 24)
	return frame
end

-- Refills a section with rows of two columns, and sizes it to them.
local function fillLines(frame: Frame, lines: { { string } })
	for _, child in frame:GetChildren() do
		if child.Name == "Line" then
			child:Destroy()
		end
	end
	for i, line in lines do
		local y = 30 + (i - 1) * LINE
		local left = Theme.label(frame, line[1], { size = 14, bold = true, color = Theme.TEXT })
		left.Name = "Line"
		left.Position = UDim2.fromOffset(28, y)
		left.Size = UDim2.new(0.4, -28, 0, LINE)
		local right = Theme.label(frame, line[2], { size = 14, color = Theme.TEXT })
		right.Name = "Line"
		right.Position = UDim2.new(0.4, 6, 0, y)
		right.Size = UDim2.new(0.6, -26, 0, LINE)
	end
	frame.Size = UDim2.new(1, 0, 0, 30 + #lines * LINE + 10)
end

local function build(): ScreenGui
	local gui = Theme.screen("Settings", 70) -- above the tome menu (60)
	gui.Enabled = false
	local panel = Theme.panel(gui, "Window")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(1, -24, 1, -24)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(WIDTH, HEIGHT)
	limit.Parent = panel
	local title = Theme.label(panel, "Settings", { size = 24, title = true, color = Theme.GOLD })
	title.Position = UDim2.fromOffset(20, 12)
	title.Size = UDim2.fromOffset(160, 30)
	local stats = Theme.label(panel, "", { size = 12, color = Theme.MUTED, alignX = Enum.TextXAlignment.Right })
	stats.Name = "Stats"
	stats.Position = UDim2.new(1, -220, 0, 18)
	stats.Size = UDim2.fromOffset(150, 18)
	local close = Theme.button(panel, "X", 16)
	close.Position = UDim2.new(1, -56, 0, 6)
	close.Size = UDim2.fromOffset(44, 44)
	close.Activated:Connect(function()
		gui.Enabled = false
	end)

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(4, 56)
	body.Size = UDim2.new(1, -8, 1, -64)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = Theme.WOOD
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.Parent = panel
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = body

	local display = section(body, 1, "Display", #ROWS * ROW + 52)
	for i, row in ROWS do
		sliderRow(display, row, 30 + (i - 1) * ROW)
	end
	local tierName = Theme.label(display, "Graphics", { size = 16, color = Theme.TEXT })
	tierName.Position = UDim2.fromOffset(20, 30 + #ROWS * ROW + 10)
	tierName.Size = UDim2.fromOffset(200, 22)
	local tier = Theme.button(display, Quality.tier(), 14)
	tier.Position = UDim2.new(1, -156, 0, 30 + #ROWS * ROW)
	tier.Size = UDim2.fromOffset(136, 44)
	tier.Activated:Connect(function()
		tier.Text = Quality.cycle()
	end)

	local who = section(body, 2, "Players", 0)
	local function showPlayers(leaving: Player?)
		local lines = {}
		for _, other in Players:GetPlayers() do
			if other ~= leaving then
				local rank = other:GetAttribute("ReaderRank")
				table.insert(lines, { other.DisplayName, `@{other.Name}{if rank then `  Reader {rank}` else ""}` })
			end
		end
		fillLines(who, lines)
	end
	local keys = section(body, 3, "Controls", 0)
	local function showKeys()
		local input = UserInputService.PreferredInput
		keys.Visible = input ~= Enum.PreferredInput.Touch -- the touch buttons say what they do
		fillLines(keys, if input == Enum.PreferredInput.Gamepad then Controls.GAMEPAD else Controls.KEYBOARD)
	end
	Players.PlayerAdded:Connect(function()
		showPlayers()
	end)
	Players.PlayerRemoving:Connect(showPlayers)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showKeys)
	showPlayers()
	showKeys()

	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled then
			return
		end
		tier.Text = Quality.tier()
		showPlayers() -- ranks change while the window is shut
		statsRun += 1 -- a quick close and reopen leaves one loop, not two
		local run = statsRun
		while gui.Enabled and statsRun == run do
			local dt = RunService.RenderStepped:Wait() -- one frame sampled every STATS_TICK
			local ping = math.floor(Players.LocalPlayer:GetNetworkPing() * 1000 + 0.5)
			stats.Text = `{math.floor(1 / math.max(dt, 1e-3) + 0.5)} FPS   {ping} ms`
			task.wait(STATS_TICK)
		end
	end)
	return gui
end

function SettingsPanel.toggle()
	if not screen then
		screen = build()
	end
	local gui = screen :: ScreenGui
	if not gui.Enabled then
		-- claim first: claiming runs the last closer, which may be this panel's own from its previous open
		Theme.claimPanel(function()
			gui.Enabled = false
		end)
	end
	gui.Enabled = not gui.Enabled
end

function SettingsPanel.close()
	if screen then
		screen.Enabled = false
	end
end

-- Tab is this window's key now, so Roblox's own player list goes: the window lists the players instead.
function SettingsPanel.start()
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
end

return SettingsPanel
