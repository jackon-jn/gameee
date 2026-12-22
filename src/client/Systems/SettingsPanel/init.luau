--!strict
-- Settings window, opened by the Settings button in the top-right menu or on the tome menu. One row per setting (Shared.PlayerSettings):
-- a slider that applies live, its value, and Reset. For now only the minimap size.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Settings = require(script.Parent.Parent.Settings)
local Theme = require(script.Parent.Parent.Theme)

local WIDTH, ROW = 440, 64
local ROWS = {
	{ key = "MinimapSize", title = "Minimap size", unit = " px" },
}

local SettingsPanel = {}

local screen: ScreenGui? = nil

local function sliderRow(parent: Frame, row: { key: string, title: string, unit: string }, y: number)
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

local function build(): ScreenGui
	local gui = Theme.screen("Settings", 70) -- above the tome menu (60)
	gui.Enabled = false
	local panel = Theme.panel(gui, "Window")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(WIDTH, 64 + #ROWS * ROW + 16)
	local title = Theme.label(panel, "Settings", { size = 24, title = true, color = Theme.GOLD })
	title.Position = UDim2.fromOffset(20, 12)
	title.Size = UDim2.fromOffset(200, 30)
	local close = Theme.button(panel, "X", 16)
	close.Position = UDim2.new(1, -44, 0, 12)
	close.Size = UDim2.fromOffset(30, 30)
	close.Activated:Connect(function()
		gui.Enabled = false
	end)
	for i, row in ROWS do
		sliderRow(panel, row, 56 + (i - 1) * ROW)
	end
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

return SettingsPanel
