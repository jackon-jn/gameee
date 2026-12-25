--!strict
-- Settings window, opened by the Settings button of the system menu (Tab) or on the tome menu: four tabs (Audio, Graphics,
-- Controls, Players) on one scrolling page, closed by a wax seal. Sliders apply live (Shared.PlayerSettings), the volumes
-- scale AudioMix.BUSES, and the Players tab replaces Roblox's player list, whose key was Tab.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Settings = require(script.Parent.Parent.Settings)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local Controls = require(script.Parent.Controls)
local Quality = require(script.Parent.Quality)

local WIDTH, HEIGHT = 560, 520
local STATS_TICK = 0.5
local TABS = { "Audio", "Graphics", "Controls", "Players" }
local VOLUMES: { { key: string, title: string, buses: { string }, sample: string? } } = {
	{ key = "MasterVolume", title = "Master", buses = { "Master" }, sample = "UiClick" },
	{ key = "MusicVolume", title = "Music", buses = { "Music" } },
	{ key = "SfxVolume", title = "Effects", buses = { "Sfx" }, sample = "Hit" },
	{ key = "UiVolume", title = "Interface", buses = { "Ui" }, sample = "UiClick" },
	{ key = "AmbienceVolume", title = "Ambience", buses = { "Ambience", "Beds" } },
}
-- The quality tiers (the attribute QualityTier) in saved order: 1, 2, 3, with 0 for Auto. A PC and a phone each keep
-- their own choice.
local TIER_IDS = { "Ultra", "Balanced", "Performance" }
local TIER_NAMES: { [string]: string } = { Ultra = "High", Balanced = "Balanced", Performance = "Low" }
local SLIDER_STEP = 0.05 -- share of a slider's range that one press of the d-pad moves
-- Controls are grouped by words in the action text, so a new action still lands somewhere (Interface at worst).
local GROUPS: { { title: string, words: { string } } } = {
	{
		title = "Movement",
		words = {
			"move",
			"camera",
			"dash",
			"sprint",
			"crouch",
			"crawl",
			"stag",
			"shift lock",
			"swim",
			"surf",
			"climb",
			"jump",
		},
	},
	{
		title = "Combat and skills",
		words = { "attack", "block", "abilit", "skill", "hotbar", "use item", "first aid" },
	},
	{ title = "Interface", words = {} },
}

-- The touch screen's list: the left column says what the button's icon shows.
local TOUCH = {
	{ "Drag on the left", "Move" },
	{ "Drag on the right", "Turn the camera" },
	{ "Arrow up", "Jump; again in the air: double jump" },
	{ "Two chevrons", "Dash" },
	{ "Crossed swords", "Attack" },
	{ "Round buttons", "Skills" },
	{ "Square buttons", "Hotbar" },
	{ "Satchel", "Bag" },
	{ "Pin", "Drop a beacon" },
	{ "Compass", "Guide to the goal" },
	{ "Scroll", "Book" },
	{ "Folded map", "Map" },
}

-- What Roblox's own RbxCharacterSounds puts on every player's root: plain Sounds, outside the buses.
local BODY_SOUNDS = {
	Climbing = true,
	Died = true,
	FreeFalling = true,
	GettingUp = true,
	Jumping = true,
	Landing = true,
	Running = true,
	Splash = true,
	Swimming = true,
}

local SettingsPanel = {}

local screen: ScreenGui? = nil
local baseGain: { [string]: number } = {}

local function percent(v: number): string
	return `{v}%`
end

local function pixels(v: number): string
	return `{v} px`
end

local function tierId(): string
	local id = Players.LocalPlayer:GetAttribute("QualityTier")
	return if type(id) == "string" then id else "Ultra"
end

local function tierLabel(): string
	local name = TIER_NAMES[tierId()] or tierId()
	return if Quality.tier() == "Auto" then `Auto ({name})` else name
end

local function pad(parent: Instance, left: number, top: number, right: number, bottom: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, left)
	p.PaddingTop = UDim.new(0, top)
	p.PaddingRight = UDim.new(0, right)
	p.PaddingBottom = UDim.new(0, bottom)
	p.Parent = parent
end

-- A label as tall as its text.
local function textLabel(parent: Instance, text: string, options: Theme.LabelOptions, size: UDim2): TextLabel
	local label = Theme.label(parent, text, options)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Size = size
	return label
end

-- A row as tall as its tallest child, children side by side.
local function flowRow(parent: Instance, order: number): Frame
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.Size = UDim2.fromScale(1, 0)
	row.LayoutOrder = order
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = row
	row.Parent = parent
	return row
end

