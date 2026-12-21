--!strict
-- Painted world map (MapArt tiles, 2026-12-18) on a sheet held in both hands (HeldPaper, 2026-12-22): pin icons, fog of
-- war over cells not yet walked (MapFog), realm and place names that change with zoom, an exploration panel, waystone /
-- landmark / pin cards (Teleport, Track, Remove), custom pins (right click or long press), a filter bar, a zoom slider
-- with scale bar and a compass. Opens with M (Input Action System), the touch Map button or a MapKiosk prompt. The
-- Underground tab keeps plain zone boxes. Input on the sheet comes in canvas pixels; UserInputService positions go
-- through HeldPaper's toCanvas.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Fog = require(ReplicatedStorage.Shared.MapFog)
local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneRules = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Icons = require(script.Parent.Parent.Icons)
local MapArt = require(script.Parent.Parent.MapArt)
local HeldPaper = require(script.Parent.Parent.HeldPaper)
local Theme = require(script.Parent.Parent.Theme)
local Minimap = require(script.Parent.Minimap)

local HALF = WorldLayout.HALF
local MAX_SCALE = 0.4 -- px per stud
local REALM_ZOOM = 0.16 -- below this realm names show, from it on place names show
local LABEL_MIN_PX = 90 -- underground zone label shows once its box is this wide on screen
local FOG_PUFF = "rbxassetid://140176376084070" -- soft smoke puff (FireballFx smoke_05), one per fogged cell
local FOG_COLOR = Color3.fromRGB(150, 158, 178) -- dusk-grey, not paper white
local FOG_SHADE = Color3.fromRGB(205, 210, 222) -- lighter wisps on top of the fog
local LONG_PRESS = 0.6
local SHEET_MARGIN = 12 -- px of cream paper around the painted map
local MAX_PINS = 40 -- same as the server's MapPins
local OVER, UNDER = "Overworld", "Underground"
local BACK = Theme.PAPER_SHADE -- the sheet's paper around the painted map
local LOCKED = Color3.fromRGB(140, 140, 140)
local LABEL_AT: { [string]: Vector2 } = { Wilds = Vector2.new(-1500, -1000), DawnMeadow = Vector2.new(0, 650) } -- realm names placed off the box centre
local FILTERS = { { "way", "Waystones" }, { "site", "Landmarks" }, { "pin", "Pins" }, { "boss", "Boss" } }

type Item = {
	frame: GuiObject,
	wx: number,
	wz: number,
	w: number?, -- stud size of a box item; nil for a fixed-size marker
	d: number?,
	layer: string,
	label: TextLabel?,
	minPx: number?,
	cat: string?, -- filter category
	zoomMin: number?,
	zoomMax: number?,
	show: (() -> boolean)?,
}

type Card = {
	title: string,
	sub: string,
	at: Vector2,
	chip: string?,
	chipOn: boolean?,
	go: string?,
	onGo: (() -> ())?,
	onRemove: (() -> ())?,
	onSwatch: ((number) -> ())?,
	noTrack: boolean?,
}

type Region = { name: string, zones: { string }, stones: { string }, fill: Frame?, pct: TextLabel? }

local player = Players.LocalPlayer

local WorldMap = {}

local paper: HeldPaper.Paper
local gui: SurfaceGui
local view: Frame
local world: Frame
local hint: TextLabel
local items: { Item } = {}
local pinItems: { Item } = {}
local zoneRects: { { frame: Frame, label: TextLabel, zone: any } } = {}
local stoneMarks: { { id: string, art: ImageLabel } } = {}
local realmTexts: { { zone: any, text: TextLabel, crest: Frame? } } = {}
local puffs: { GuiObject } = {}
local regions: { Region } = {}
local overall: TextLabel
local totals: TextLabel
local arrow: ImageLabel
local golem: ImageLabel
local knob: Frame
local scaleLine: Frame
local scaleText: TextLabel
local tabs: { [string]: TextButton } = {}
local filterButtons: { [string]: TextButton } = {}
local filters: { [string]: boolean } = { way = true, site = true, pin = true, boss = true }
local closeButton: TextButton
local card: Frame
local cardTitle: TextLabel
local cardSub: TextLabel
local cardChip: TextLabel
local cardInfo: TextLabel
local goButton: TextButton
local trackButton: TextButton
local removeButton: TextButton
local swatches: Frame
local cardSpec: Card? = nil
local seen: { [string]: boolean } = {}
local open: { [string]: boolean } = {}
local layer = OVER
local center = Vector2.zero
local scale = 0.05
local minScale = 0.05
local zoomTarget: number? = nil
local isOpen = false
local dragging = false
local pinchStart = 1
local press = 0 -- ticket of the current touch press, for long press
local pressAt = Vector2.zero
local pressMoved = false
local closeContext: InputContext

local function rootPart(): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function commas(n: number): string
	local text = string.reverse(tostring(math.floor(n)))
	text = string.reverse((string.gsub(text, "(%d%d%d)", "%1,")))
	return (string.gsub(text, "^,", ""))
end

local function spaced(text: string): string
	return (string.gsub(string.upper(text), "(.)", "%1 "))
end

local function pretty(key: string): string
	local text = string.gsub(key, "(%l)(%u)", "%1 %2")
	return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

local function inBox(zone: any, x: number, z: number): boolean
	return x >= zone.min.X and x <= zone.max.X and z >= zone.min.Z and z <= zone.max.Z
end

local function isRealm(zone: any): boolean
	return string.sub(zone.id, 1, 5) == "Realm"
end

local function zoneName(zone: any): string
	local kingdom = Kingdoms.BY_ID[zone.id]
	return if kingdom then kingdom.name else zone.name
