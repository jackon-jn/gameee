--!strict
-- Round minimap (top-left, north up) over the world-map parchment, plus a client-only sky beacon (B) that also shows on it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneRules = require(ReplicatedStorage.Shared.ZoneDiscovery)
local TaggedSet = require(script.Parent.Parent.TaggedSet)
local Theme = require(script.Parent.Parent.Theme)

local HALF = WorldLayout.HALF
local MAP_IMAGE = "rbxassetid://117112162176674" -- art/renders/worldmap.png: the plain map; WorldMap shows the parchment version
local SIZE, SIZE_TOUCH, ZOOM = 168, 120, 2.5
local STUDS_PER_PX = 3.5 -- constant: zooming grows the frame, so it shows more area, not bigger things
local TICK = 1 / 20
local ISLAND_Y = 3000 -- the player's island floats above this; there B is the build toggle
local BEAM_HEIGHT, RANGE, AHEAD = 600, 2000, 60
local BEACON_GOLD = Color3.fromRGB(255, 236, 190)
local HOLD_TO_ZOOM = 0.15 -- seconds Z must be held before zoom starts; a shorter press is the quick item
local MARGIN = 12
local NAME_HEIGHT = 18
local ROLE_MARK: { [string]: { letter: string, color: Color3 } } = {
	Blacksmith = { letter = "B", color = Color3.fromRGB(224, 106, 60) },
	Potions = { letter = "P", color = Color3.fromRGB(120, 200, 140) },
	Inn = { letter = "I", color = Color3.fromRGB(220, 190, 130) },
	BloodlineAltar = { letter = "A", color = Color3.fromRGB(190, 120, 220) },
	Outpost = { letter = "O", color = Color3.fromRGB(150, 190, 230) },
}

local player = Players.LocalPlayer
local Minimap = {}

local beaconAt: Vector3? = nil
local beaconPart: Part? = nil
local ring: Part? = nil
local zoomed = false
local zoomHeld = 0 -- ticket of the current Z press, so a late delay from an earlier press does nothing
local tapEvent = Instance.new("BindableEvent")
local zoneNames: { [string]: string } = {}
local regionLabel: TextLabel
local unlockedStones: { [string]: boolean } = {}
local npcMarks: { [BasePart]: Frame } = {}
local landmarkMarks: { [BasePart]: Frame } = {}
local touchMode = false
local holder: Frame
local clip: CanvasGroup
local rim: Frame
local backdrop: ImageLabel
local arrow: TextLabel
local beaconDot: Frame
local tapButton: TextButton
local beaconButton: TextButton
local stoneDots: { { dot: Frame, x: number, z: number } } = {}

-- Fires when Z is pressed and released within HOLD_TO_ZOOM (CombatHud turns it into the quick item).
Minimap.quickTap = tapEvent.Event

function Minimap.beacon(): Vector3?
	return beaconAt
end

-- Right edge of the unzoomed map in its TopbarSafeInsets screen, for top-row panels that must clear it.
function Minimap.rightEdge(): number
	return MARGIN + (if UserInputService.PreferredInput == Enum.PreferredInput.Touch then SIZE_TOUCH else SIZE)
end

