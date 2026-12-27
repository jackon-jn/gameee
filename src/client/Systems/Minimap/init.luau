--!strict
-- Round minimap (top-right, or top-left on phones whose right edge is full of skill buttons; north up) over the painted world tiles (MapArt), plus a client-only
-- sky beacon (B, or Track on the world map) that also shows on it, clamped to the rim when far away, and as a marker
-- with the distance over the world (BeaconMark). Custom map pins show as their icon, mini-boss lairs carry a check once
-- beaten, and the stone WayGuide suggests is ringed. Clicking it opens the world map; its size is the MinimapSize
-- setting (Settings panel).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MapPinData = require(ReplicatedStorage.Shared.MapPinData)
local Book = require(ReplicatedStorage.Shared.MemoryBook)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Villages = require(ReplicatedStorage.Shared.Villages)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneRules = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Icons = require(script.Parent.Parent.Icons)
local MapArt = require(script.Parent.Parent.MapArt)
local Settings = require(script.Parent.Parent.Settings)
local TaggedSet = require(script.Parent.Parent.TaggedSet)
local Theme = require(script.Parent.Parent.Theme)
local Banners = require(script.Parent.Banners)
local MemoryBook = require(script.Parent.MemoryBook)
local WayGuide = require(script.Parent.WayGuide)
local BeaconMark = require(script.BeaconMark)

local HALF = WorldLayout.HALF
local ZOOM = 2.5
local ZOOM_MAX = 0.7 -- the held-Z zoom never grows past this share of the screen height
local STUDS_PER_PX = 3.5 -- constant: zooming grows the frame, so it shows more area, not bigger things
local TICK = 1 / 20
local GUIDE_TICK = 0.5 -- seconds between asking WayGuide for the suggested stone
local ISLAND_Y = 3000 -- the player's island floats above this; there B is the build toggle
local BEAM_HEIGHT, RANGE, AHEAD = 600, 2000, 60
local BEACON_GOLD = Color3.fromRGB(255, 236, 190)
local HOLD_TO_ZOOM = 0.15 -- seconds Z must be held before zoom starts; a shorter press is the quick item
local MARGIN = 12
local CARD_WIDTH = 260
local NAME_HEIGHT = 18
-- What stands where: a picture in the role's colour. A side-request giver keeps "!", the usual quest mark.
local ROLE_MARK: { [string]: { icon: string?, image: string?, hud: string?, color: Color3 } } = {
	Blacksmith = { icon = "Blade", color = Color3.fromRGB(224, 106, 60) },
	Potions = { icon = "HealingDraught", color = Color3.fromRGB(120, 200, 140) },
	Inn = { icon = "HoneyBread", color = Color3.fromRGB(220, 190, 130) },
	BloodlineAltar = { image = Icons.CHAPTER.Blood, color = Color3.fromRGB(190, 120, 220) },
	Outpost = { icon = "Defense", color = Color3.fromRGB(150, 190, 230) },
	Townsfolk = { color = Color3.fromRGB(232, 190, 92) },
	Board = { hud = "Scroll", color = Color3.fromRGB(232, 190, 92) }, -- a request board
}

local player = Players.LocalPlayer
local SHORT_WINDOW = 700 -- px: below this height the full-size map would reach down to the skills
local PHONE_SHARE = 0.28

local Minimap = {}

