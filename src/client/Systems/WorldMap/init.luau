--!strict
-- Full-screen parchment world map drawn from WorldLayout data, with game-icons for places. Opens with M (Input Action System), the
-- bottom-right map button or a MapKiosk prompt. Zones are named only once discovered; unlocked waystones travel.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneRules = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Icons = require(script.Parent.Parent.Icons)
local Theme = require(script.Parent.Parent.Theme)
local Minimap = require(script.Parent.Minimap)

local HALF = WorldLayout.HALF
-- Background map image hook: a square contour/hillshade render of the whole world (north up, covering -HALF..HALF on
-- both axes) as "rbxassetid://<id>". Empty shows plain parchment under the zone boxes.
local MAP_IMAGE = "rbxassetid://79367386712914" -- art/renders/WorldMapParchment.png (tools/map/render_worldmap.py)
local MAX_SCALE = 0.4 -- px per stud
local LABEL_MIN_PX = 90 -- a zone label shows once its box is this wide on screen
local OVER, UNDER = "Overworld", "Underground"
local SEA = Color3.fromRGB(92, 74, 50)
local PAPER = Color3.fromRGB(222, 205, 168)
local WATER = Color3.fromRGB(120, 160, 180)
local INK = Color3.fromRGB(60, 44, 24)

type Item = {
	frame: GuiObject,
	wx: number,
	wz: number,
	w: number?, -- stud size of a box item; nil for a fixed-size marker
	d: number?,
	layer: string,
	label: TextLabel?,
	minPx: number?, -- label shows only at this on-screen width
	show: (() -> boolean)?,
}

local player = Players.LocalPlayer

local WorldMap = {}

local gui: ScreenGui
local view: Frame
local world: Frame
local hint: TextLabel
local confirm: Frame
local confirmText: TextLabel
local confirmId = ""
local items: { Item } = {}
local zoneRects: { [string]: { frame: Frame, label: TextLabel, zone: any, crest: Frame? } } = {}
local stoneMarks: { { id: string, dot: Frame, label: TextLabel } } = {}
local arrow: Frame
local golem: TextLabel
local tabs: { [string]: TextButton } = {}
local closeButton: TextButton
local layer = OVER
local center = Vector2.zero
local scale = 0.05
local minScale = 0.05
local isOpen = false
local dragging = false
local pinchStart = 1
local closeContext: InputContext

local function discovered(): { [string]: boolean }
	return ZoneRules.decode(player:GetAttribute("ZonesDiscovered"))
end

local function unlocked(id: string): boolean
	if id == "Hub" then
		return true
	end
	local text = player:GetAttribute("WaystonesUnlocked")
	return type(text) == "string" and table.find(string.split(text, ","), id) ~= nil
end

local function toScreen(wx: number, wz: number): Vector2
	return view.AbsoluteSize / 2 + (Vector2.new(wx, wz) - center) * scale
end

local function layout()
	minScale = math.min(view.AbsoluteSize.X, view.AbsoluteSize.Y) / (2 * HALF) * 0.95
	scale = math.clamp(scale, minScale, MAX_SCALE)
	local limit = HALF
	center = Vector2.new(math.clamp(center.X, -limit, limit), math.clamp(center.Y, -limit, limit))
	for _, item in items do
		local on = item.layer == layer and (item.show == nil or item.show())
		item.frame.Visible = on
		if on then
			local at = toScreen(item.wx, item.wz)
			item.frame.Position = UDim2.fromOffset(math.floor(at.X), math.floor(at.Y))
			if item.w and item.d then
				item.frame.Size = UDim2.fromOffset(math.max(2, item.w * scale), math.max(2, item.d * scale))
				if item.label and item.minPx then
					item.label.Visible = item.w * scale >= item.minPx
				end
			end
		end
	end
	local half = HALF * scale
	local origin = toScreen(0, 0)
	world.Position = UDim2.fromOffset(origin.X, origin.Y)
	world.Size = UDim2.fromOffset(half * 2, half * 2)
	world.Visible = layer == OVER