-- Reads and writes one setting; `keep` collects the connections the tab drops when it is rebuilt.
local function sliderRow(
	parent: Instance,
	order: number,
	key: string,
	title: string,
	format: (number) -> string,
	keep: (RBXScriptConnection) -> (),
	sample: string? -- played after a change, so the new level can be heard
)
	local range = PlayerSettings.RANGES[key]
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 70)
	row.LayoutOrder = order
	row.Parent = parent
	local name = Theme.label(row, title, { size = 16, color = Theme.TEXT })
	name.Size = UDim2.new(0.6, 0, 0, 22)
	local value =
		Theme.label(row, "", { size = 15, bold = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Right })
	value.Position = UDim2.new(1, -90, 0, 0)
	value.Size = UDim2.fromOffset(90, 22)

	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(8, 43)
	track.Size = UDim2.new(1, -108, 0, 6)
	track.BackgroundColor3 = Theme.MUTED
	track.BackgroundTransparency = 0.5
	track.BorderSizePixel = 0
	Theme.corner(track, 3)
	track.Parent = row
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

	local reset = Theme.button(row, "Reset", 14)
	reset.Position = UDim2.new(1, -78, 0, 24)
	reset.Size = UDim2.fromOffset(74, 44)
	reset.Activated:Connect(function()
		Settings.set(key, range.default)
	end)

	local function show()
		local v = Settings.get(key)
		local t = (v - range.low) / (range.high - range.low)
		fill.Size = UDim2.fromScale(t, 1)
		knob.Position = UDim2.fromScale(t, 0.5)
		value.Text = format(v)
	end
	show()
	keep(Settings.changed:Connect(function(changed)
		if changed == key then
			show()
		end
	end))

	local hit = Instance.new("TextButton") -- taller than the track, so it is easy to grab
	hit.AnchorPoint = Vector2.new(0, 0.5)
	hit.Position = UDim2.new(0, -10, 0.5, 0)
	hit.Size = UDim2.new(1, 20, 0, 44)
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.ZIndex = 3
	hit.Parent = track
	hit.NextSelectionLeft, hit.NextSelectionRight = hit, hit -- left and right move the slider on a gamepad
	local function playSample()
		if sample then
			Sounds.play(sample)
		end
	end
	local dragging = false
	local function drag(x: number)
		local t = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		Settings.set(key, range.low + t * (range.high - range.low))
	end
	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	keep(hit.InputBegan:Connect(function(input)
		if isPointer(input) then
			dragging = true
			drag(input.Position.X)
		end
	end))
	keep(UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			drag(input.Position.X)
		end
	end))
	keep(UserInputService.InputEnded:Connect(function(input)
		if dragging and isPointer(input) then
			dragging = false
			playSample()
		end
	end))
	keep(UserInputService.InputBegan:Connect(function(input)
		local dir = if input.KeyCode == Enum.KeyCode.DPadLeft
			then -1
			elseif input.KeyCode == Enum.KeyCode.DPadRight then 1
			else 0
		if dir ~= 0 and GuiService.SelectedObject == hit then
			local step = (range.high - range.low) * SLIDER_STEP
			Settings.set(key, math.clamp(Settings.get(key) + dir * step, range.low, range.high))
			playSample()
		end
	end))
end

-- Lifted glass with gold words when open, plain glass otherwise.
local function styleTab(button: TextButton, open: boolean)
	button.BackgroundColor3 = if open then Theme.GLASS_LIFT else Theme.GLASS
	button.TextColor3 = if open then Theme.GOLD else Theme.PARCHMENT
	Theme.stroke(button, Theme.GOLD, if open then 2 else 1, if open then 0 else 0.6)
end

local function groupOf(action: string): number
	local lower = string.lower(action)
	for i, group in GROUPS do
		for _, word in group.words do
			if string.find(lower, word, 1, true) then
				return i
			end
		end
	end
	return #GROUPS
end