local beaconAt: Vector3? = nil
local SEEK_EVERY = 2 -- seconds between looks for a tracked spot's ground
local seeking: thread? = nil
local beaconPart: Part? = nil
local ring: Part? = nil
local zoomed = false
local zoomHeld = 0 -- ticket of the current Z press, so a late delay from an earlier press does nothing
local tapEvent = Instance.new("BindableEvent")
local resizedEvent = Instance.new("BindableEvent")
local zoneNames: { [string]: string } = {}
local regionLabel: TextLabel
local unlockedStones: { [string]: boolean } = {}
local npcMarks: { [BasePart]: Frame } = {}
local landmarkMarks: { [BasePart]: Frame } = {}
local boardMarks: { [BasePart]: Frame } = {}
local keeperMarks: { { mark: Frame, at: Vector2 } } = {} -- the villages' sellers of first-aid kits
local huntAt: Vector2? = nil -- the place of the running hunt (Journal.Data's hunt row); nil without one
local huntDot: Frame
local holder: Frame
local clip: CanvasGroup
local rim: Frame
local backdrop: Frame
local arrow: ImageLabel
local beaconDot: ImageLabel
local pinMarks: { { mark: ImageLabel, x: number, z: number } } = {}
local tapButton: TextButton
local stoneDots: { { id: string, dot: ImageLabel, x: number, z: number } } = {}
local lairMarks: { { id: string, mark: ImageLabel, check: Frame, x: number, z: number } } = {}
local guideRing: ImageLabel
local guideStone: { x: number, z: number }? = nil -- the stone WayGuide suggests, ringed

-- Fires when Z is pressed and released within HOLD_TO_ZOOM (CombatHud turns it into the quick item).
Minimap.quickTap = tapEvent.Event

function Minimap.beacon(): Vector3?
	return beaconAt
end

-- The hunted beast's place, for both maps. Nil while the beacon stands on it (a rally there): one mark, not two.
function Minimap.hunt(): Vector2?
	local at, beacon = huntAt, beaconAt
	if at and beacon and (Vector2.new(beacon.X, beacon.Z) - at).Magnitude < 1 then
		return nil
	end
	return at
end

function Minimap.huntArt(size: number): Frame
	local mark = Instance.new("Frame")
	mark.Name = "Hunt"
	mark.Size = UDim2.fromOffset(size, size)
	mark.BackgroundColor3 = Theme.INK
	mark.BorderSizePixel = 0
	Theme.corner(mark, size)
	Theme.stroke(mark, Theme.EMBER, 2, 0)
	Icons.image(mark, Icons.GOLEM, Theme.EMBER)
	return mark
end

local function readHunt(raw: any)
	if type(raw) ~= "table" or type(raw.side) ~= "table" then
		return
	end
	huntAt = nil
	for _, row in raw.side do
		if type(row) == "table" and row.key == "side:hunt" then
			for _, site in WorldLayout.WILD_SITES do
				if site.id == row.site then
					huntAt = site.at
				end
			end
		end
	end
end

-- Fires after the map changes size (setting, input type, zoom).
Minimap.resized = resizedEvent.Event

-- Unzoomed diameter in px: the MinimapSize setting, smaller on touch screens and in a short window.
function Minimap.size(): number
	local size = Settings.get("MinimapSize")
	local view = workspace.CurrentCamera.ViewportSize
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if view.Y < SHORT_WINDOW or touch then
		size = math.round(size * PlayerSettings.TOUCH_SCALE)
	end
	-- a phone gives the map at most this share of its height
	local phone = touch and math.min(view.X, view.Y) <= 500
	return if phone then math.min(size, math.floor(view.Y * PHONE_SHARE)) else size
end

-- Top edge of the map: MARGIN under the Roblox top bar (its screen uses CoreUISafeInsets with the top-bar inset).
Minimap.MARGIN = MARGIN
Minimap.openMap = nil :: (() -> ())? -- set by WorldMap; a tap on the minimap calls it

-- Top-right, except on a phone: its skill buttons climb the right edge, so the map keeps to the left there.
local function onRight(): boolean
	local view = workspace.CurrentCamera.ViewportSize
	return UserInputService.PreferredInput ~= Enum.PreferredInput.Touch or math.min(view.X, view.Y) > 500
end

-- The touch menu row's distance from the right screen edge: left of the map, or of the time banner on a phone.
function Minimap.menuInset(): number
	return MARGIN + (if onRight() then Minimap.size() else Banners.CHIP_WIDTH) + 8
end

-- Where the quest card goes: its x from the left screen edge, and how wide it may be.
function Minimap.cardSpan(screenWidth: number): (number, number)
	if onRight() then
		return MARGIN, CARD_WIDTH
	end
	local x = MARGIN + Minimap.size() + 10
	return x, math.clamp(screenWidth - x - Minimap.menuInset() - 2 * 44 - 14, 150, CARD_WIDTH) -- clear of the menu row
end

-- A one-line message on a phone: the centre x and width of the gap between the map and the menu row, so it covers
-- neither. nil where the map is on the right and the screen's middle is free.
function Minimap.lineSpan(screenWidth: number): (number?, number)
	if onRight() then
		return nil, 0
	end
	local x, width = Minimap.cardSpan(screenWidth)
	return x + width / 2, width
end

-- Where a small card tied to the map goes (anchor, position): left of the map's foot, or on its foot on a phone.
function Minimap.footSpot(): (Vector2, UDim2)
	local size = Minimap.size()
	if onRight() then
		return Vector2.new(1, 1), UDim2.new(1, -MARGIN - size - 10, 0, MARGIN + size)
	end
	return Vector2.new(0.5, 1), UDim2.fromOffset(MARGIN + size / 2, MARGIN + size)
end

-- The free space under the map's texts, or under the time badge on a phone: its centre's px from the right screen edge,
-- and its top.
function Minimap.underSpot(): (number, number)
	if onRight() then
		-- as drawn now, so a zoomed map pushes it down; another system may ask before the map is built
		local size = if holder then holder.Size.X.Offset else Minimap.size()
		return -MARGIN - size / 2, MARGIN + size + Banners.CHIP_UNDER + NAME_HEIGHT + 6
	end
	return -MARGIN - Banners.CHIP_WIDTH / 2, MARGIN + Banners.CHIP_TALL + 6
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
	local size = Minimap.size()
	if zoomed then
		size = math.max(size, math.min(size * ZOOM, workspace.CurrentCamera.ViewportSize.Y * ZOOM_MAX))
	end
	holder.Size = UDim2.fromOffset(size, size)
	local right = onRight()
	local side = if right then 1 else 0
	local inset = if right then -MARGIN else MARGIN
	holder.AnchorPoint = Vector2.new(side, 0)
	holder.Position = UDim2.new(side, inset, 0, MARGIN)
	-- on the right side the time badge sits on the map's lower rim, with the region's name under it
	local centre = inset + (if right then -size / 2 else size / 2)
	regionLabel.Position = UDim2.new(side, centre, 0, MARGIN + size + (if right then Banners.CHIP_UNDER else 6))
	-- beside a phone's map the quest card and the Chronicler start 10 px off it, and the screen's edge is as near
	regionLabel.Size = UDim2.fromOffset(if right then 200 else size + 16, NAME_HEIGHT)
	regionLabel.TextScaled = not right -- a long region name shrinks instead of being cut
	Banners.placeTime(centre, if right then MARGIN + size else nil)
	resizedEvent:Fire()
end

local function setZoom(on: boolean)
	zoomed = on
	resize()
end

local function build()
	local screen = Theme.screen("Minimap", 5)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- with the top-bar inset: starts under the Roblox buttons
	holder = Instance.new("Frame")
	holder.Name = "Minimap"
	holder.BackgroundTransparency = 1
	holder.Parent = screen

	clip = Instance.new("CanvasGroup") -- a Frame's ClipsDescendants ignores UICorner; a CanvasGroup clips to the circle
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundColor3 = Theme.INK
	clip.BorderSizePixel = 0
	Theme.stroke(clip, Theme.INK, 2, 0.2)
	Theme.corner(clip).CornerRadius = UDim.new(0.5, 0) -- a circle at any size
	clip.Parent = holder

	backdrop = Instance.new("Frame")
	backdrop.AnchorPoint = Vector2.new(0.5, 0.5)
	backdrop.BackgroundTransparency = 1
	backdrop.Size = UDim2.fromOffset(2 * HALF / STUDS_PER_PX, 2 * HALF / STUDS_PER_PX)
	backdrop.Parent = clip
	MapArt.tiles(backdrop)

	for _, stone in WorldLayout.WAYSTONES do
		if stone.layer == "Overworld" then
			local mark = MapArt.image(clip, "way", 20)
			mark.ZIndex = 3
			table.insert(stoneDots, { id = stone.id, dot = mark, x = stone.at.X, z = stone.at.Y })
		end
	end
	guideRing = MapArt.image(clip, "ring", 30)
	guideRing.ZIndex = 4
	guideRing.Visible = false
	for _, lair in WorldLayout.MINIBOSSES do
		local mark = MapArt.image(clip, "boss", 16)
		mark.ImageColor3 = Color3.fromRGB(255, 140, 120)
		mark.ZIndex = 3
		local check = Instance.new("Frame") -- tiny gold check on a dark disc
		check.AnchorPoint = Vector2.new(0.5, 0.5)
		check.Position = UDim2.fromScale(0.9, 0.1)
		check.Size = UDim2.fromOffset(10, 10)
		check.BackgroundColor3 = Theme.INK
		check.BorderSizePixel = 0
		check.ZIndex = 4
		check.Visible = false
		Theme.corner(check, 5)
		Theme.stroke(check, Theme.GOLD, 1, 0.2)
		local tick = Theme.label(
			check,
			"✓",
			{ size = 8, bold = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center }
		)
		tick.Size = UDim2.fromScale(1, 1)
		tick.ZIndex = 5
		check.Parent = mark
		table.insert(
			lairMarks,
			{ id = "mini:" .. lair.id, mark = mark, check = check, x = lair.home.X, z = lair.home.Y }
		)
	end
	huntDot = Minimap.huntArt(20)
	huntDot.AnchorPoint = Vector2.new(0.5, 0.5)
	huntDot.ZIndex = 3
	huntDot.Visible = false
	huntDot.Parent = clip
	beaconDot = MapArt.image(clip, "ring", 24)
	beaconDot.ZIndex = 4
	beaconDot.Visible = false

	arrow = MapArt.image(clip, "arrow", 40)
	arrow.Position = UDim2.fromScale(0.5, 0.5)
	arrow.ZIndex = 5

	local shade = Instance.new("Frame") -- soft dark edge so the rim reads against bright ground
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundTransparency = 1
	shade.ZIndex = 6
	shade.Parent = clip
	Theme.stroke(shade, Theme.INK, 10, 0.55)

	rim = Instance.new("Frame") -- dark inner rim over the picture
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	rim.Size = UDim2.new(1, -4, 1, -4)
	rim.BackgroundTransparency = 1
	rim.ZIndex = 6
	Theme.corner(rim).CornerRadius = UDim.new(0.5, 0)
	Theme.stroke(rim, Theme.EDGE, 1, Theme.EDGE_ALPHA) -- thin inner line inside the thick outer one: an engraved bezel
	rim.Parent = holder
	local outer = Instance.new("Frame")
	outer.AnchorPoint = Vector2.new(0.5, 0.5)
	outer.Position = UDim2.fromScale(0.5, 0.5)
	outer.Size = UDim2.new(1, 8, 1, 8)
	outer.BackgroundTransparency = 1
	outer.ZIndex = 6
	Theme.corner(outer).CornerRadius = UDim.new(0.5, 0)
	Theme.stroke(outer, Theme.INK, 2, 0.2)
	outer.Parent = holder

	local plate = Instance.new("Frame") -- north marker sitting on the bezel
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Position = UDim2.fromScale(0.5, 0)
	plate.Size = UDim2.fromOffset(20, 20)
	plate.BackgroundColor3 = Theme.INK
	plate.Rotation = 45
	plate.ZIndex = 7
	Theme.stroke(plate, Theme.EDGE, 1.5, 0)
	plate.Parent = holder
	local north =
		Theme.label(holder, "N", { size = 13, title = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center })
	north.AnchorPoint = Vector2.new(0.5, 0.5)
	north.Position = UDim2.fromScale(0.5, 0)
	north.Size = UDim2.fromOffset(16, 16)
	north.ZIndex = 8

	tapButton = Instance.new("TextButton") -- click or tap the map to open the world map
	tapButton.Size = UDim2.fromScale(1, 1)
	tapButton.BackgroundTransparency = 1
	tapButton.Text = ""
	tapButton.ZIndex = 8
	tapButton.Parent = holder
	tapButton.Activated:Connect(function()
		if zoomed then
			setZoom(false)
		end
		if Minimap.openMap then
			Minimap.openMap() -- set by WorldMap, which requires this module
		end
	end)

	regionLabel = Theme.label(
		screen,
		"",
		{ size = 15, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
	)
	regionLabel.AnchorPoint = Vector2.new(0.5, 0)
	regionLabel.Size = UDim2.fromOffset(200, NAME_HEIGHT)
end

local function placeBeacon(pos: Vector3, look: BeaconMark.Look?)
	beaconAt = pos
	BeaconMark.show(pos, look or { glyph = "flag", color = BEACON_GOLD, note = "" })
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

local function groundAt(x: number, z: number): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if player.Character then { player.Character :: Instance } else {}
	local hit = workspace:Raycast(Vector3.new(x, 2000, z), Vector3.new(0, -2600, 0), params)
	return hit and hit.Position
end

local function stopSeeking()
	if seeking then
		task.cancel(seeking)
		seeking = nil
	end
end

-- Track a spot from the world map (nil clears it). The ground there may not be streamed in: the beam then starts at
-- the player's height (it is tall enough to see either way) and drops to the ground once that is there.
function Minimap.setBeacon(x: number?, z: number?, look: BeaconMark.Look?)
	stopSeeking()
	if not x or not z then
		beaconAt = nil
		BeaconMark.hide()
		if beaconPart then
			beaconPart:Destroy()
			beaconPart, ring = nil, nil
		end
		return
	end
	local root = rootPart()
	local ground = groundAt(x, z)
	placeBeacon(ground or Vector3.new(x, if root then root.Position.Y - 3 else 0, z), look)
	if not ground then
		seeking = task.spawn(function()
			local found: Vector3?
			repeat
				task.wait(SEEK_EVERY)
				found = groundAt(x, z)
			until found
			seeking = nil
			placeBeacon(found :: Vector3, look)
		end)
	end
end

function Minimap.dropBeacon()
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
	stopSeeking()
	placeBeacon(at :: Vector3)
end

local function updatePins()
	for _, entry in pinMarks do
		entry.mark:Destroy()
	end
	table.clear(pinMarks)
	for _, pin in MapPinData.decode(player:GetAttribute("MapPins")) do
		local mark = MapArt.image(clip, MapArt.pinGlyph(pin.i), 18)
		mark.ImageColor3 = MapArt.PIN_COLORS[pin.c] or Theme.PARCHMENT
		mark.ZIndex = 3
		table.insert(pinMarks, { mark = mark, x = pin.x, z = pin.z })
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
	for _, entry in pinMarks do
		entry.mark.Position = UDim2.new(0.5, (entry.x - p.X) / STUDS_PER_PX, 0.5, (entry.z - p.Z) / STUDS_PER_PX)
	end
	for _, entry in lairMarks do
		entry.mark.Position = UDim2.new(0.5, (entry.x - p.X) / STUDS_PER_PX, 0.5, (entry.z - p.Z) / STUDS_PER_PX)
	end
	local guide = guideStone
	guideRing.Visible = guide ~= nil
	if guide then
		guideRing.Position = UDim2.new(0.5, (guide.x - p.X) / STUDS_PER_PX, 0.5, (guide.z - p.Z) / STUDS_PER_PX)
	end
	for part, mark in npcMarks do
		local at = part.Position
		mark.Position = UDim2.new(0.5, (at.X - p.X) / STUDS_PER_PX, 0.5, (at.Z - p.Z) / STUDS_PER_PX)
	end
	for part, mark in boardMarks do
		local at = part.Position
		mark.Position = UDim2.new(0.5, (at.X - p.X) / STUDS_PER_PX, 0.5, (at.Z - p.Z) / STUDS_PER_PX)
	end
	for _, entry in keeperMarks do
		local at = entry.at
		entry.mark.Position = UDim2.new(0.5, (at.X - p.X) / STUDS_PER_PX, 0.5, (at.Y - p.Z) / STUDS_PER_PX)
	end
	for part, mark in landmarkMarks do
		local at = part.Position
		mark.Position = UDim2.new(0.5, (at.X - p.X) / STUDS_PER_PX, 0.5, (at.Z - p.Z) / STUDS_PER_PX)
	end
	-- far away, the beacon and the hunt are pinned to the rim, pointing the way
	local function pin(mark: GuiObject, x: number, z: number)
		local offset = Vector2.new(x - p.X, z - p.Z) / STUDS_PER_PX
		local edge = holder.AbsoluteSize.X / 2 - 12
		if offset.Magnitude > edge then
			offset = offset.Unit * edge
		end
		mark.Position = UDim2.new(0.5, offset.X, 0.5, offset.Y)
	end
	beaconDot.Visible = beaconAt ~= nil
	if beaconAt then
		pin(beaconDot, beaconAt.X, beaconAt.Z)
	end
	local hunt = Minimap.hunt()
	huntDot.Visible = hunt ~= nil
	if hunt then
		pin(huntDot, hunt.X, hunt.Y)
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
		if UserInputService:GetFocusedTextBox() or not player:GetAttribute("IntroDone") then -- the title's D-pad
			return
		end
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
		elseif UserInputService:GetFocusedTextBox() == nil then
			tapEvent:Fire()
		end
	end)
	action("DropBeacon", Enum.KeyCode.N, Enum.KeyCode.DPadDown).Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil and player:GetAttribute("IntroDone") then
			Minimap.dropBeacon()
		end
	end)
	context.Parent = ReplicatedStorage