end

local function paint()
	local seen = discovered()
	for _, entry in zoneRects do
		local found = seen[entry.zone.id] == true
		entry.frame.BackgroundColor3 = if found then Theme.GOLD else Theme.INK
		entry.frame.BackgroundTransparency = if found then 0.82 else 0.5
		local kingdom = Kingdoms.BY_ID[entry.zone.id]
		entry.label.Text = if found then (if kingdom then kingdom.name else entry.zone.name) else ""
		if entry.crest then
			entry.crest.Visible = found
		end
	end
	for _, mark in stoneMarks do
		local open = unlocked(mark.id)
		mark.dot.BackgroundColor3 = if open then Theme.GOLD else Theme.MUTED
		mark.dot.BackgroundTransparency = if open then 0 else 0.55
		mark.label.TextTransparency = if open then 0 else 1
	end
end

local function setOpen(open: boolean)
	if open == isOpen or not gui then
		return
	end
	if open then
		Theme.claimPanel(function()
			setOpen(false)
		end)
	end
	isOpen = open
	gui.Enabled = open
	closeContext.Enabled = open
	confirm.Visible = false
	if not open and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil -- else the gamepad keeps driving a hidden screen
	end
	if open then
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = closeButton
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		layer = if root and root:IsA("BasePart") and root.Position.Y < WorldLayout.UNDER_Y / 2 then UNDER else OVER
		scale = 0
		center = Vector2.zero
		paint()
		layout()
		for name, tab in tabs do
			tab.BackgroundTransparency = if name == layer then 0.1 else 0.6
		end
	end
end

local function zoomAt(factor: number, anchor: Vector2)
	local before = center + (anchor - view.AbsoluteSize / 2) / scale
	scale = math.clamp(scale * factor, minScale, MAX_SCALE)
	center = before - (anchor - view.AbsoluteSize / 2) / scale
	layout()
end

local function addItem(item: Item)
	item.frame.Parent = view
	table.insert(items, item)
end

local function marker(size: number, color: Color3, round: boolean): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	if round then
		Theme.corner(frame, size)
	else
		frame.Rotation = 45
	end
	return frame
end

local function tag(parent: GuiObject, text: string, dy: number): TextLabel
	local label = Theme.label(
		parent,
		text,
		{ size = 14, bold = true, color = Color3.fromRGB(60, 44, 24), alignX = Enum.TextXAlignment.Center }
	)
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0.5, dy)
	label.Size = UDim2.fromOffset(180, 18)
	label.TextStrokeTransparency = 1
	label.TextWrapped = false
	return label
end