local function build(): ScreenGui
	local gui = Theme.screen("Settings", 70) -- above the tome menu (60)
	gui.Enabled = false
	-- Dims what is behind: the tome menu's text would read through the glass. Larger than the screen, so it also covers
	-- the top bar and a notch.
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.BackgroundColor3 = Theme.INK
	shade.BackgroundTransparency = 0.4
	shade.BorderSizePixel = 0
	shade.Position = UDim2.fromScale(-0.5, -0.5)
	shade.Size = UDim2.fromScale(2, 2)
	shade.Parent = gui
	local panel = Theme.panel(gui, "Window")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(1, -24, 1, -24)
	panel.Active = true -- a click stays in the window
	panel.SelectionGroup = true -- a gamepad stays inside the window
	panel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(WIDTH, HEIGHT)
	limit.Parent = panel
	local title = Theme.label(panel, "Settings", { size = 24, title = true, color = Theme.GOLD })
	title.Position = UDim2.fromOffset(20, 12)
	title.Size = UDim2.fromOffset(200, 32)
	local function close()
		gui.Enabled = false
	end
	Theme.sealButton(panel).Activated:Connect(close)

	local bar = Instance.new("Frame")
	bar.Name = "Tabs"
	bar.BackgroundTransparency = 1
	bar.Position = UDim2.fromOffset(12, 56)
	bar.Size = UDim2.new(1, -24, 0, 44)
	bar.Parent = panel
	local barLayout = Instance.new("UIListLayout")
	barLayout.FillDirection = Enum.FillDirection.Horizontal
	barLayout.Padding = UDim.new(0, 4)
	barLayout.SortOrder = Enum.SortOrder.LayoutOrder
	barLayout.Parent = bar

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(8, 108)
	body.Size = UDim2.new(1, -16, 1, -116)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.ScrollBarThickness = 5
	body.ScrollBarImageColor3 = Theme.GOLD
	body.ScrollBarImageTransparency = 0
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.Parent = panel
	pad(body, 8, 4, 14, 8)
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = body

	local current = "Audio"
	local leaving: Player? = nil
	local conns: { RBXScriptConnection } = {}
	local statsRun = 0
	local tabButtons: { [string]: TextButton } = {}

	local function keep(conn: RBXScriptConnection)
		table.insert(conns, conn)
	end

	local function heading(order: number, text: string)
		textLabel(body, text, { size = 18, title = true, color = Theme.GOLD }, UDim2.fromScale(1, 0)).LayoutOrder =
			order
	end

	local function showAudio()
		for i, volume in VOLUMES do
			sliderRow(body, i, volume.key, volume.title, percent, keep, volume.sample)
		end
	end

	local function showGraphics()
		local row = flowRow(body, 1)
		textLabel(row, "Graphics quality", { size = 16, color = Theme.TEXT }, UDim2.new(1, -156, 0, 0))
		local tier = Theme.button(row, tierLabel(), 14)
		tier.Size = UDim2.fromOffset(146, 44)
		tier.Activated:Connect(function()
			Quality.cycle()
			tier.Text = tierLabel()
			local key = if UserInputService.PreferredInput == Enum.PreferredInput.Touch
				then "QualityPhone"
				else "QualityPc"
			Settings.set(key, if Quality.tier() == "Auto" then 0 else table.find(TIER_IDS, tierId()) or 0)
		end)
		keep(Players.LocalPlayer:GetAttributeChangedSignal("QualityTier"):Connect(function()
			tier.Text = tierLabel()
		end))
		sliderRow(body, 2, "MinimapSize", "Minimap size", pixels, keep)
		local stats = textLabel(body, "", { size = 14, color = Theme.MUTED }, UDim2.fromScale(1, 0))
		stats.LayoutOrder = 3
		statsRun += 1 -- a quick tab change leaves one loop, not two
		local run = statsRun
		task.spawn(function()
			while stats.Parent and gui.Enabled and statsRun == run do
				local dt = RunService.RenderStepped:Wait() -- one frame sampled every STATS_TICK
				local ping = math.floor(Players.LocalPlayer:GetNetworkPing() * 1000 + 0.5)
				stats.Text = `{math.floor(1 / math.max(dt, 1e-3) + 0.5)} FPS   {ping} ms`
				task.wait(STATS_TICK)
			end
		end)
	end

	local function showControls()
		local input = UserInputService.PreferredInput
		local grouped: { { { string } } } = {}
		for i = 1, #GROUPS do
			grouped[i] = {}
		end
		local lines: { { string } } = if input == Enum.PreferredInput.Touch
			then TOUCH
			elseif input == Enum.PreferredInput.Gamepad then Controls.GAMEPAD
			else Controls.KEYBOARD
		for _, line in lines do
			table.insert(grouped[groupOf(line[2])], line)
		end
		local order = 0
		for i, group in GROUPS do
			if #grouped[i] > 0 then
				order += 1
				heading(order, group.title)
				for _, line in grouped[i] do
					order += 1
					local row = flowRow(body, order)
					local plate = Instance.new("Frame")
					plate.BackgroundColor3 = Theme.GLASS_LIFT
					plate.BorderSizePixel = 0
					plate.AutomaticSize = Enum.AutomaticSize.Y
					plate.Size = UDim2.fromScale(0.36, 0)
					Theme.corner(plate, 3)
					Theme.stroke(plate, Theme.GOLD, 1, 0.35)
					pad(plate, 6, 6, 6, 6)
					plate.Parent = row
					textLabel(
						plate,
						line[1],
						{ size = 14, bold = true, color = Theme.TEXT, alignX = Enum.TextXAlignment.Center },
						UDim2.fromScale(1, 0)
					)
					textLabel(row, line[2], { size = 14, color = Theme.TEXT }, UDim2.new(0.64, -10, 0, 0))
				end
			end
		end
	end

	local function showPlayers()
		local order = 0
		for _, other in Players:GetPlayers() do
			if other ~= leaving then
				order += 1
				local rank = other:GetAttribute("ReaderRank")
				local row = flowRow(body, order)
				textLabel(
					row,
					other.DisplayName,
					{ size = 14, bold = true, color = Theme.TEXT },
					UDim2.fromScale(0.4, 0)
				)
				textLabel(
					row,
					`@{other.Name}{if rank then `  Reader {rank}` else ""}`,
					{ size = 14, color = Theme.TEXT },
					UDim2.new(0.6, -10, 0, 0)
				)
			end
		end
	end

	local pages: { [string]: () -> () } =
		{ Audio = showAudio, Graphics = showGraphics, Controls = showControls, Players = showPlayers }

	local function render(tab: string)
		for _, conn in conns do
			conn:Disconnect()
		end
		table.clear(conns)
		for _, child in body:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		statsRun += 1
		for name, button in tabButtons do
			styleTab(button, name == tab)
		end
		pages[tab]()
		body.CanvasPosition = Vector2.zero
	end

	for i, name in TABS do
		local button = Theme.button(bar, name, 17)
		button.LayoutOrder = i
		button.Size = UDim2.new(0.25, -3, 1, 0)
		button.AutoButtonColor = false
		tabButtons[name] = button
		button.Activated:Connect(function()
			current = name
			render(name)
		end)
	end

	Players.PlayerAdded:Connect(function()
		if gui.Enabled and current == "Players" then
			render(current)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if gui.Enabled and current == "Players" then
			leaving = player
			render(current)
			leaving = nil
		end
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if gui.Enabled and current == "Controls" then
			render(current)
		end
	end)
	-- While the window is open B closes it, and the D-pad only moves in it: in the world its keys also splint a limb,
	-- drop a beacon and use an item.
	local keys = Instance.new("InputContext")
	keys.Name = "SettingsKeys"
	keys.Priority = 2000
	keys.Sink = true
	keys.Enabled = false
	local function action(name: string, codes: { Enum.KeyCode }): InputAction
		local made = Instance.new("InputAction")
		made.Name = name
		made.Type = Enum.InputActionType.Bool
		for _, code in codes do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = code
			binding.Parent = made
		end
		made.Parent = keys
		return made
	end
	action("CloseSettings", { Enum.KeyCode.ButtonB }).Pressed:Connect(close)
	action("MoveInSettings", {
		Enum.KeyCode.DPadLeft,
		Enum.KeyCode.DPadRight,
		Enum.KeyCode.DPadUp,
		Enum.KeyCode.DPadDown,
	})
	keys.Parent = ReplicatedStorage

	local before: GuiObject? = nil -- what a gamepad had selected when the window opened
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		keys.Enabled = gui.Enabled
		local selected = GuiService.SelectedObject
		if not gui.Enabled then
			if before and before:IsDescendantOf(game) and (not selected or selected:IsDescendantOf(gui)) then
				GuiService.SelectedObject = before
			end
			before = nil
			return
		end
		before = selected
		render(current) -- ranks, tier and keys change while the window is shut
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = tabButtons[current]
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