local function rootPart(): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function dot(size: number, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = 3
	Theme.corner(frame, size)
	Theme.stroke(frame, Theme.INK, 1, 0)
	frame.Parent = clip
	return frame
end

local function resize()
	touchMode = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local size = (if touchMode then SIZE_TOUCH else SIZE) * (if zoomed then ZOOM else 1)
	holder.Size = UDim2.fromOffset(size, size)
	regionLabel.Position = UDim2.fromOffset(MARGIN, MARGIN + size + 2)
	Theme.corner(clip, size / 2)
	Theme.corner(rim, size / 2)
	tapButton.Visible = touchMode
	beaconButton.Visible = touchMode
	beaconButton.Position = Theme.touchRowPosition(3)
end

local function setZoom(on: boolean)
	zoomed = on
	resize()
end

local function build()
	local screen = Theme.screen("Minimap", 5)
	screen.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	holder = Instance.new("Frame")
	holder.Name = "Minimap"
	holder.Position = UDim2.fromOffset(MARGIN, MARGIN)
	holder.BackgroundTransparency = 1
	holder.Parent = screen

	clip = Instance.new("CanvasGroup") -- a Frame's ClipsDescendants ignores UICorner; a CanvasGroup clips to the circle
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundColor3 = Theme.INK
	clip.BorderSizePixel = 0
	Theme.stroke(clip, Theme.GOLD, 3, 0)
	clip.Parent = holder

	backdrop = Instance.new("ImageLabel")
	backdrop.AnchorPoint = Vector2.new(0.5, 0.5)
	backdrop.BackgroundTransparency = 1
	backdrop.Size = UDim2.fromOffset(2 * HALF / STUDS_PER_PX, 2 * HALF / STUDS_PER_PX)
	backdrop.Image = MAP_IMAGE
	backdrop.ScaleType = Enum.ScaleType.Stretch
	backdrop.Parent = clip

	for _, stone in WorldLayout.WAYSTONES do
		if stone.layer == "Overworld" then
			table.insert(stoneDots, { dot = dot(7, Theme.GOLD), x = stone.at.X, z = stone.at.Y })
		end
	end
	beaconDot = dot(9, BEACON_GOLD)
	beaconDot.Visible = false

	arrow =
		Theme.label(clip, "▲", { size = 16, bold = true, color = Theme.EMBER, alignX = Enum.TextXAlignment.Center })
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.fromScale(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(20, 20)
	arrow.ZIndex = 5

	rim = Instance.new("Frame") -- dark inner rim over the picture
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	rim.Size = UDim2.new(1, -4, 1, -4)
	rim.BackgroundTransparency = 1
	rim.ZIndex = 6
	Theme.stroke(rim, Theme.INK, 3, 0.15)
	rim.Parent = holder

	local north =
		Theme.label(holder, "N", { size = 14, bold = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center })
	north.AnchorPoint = Vector2.new(0.5, 0.5)
	north.Position = UDim2.fromScale(0.5, 0.06)
	north.Size = UDim2.fromOffset(16, 16)
	north.ZIndex = 7

	tapButton = Instance.new("TextButton") -- touch: tap the map to grow or shrink it
	tapButton.Size = UDim2.fromScale(1, 1)
	tapButton.BackgroundTransparency = 1
	tapButton.Text = ""
	tapButton.ZIndex = 8
	tapButton.Parent = holder
	tapButton.Activated:Connect(function()
		setZoom(not zoomed)
	end)

	regionLabel = Theme.label(screen, "", { size = 15, title = true, color = Theme.PARCHMENT })
	regionLabel.Size = UDim2.fromOffset(240, NAME_HEIGHT)
	regionLabel.TextStrokeColor3 = Theme.INK -- readable over bright sky
	regionLabel.TextStrokeTransparency = 0

	local buttonScreen = Theme.screen("BeaconButton", 4)
	beaconButton = Theme.button(buttonScreen, "Beacon", 14)
	beaconButton.AnchorPoint = Vector2.new(1, 1)
	beaconButton.Size = UDim2.fromOffset(56, 56)
end

local function dropBeacon()
	local root = rootPart()
	if not root or root.Position.Y > ISLAND_Y then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local camera = workspace.CurrentCamera
	local at: Vector3? = nil
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * RANGE, params)
		at = hit and hit.Position
	end
	if not at then
		local flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		local spot = root.Position + (if flat.Magnitude > 0 then flat.Unit else Vector3.zAxis) * AHEAD
		local hit = workspace:Raycast(spot + Vector3.new(0, 200, 0), Vector3.new(0, -600, 0), params)
		at = if hit then hit.Position else Vector3.new(spot.X, root.Position.Y - 3, spot.Z)
	end
	local pos = at :: Vector3
	beaconAt = pos
	if not beaconPart then
		local anchor = Instance.new("Part")
		anchor.Name = "LocalBeacon"
		anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
		anchor.Transparency = 1
		anchor.Size = Vector3.one
		local low, high = Instance.new("Attachment"), Instance.new("Attachment")
		high.Position = Vector3.new(0, BEAM_HEIGHT, 0)
		low.Parent, high.Parent = anchor, anchor
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Width0, beam.Width1 = 5, 5
		beam.Color = ColorSequence.new(BEACON_GOLD)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.08, 0.35),
			NumberSequenceKeypoint.new(0.85, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = anchor
		local disc = Instance.new("Part")
		disc.Name = "Ring"
		disc.Shape = Enum.PartType.Cylinder
		disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch = true, false, false, false
		disc.Material = Enum.Material.Neon
		disc.Color = Theme.GOLD
		disc.Transparency = 0.45
		disc.Size = Vector3.new(0.4, 22, 22)
		disc.Parent = anchor
		ring = disc
		anchor.Parent = workspace
		beaconPart = anchor
	end
	(beaconPart :: Part).CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0))
	if ring then
		ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	end
end