local function build()
	gui = Theme.screen("WorldMap", 30)
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- keep the buttons off notches and Roblox's own buttons
	gui.Enabled = false
	view = Instance.new("Frame")
	view.Name = "View"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundColor3 = SEA
	view.BorderSizePixel = 0
	view.ClipsDescendants = true
	view.Active = true
	view.Parent = gui

	world = Instance.new("Frame")
	world.AnchorPoint = Vector2.new(0.5, 0.5)
	world.BackgroundColor3 = PAPER
	world.BorderSizePixel = 0
	Theme.stroke(world, Color3.fromRGB(60, 44, 24), 3, 0)
	world.Parent = view
	local backdrop = Instance.new("ImageLabel")
	backdrop.Name = "MapImage"
	backdrop.BackgroundTransparency = 1
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Image = MAP_IMAGE
	backdrop.ScaleType = Enum.ScaleType.Stretch
	backdrop.Visible = MAP_IMAGE ~= ""
	backdrop.ZIndex = 0
	backdrop.Parent = world

	-- Zone boxes, biggest first so small ones sit on top of the ones around them.
	local zones: { any } = table.clone(WorldLayout.ZONES)
	table.sort(zones, function(a, b)
		return (a.max.X - a.min.X) * (a.max.Z - a.min.Z) > (b.max.X - b.min.X) * (b.max.Z - b.min.Z)
	end)
	for rank, zone in zones do
		local w, d = zone.max.X - zone.min.X, zone.max.Z - zone.min.Z
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BorderSizePixel = 0
		frame.ZIndex = 1 + rank
		Theme.stroke(frame, Theme.GOLD, 1, 0.4)
		local label = tag(frame, "", 0)
		label.ZIndex = 100 + rank
		if math.max(w, d) >= 2000 then
			label.AnchorPoint = Vector2.new(0.5, 0)
			label.Position = UDim2.new(0.5, 0, 0, 10 + rank * 2)
		else
			label.AnchorPoint = Vector2.new(0.5, 0.5)
		end
		local crest: Frame? = nil
		local kingdom = Kingdoms.BY_ID[zone.id]
		if kingdom then -- a kingdom's crest hangs under its name; it shows with the label once the realm is found
			local disc = Instance.new("Frame")
			disc.Name = "Crest"
			disc.AnchorPoint = Vector2.new(0.5, 0)
			disc.Position = UDim2.new(0.5, 0, 1, 2)
			disc.Size = UDim2.fromOffset(26, 26)
			disc.BackgroundColor3 = kingdom.crest.color
			disc.BorderSizePixel = 0
			disc.ZIndex = 110 + rank
			Theme.corner(disc, 13)
			Theme.stroke(disc, INK, 1.5, 0)
			Icons.image(disc, kingdom.crest.image, kingdom.crest.trim).ZIndex = 111 + rank
			disc.Visible = false
			disc.Parent = label
			crest = disc
		end
		zoneRects[zone.id] = { frame = frame, label = label, zone = zone, crest = crest }
		addItem({
			frame = frame,
			wx = (zone.min.X + zone.max.X) / 2,
			wz = (zone.min.Z + zone.max.Z) / 2,
			w = w,
			d = d,
			layer = zone.layer,
			label = label,
			minPx = LABEL_MIN_PX,
		})
	end

	for _, lake in WorldLayout.LAKES do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = WATER
		frame.BorderSizePixel = 0
		frame.ZIndex = 120
		Theme.corner(frame, 1000)
		addItem({ frame = frame, wx = lake.c.X, wz = lake.c.Y, w = lake.r * 2, d = lake.r * 2, layer = OVER })
	end

	-- Points of interest show only inside zones the player has found.
	local boxes: { any } = WorldLayout.ZONES
	for key, at in WorldLayout.POI :: { [string]: Vector2 } do
		local zone = ZoneRules.zoneAt(boxes, Vector3.new(at.X, 0, at.Y))
		local image = Icons.POI[key]
		local mark: Frame
		if image then
			mark = marker(26, PAPER, true)
			Theme.stroke(mark, INK, 1.5, 0)
			Icons.image(mark, image, INK).ZIndex = 131
		else
			mark = marker(9, Color3.fromRGB(110, 70, 40), false)
		end
		mark.ZIndex = 130
		local text = string.gsub(key, "(%l)(%u)", "%1 %2")
		local label = tag(mark, string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2), 8)
		label.TextSize = 12
		if image then
			label.Position = UDim2.new(0.5, 0, 1, 2)
		else
			label.Rotation = -45
			label.Position = UDim2.new(0.5, 0, 0.5, 14)
		end
		addItem({
			frame = mark,
			wx = at.X,
			wz = at.Y,
			layer = OVER,
			show = function()
				return zone ~= nil and discovered()[zone.id] == true
			end,
		})
	end

	for _, stone in WorldLayout.WAYSTONES do
		local button = Instance.new("TextButton") -- invisible 44 px touch target around the 22 px stone
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Size = UDim2.fromOffset(44, 44)
		button.Text = ""
		button.BackgroundTransparency = 1
		button.AutoButtonColor = false
		button.BorderSizePixel = 0
		button.ZIndex = 140
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5, 0.5)
		dot.Size = UDim2.fromOffset(22, 22)
		dot.BorderSizePixel = 0
		dot.ZIndex = 140
		Theme.corner(dot, 11)
		Theme.stroke(dot, INK, 2, 0)
		Icons.image(dot, Icons.WAYSTONE, INK).ZIndex = 141
		dot.Parent = button
		local label = tag(button, stone.label, 14)
		button.Activated:Connect(function()
			if unlocked(stone.id) then
				confirmId = stone.id
				confirmText.Text = `Travel to {stone.label}?`
				confirm.Visible = true
			end
		end)
		table.insert(stoneMarks, { id = stone.id, dot = dot, label = label })
		addItem({ frame = button, wx = stone.at.X, wz = stone.at.Y, layer = stone.layer })
	end

	local beaconMark = marker(14, Color3.fromRGB(255, 236, 190), true) -- the local sky beacon (Minimap)
	beaconMark.ZIndex = 145
	Theme.stroke(beaconMark, INK, 2, 0)
	local beaconItem: Item
	beaconItem = {
		frame = beaconMark,
		wx = 0,
		wz = 0,
		layer = OVER,
		show = function()
			local at = Minimap.beacon()
			if at then
				beaconItem.wx, beaconItem.wz = at.X, at.Z
			end
			return at ~= nil
		end,
	}
	addItem(beaconItem)

	-- Live markers: the player arrow and the Golem.
	arrow = Instance.new("Frame")
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(20, 20)
	arrow.BackgroundTransparency = 1
	arrow.ZIndex = 160
	local shaft = Instance.new("Frame")
	shaft.AnchorPoint = Vector2.new(0.5, 0.5)
	shaft.Position = UDim2.fromScale(0.5, 0.62)
	shaft.Size = UDim2.fromOffset(5, 12)
	shaft.BackgroundColor3 = Theme.EMBER
	shaft.BorderSizePixel = 0
	shaft.ZIndex = 160
	shaft.Parent = arrow
	local tip = marker(10, Theme.EMBER, false)
	tip.Position = UDim2.fromScale(0.5, 0.2)
	tip.ZIndex = 160
	tip.Parent = arrow
	arrow.Parent = view

	golem = Theme.label(view, "", { size = 16 })
	golem.AnchorPoint = Vector2.new(0.5, 0.5)
	golem.Size = UDim2.fromOffset(30, 30)
	golem.BackgroundTransparency = 0
	golem.BackgroundColor3 = Color3.fromRGB(150, 140, 126)
	golem.ZIndex = 150
	Theme.corner(golem, 15)
	Theme.stroke(golem, Theme.EMBER, 2, 0)
	Icons.image(golem, Icons.GOLEM, Color3.fromRGB(40, 30, 20)).ZIndex = 151
	golem.Visible = false

	-- Top bar: layer tabs and close.
	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.fromScale(1, 0.14)
	bar.ZIndex = 200
	bar.Parent = gui
	local barMin = Instance.new("UISizeConstraint")
	barMin.MinSize = Vector2.new(0, 56)
	barMin.Parent = bar
	local tabRow = Instance.new("Frame")
	tabRow.BackgroundTransparency = 1
	tabRow.AnchorPoint = Vector2.new(0.5, 0.5)
	tabRow.Position = UDim2.fromScale(0.5, 0.5)
	tabRow.Size = UDim2.fromScale(0.36, 0.8)
	tabRow.ZIndex = 200
	tabRow.Parent = bar
	local tabBounds = Instance.new("UISizeConstraint")
	tabBounds.MinSize = Vector2.new(240, 44)
	tabBounds.MaxSize = Vector2.new(340, 60)
	tabBounds.Parent = tabRow
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.Padding = UDim.new(0.04, 0)
	row.Parent = tabRow
	for _, name in { OVER, UNDER } do
		local tab = Theme.button(tabRow, name, 16)
		tab.Size = UDim2.fromScale(0.48, 1)
		tab.ZIndex = 200
		tab.Activated:Connect(function()
			layer = name
			for other, button in tabs do
				button.BackgroundTransparency = if other == layer then 0.1 else 0.6
			end
			layout()
		end)
		tabs[name] = tab
	end
	local close = Theme.button(bar, "Close", 16)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.fromScale(0.98, 0.5)
	close.Size = UDim2.fromScale(0.13, 0.8)
	close.ZIndex = 200
	local closeBounds = Instance.new("UISizeConstraint")
	closeBounds.MinSize = Vector2.new(84, 44)
	closeBounds.MaxSize = Vector2.new(120, 60)
	closeBounds.Parent = close
	closeButton = close
	close.Activated:Connect(function()
		setOpen(false)
	end)

	hint = Theme.label(gui, "", { size = 14, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center })
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.fromScale(0.5, 0.99)
	hint.Size = UDim2.fromScale(0.9, 0.07)
	local hintMin = Instance.new("UISizeConstraint")
	hintMin.MinSize = Vector2.new(0, 22)
	hintMin.Parent = hint
	hint.ZIndex = 200

	local credit = Theme.label(gui, Icons.CREDIT, { size = 12, color = Theme.PARCHMENT })
	credit.AnchorPoint = Vector2.new(0, 1)
	credit.Position = UDim2.fromScale(0.01, 0.92) -- above the centred hint line, clear of it on phones
	credit.Size = UDim2.fromScale(0.6, 0.08)
	local creditMin = Instance.new("UISizeConstraint")
	creditMin.MinSize = Vector2.new(0, 16)
	creditMin.Parent = credit
	credit.TextTransparency = 0.35
	credit.ZIndex = 200

	confirm = Theme.panel(gui, "Confirm")
	confirm.AnchorPoint = Vector2.new(0.5, 0.5)
	confirm.Position = UDim2.fromScale(0.5, 0.5)
	confirm.Size = UDim2.fromScale(0.5, 0.4)
	local confirmBounds = Instance.new("UISizeConstraint")
	confirmBounds.MinSize = Vector2.new(260, 140)
	confirmBounds.MaxSize = Vector2.new(420, 190)
	confirmBounds.Parent = confirm
	confirm.BackgroundTransparency = 0.05
	confirm.ZIndex = 300
	confirm.Visible = false
	confirmText = Theme.label(
		confirm,
		"",
		{ size = 20, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
	)
	confirmText.Position = UDim2.fromScale(0.05, 0.08)
	confirmText.Size = UDim2.fromScale(0.9, 0.42)
	confirmText.ZIndex = 301
	local go = Theme.button(confirm, "Travel", 18)
	go.Position = UDim2.fromScale(0.05, 0.58)
	go.Size = UDim2.fromScale(0.43, 0.34)
	go.ZIndex = 301
	go.Activated:Connect(function()
		local id = confirmId
		confirm.Visible = false
		setOpen(false)
		Net.fireServer("Waystones.Travel", id, true)
	end)
	local stay = Theme.button(confirm, "Cancel", 18)
	stay.Position = UDim2.fromScale(0.52, 0.58)
	stay.Size = UDim2.fromScale(0.43, 0.34)
	stay.ZIndex = 301
	stay.Activated:Connect(function()
		confirm.Visible = false
	end)
end

local function updateHint()
	local mode = UserInputService.PreferredInput
	hint.Text = if mode == Enum.PreferredInput.Touch
		then "Drag to move the map, pinch to zoom"
		elseif mode == Enum.PreferredInput.Gamepad then "Press B to close"
		else "Drag to move, scroll to zoom, M to close"
end

local function live()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local under = root.Position.Y < WorldLayout.UNDER_Y / 2
		arrow.Visible = (layer == UNDER) == under
		if arrow.Visible then
			local at = toScreen(root.Position.X, root.Position.Z)
			arrow.Position = UDim2.fromOffset(at.X, at.Y)
			local look = root.CFrame.LookVector
			arrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
		end
	else
		arrow.Visible = false
	end
	local pos = workspace:GetAttribute("GolemPos") -- set by RoamingBoss; the golem model is never read (it can stream out)
	local at: Vector2? = if typeof(pos) == "Vector3"
		then Vector2.new(pos.X, pos.Z)
		elseif typeof(pos) == "Vector2" then pos
		else nil
	golem.Visible = layer == OVER and workspace:GetAttribute("GolemAlive") == true and at ~= nil
	if golem.Visible and at then
		local s = toScreen(at.X, at.Y)
		golem.Position = UDim2.fromOffset(s.X, s.Y)
	end
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "WorldMapOpen"
	context.Priority = 1
	local open = Instance.new("InputAction")
	open.Name = "ToggleMap"
	open.Type = Enum.InputActionType.Bool
	open.Parent = context
	local key = Instance.new("InputBinding")
	key.KeyCode = Enum.KeyCode.M
	key.Parent = open
	local pad = Instance.new("InputBinding")
	pad.KeyCode = Enum.KeyCode.ButtonSelect
	pad.Parent = open
	context.Parent = ReplicatedStorage
	open.Pressed:Connect(function()
		if player:GetAttribute("IntroDone") then -- not over the title screen or the cinematic
			setOpen(not isOpen)
		end
	end)

	closeContext = Instance.new("InputContext")
	closeContext.Name = "WorldMapClose"
	closeContext.Priority = 100
	closeContext.Sink = true
	closeContext.Enabled = false
	local shut = Instance.new("InputAction")
	shut.Name = "CloseMap"
	shut.Type = Enum.InputActionType.Bool
	shut.Parent = closeContext
	for _, code in { Enum.KeyCode.Escape, Enum.KeyCode.ButtonB } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = shut
	end
	closeContext.Parent = ReplicatedStorage
	shut.Pressed:Connect(function()
		setOpen(false)
	end)
end

local function makeButton()
	local screen = Theme.screen("MapButton", 4)
	local button = Theme.button(screen, "Map", 16)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Size = UDim2.fromOffset(56, 56)
	button.Activated:Connect(function()
		setOpen(not isOpen)
	end)
	local function place()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		button.Visible = touch -- desktop opens it from the CombatHud system menu (M), clear of the skill cluster
		button.Position = if touch then Theme.touchRowPosition(0) else UDim2.new(1, -16, 1, -16)
		button.Text = if touch then "Map" else "Map (M)"
		button.Size = if touch then UDim2.fromOffset(56, 56) else UDim2.fromOffset(86, 44)
	end
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		place()
		if hint then
			updateHint()
		end
	end)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