end

local function toScreen(wx: number, wz: number): Vector2
	return view.AbsoluteSize / 2 + (Vector2.new(wx, wz) - center) * scale
end

local function toWorld(screen: Vector2): Vector2
	return center + (screen - view.AbsolutePosition - view.AbsoluteSize / 2) / scale
end

local function place(item: Item)
	local on = item.layer == layer
		and (item.cat == nil or filters[item.cat] == true)
		and (item.zoomMin == nil or scale >= item.zoomMin)
		and (item.zoomMax == nil or scale < item.zoomMax)
		and (item.show == nil or item.show())
	item.frame.Visible = on
	if not on then
		return
	end
	local at = toScreen(item.wx, item.wz)
	item.frame.Position = UDim2.fromOffset(math.floor(at.X), math.floor(at.Y))
	if item.w and item.d then
		item.frame.Size = UDim2.fromOffset(math.max(2, item.w * scale), math.max(2, item.d * scale))
		if item.label and item.minPx then
			item.label.Visible = item.w * scale >= item.minPx
		end
	end
end

local function layout()
	minScale = math.min(view.AbsoluteSize.X, view.AbsoluteSize.Y) / (2 * HALF) * 0.95
	scale = math.clamp(scale, minScale, MAX_SCALE)
	center = Vector2.new(math.clamp(center.X, -HALF, HALF), math.clamp(center.Y, -HALF, HALF))
	for _, item in items do
		place(item)
	end
	for _, item in pinItems do
		place(item)
	end
	local origin = toScreen(0, 0)
	world.Position = UDim2.fromOffset(origin.X, origin.Y)
	world.Size = UDim2.fromOffset(HALF * 2 * scale, HALF * 2 * scale)
	world.Visible = layer == OVER
	local t = if MAX_SCALE > minScale then math.log(scale / minScale) / math.log(MAX_SCALE / minScale) else 0
	knob.Position = UDim2.fromScale(0.5, 1 - t)
	local studs = 100
	for _, step in { 100, 250, 500, 1000, 2000 } do
		if step * scale <= 140 then
			studs = step
		end
	end
	scaleLine.Size = UDim2.fromOffset(studs * scale, 3)
	scaleText.Text = `{commas(studs)} studs`
end

local function tracking(at: Vector2): boolean
	local beacon = Minimap.beacon()
	return beacon ~= nil and math.abs(beacon.X - at.X) < 2 and math.abs(beacon.Z - at.Y) < 2
end

local function refreshCard()
	local spec = cardSpec
	card.Visible = spec ~= nil
	if not spec then
		return
	end
	cardTitle.Text = spec.title
	cardSub.Text = spec.sub
	cardChip.Visible = spec.chip ~= nil
	cardChip.Text = spec.chip or ""
	cardChip.BackgroundColor3 = if spec.chipOn then Theme.GOLD else Theme.MUTED
	local root = rootPart()
	cardInfo.Text = if root
		then `{commas((Vector2.new(root.Position.X, root.Position.Z) - spec.at).Magnitude)} studs away`
		else ""
	goButton.Visible = spec.go ~= nil
	goButton.Text = spec.go or ""
	trackButton.Visible = not spec.noTrack
	trackButton.Text = if tracking(spec.at) then "Stop tracking" else "Track"
	removeButton.Visible = spec.onRemove ~= nil
	swatches.Visible = spec.onSwatch ~= nil
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = if goButton.Visible then goButton else trackButton
	end
end

local function openCard(spec: Card?)
	cardSpec = spec
	refreshCard()
end

local function regionOf(x: number, z: number): string
	for _, zone in WorldLayout.ZONES do
		if isRealm(zone) and inBox(zone, x, z) then
			return zoneName(zone)
		end
	end
	return "Heartlands"
end

local function paint()
	seen = ZoneRules.decode(player:GetAttribute("ZonesDiscovered"))
	open = ZoneRules.decode(player:GetAttribute("WaystonesUnlocked"))
	open.Hub = true
	for _, entry in zoneRects do
		local found = seen[entry.zone.id] == true
		entry.frame.BackgroundColor3 = if found then Theme.GOLD else Theme.INK
		entry.frame.BackgroundTransparency = if found then 0.82 else 0.5
		entry.label.Text = if found then zoneName(entry.zone) else ""
	end
	local fog = player:GetAttribute("MapFog")
	local bits = if type(fog) == "string" then fog else ""
	for i, puff in puffs do
		puff.Visible = string.byte(bits, i) ~= 49
	end
	for _, entry in realmTexts do
		local found = seen[entry.zone.id] == true
		entry.text.Text = spaced(if found then zoneName(entry.zone) else "Uncharted")
		entry.text.TextTransparency = if found then 0 else 0.35
		if entry.crest then
			entry.crest.Visible = found
		end
	end
	for _, mark in stoneMarks do
		local on = open[mark.id] == true
		mark.art.ImageColor3 = if on then Color3.new(1, 1, 1) else LOCKED
		local glyph = mark.art:FindFirstChild("Glyph") :: ImageLabel
		glyph.ImageTransparency = if on then 0 else 0.5
	end
	local got, all, stonesGot, stonesAll, placesGot, placesAll = 0, 0, 0, 0, 0, 0
	for _, region in regions do
		local have = 0
		for _, id in region.zones do
			have += if seen[id] then 1 else 0
		end
		placesGot += have
		placesAll += #region.zones
		local stones = 0
		for _, id in region.stones do
			stones += if open[id] then 1 else 0
		end
		stonesGot += stones
		stonesAll += #region.stones
		have += stones
		local total = #region.zones + #region.stones
		got += have
		all += total
		local share = if total > 0 then have / total else 0
		if region.fill and region.pct then
			region.fill.Size = UDim2.fromScale(share, 1)
			region.pct.Text = `{math.floor(share * 100 + 0.5)}%`
		end
	end
	overall.Text = `{math.floor((if all > 0 then got / all else 0) * 100 + 0.5)}%`
	totals.Text = `Waystones {stonesGot}/{stonesAll}   Places {placesGot}/{placesAll}`
	if cardSpec then
		refreshCard()
	end