end

local function showRegion()
	local id = player:GetAttribute("Zone")
	regionLabel.Text = if type(id) == "string" then zoneNames[id] or "" else ""
end

local function updateLandmarks()
	unlockedStones = ZoneRules.decode(player:GetAttribute("WaystonesUnlocked"))
	for _, entry in stoneDots do
		entry.dot.ImageTransparency = if unlockedStones[entry.id] or entry.id == "Hub" then 0 else 0.55
	end
	for part, mark in landmarkMarks do
		local id = part:GetAttribute("RevealBy")
		mark.Visible = type(id) == "string" and unlockedStones[id] == true
	end
end

local function updateLairs()
	local entries = MemoryBook.entries()
	for _, entry in lairMarks do
		entry.check.Visible = Book.has(entries, entry.id)
	end
end

local function updateGuide()
	local id = WayGuide.target()
	guideStone = nil
	for _, entry in stoneDots do
		if entry.id == id then
			guideStone = entry
		end
	end
end

local function roleMark(info: typeof(ROLE_MARK.Board)): Frame
	local mark = dot(18, Theme.INK)
	Theme.stroke(mark, info.color, 1, 0)
	if info.icon or info.image or info.hud then
		local art = Icons.image(mark, info.image or "", info.color)
		art.ZIndex = 4
		if info.icon then
			Icons.setBag(art, info.icon)
		elseif info.hud then
			Icons.setHud(art, info.hud)
		end
	else
		local bang =
			Theme.label(mark, "!", { size = 14, bold = true, color = info.color, alignX = Enum.TextXAlignment.Center })
		bang.Size = UDim2.fromScale(1, 1)
		bang.ZIndex = 4
	end
	return mark
