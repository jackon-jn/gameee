--!strict
-- Island build mode: a 4-stud grid ghost under the pointer, rotate, level, place, and remove (50% refund). Only the
-- server decides; the ghost is a preview. Mouse: click places. Touch: tap moves the ghost, the Place button commits.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local C = require(ReplicatedStorage.Shared.IslandCatalog)
local Net = require(ReplicatedStorage.Shared.Net)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)
local Steady = require(script.Parent.Parent.Parent.Steady)
local Theme = require(script.Parent.Parent.Parent.Theme)

local player = Players.LocalPlayer

local LOOK_EVERY = 0.25 -- seconds between looks at whether the player is on their island

local Build = {}

local gui: ScreenGui
local bar: Frame
local entry: TextButton
local active = false
local removing = false
local selected = "Floor"
local rot = 0
local level = 0
local ghost: Model? = nil
local ghostKey = ""
local tapAt: Vector2? = nil
local hover: Highlight? = nil
local status: TextLabel
local levelLabel: TextLabel
local pieceButtons: { [string]: TextButton } = {}
local update: () -> ()
local frames: RBXScriptConnection? = nil -- only while building

local function origin(): Vector3?
	local at = player:GetAttribute("IslandOrigin")
	return if typeof(at) == "Vector3" then at else nil
end

local function onOwnIsland(): boolean
	local o = origin()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not o or not root or not root:IsA("BasePart") then
		return false
	end
	local p = root.Position
	return Vector2.new(p.X - o.X, p.Z - o.Z).Magnitude <= C.NEAR_ISLAND and math.abs(p.Y - o.Y) <= 60
end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost, ghostKey = nil, ""
	end
	if hover then
		hover.Adornee = nil
	end
end

local function setActive(on: boolean)
	if on then
		Theme.claimPanel(function() -- one panel at a time: the shop, the bag or any other window ends building
			if active then
				setActive(false)
			end
		end)
	end
	active = on
	if frames then
		frames:Disconnect()
		frames = nil
	end
	if on then
		frames = RunService.RenderStepped:Connect(update)
	end
	player:SetAttribute("KeysTaken", if on then true else nil) -- R turns the piece: the abilities stay quiet
	bar.Visible = on
	entry.Text = if on then "Stop building" else "Build"
	-- the build bar covers the bottom-centre stack: hide the hotbar and the vitals while it is open
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hotbar = playerGui and playerGui:FindFirstChild("Hotbar")
	if hotbar and hotbar:IsA("ScreenGui") then
		hotbar.Enabled = not on
	end
	local vitals = playerGui and playerGui:FindFirstChild("CombatHud") and playerGui.CombatHud:FindFirstChild("Vitals")
	if vitals and vitals:IsA("GuiObject") then
		vitals.Visible = not on
	end
	if not on then
		clearGhost()
	end
end

local function refreshBar()
	levelLabel.Text = `Level {level}`
	for id, button in pieceButtons do
		local def = C.PIECES[id]
		local price = ReputationConfig.shown(player, def.cost)
		button.Text = `{def.name}\n{if price then `{price}g` else "Wanted"}`
		button.BackgroundTransparency = if id == selected and not removing then 0 else 0.5
	end
end

-- Screen point the pointer is at, as a viewport point for ViewportPointToRay.
local function pointer(): Vector2
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		return tapAt or (workspace.CurrentCamera :: Camera).ViewportSize / 2
	end
	return UserInputService:GetMouseLocation()
end

local function ray(): Ray?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local at = pointer()
	return camera:ViewportPointToRay(at.X, at.Y)
end

-- Grid cell of the piece's low corner under the pointer, or nil when the ray misses the building plane.
local function targetCell(): (number?, number?)
	local o, r, def = origin(), ray(), C.PIECES[selected]
	if not o or not r or not def or math.abs(r.Direction.Y) < 1e-3 then
		return nil, nil
	end
	local planeY = o.Y + level * C.LEVEL_H + (if def.slot == "floor" then 0 else C.FLOOR_THICK)
	local t = (planeY - r.Origin.Y) / r.Direction.Y
	if t <= 0 then
		return nil, nil
	end
	local hit = r.Origin + r.Direction * t
	local fw, fd = C.footprint(def, rot)
	local x = math.round((hit.X - o.X) / C.CELL - fw / 2)
	local z = math.round((hit.Z - o.Z) / C.CELL - fd / 2)
	return math.clamp(x, -C.GRID_HALF, C.GRID_HALF - fw), math.clamp(z, -C.GRID_HALF, C.GRID_HALF - fd)
end

local function pieceUnderPointer(): Model?
	local r = ray()
	if not r then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if player.Character then { player.Character } else {}
	local hit = workspace:Raycast(r.Origin, r.Direction * 600, params)
	local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	if model and model:GetAttribute("IslandPiece") == true and model:GetAttribute("Owner") == player.UserId then
		return model
	end
	return nil
end

update = function()
	local o = origin()
	if not o then
		return
	end
	if removing then
		clearGhost()
		hover = hover or Instance.new("Highlight")
		local h = hover :: Highlight
		h.Parent = workspace
		h.FillColor = Theme.EMBER
		h.Adornee = pieceUnderPointer()
		return
	end
	if hover then
		hover.Adornee = nil
	end
	local x, z = targetCell()
	if not x or not z then
		clearGhost()
		return
	end
	local key = `{selected}:{x}:{z}:{level}:{rot}`
	if key ~= ghostKey then
		clearGhost()
		local model = C.build(selected, x, z, level, rot, o, true)
		model.Parent = workspace
		ghost = model
		ghostKey = key
	end