end

local function setOpen(want: boolean)
	if want == isOpen or not gui then
		return
	end
	if want then
		Theme.claimPanel(function()
			setOpen(false)
		end)
	end
	isOpen = want
	paper.setOpen(want)
	closeContext.Enabled = want
	openCard(nil)
	if not want and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil -- else the gamepad keeps driving a hidden screen
	end
	if want then
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = closeButton
		end
		local root = rootPart()
		layer = if root and root.Position.Y < WorldLayout.UNDER_Y / 2 then UNDER else OVER
		scale = 0
		zoomTarget = nil
		center = if root and layer == OVER then Vector2.new(root.Position.X, root.Position.Z) else Vector2.zero
		paint()
		layout()
		for name, tab in tabs do
			tab.BackgroundTransparency = if name == layer then 0.1 else 0.6
		end
	end
end

-- Zoom eases toward zoomTarget each frame (stepZoom), keeping the map point under zoomAnchor still.
local zoomAnchor = Vector2.zero
local ZOOM_EASE = 14 -- higher = snappier

local function zoomTo(target: number, anchor: Vector2)
	zoomTarget = math.clamp(target, minScale, MAX_SCALE)
	zoomAnchor = anchor
end

local function zoomAt(factor: number, anchor: Vector2)
	zoomTo((zoomTarget or scale) * factor, anchor)
end

local function stepZoom(dt: number)
	local target = zoomTarget
	if not target or scale <= 0 then
		return
	end
	local ease = 1 - math.exp(-dt * ZOOM_EASE)
	local nextScale = math.exp(math.log(scale) + (math.log(target) - math.log(scale)) * ease)
	if math.abs(math.log(nextScale / target)) < 0.002 then
		nextScale = target
		zoomTarget = nil
	end
	local before = center + (zoomAnchor - view.AbsoluteSize / 2) / scale
	scale = nextScale
	center = before - (zoomAnchor - view.AbsoluteSize / 2) / scale
	layout()
end

local function addItem(item: Item)
	item.frame.Parent = view
	table.insert(items, item)
end

-- A clickable pin: a 40 px touch target whose anchor is the pin's tip.
local function pinButton(glyph: string, size: number, z: number): (TextButton, ImageLabel)
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0.98)
	button.Size = UDim2.fromOffset(size, size)
	button.Text = ""
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	button.ZIndex = z
	local art = MapArt.pin(button, glyph, size)
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	return button, art
end

local function plate(text: string, size: number): TextLabel
	local label = Theme.label(nil :: any, text, { size = size, bold = true, color = Theme.PARCHMENT })
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, size + 8)
	label.BackgroundColor3 = Theme.INK
	label.BackgroundTransparency = 0.2
	label.TextWrapped = false
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 7)
	pad.PaddingRight = UDim.new(0, 7)
	pad.Parent = label
	Theme.corner(label, 3)
	Theme.stroke(label, Theme.GOLD, 1, 0.45)
	return label
end