end

local function attachKiosk(inst: Instance)
	local part = if inst:IsA("BasePart")
		then inst
		elseif inst:IsA("Model") then inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
		else nil
	if not part or part:FindFirstChild("MapPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MapPrompt"
	prompt.ActionText = "Open map"
	prompt.ObjectText = "World map"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function()
		setOpen(true)
	end)
end

function WorldMap.start()
	build()
	makeInput()
	makeButton()
	updateHint()

	view.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
		end
	end)
	view.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoomAt(if input.Position.Z > 0 then 1.25 else 0.8, UserInputService:GetMouseLocation())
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
			center -= Vector2.new(input.Delta.X, input.Delta.Y) / scale
			layout()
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
	UserInputService.TouchPinch:Connect(function(_, pinch, _, state)
		if not isOpen then
			return
		end
		if state == Enum.UserInputState.Begin then
			pinchStart = scale
		else
			dragging = false
			local target = math.clamp(pinchStart * pinch, minScale, MAX_SCALE)
			zoomAt(target / scale, view.AbsoluteSize / 2)
		end
	end)
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	player:GetAttributeChangedSignal("ZonesDiscovered"):Connect(paint)
	player:GetAttributeChangedSignal("WaystonesUnlocked"):Connect(paint)
	RunService.RenderStepped:Connect(function()
		if isOpen then
			live()
			if scale == 0 or scale ~= scale then
				layout()
			end
		end
	end)

	CollectionService:GetInstanceAddedSignal("MapKiosk"):Connect(attachKiosk)
	for _, inst in CollectionService:GetTagged("MapKiosk") do
		attachKiosk(inst)
	end
end

function WorldMap.toggle()
	setOpen(not isOpen)
end

return WorldMap