end

local function commit()
	if removing then
		local model = pieceUnderPointer()
		if model then
			Net.fireServer(
				"PlayerIsland.Remove",
				model:GetAttribute("X"),
				model:GetAttribute("Z"),
				model:GetAttribute("Level"),
				model:GetAttribute("Slot")
			)
		end
		return
	end
	local x, z = targetCell()
	if x and z then
		Net.fireServer("PlayerIsland.Place", selected, x, z, level, rot)
	end
end

local function toolButton(parent: Instance, text: string, width: number, order: number, action: () -> ()): TextButton
	local button = Theme.button(parent, text, 15)
	button.LayoutOrder = order
	button.Size = UDim2.fromOffset(width, 44)
	button.Activated:Connect(action)
	return button
end

local function row(parent: Instance, height: number, order: number): Frame
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, -12, 0, height)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, Theme.SPACE.s)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	frame.Parent = parent
	return frame
end

function Build.say(ok: boolean, text: string)
	if status then
		status.Text = text
		status.TextColor3 = if ok then Theme.GOLD else Theme.LOSS
	end
end

function Build.start()
	gui = Theme.screen("IslandBuild", 9)
	entry = Theme.button(gui, "Build", 16)
	entry.AnchorPoint = Vector2.new(0, 1)
	entry.Position = UDim2.new(0, 16, 1, -16)
	entry.Size = UDim2.fromOffset(110, 44)
	entry.Visible = false
	entry.Activated:Connect(function()
		setActive(not active)
	end)

	bar = Theme.panel(gui, "Bar")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -68)
	bar.Size = UDim2.new(0.96, 0, 0, 170)
	bar.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(680, 170)
	limit.Parent = bar
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = bar
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.Parent = bar

	status = Theme.label(
		bar,
		"Pick a piece, aim, then place.",
		{ size = 14, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
	)
	status.LayoutOrder = 1
	status.Size = UDim2.new(1, -12, 0, 20)

	local scroll = Instance.new("ScrollingFrame")
	scroll.LayoutOrder = 2
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.new(1, -12, 0, 52)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	scroll.ScrollingDirection = Enum.ScrollingDirection.X
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Theme.GOLD
	local pieces = Instance.new("UIListLayout")
	pieces.FillDirection = Enum.FillDirection.Horizontal
	pieces.Padding = UDim.new(0, Theme.SPACE.s)
	pieces.SortOrder = Enum.SortOrder.LayoutOrder
	pieces.Parent = scroll
	scroll.Parent = bar
	for i, id in C.ORDER do
		local def = C.PIECES[id]
		local button = Theme.button(scroll, def.name, 13)
		button.LayoutOrder = i
		button.Size = UDim2.fromOffset(100, 44)
		button.Activated:Connect(function()
			selected, removing = id, false
			refreshBar()
		end)
		pieceButtons[id] = button
	end

	local controls = row(bar, 44, 3)
	toolButton(controls, "Rotate", 78, 1, function()
		rot = (rot + 1) % 4
	end)
	toolButton(controls, "Lvl -", 62, 2, function()
		level = math.max(0, level - 1)
		refreshBar()
	end)
	levelLabel = Theme.label(controls, "Level 0", { size = 14, alignX = Enum.TextXAlignment.Center })
	levelLabel.LayoutOrder = 3
	levelLabel.Size = UDim2.fromOffset(60, 40)
	toolButton(controls, "Lvl +", 62, 4, function()
		level = math.min(C.MAX_LEVEL, level + 1)
		refreshBar()
	end)
	toolButton(controls, "Remove", 78, 5, function()
		removing = not removing
		refreshBar()
	end)
	toolButton(controls, "Place", 78, 6, commit)
	refreshBar()
	for _, attribute in { "Reputation", "Bounty", "Debt" } do -- the prices follow the player's name
		player:GetAttributeChangedSignal(attribute):Connect(refreshBar)
	end

	-- Keys go through the Input Action System: R rotates, B toggles building.
	local context = Instance.new("InputContext")
	context.Name = "IslandBuild"
	local spin = Instance.new("InputAction")
	spin.Name = "RotatePiece"
	spin.Type = Enum.InputActionType.Bool
	spin.Parent = context
	local spinKey = Instance.new("InputBinding")
	spinKey.KeyCode = Enum.KeyCode.R
	spinKey.Parent = spin
	local toggle = Instance.new("InputAction")
	toggle.Name = "ToggleBuild"
	toggle.Type = Enum.InputActionType.Bool
	toggle.Parent = context
	local toggleKey = Instance.new("InputBinding")
	toggleKey.KeyCode = Enum.KeyCode.B
	toggleKey.Parent = toggle
	context.Parent = ReplicatedStorage
	spin.Pressed:Connect(function()
		if active then
			rot = (rot + 1) % 4
		end
	end)
	toggle.Pressed:Connect(function()
		if onOwnIsland() and player:GetAttribute("BagOpen") ~= true then
			setActive(not active)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not active or processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			commit()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			tapAt = Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
		end
	end)
	task.spawn(function()
		while true do
			Steady.step("Build", function()
				local home = onOwnIsland()
				if active and not home then
					setActive(false)
				end
				entry.Visible = home
			end)
			task.wait(LOOK_EVERY)
		end
	end)
end

return Build