local function buildWorld()
	world = Instance.new("Frame")
	world.AnchorPoint = Vector2.new(0.5, 0.5)
	world.BackgroundColor3 = BACK
	world.BorderSizePixel = 0
	Theme.stroke(world, Theme.GOLD, 2, 0.2)
	world.Parent = view
	MapArt.tiles(world)
	local fog = Instance.new("Frame")
	fog.Name = "Fog"
	fog.BackgroundTransparency = 1
	fog.ClipsDescendants = true
	fog.Size = UDim2.fromScale(1, 1)
	fog.ZIndex = 2
	fog.Parent = world
	local random = Random.new(7)
	for i = 1, Fog.N * Fog.N do
		local cx, cz = (i - 1) % Fog.N, (i - 1) // Fog.N
		local edge = math.max(math.abs(cx + 0.5 - Fog.N / 2), math.abs(cz + 0.5 - Fog.N / 2)) * Fog.CELL
		if edge > WorldLayout.PLAY_HALF then
			continue -- the painted paper border stays clear
		end
		-- a solid round blob (covers, gives a cloud-like scalloped edge) with a smoke puff over it for texture
		local size = random:NextNumber(1.45, 1.75) / Fog.N
		local jitter = 0.18 / Fog.N
		local blob = Instance.new("Frame")
		blob.AnchorPoint = Vector2.new(0.5, 0.5)
		blob.BackgroundColor3 = FOG_COLOR
		blob.BackgroundTransparency = 0 -- opaque, so overlapping blobs show no seams
		blob.BorderSizePixel = 0
		blob.Position = UDim2.fromScale(
			(cx + 0.5) / Fog.N + random:NextNumber(-jitter, jitter),
			(cz + 0.5) / Fog.N + random:NextNumber(-jitter, jitter)
		)
		blob.Size = UDim2.fromScale(size, size)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = blob
		local puff = Instance.new("ImageLabel")
		puff.AnchorPoint = Vector2.new(0.5, 0.5)
		puff.BackgroundTransparency = 1
		puff.Image = FOG_PUFF
		puff.ImageColor3 = FOG_SHADE
		puff.ImageTransparency = 0.35
		puff.Rotation = random:NextInteger(0, 359)
		puff.Position = UDim2.fromScale(0.5, 0.5)
		puff.Size = UDim2.fromScale(1.25, 1.25)
		puff.Parent = blob
		blob.Parent = fog
		puffs[i] = blob
	end

	for rank, zone in WorldLayout.ZONES do
		local w, d = zone.max.X - zone.min.X, zone.max.Z - zone.min.Z
		local cx, cz = (zone.min.X + zone.max.X) / 2, (zone.min.Z + zone.max.Z) / 2
		if zone.layer == UNDER then
			local frame = Instance.new("Frame")
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.BorderSizePixel = 0
			frame.ZIndex = 2 + rank
			Theme.stroke(frame, Theme.GOLD, 1, 0.4)
			local label = Theme.label(
				frame,
				"",
				{ size = 14, bold = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
			)
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(0.5, 0.5)
			label.Size = UDim2.fromOffset(180, 18)
			table.insert(zoneRects, { frame = frame, label = label, zone = zone })
			addItem({
				frame = frame,
				wx = cx,
				wz = cz,
				w = w,
				d = d,
				layer = UNDER,
				label = label,
				minPx = LABEL_MIN_PX,
			})
		elseif isRealm(zone) or zone.id == "Wilds" or zone.id == "DawnMeadow" then
			local holder = Instance.new("Frame")
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Size = UDim2.fromOffset(420, 90)
			holder.BackgroundTransparency = 1
			holder.ZIndex = 20
			local text = Theme.label(
				holder,
				"",
				{ size = 22, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
			)
			text.Size = UDim2.new(1, 0, 0, 30)
			text.TextStrokeColor3 = Theme.INK
			text.TextStrokeTransparency = 0.35
			local line = MapArt.divider(holder, 200)
			line.Position = UDim2.new(0.5, 0, 0, 36)
			local crest: Frame? = nil
			local kingdom = Kingdoms.BY_ID[zone.id]
			if kingdom then
				local disc = Instance.new("Frame")
				disc.AnchorPoint = Vector2.new(0.5, 0)
				disc.Position = UDim2.new(0.5, 0, 0, 50)
				disc.Size = UDim2.fromOffset(28, 28)
				disc.BackgroundColor3 = kingdom.crest.color
				disc.BorderSizePixel = 0
				disc.ZIndex = 2
				Theme.corner(disc, 14)
				Theme.stroke(disc, Theme.GOLD, 1.5, 0)
				Icons.image(disc, kingdom.crest.image, kingdom.crest.trim)
				disc.Visible = false
				disc.Parent = holder
				crest = disc
			end
			table.insert(realmTexts, { zone = zone, text = text, crest = crest })
			local at = LABEL_AT[zone.id] or Vector2.new(cx, cz)
			addItem({
				frame = holder,
				wx = at.X,
				wz = at.Y,
				layer = OVER,
				zoomMax = REALM_ZOOM,
				show = function()
					return isRealm(zone) or seen[zone.id] == true
				end,
			})
		else -- a town or site: its name shows once found, when zoomed in
			local label = plate(zoneName(zone), 13)
			label.AnchorPoint = Vector2.new(0.5, -0.35) -- just under its pin
			label.ZIndex = 21
			addItem({
				frame = label,
				wx = cx,
				wz = cz,
				layer = OVER,
				zoomMin = REALM_ZOOM,
				show = function()
					return seen[zone.id] == true
				end,
			})
		end
	end

	-- Landmark pins show only inside zones the player has found; one that shares a waystone's spot is left out.
	local boxes: { any } = WorldLayout.ZONES
	for key, at in WorldLayout.POI :: { [string]: Vector2 } do
		local near = false
		for _, stone in WorldLayout.WAYSTONES do
			near = near or (stone.layer == OVER and (stone.at - at).Magnitude < 80)
		end
		if not near then
			local zone = ZoneRules.zoneAt(boxes, Vector3.new(at.X, 0, at.Y))
			local button = pinButton(MapArt.poiGlyph(key), 34, 30)
			button.Activated:Connect(function()
				openCard({ title = pretty(key), sub = `Landmark  ·  {regionOf(at.X, at.Y)}`, at = at })
			end)
			addItem({
				frame = button,
				wx = at.X,
				wz = at.Y,
				layer = OVER,
				cat = "site",
				show = function()
					return zone ~= nil and seen[zone.id] == true
				end,
			})
		end
	end

	for _, stone in WorldLayout.WAYSTONES do
		local button, art = pinButton(if stone.id == "Hub" then "hub" else "way", 40, 31)
		button.Activated:Connect(function()
			local on = open[stone.id] == true
			openCard({
				title = stone.label,
				sub = `Waystone  ·  {if stone.layer == UNDER then "Underground" else regionOf(stone.at.X, stone.at.Y)}`,
				at = stone.at,
				chip = if on then "Attuned" else "Not attuned: visit it to travel here",
				chipOn = on,
				go = if on then "Teleport" else nil,
				onGo = function()
					setOpen(false)
					Net.fireServer("Waystones.Travel", stone.id, true)
				end,
			})
		end)
		table.insert(stoneMarks, { id = stone.id, art = art })
		addItem({ frame = button, wx = stone.at.X, wz = stone.at.Y, layer = stone.layer, cat = "way" })
	end

	local beaconMark = MapArt.image(nil, "ring", 40) -- the tracked spot / sky beacon (Minimap)
	beaconMark.ZIndex = 33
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

	golem = MapArt.pin(view, "boss", 42)
	golem.ImageColor3 = Color3.fromRGB(255, 160, 140)
	golem.ZIndex = 34
	golem.Visible = false

	arrow = MapArt.image(view, "arrow", 54)
	arrow.ZIndex = 40
end

local function rebuildPins()
	for _, item in pinItems do
		item.frame:Destroy()
	end
	table.clear(pinItems)
	for i, pin in MapArt.pins(player:GetAttribute("MapPins")) do
		local button, art = pinButton("flag", 36, 32)
		local glyph = art:FindFirstChild("Glyph") :: ImageLabel
		glyph.ImageColor3 = MapArt.PIN_COLORS[pin.c] or Theme.PARCHMENT
		local at = Vector2.new(pin.x, pin.z)
		button.Activated:Connect(function()
			openCard({
				title = "Your pin",
				sub = `Marker  ·  {regionOf(at.X, at.Y)}`,
				at = at,
				onRemove = function()
					if tracking(at) then
						Minimap.setBeacon(nil, nil)
					end
					Net.fireServer("MapPins.Remove", i)
					openCard(nil)
				end,
			})
		end)
		button.Parent = view
		local item: Item = { frame = button, wx = pin.x, wz = pin.z, layer = OVER, cat = "pin" }
		table.insert(pinItems, item)
	end
	if isOpen then
		layout()
	end
end

local function newPin(at: Vector2)
	if layer ~= OVER or math.abs(at.X) > HALF or math.abs(at.Y) > HALF then
		return
	end
	local full = #pinItems >= MAX_PINS
	openCard({
		title = "New pin",
		sub = if full then `Pin limit reached ({MAX_PINS}). Remove one first.` else "Pick a colour to place it",
		at = at,
		noTrack = true,
		onSwatch = if full
			then nil
			else function(c: number)
				Net.fireServer("MapPins.Add", at.X, at.Y, c)
				openCard(nil)
			end,
	})
end

local function buildCard()
	card = Theme.panel(gui, "Card")
	card.AnchorPoint = Vector2.new(1, 0.5)
	card.Position = UDim2.new(1, -76, 0.5, 0) -- left of the zoom slider
	card.Size = UDim2.fromOffset(290, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundTransparency = 0.08
	card.ZIndex = 300
	card.Visible = false
	Theme.stroke(card, Theme.GOLD, 1.5, 0.2)
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		local any: any = pad
		any[side] = UDim.new(0, 14)
	end
	pad.Parent = card
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = card

	local function row(object: GuiObject, order: number)
		object.LayoutOrder = order
		object.Parent = card
	end
	local head = Instance.new("Frame")
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, 30)
	row(head, 1)
	cardTitle = Theme.label(head, "", { size = 22, title = true, color = Theme.PARCHMENT })
	cardTitle.Size = UDim2.new(1, -36, 1, 0)
	local shut = Instance.new("TextButton")
	shut.AnchorPoint = Vector2.new(1, 0.5)
	shut.Position = UDim2.fromScale(1, 0.5)
	shut.Size = UDim2.fromOffset(32, 32)
	shut.BackgroundTransparency = 1
	shut.Text = "X"
	shut.FontFace = Theme.TITLE_FONT
	shut.TextColor3 = Theme.ink(Theme.MUTED)
	shut.TextSize = 18
	shut.Parent = head
	shut.Activated:Connect(function()
		openCard(nil)
	end)
	cardSub = Theme.label(nil :: any, "", { size = 13, color = Theme.ink(Theme.MUTED) })
	cardSub.TextStrokeTransparency = 1
	cardSub.Size = UDim2.new(1, 0, 0, 18)
	row(cardSub, 2)
	cardChip =
		Theme.label(nil :: any, "", { size = 13, bold = true, color = Theme.INK, alignX = Enum.TextXAlignment.Center })
	cardChip.AutomaticSize = Enum.AutomaticSize.X
	cardChip.Size = UDim2.fromOffset(0, 22)
	cardChip.BackgroundTransparency = 0
	cardChip.TextWrapped = false
	Theme.corner(cardChip, 11)
	local chipPad = Instance.new("UIPadding")
	chipPad.PaddingLeft = UDim.new(0, 9)
	chipPad.PaddingRight = UDim.new(0, 9)
	chipPad.Parent = cardChip
	row(cardChip, 3)
	cardInfo = Theme.label(nil :: any, "", { size = 14, color = Theme.ink(Theme.TEXT) })
	cardInfo.TextStrokeTransparency = 1
	cardInfo.Size = UDim2.new(1, 0, 0, 20)
	row(cardInfo, 4)

	swatches = Instance.new("Frame")
	swatches.BackgroundTransparency = 1
	swatches.Size = UDim2.new(1, 0, 0, 38)
	local swatchRow = Instance.new("UIListLayout")
	swatchRow.FillDirection = Enum.FillDirection.Horizontal
	swatchRow.Padding = UDim.new(0, 8)
	swatchRow.Parent = swatches
	for c, color in MapArt.PIN_COLORS do
		local swatch = Instance.new("TextButton")
		swatch.Size = UDim2.fromOffset(34, 34)
		swatch.Text = ""
		swatch.BackgroundColor3 = color
		swatch.LayoutOrder = c
		Theme.corner(swatch, 17)
		Theme.stroke(swatch, Theme.INK, 2, 0)
		swatch.Activated:Connect(function()
			local spec = cardSpec
			if spec and spec.onSwatch then
				spec.onSwatch(c)
			end
		end)
		swatch.Parent = swatches
	end
	row(swatches, 5)

	local function cardButton(text: string, order: number): TextButton
		local button = Theme.button(nil :: any, text, 16)
		button.Size = UDim2.new(1, 0, 0, 40)
		row(button, order)
		return button
	end
	goButton = cardButton("Teleport", 6)
	goButton.BackgroundColor3 = Theme.GOLD
	goButton.TextColor3 = Theme.INK
	goButton.Activated:Connect(function()
		local spec = cardSpec
		if spec and spec.onGo then
			spec.onGo()
		end
	end)
	trackButton = cardButton("Track", 7)
	trackButton.Activated:Connect(function()
		local spec = cardSpec
		if not spec then
			return
		end
		if tracking(spec.at) then
			Minimap.setBeacon(nil, nil)
		else
			Minimap.setBeacon(spec.at.X, spec.at.Y)
		end
		refreshCard()
		layout()
	end)
	removeButton = cardButton("Remove pin", 8)
	removeButton.TextColor3 = Theme.TEXT
	removeButton.Activated:Connect(function()
		local spec = cardSpec
		if spec and spec.onRemove then
			spec.onRemove()
		end
	end)
end

local function buildExplore()
	for _, zone in WorldLayout.ZONES do
		if isRealm(zone) then
			table.insert(regions, { name = zoneName(zone), zones = {}, stones = {} })
		end
	end
	table.insert(regions, { name = "Heartlands", zones = {}, stones = {} })
	local function regionFor(x: number, z: number): Region
		local name = regionOf(x, z)
		for _, region in regions do
			if region.name == name then
				return region
			end
		end
		return regions[#regions]
	end
	for _, zone in WorldLayout.ZONES do
		if zone.layer == OVER and zone.id ~= "Wilds" then
			table.insert(regionFor((zone.min.X + zone.max.X) / 2, (zone.min.Z + zone.max.Z) / 2).zones, zone.id)
		end
	end
	for _, stone in WorldLayout.WAYSTONES do
		if stone.layer == OVER and stone.id ~= "Hub" then
			table.insert(regionFor(stone.at.X, stone.at.Y).stones, stone.id)
		end
	end

	local panel = Theme.panel(gui, "Exploration")
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 16, 0.5, 0)
	panel.Size = UDim2.fromOffset(250, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundTransparency = 0.12
	panel.ZIndex = 250
	Theme.stroke(panel, Theme.GOLD, 1.5, 0.3)
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		local any: any = pad
		any[side] = UDim.new(0, 12)
	end
	pad.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local head = Instance.new("Frame")
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, 30)
	head.Parent = panel
	local title = Theme.label(head, "Exploration", { size = 20, title = true, color = Theme.PARCHMENT })
	title.Size = UDim2.fromScale(0.6, 1)
	overall =
		Theme.label(head, "0%", { size = 20, title = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Right })
	overall.AnchorPoint = Vector2.new(1, 0)
	overall.Position = UDim2.fromScale(0.82, 0)
	overall.Size = UDim2.fromScale(0.3, 1)
	local fold = Instance.new("TextButton")
	fold.AnchorPoint = Vector2.new(1, 0.5)
	fold.Position = UDim2.fromScale(1, 0.5)
	fold.Size = UDim2.fromOffset(30, 30)
	fold.BackgroundTransparency = 1
	fold.Text = "–"
	fold.TextColor3 = Theme.ink(Theme.MUTED)
	fold.TextSize = 20
	fold.Parent = head

	local body: { GuiObject } = {}
	for i, region in regions do
		local line = Instance.new("Frame")
		line.BackgroundTransparency = 1
		line.Size = UDim2.new(1, 0, 0, 34)
		line.LayoutOrder = i
		line.Parent = panel
		local name = Theme.label(line, region.name, { size = 13, color = Theme.TEXT })
		name.Size = UDim2.new(0.8, 0, 0, 18)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		region.pct =
			Theme.label(line, "0%", { size = 13, bold = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Right });
		(region.pct :: TextLabel).AnchorPoint = Vector2.new(1, 0);
		(region.pct :: TextLabel).Position = UDim2.fromScale(1, 0);
		(region.pct :: TextLabel).Size = UDim2.new(0.25, 0, 0, 18)
		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(0, 22)
		track.Size = UDim2.new(1, 0, 0, 6)
		track.BackgroundColor3 = Color3.fromRGB(40, 42, 50)
		track.BorderSizePixel = 0
		Theme.corner(track, 3)
		track.Parent = line
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = Theme.GOLD
		fill.BorderSizePixel = 0
		Theme.corner(fill, 3)
		fill.Parent = track
		region.fill = fill
		table.insert(body, line)
	end
	totals = Theme.label(panel, "", { size = 12, color = Theme.MUTED })
	totals.Size = UDim2.new(1, 0, 0, 16)
	totals.LayoutOrder = 100
	table.insert(body, totals)
	fold.Activated:Connect(function()
		local show = not totals.Visible
		for _, object in body do
			object.Visible = show
		end
		fold.Text = if show then "–" else "+"
	end)
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then -- small screens start folded
		for _, object in body do
			object.Visible = false
		end
		fold.Text = "+"
	end
end

local function buildControls()
	-- Top bar: compass, layer tabs and close.
	local compass = MapArt.image(gui, "compass", 64)
	compass.AnchorPoint = Vector2.new(0, 0)
	compass.Position = UDim2.fromOffset(16, 10)
	compass.ZIndex = 200

	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.fromScale(1, 0.12)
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
	tabBounds.MaxSize = Vector2.new(340, 56)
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
			openCard(nil)
			for other, button in tabs do
				button.BackgroundTransparency = if other == layer then 0.1 else 0.6
			end
			layout()
		end)
		tabs[name] = tab
	end
	local close = Theme.button(bar, "Close", 16)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.fromScale(0.985, 0.5)
	close.Size = UDim2.fromScale(0.13, 0.8)
	close.ZIndex = 200
	local closeBounds = Instance.new("UISizeConstraint")
	closeBounds.MinSize = Vector2.new(84, 44)
	closeBounds.MaxSize = Vector2.new(120, 56)
	closeBounds.Parent = close
	closeButton = close
	close.Activated:Connect(function()
		setOpen(false)
	end)

	-- Zoom slider on the right: + / - and a track you can tap.
	local slider = Instance.new("Frame")
	slider.AnchorPoint = Vector2.new(1, 0.5)
	slider.Position = UDim2.new(1, -18, 0.5, 0)
	slider.Size = UDim2.fromOffset(40, 230)
	slider.BackgroundColor3 = Theme.INK
	slider.BackgroundTransparency = 0.25
	slider.ZIndex = 200
	Theme.corner(slider, 20)
	Theme.stroke(slider, Theme.GOLD, 1.5, 0.3)
	slider.Parent = gui
	local function step(text: string, y: number, factor: number)
		local button = Instance.new("TextButton")
		button.AnchorPoint = Vector2.new(0.5, y)
		button.Position = UDim2.fromScale(0.5, y)
		button.Size = UDim2.fromOffset(40, 40)
		button.BackgroundTransparency = 1
		button.Text = text
		button.TextColor3 = Theme.GOLD
		button.TextSize = 24
		button.FontFace = Theme.TITLE_FONT
		button.Parent = slider
		button.Activated:Connect(function()
			zoomAt(factor, view.AbsoluteSize / 2)
		end)
	end
	step("+", 0, 1.5)
	step("–", 1, 1 / 1.5)
	local rail = Instance.new("TextButton")
	rail.AnchorPoint = Vector2.new(0.5, 0.5)
	rail.Position = UDim2.fromScale(0.5, 0.5)
	rail.Size = UDim2.new(0, 24, 1, -92)
	rail.BackgroundTransparency = 1
	rail.Text = ""
	rail.Parent = slider
	local groove = Instance.new("Frame")
	groove.AnchorPoint = Vector2.new(0.5, 0)
	groove.Position = UDim2.fromScale(0.5, 0)
	groove.Size = UDim2.new(0, 3, 1, 0)
	groove.BackgroundColor3 = Theme.GOLD
	groove.BackgroundTransparency = 0.5
	groove.BorderSizePixel = 0
	groove.Parent = rail
	knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(14, 14)
	knob.Rotation = 45
	knob.BackgroundColor3 = Theme.PARCHMENT
	knob.BorderSizePixel = 0
	knob.ZIndex = 2
	Theme.stroke(knob, Theme.GOLD, 1.5, 0)
	knob.Parent = rail
	local sliding = false
	local function slideTo(y: number)
		local t = 1 - math.clamp((y - rail.AbsolutePosition.Y) / rail.AbsoluteSize.Y, 0, 1)
		zoomTo(minScale * (MAX_SCALE / minScale) ^ t, view.AbsoluteSize / 2)
	end
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	rail.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			sliding = true
			slideTo(input.Position.Y)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local kind = input.UserInputType
		local at = if sliding then paper.toCanvas(Vector2.new(input.Position.X, input.Position.Y)) else nil
		if at and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			slideTo(at.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isPress(input) then
			sliding = false
		end
	end)
	rail.Activated:Connect(function(input: InputObject) -- gamepad select
		slideTo(input.Position.Y)
	end)

	-- Scale bar under the slider.
	local ruler = Instance.new("Frame")
	ruler.AnchorPoint = Vector2.new(1, 0)
	ruler.Position = UDim2.new(1, -18, 0.5, 128)
	ruler.Size = UDim2.fromOffset(150, 30)
	ruler.BackgroundTransparency = 1
	ruler.Parent = gui
	scaleLine = Instance.new("Frame")
	scaleLine.AnchorPoint = Vector2.new(1, 0)
	scaleLine.Position = UDim2.new(1, 0, 0, 22)
	scaleLine.BackgroundColor3 = Theme.PARCHMENT
	scaleLine.BorderSizePixel = 0
	Theme.stroke(scaleLine, Theme.INK, 1, 0.3)
	scaleLine.Parent = ruler
	scaleText =
		Theme.label(ruler, "", { size = 12, bold = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Right })
	scaleText.Size = UDim2.new(1, 0, 0, 18)
	scaleText.TextStrokeColor3 = Theme.INK
	scaleText.TextStrokeTransparency = 0.3

	-- Filter bar at the bottom.
	local filterRow = Instance.new("Frame")
	filterRow.AnchorPoint = Vector2.new(0.5, 1)
	filterRow.Position = UDim2.new(0.5, 0, 1, -12)
	filterRow.Size = UDim2.fromOffset(0, 40)
	filterRow.AutomaticSize = Enum.AutomaticSize.X
	filterRow.BackgroundTransparency = 1
	filterRow.ZIndex = 200
	filterRow.Parent = gui
	local filterList = Instance.new("UIListLayout")
	filterList.FillDirection = Enum.FillDirection.Horizontal
	filterList.Padding = UDim.new(0, 8)
	filterList.SortOrder = Enum.SortOrder.LayoutOrder
	filterList.Parent = filterRow
	for i, entry in FILTERS do
		local key, text = entry[1], entry[2]
		local button = Theme.button(filterRow, text, 14)
		button.Size = UDim2.fromOffset(104, 40)
		button.LayoutOrder = i
		button.BackgroundTransparency = 0.1
		button.Activated:Connect(function()
			filters[key] = not filters[key]
			button.BackgroundTransparency = if filters[key] then 0.1 else 0.65
			button.TextTransparency = if filters[key] then 0 else 0.45
			layout()
		end)
		filterButtons[key] = button
	end

	hint = Theme.label(gui, "", { size = 13, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center })
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -58)
	hint.Size = UDim2.new(0.9, 0, 0, 20)
	hint.TextStrokeColor3 = Theme.INK
	hint.TextStrokeTransparency = 0.3
	hint.ZIndex = 200

	local credit = Theme.label(gui, Icons.CREDIT, { size = 11, color = Theme.PARCHMENT })
	credit.AnchorPoint = Vector2.new(0, 1)
	credit.Position = UDim2.new(0, 12, 1, -4)
	credit.Size = UDim2.new(0.3, 0, 0, 14)
	credit.TextTransparency = 0.5
	credit.ZIndex = 200