end

local function addNpc(part: BasePart)
	local role = part:GetAttribute("Role")
	local info = if type(role) == "string" then ROLE_MARK[role] else nil
	npcMarks[part] = if info then roleMark(info) else dot(8, Theme.MUTED)
end

local function addBoard(part: BasePart)
	if part:GetAttribute("Page") == "QuestBoard" then
		boardMarks[part] = roleMark(ROLE_MARK.Board)
	end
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
	updateLandmarks()
	task.spawn(function()
		Net.onClient("Journal.Data", readHunt) -- waits for the server's remote
		Net.fireServer("Journal.Open") -- a hunt saved from before is on the map from the start
	end)
	MemoryBook.onChanged(updateLairs)
	updateLairs()
	player:GetAttributeChangedSignal("MapPins"):Connect(updatePins)
	updatePins()
	TaggedSet.watch("NPC_Anchor", addNpc, function(part)
		dropMark(npcMarks, part)
	end)
	TaggedSet.watch("Readable", addBoard, function(part)
		dropMark(boardMarks, part)
	end)
	for _, village in Villages do
		table.insert(keeperMarks, { mark = roleMark(ROLE_MARK.Potions), at = village.stalls[1] })
	end
	TaggedSet.watch("VistaLandmark", addLandmark, function(part)
		dropMark(landmarkMarks, part)
	end)
	makeInput()
	resize()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(resize)
	Settings.changed:Connect(function(key)
		if key == "MinimapSize" then
			resize()
		end
	end)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	local elapsed = 0
	local guideElapsed = 0
	RunService.RenderStepped:Connect(function(dt)
		guideElapsed += dt
		if guideElapsed >= GUIDE_TICK then
			guideElapsed = 0
			updateGuide() -- twice a second, not per frame
		end
		elapsed += dt
		if elapsed >= TICK then
			elapsed = 0
			redraw()
		end
	end)
end

return Minimap