-- Tab is this window's key now, so Roblox's own player list goes: the window lists the players instead. The volumes
-- scale AudioMix.BUSES from the values the table had before any change.
function SettingsPanel.start()
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
	local body = Instance.new("SoundGroup")
	body.Name = "CharacterSounds"
	body.Parent = SoundService
	local function join(item: Instance)
		local parent = item.Parent -- nil when the character is gone again before this runs
		if parent and parent.Name == "HumanoidRootPart" and item:IsA("Sound") and BODY_SOUNDS[item.Name] then
			item.SoundGroup = body
		end
	end
	workspace.DescendantAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		for _, item in if root then root:GetChildren() else {} do
			join(item)
		end
	end
	for _, volume in VOLUMES do
		for _, bus in volume.buses do
			baseGain[bus] = AudioMix.BUSES[bus]
		end
	end
	local function apply(key: string)
		for _, volume in VOLUMES do
			if volume.key == key then
				for _, bus in volume.buses do
					AudioMix.BUSES[bus] = baseGain[bus] * Settings.get(key) / 100
				end
			end
		end
		body.Volume = AudioMix.BUSES.Master * AudioMix.BUSES.Sfx
	end
	for _, volume in VOLUMES do
		apply(volume.key)
	end
	Settings.changed:Connect(apply)
end

return SettingsPanel