end

local function build()
	paper = HeldPaper.new("WorldMap", function()
		setOpen(false)
	end)
	gui = paper.surface
	local sheet = Instance.new("Frame") -- the paper the map is painted on: a cream margin and an ink edge
	sheet.Name = "Sheet"
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BackgroundColor3 = Theme.PAPER
	sheet.BorderSizePixel = 0
	Theme.stroke(sheet, Theme.WOOD_DARK, 3, 0)
	sheet.Parent = gui
	view = Instance.new("Frame")
	view.Name = "View"
	view.Position = UDim2.fromOffset(SHEET_MARGIN, SHEET_MARGIN)
	view.Size = UDim2.new(1, -2 * SHEET_MARGIN, 1, -2 * SHEET_MARGIN)
	view.BackgroundColor3 = BACK
	view.BorderSizePixel = 0
	view.ClipsDescendants = true
	view.Active = true
	Theme.stroke(view, Theme.INK_MUTED, 1, 0.3)
	view.Parent = sheet
	local vignette = Instance.new("UIGradient") -- lighter paper at the top, shaded at the bottom
	vignette.Color = ColorSequence.new(Theme.PAPER, BACK)
	vignette.Rotation = 90
	vignette.Parent = view
	buildWorld()
	buildControls()
	buildExplore()
	buildCard()