local function redraw()
	local worldMap = player.PlayerGui:FindFirstChild("WorldMap")
	local root = rootPart()
	holder.Visible = root ~= nil and not (worldMap and worldMap:IsA("ScreenGui") and worldMap.Enabled)
	if not root or not holder.Visible then
		return
	end
	local p = root.Position
	backdrop.Position = UDim2.new(0.5, -p.X / STUDS_PER_PX, 0.5, -p.Z / STUDS_PER_PX)
	for _, entry in stoneDots do
		entry.dot.Position = UDim2.new(0.5, (entry.x - p.X) / STUDS_PER_PX, 0.5, (entry.z - p.Z) / STUDS_PER_PX)
	end
	for part, mark in npcMarks do
		local at = part.Position
		mark.Position = UDim2.new(0.5, (at.X - p.X) / STUDS_PER_PX, 0.5, (at.Z - p.Z) / STUDS_PER_PX)
	end
	for part, mark in landmarkMarks do
		local at = part.Position
		mark.Position = UDim2.new(0.5, (at.X - p.X) / STUDS_PER_PX, 0.5, (at.Z - p.Z) / STUDS_PER_PX)
	end
	beaconDot.Visible = beaconAt ~= nil
	if beaconAt then
		beaconDot.Position = UDim2.new(0.5, (beaconAt.X - p.X) / STUDS_PER_PX, 0.5, (beaconAt.Z - p.Z) / STUDS_PER_PX)
	end
	local look = workspace.CurrentCamera.CFrame.LookVector
	arrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "Minimap"
	local function action(name: string, key: Enum.KeyCode, pad: Enum.KeyCode): InputAction
		local act = Instance.new("InputAction")
		act.Name = name
		act.Type = Enum.InputActionType.Bool
		act.Parent = context
		for _, code in { key, pad } do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = code
			binding.Parent = act
		end
		return act
	end
	local zoom = action("MinimapZoom", Enum.KeyCode.Z, Enum.KeyCode.DPadRight)
	zoom.Pressed:Connect(function()
		zoomHeld += 1
		local mine = zoomHeld
		task.delay(HOLD_TO_ZOOM, function()
			if zoomHeld == mine and not zoomed then
				setZoom(true)
			end
		end)
	end)
	zoom.Released:Connect(function()
		zoomHeld += 1 -- cancels a pending zoom
		if zoomed then
			setZoom(false)
		else
			tapEvent:Fire()
		end
	end)
	action("DropBeacon", Enum.KeyCode.B, Enum.KeyCode.DPadDown).Pressed:Connect(dropBeacon)
	context.Parent = ReplicatedStorage
end

local function showRegion()
	local id = player:GetAttribute("Zone")
	regionLabel.Text = if type(id) == "string" then zoneNames[id] or "" else ""
end

local function updateLandmarks()
	unlockedStones = ZoneRules.decode(player:GetAttribute("WaystonesUnlocked"))
	for part, mark in landmarkMarks do
		local id = part:GetAttribute("RevealBy")
		mark.Visible = type(id) == "string" and unlockedStones[id] == true
	end
end

local function addNpc(part: BasePart)
	local role = part:GetAttribute("Role")
	local info = if type(role) == "string" then ROLE_MARK[role] else nil
	local mark = dot(14, if info then info.color else Theme.MUTED)
	local letter = Theme.label(
		mark,
		if info then info.letter else "?",
		{ size = 10, bold = true, color = Theme.INK, alignX = Enum.TextXAlignment.Center }
	)
	letter.Size = UDim2.fromScale(1, 1)
	letter.ZIndex = 4
	npcMarks[part] = mark
end

local function addLandmark(part: BasePart)
	local mark = dot(10, BEACON_GOLD)
	mark.Rotation = 45
	mark.Visible = false
	landmarkMarks[part] = mark
	updateLandmarks()
end

local function dropMark(marks: { [BasePart]: Frame }, part: BasePart)
	local mark = marks[part]
	if mark then
		mark:Destroy()
		marks[part] = nil
	end
end

function Minimap.start()
	for _, zone in WorldLayout.ZONES do
		zoneNames[zone.id] = zone.name
	end
	build()
	showRegion()
	player:GetAttributeChangedSignal("Zone"):Connect(showRegion)
	player:GetAttributeChangedSignal("WaystonesUnlocked"):Connect(updateLandmarks)
	TaggedSet.watch("NPC_Anchor", addNpc, function(part)
		dropMark(npcMarks, part)
	end)
	TaggedSet.watch("VistaLandmark", addLandmark, function(part)
		dropMark(landmarkMarks, part)
	end)
	makeInput()
	resize()
	beaconButton.Activated:Connect(dropBeacon)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(resize)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	local elapsed = 0
	RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= TICK then
			elapsed = 0
			redraw()
		end
	end)
end

return Minimap