end

local function updateHint()
	local mode = UserInputService.PreferredInput
	hint.Text = if mode == Enum.PreferredInput.Touch
		then "Drag to move, pinch to zoom, hold to place a pin, tap an icon for details"
		elseif mode == Enum.PreferredInput.Gamepad then "Press B to close"
		else "Drag to move, scroll to zoom, right-click to place a pin, click an icon for details, M to close"
end

local function live()
	local root = rootPart()
	if root then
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
	golem.Visible = layer == OVER and filters.boss and workspace:GetAttribute("GolemAlive") == true and at ~= nil
	if golem.Visible and at then
		local s = toScreen(at.X, at.Y)
		golem.Position = UDim2.fromOffset(s.X, s.Y)
	end
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "WorldMapOpen"
	context.Priority = 1
	local toggle = Instance.new("InputAction")
	toggle.Name = "ToggleMap"
	toggle.Type = Enum.InputActionType.Bool
	toggle.Parent = context
	for _, code in { Enum.KeyCode.M, Enum.KeyCode.ButtonSelect } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = toggle
	end
	context.Parent = ReplicatedStorage
	toggle.Pressed:Connect(function()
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
		if cardSpec then
			openCard(nil)
		else
			setOpen(false)
		end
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
	local function placeButton()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		button.Visible = touch -- desktop opens it from the CombatHud system menu (M), clear of the skill cluster
		button.Position = if touch then Theme.touchRowPosition(0) else UDim2.new(1, -16, 1, -16)
		button.Text = if touch then "Map" else "Map (M)"
		button.Size = if touch then UDim2.fromOffset(56, 56) else UDim2.fromOffset(86, 44)
	end
	placeButton()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		placeButton()
		if hint then
			updateHint()
		end
	end)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeButton)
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

local function point(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

function WorldMap.start()
	Minimap.openMap = WorldMap.toggle
	build()
	makeInput()
	makeButton()
	updateHint()
	rebuildPins()

	view.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
		end
		if kind == Enum.UserInputType.MouseButton2 then
			newPin(toWorld(point(input)))
		elseif kind == Enum.UserInputType.Touch then
			press += 1
			local mine = press
			pressAt = point(input)
			pressMoved = false
			task.delay(LONG_PRESS, function()
				if press == mine and not pressMoved and isOpen then
					dragging = false
					newPin(toWorld(pressAt))
				end
			end)
		end
	end)
	view.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoomAt(if input.Position.Z > 0 then 1.25 else 0.8, point(input) - view.AbsolutePosition)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		local kind = input.UserInputType
		local at = if kind == Enum.UserInputType.Touch then paper.toCanvas(point(input)) else nil
		if at and (at - pressAt).Magnitude > 12 then -- pressAt is on the sheet's canvas, this input on the screen
			pressMoved = true
		end
		if dragging and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			center -= Vector2.new(input.Delta.X, input.Delta.Y) / scale
			layout()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = false
			press += 1
		end
	end)
	UserInputService.TouchPinch:Connect(function(_, pinch, _, state)
		if not isOpen then
			return
		end
		press += 1
		if state == Enum.UserInputState.Begin then
			pinchStart = scale
		else
			dragging = false
			zoomTo(pinchStart * pinch, view.AbsoluteSize / 2)
		end
	end)
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	player:GetAttributeChangedSignal("ZonesDiscovered"):Connect(paint)
	player:GetAttributeChangedSignal("WaystonesUnlocked"):Connect(paint)
	player:GetAttributeChangedSignal("MapPins"):Connect(rebuildPins)
	player:GetAttributeChangedSignal("MapFog"):Connect(function()
		if isOpen then
			paint()
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		if isOpen then
			stepZoom(dt)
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
