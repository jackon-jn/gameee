--!strict
-- Painted world map (MapArt tiles, 2026-12-18) on a paper sheet held in one hand (HeldPaper, 2026-12-22). The paper
-- slides under the finger and glides on (MapPan); a short click or tap on it draws a pin. Everything else is printed on
-- the sheet: a legend whose rows switch their marks on and off, how much is explored, a compass, a scale bar, a line of
-- controls, two zoom buttons and a wax seal that closes the map. Ground not yet walked (MapFog) is blank paper, and what was found since
-- the map was last out bleeds in like ink. A waystone's card tells of its region and travels there once
-- attuned; a pin's card sets its colour, icon and note; the tracked spot pulses (Minimap shows it in the world). Opens with
-- M (Input Action System), the touch Map button or a MapKiosk prompt. Input on the sheet comes in canvas pixels;
-- UserInputService positions go through HeldPaper's toCanvas.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local Fog = require(ReplicatedStorage.Shared.MapFog)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local Villages = require(ReplicatedStorage.Shared.Villages)
local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local MapPan = require(ReplicatedStorage.Shared.MapPan)
local MapPinData = require(ReplicatedStorage.Shared.MapPinData)
local MemoryBookRules = require(ReplicatedStorage.Shared.MemoryBook)
local Net = require(ReplicatedStorage.Shared.Net)
local OpenWorld = require(ReplicatedStorage.Shared.OpenWorld)
local PhoneLayout = require(ReplicatedStorage.Shared.PhoneLayout)
local Islands = require(ReplicatedStorage.Shared.Islands)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneRules = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Icons = require(script.Parent.Parent.Icons)
local MapArt = require(script.Parent.Parent.MapArt)
local HeldPaper = require(script.Parent.Parent.HeldPaper)
local MenuKeys = require(script.Parent.Parent.MenuKeys)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local MemoryBook = require(script.Parent.MemoryBook)
local Minimap = require(script.Parent.Minimap)

local HALF = WorldLayout.HALF
local REACH = HALF + Islands.beyondHome() -- how far the view goes: past the painted sheet only for a far island
local MAX_SCALE = 0.4 -- px per stud
local REALM_ZOOM = 0.16 -- below this realm names show, from it on place names show
local LABEL_MIN_PX = 90 -- underground zone label shows once its box is this wide on screen
local OPEN_ZOOM = 4 -- the map comes out this many times closer than the whole world: a new player's painted land fills it
local FOG_COLOR = Color3.fromRGB(200, 182, 148) -- land not found yet: bare tan parchment
local GHOST = 0.6 -- how clear the paint is that shows through on it, so the whole sheet reads as a map
local PUFF_CELLS = 1.95 -- cells one blot of it spans; under 1.85 its solid middle no longer reaches the cell's corners
local SHEET = Color3.fromRGB(236, 220, 184) -- the margin round the map
local SEA = Color3.fromRGB(74, 118, 113) -- the painted sea at the map's edge as `MapArt` ages it, carried on past it
local SEPIA = Color3.fromRGB(120, 84, 48) -- wet ink, while new ground bleeds in
local INK_AFTER, INK_SPREAD = 0.85, 3000 -- s to wait for the paper to unroll, then studs per second from the player
local TAP_TIME, TAP_MOVE = 0.35, 10 -- a press shorter (s) and stiller (px) than this is a click, not a drag
local SLACK = 70 -- px the map can be pulled past its edge
local RUSTLE_EVERY, RUSTLE_AFTER = 0.7, 160 -- s between rustles of the dragged paper, and px of drag for each
local QUILL = "rbxassetid://123876688664286" -- own art (2026-12-22): a feather quill, its nib at the bottom left
local MARGIN, MARGIN_SMALL = 40, 28 -- px of paper around the painted map, for its frame
local FOOT, FOOT_SMALL = 56, 42 -- the margin under it, with the controls printed in it
local BEAD = 7 -- px of one bead of the line round the map
local WAVE_WIDE, WAVE_EVERY = 260, 740 -- studs: a wave mark's width, and the way along the shore between two
local YOU = PhoneLayout.ART.you -- px across the player's marker
local CROSS = 44 -- px across a pin's ink cross with the room round it
local MAX_PINS = 40 -- same as the server's MapPins
local OVER, UNDER = "Overworld", "Underground"
local BACK = Theme.PAPER_SHADE -- the sheet's paper, seen on the underground map
local ITALIC = Font.new(Theme.TITLE_FONT.Family, Theme.TITLE_FONT.Weight, Enum.FontStyle.Italic)
local LOCKED = Color3.fromRGB(140, 140, 140)
local LABEL_AT: { [string]: Vector2 } = { -- names placed off the box centre
	Wilds = Vector2.new(-1500, -1000),
	DawnMeadow = Vector2.new(0, 650),
	Hub = Vector2.zero, -- under its waystone
}
local FILTERS = {
	{ "you", "You", "you" },
	{ "way", "Waystone", "way" },
	{ "pin", "Your pin" },
	{ "site", "Landmark", "castle" },
	{ "boss", "Boss", "boss" },
} -- category, name in the legend, MapArt icon (a pin is drawn as an ink cross)
-- The places one goes to for something. On the map from the start, by name; switched with the landmarks.
local SHOPS: { { name: string, icon: string?, hud: string?, at: Vector2, about: string } } = {
	{
		name = "Forge",
		icon = "Blade",
		at = HubLayout.FORGE,
		about = "The Blacksmith's anvil: forge a blade or a better tool.",
	},
	{
		name = "Fish merchant",
		icon = "Fish",
		at = HubLayout.FISH_STALL,
		about = "Tobin the Fishmonger buys your catch.",
	},
	{
		name = "Healer",
		icon = "HealingDraught",
		at = HubLayout.BUILDINGS.PotionShop.c,
		about = "The apothecary sells a first-aid kit.",
	},
	{
		name = "Request board",
		hud = "Scroll",
		at = HubLayout.BUILDINGS.GuildHall.c,
		about = "In the Guild Hall: take a side request here, or hand one in.",
	},
}
local HEARTLANDS = "The open land between the realms."
local UNDERWORLD = "The deep roads under the realms."
local PULSE = TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, -1)

type Item = {
	frame: GuiObject,
	wx: number,
	wz: number,
	dy: number?, -- pixels to move it down (AnchorPoint cannot go below 0)
	w: number?, -- stud size of a box item; nil for a fixed-size marker
	d: number?,
	layer: string,
	label: TextLabel?,
	minPx: number?,
	cat: string?, -- filter category
	zoomMin: number?,
	zoomMax: number?,
	show: (() -> boolean)?,
	art: number?, -- px across what is drawn of a mark, in the middle of its frame
	named: TextLabel?, -- a name written on the map with it
}

type Card = {
	title: string,
	sub: string,
	at: Vector2,
	chip: string?,
	chipOn: boolean?,
	about: string?,
	glyph: string?, -- its marker in the world while tracked
	onGo: (() -> ())?,
	goLocked: boolean?,
	onRemove: (() -> ())?,
	pin: MapPinData.Pin?,
	onEdit: ((c: number?, icon: number?, note: string?) -> ())?, -- asks the server; the card shows its answer
	noTrack: boolean?,
}

type Region = { name: string, zones: { string }, stones: { string }, pct: TextLabel? }

local player = Players.LocalPlayer

local WorldMap = {}

local paper: HeldPaper.Paper
local gui: SurfaceGui
local view: Frame
local world: Frame
local hints: Frame -- the row of control badges in the foot of the sheet
local items: { Item } = {}
local pinItems: { Item } = {}
local taps: { [GuiObject]: () -> () } = {} -- what each mark on the map does
local MARKS = { items, pinItems }
local pressAt: Vector2? = nil -- canvas point of the press in hand
local phone = false -- built for a finger: larger targets, and shop names that make way for them
local shops: { { button: GuiObject, label: TextLabel } } = {}
local shopNames: { PhoneLayout.Name } = {} -- where the names of `shops` stand, in the same order
local blockers: { PhoneLayout.Rect } = {} -- what those names must not cover: the first `blocking`, the rest is spare
local blocking = 0
local zoneRects: { { frame: Frame, label: TextLabel, zone: any } } = {}
local stoneMarks: { { id: string, art: ImageLabel } } = {}
local realmTexts: { { zone: any, text: TextLabel, crest: Frame? } } = {}
local puffs: { ImageLabel } = {}
local regions: { Region } = {}
local overall: TextButton
local totals: TextLabel
local you: Frame -- the player's marker
local pointer: Frame -- the part of it that turns
local golem: ImageLabel
local huntMark: Frame
local scaleLine: Frame
local scaleText: TextLabel
local legend: ScrollingFrame
local refitLegend: (boolean) -> () -- true folds a phone's legend away again
local fitCard: () -> ()
local cardBody: ScrollingFrame -- the card's rows between its title and its buttons
local underButton: TextButton
local quill: ImageLabel
local filters: { [string]: boolean } = { way = true, site = true, pin = true, boss = true, you = true }
local closeButton: ImageButton
local card: Frame
local cardTitle: TextLabel
local cardSub: TextLabel
local cardChip: TextLabel
local cardAbout: TextLabel
local goButton: TextButton
local trackButton: TextButton
local removeButton: TextButton
local swatches: Frame
local iconRow: Frame
local choices: { { stroke: UIStroke, key: string, value: number } } = {} -- the card's colour and icon buttons
local noteBox: TextBox
local pulse: Tween
local cardSpec: Card? = nil
local seen: { [string]: boolean } = {}
local open: { [string]: boolean } = {}
local layer = OVER
local center = Vector2.zero
local scale = 0.05
local minScale = 0.05
local zoomTarget: number? = nil
local isOpen = false
local eachFrame: (dt: number) -> () -- set by start
local frames: RBXScriptConnection? = nil -- only while the map is open
local dragInput: InputObject? = nil -- the press that is dragging the paper
local dragAt: Vector2? = nil -- where it last was on the screen
local dragged = Vector2.zero -- studs since the last frame
local glide = Vector2.zero -- studs per second
local pressTime, pressMoved = 0, 0 -- when the press began, px it has moved since
local rustleAt, rustleMoved = 0, 0
local pinchStart = 1
local NOTE_WAIT = 3 -- seconds for the text filter to answer
local pinColour = 1 -- the last colour picked; new pins are drawn in it
local shownFog = "" -- the MapFog the paper shows
local closeContext: InputContext

local function rootPart(): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Whether a point belongs on the underground map: in the great caverns, or inside a cave under the hills.
local function isUnder(at: Vector3): boolean
	return at.Y < WorldLayout.UNDER_Y / 2 or CaveLayout.gloomAt(at) > 0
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
	item.frame.Position = UDim2.fromOffset(math.floor(at.X), math.floor(at.Y) + (item.dy or 0))
	if item.w and item.d then
		item.frame.Size = UDim2.fromOffset(math.max(2, item.w * scale), math.max(2, item.d * scale))
		if item.label and item.minPx then
			item.label.Visible = item.w * scale >= item.minPx
		end
	end
end

-- How far the centre may go on each axis: the map's edge comes a little inside the view.
local function limits(): Vector2
	local reach = view.AbsoluteSize * 0.4 / math.max(scale, 1e-4)
	return Vector2.new(math.max(0, REACH - reach.X), math.max(0, REACH - reach.Y))
end

-- Notes what is drawn here, `across` px round the middle of the object or else all of it, as in the way of a shop's name.
local function block(object: GuiObject, across: number?)
	local size = object.AbsoluteSize
	local w, h = across or size.X, across or size.Y
	local middle = object.AbsolutePosition + size / 2
	blocking += 1
	local box = blockers[blocking]
	if not box then
		box = { x = 0, y = 0, w = 0, h = 0 }
		blockers[blocking] = box
	end
	box.x, box.y, box.w, box.h = middle.X - w / 2, middle.Y - h / 2, w, h
end

local namesKey, namesFrames = "", 0 -- where the marks that move by themselves stood, and frames still to place names in

-- On a phone the marks crowd each other: each shop's name goes where it covers least of them. Again after a layout() and
-- when the player's marker, the boss or the hunted one has moved. A PC has room, and the names stay under their marks.
local function placeShopNames()
	if not phone or not shops[1].button.Visible then -- the shops show and hide together
		return
	end
	local key = `{you.AbsolutePosition // 8} {golem.AbsolutePosition // 8} {huntMark.AbsolutePosition // 8}`
	if key ~= namesKey then
		namesKey, namesFrames = key, 2 -- a label's size can be a frame late
	elseif namesFrames == 0 then
		return
	end
	namesFrames -= 1
	blocking = 0
	for _, list in MARKS do
		for _, item in list do
			if item.frame.Visible then
				if item.art then
					block(item.frame, item.art)
				end
				if item.named then
					block(item.named)
				end
			end
		end
	end
	if you.Visible then
		block(you)
	end
	if golem.Visible then
		block(golem)
	end
	if huntMark.Visible then
		block(huntMark)
	end
	for i, shop in shops do
		local name = shopNames[i]
		local at = shop.button.AbsolutePosition + shop.button.AbsoluteSize / 2
		name.x, name.y, name.w = at.X, at.Y, shop.label.TextBounds.X
	end
	PhoneLayout.placeNames(shopNames, blockers, blocking)
	for i, shop in shops do
		shop.label.Position = UDim2.new(0.5, shopNames[i].dx, 0.5, shopNames[i].dy)
	end
end

local function layout()
	namesFrames = 2
	minScale = math.min(view.AbsoluteSize.X, view.AbsoluteSize.Y) / (2 * REACH) * 0.95
	scale = math.clamp(scale, minScale, MAX_SCALE)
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
	view.BackgroundColor3 = if layer == OVER then SEA else BACK
	local metres, pxPerMetre = 50, scale / CombatUIConfig.METRES_PER_STUD
	for _, step in { 100, 200, 500, 1000 } do
		if step * pxPerMetre <= 130 then
			metres = step
		end
	end
	scaleLine.Size = UDim2.fromOffset(metres * pxPerMetre, 7)
	scaleText.Text = `{commas(metres)} m`
end

local function tracking(at: Vector2): boolean
	local beacon = Minimap.beacon()
	return beacon ~= nil and math.abs(beacon.X - at.X) < 0.5 and math.abs(beacon.Z - at.Y) < 0.5
end

local function refreshCard()
	local spec = cardSpec
	card.Visible = spec ~= nil
	if not spec then
		return
	end
	local pin = spec.pin
	cardTitle.Text = if pin and pin.n ~= "" then pin.n :: string else spec.title
	local root = rootPart()
	cardSub.Text = spec.sub
	if root and not spec.noTrack then
		local studs = (Vector2.new(root.Position.X, root.Position.Z) - spec.at).Magnitude
		cardSub.Text ..= `  ·  {commas(studs * CombatUIConfig.METRES_PER_STUD)} m`
	end
	cardChip.Visible = spec.chip ~= nil
	cardChip.Text = spec.chip or ""
	cardChip.BackgroundColor3 = if spec.chipOn then Theme.GOLD else Theme.MUTED
	cardAbout.Visible = spec.about ~= nil
	cardAbout.Text = spec.about or ""
	goButton.Visible = spec.onGo ~= nil
	goButton.Active, goButton.AutoButtonColor, goButton.TextTransparency = true, true, 0
	goButton.BackgroundColor3 = if spec.goLocked then Theme.MUTED else Theme.GOLD
	if spec.goLocked then
		Theme.disable(goButton)
	end
	trackButton.Visible = not spec.noTrack
	trackButton.Text = if tracking(spec.at) then "Stop tracking" else "Track"
	trackButton.Size = UDim2.new(if spec.onRemove then 0.5 else 1, if spec.onRemove then -4 else 0, 1, 0)
	removeButton.Visible = spec.onRemove ~= nil
	swatches.Visible, iconRow.Visible, noteBox.Visible = pin ~= nil, pin ~= nil, pin ~= nil
	if pin then
		for _, choice in choices do
			local on = (pin :: any)[choice.key] == choice.value
			choice.stroke.Thickness = if on then 3 else 1
			choice.stroke.Color = if on then Theme.GOLD else Theme.TAN
		end
		if not noteBox:IsFocused() then
			noteBox.Text = pin.n or ""
		end
	end
end

local function openCard(spec: Card?)
	cardSpec = spec
	refreshCard()
	cardBody.CanvasPosition = Vector2.zero -- where the last card was scrolled to means nothing on this one
	fitCard()
	if spec and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = if goButton.Visible and not spec.goLocked then goButton else trackButton
	end
end

local function realmAt(x: number, z: number): any
	for _, zone in WorldLayout.ZONES do
		if isRealm(zone) and inBox(zone, x, z) then
			return zone
		end
	end
	return nil
end

local function regionOf(x: number, z: number): string
	local zone = realmAt(x, z)
	return if zone then zoneName(zone) else "Heartlands"
end

-- A line on the land around a spot: its kingdom's motto and how much of it the player has found.
local function aboutRegion(x: number, z: number): string
	local zone = realmAt(x, z)
	local kingdom = zone and Kingdoms.BY_ID[zone.id]
	local name = regionOf(x, z)
	for _, region in regions do
		if region.name == name and region.pct then
			return `{if kingdom then kingdom.motto else HEARTLANDS} {region.pct.Text} explored.`
		end
	end
	return HEARTLANDS
end

-- How a tracked spot is marked in the world.
local function lookOf(glyph: string?, pin: MapPinData.Pin?, name: string): any
	if pin then
		return {
			glyph = MapArt.pinGlyph(pin.i),
			color = MapArt.PIN_COLORS[pin.c] or Theme.PARCHMENT,
			note = pin.n or "",
		}
	end
	return { glyph = glyph or "flag", color = Theme.PARCHMENT, note = name }
end

-- Lets ground found since the last look bleed in: the bare paper stains, then clears, outward from the player.
local function showFog(after: number)
	local fog = player:GetAttribute("MapFog")
	if type(fog) ~= "string" or fog == shownFog then
		return
	end
	local instant = shownFog == "" or GuiService.ReducedMotionEnabled
	local root = rootPart()
	local from = if root then Vector2.new(root.Position.X, root.Position.Z) else center
	for i, puff in puffs do
		if string.byte(fog, i) ~= 49 or string.byte(shownFog, i) == 49 then
			continue
		end
		if instant then
			puff.Visible = false
			continue
		end
		local cell = Vector2.new((i - 1) % Fog.N + 0.5, (i - 1) // Fog.N + 0.5) * Fog.CELL - Vector2.one * HALF
		local start = after + math.min(1.2, (cell - from).Magnitude / INK_SPREAD)
		local stain = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, false, start)
		local clear = TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, start + 0.3)
		TweenService:Create(puff, stain, { ImageColor3 = SEPIA }):Play()
		local gone = TweenService:Create(puff, clear, { ImageTransparency = 1 })
		gone.Completed:Once(function()
			puff.Visible = false
		end)
		gone:Play()
	end
	shownFog = fog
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
	for _, entry in realmTexts do
		local found = seen[entry.zone.id] == true
		entry.text.Text = if found then spaced(zoneName(entry.zone)) else "Unwritten"
		entry.text.TextColor3 = if found then Theme.INK_TEXT else Theme.INK_MUTED
		entry.text.FontFace = if found then Theme.TITLE_FONT else ITALIC
		if entry.crest then
			entry.crest.Visible = found
		end
	end
	for _, mark in stoneMarks do
		local on = open[mark.id] == true
		mark.art.ImageColor3 = if on then Color3.new(1, 1, 1) else LOCKED
		mark.art.ImageTransparency = if on then 0 else 0.25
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
		if region.pct then
			region.pct.Text = `{math.floor(share * 100 + 0.5)}%`
		end
	end
	overall.Text = `Explored  {math.floor((if all > 0 then got / all else 0) * 100 + 0.5)}%`
	totals.Text = `Waystones {stonesGot}/{stonesAll}, places {placesGot}/{placesAll}`
	if cardSpec then
		refreshCard()
	end
end

local function setLayer(name: string)
	layer = name
	underButton.Text = if name == UNDER then "Back to the surface" else "Underground"
	underButton.BackgroundTransparency = if name == UNDER then 0 else 1
end

local function setOpen(want: boolean)
	if want == isOpen or not gui or (want and player:GetAttribute("Cinematic")) then -- no menu opens in a camera shot
		return
	end
	if want then
		Theme.claimPanel(function()
			setOpen(false)
		end)
	end
	isOpen = want
	if frames then
		frames:Disconnect()
		frames = nil
	end
	if want then
		frames = RunService.RenderStepped:Connect(eachFrame)
	end
	dragInput, dragged, glide = nil, Vector2.zero, Vector2.zero
	paper.setOpen(want)
	Sounds.play(if want then "MapOpen" else "MapClose")
	closeContext.Enabled = want
	noteBox:ReleaseFocus()
	openCard(nil)
	pulse:Cancel()
	local wave = pulse.Instance :: ImageLabel
	wave.Size, wave.ImageTransparency = UDim2.fromScale(1, 1), 0 -- a cancelled tween leaves them where it stopped
	if want and not GuiService.ReducedMotionEnabled then
		pulse:Play()
	end
	if not want then
		quill.Visible = false
		UserInputService.MouseIconEnabled = true
	end
	if not want and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil -- else the gamepad keeps driving a hidden screen
	end
	if want then
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = closeButton
		end
		local root = rootPart()
		setLayer(if root and isUnder(root.Position) then UNDER else OVER)
		scale = 0
		zoomTarget = nil
		center = if root and layer == OVER then Vector2.new(root.Position.X, root.Position.Z) else Vector2.zero
		refitLegend(true)
		paint()
		showFog(INK_AFTER)
		layout()
		if layer == OVER then
			scale = math.max(minScale * OPEN_ZOOM, REALM_ZOOM) -- on a phone too, place names and shops show at once
			local limit = limits()
			center = Vector2.new(math.clamp(center.X, -limit.X, limit.X), math.clamp(center.Y, -limit.Y, limit.Y))
			layout()
		end
	end
end

-- Zoom eases toward zoomTarget each frame (stepZoom), keeping the map point under zoomAnchor still.
local zoomAnchor = Vector2.zero
local ZOOM_EASE = 14 -- higher = snappier
local ZOOM_STEP = 1.5 -- one press of a zoom button or key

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

-- A press on a mark. On a phone the targets of crowded marks overlap, and the one nearest the finger is meant.
local function onTap(button: GuiButton, act: () -> ())
	taps[button] = act
	button.Activated:Connect(function()
		local at, chosen = pressAt, act
		pressAt = nil
		if phone and at then
			local marks: { GuiObject }, centres: { Vector2 } = {}, {}
			for _, list in MARKS do
				for _, item in list do
					local mark = item.frame
					if taps[mark] and mark.Visible then
						table.insert(marks, mark)
						table.insert(centres, mark.AbsolutePosition + mark.AbsoluteSize / 2)
					end
				end
			end
			local near = PhoneLayout.pick(at, button.AbsolutePosition + button.AbsoluteSize / 2, centres)
			if near then
				chosen = taps[marks[near]]
			end
		end
		chosen()
	end)
end

-- px across the target of a mark or button drawn this size: no less than a finger needs on a phone.
local function target(size: number): number
	return if phone then math.max(size, PhoneLayout.HIT) else size
end

-- A clickable coloured icon in the middle of the spot it marks.
local function iconButton(icon: string, size: number, z: number): (TextButton, ImageLabel)
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(target(size), target(size)) -- the art keeps its size, the target grows round it
	button.Text = ""
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	button.ZIndex = z
	local art = MapArt.icon(button, icon, size)
	art.Position = UDim2.fromScale(0.5, 0.5)
	return button, art
end

-- A clickable pin, anchored at its tip, in a touch target of its own size or more.
local function pinButton(glyph: string, size: number, z: number): (TextButton, ImageLabel)
	local button = Instance.new("TextButton")
	local hit = target(size)
	button.AnchorPoint = Vector2.new(0.5, 0.5 + 0.48 * size / hit)
	button.Size = UDim2.fromOffset(hit, hit)
	button.Text = ""
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	button.ZIndex = z
	local art = MapArt.pin(button, glyph, size)
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	return button, art
end

-- A place name written on the map: dark slanted ink with a light edge.
local function plate(text: string, size: number): TextLabel
	local label = Theme.label(nil :: any, text, { size = size, title = true, color = Theme.INK_TEXT })
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, size + 6)
	label.FontFace = ITALIC
	label.TextStrokeTransparency = 1
	label.TextWrapped = false
	local halo = Instance.new("UIStroke")
	halo.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	halo.Color = Theme.PAPER
	halo.Thickness = 1.5
	halo.Transparency = 0.3
	halo.Parent = label
	return label
end

local function buildWorld()
	world = Instance.new("Frame")
	world.AnchorPoint = Vector2.new(0.5, 0.5)
	world.BackgroundColor3 = SEA
	world.BorderSizePixel = 0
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
		local puff = Instance.new("ImageLabel")
		puff.AnchorPoint = Vector2.new(0.5, 0.5)
		puff.BackgroundTransparency = 1
		puff.Image = MapArt.PUFF
		puff.ImageColor3 = FOG_COLOR
		puff.Rotation = random:NextInteger(0, 3) * 90
		puff.Position = UDim2.fromScale(((i - 1) % Fog.N + 0.5) / Fog.N, ((i - 1) // Fog.N + 0.5) / Fog.N)
		puff.Size = UDim2.fromScale(PUFF_CELLS / Fog.N, PUFF_CELLS / Fog.N)
		puff.Parent = fog
		puffs[i] = puff
	end
	MapArt.tiles(world, GHOST).ZIndex = 3 -- the same picture again: only visible where fog hides the first one
	MapArt.water(world).ZIndex = 4 -- coasts, lakes and rivers show on land not found yet, to give it a shape
	local function waves(at: Vector2, size: Vector2, text: string) -- in studs; inked like an old chart
		local wave = Instance.new("TextLabel")
		wave.Name = "Waves"
		wave.AnchorPoint = Vector2.new(0.5, 0.5)
		wave.BackgroundTransparency = 1
		wave.FontFace = ITALIC
		wave.LineHeight = 1.8
		wave.Position = UDim2.fromScale(0.5 + at.X / (2 * HALF), 0.5 + at.Y / (2 * HALF))
		wave.Size = UDim2.fromScale(size.X / (2 * HALF), size.Y / (2 * HALF))
		wave.Text = text
		wave.TextColor3 = Theme.INK_TEXT
		wave.TextScaled = true
		wave.TextTransparency = 0.55
		wave.ZIndex = 4
		wave.Parent = world
	end
	local swell = string.rep("~ ~ ~                ~ ~ ~                ~ ~ ~\n~ ~ ~                ~ ~ ~\n", 3)
	for _, side in { -1, 1 } do -- the sea beyond the sheet's square, seen when the whole world is on it
		waves(Vector2.new(side * (2.1 * HALF + REACH - HALF), 0), Vector2.new(1.9 * HALF, 1.8 * HALF), swell)
	end
	local out = (WorldLayout.PLAY_HALF + HALF) / 2 + 40 -- the strip of open sea round the continent
	for along = -out, out - WAVE_EVERY / 2, WAVE_EVERY do
		for turn = 0, 3 do -- one mark on each shore
			local at = Vector2.new(along + random:NextInteger(-90, 90), -out + random:NextInteger(-40, 40))
			for _ = 1, turn do
				at = Vector2.new(-at.Y, at.X)
			end
			if Islands.shore(at.X, at.Y) <= 0 then -- no sea mark on an island
				waves(at, Vector2.new(WAVE_WIDE, WAVE_WIDE), "~ ~ ~\n~ ~")
			end
		end
	end

	for rank, zone in WorldLayout.ZONES do
		local w, d = zone.max.X - zone.min.X, zone.max.Z - zone.min.Z
		local cx, cz = (zone.min.X + zone.max.X) / 2, (zone.min.Z + zone.max.Z) / 2
		if zone.layer == UNDER then
			local frame = Instance.new("Frame")
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.BorderSizePixel = 0
			frame.ZIndex = 2 + rank
			Theme.stroke(frame, Theme.EDGE, 1, Theme.EDGE_ALPHA)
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
				{ size = 24, title = true, color = Theme.INK_TEXT, alignX = Enum.TextXAlignment.Center }
			)
			text.Size = UDim2.new(1, 0, 0, 30)
			text.TextStrokeTransparency = 1
			local halo = Instance.new("UIStroke") -- round the letters (Theme.stroke draws round the box)
			halo.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			halo.Color = Theme.PAPER
			halo.Thickness = 2
			halo.Transparency = 0.25
			halo.Parent = text
			local line = MapArt.divider(holder, 200)
			line.ImageColor3 = Theme.INK_MUTED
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
			local label = plate(zoneName(zone), 19)
			label.AnchorPoint = Vector2.new(0.5, 0)
			label.ZIndex = 21
			local at = LABEL_AT[zone.id] or Vector2.new(cx, cz)
			addItem({
				frame = label,
				wx = at.X,
				wz = at.Y,
				dy = if zone.id == "Hub" then -60 else 20, -- under its icon; the hub's goes above "You"
				layer = OVER,
				zoomMin = REALM_ZOOM,
				show = function()
					return seen[zone.id] == true
				end,
				named = label,
			})
		end
	end

	-- A landmark shows its icon once its zone is found, and a "?" once the paper is inked up to a cell away from it: a
	-- reason to walk there. One that shares a waystone's spot is left out.
	local boxes: { any } = WorldLayout.ZONES
	for key, at in WorldLayout.POI :: { [string]: Vector2 } do
		local near = false
		for _, stone in WorldLayout.WAYSTONES do
			near = near or (stone.layer == OVER and (stone.at - at).Magnitude < 80)
		end
		if not near then
			-- written down with the zone of its own name, else with the zone it stands in
			local zone = ZoneRules.zoneAt(boxes, Vector3.new(at.X, 0, at.Y))
			for _, box in boxes do
				if box.id:lower() == key:lower() then
					zone = box
				end
			end
			local button, art = iconButton(MapArt.poiGlyph(key), PhoneLayout.ART.site, 30)
			local query = plate("?", 28)
			query.AnchorPoint = Vector2.new(0.5, 0.5)
			query.Position = UDim2.fromScale(0.5, 0.5)
			query.Parent = button
			onTap(button, function()
				if query.Visible then
					openCard({
						title = "Unwritten place",
						sub = regionOf(at.X, at.Y),
						about = "Something stands here. Walk to it to write it down.",
						at = at,
					})
					return
				end
				openCard({
					title = pretty(key),
					sub = `Landmark  ·  {regionOf(at.X, at.Y)}`,
					at = at,
					glyph = MapArt.poiGlyph(key),
					about = if Villages[key] then "A keeper at the first stall sells first-aid kits." else nil,
				})
			end)
			addItem({
				frame = button,
				wx = at.X,
				wz = at.Y,
				layer = OVER,
				cat = "site",
				show = function()
					local found = zone ~= nil and seen[zone.id] == true
					art.Visible, query.Visible = found, not found
					return found or Fog.near(shownFog, at.X, at.Y)
				end,
				art = PhoneLayout.ART.site,
			})
		end
	end

	-- A hidden hall is on the map only once its chest is opened (server Delves), so the map never gives one away. It is
	-- drawn above the landmark the hall lies under.
	for id, hall in OpenWorld.DELVES do
		local button = iconButton("mine", PhoneLayout.ART.hall, 31)
		local at = Vector2.new(hall.x, hall.z)
		button.Name = "Hall" .. id
		onTap(button, function()
			openCard({
				title = hall.title,
				sub = `Hidden hall  ·  {regionOf(at.X, at.Y)}`,
				at = at,
				chip = "Cleared",
				chipOn = true,
				glyph = "mine",
			})
		end)
		addItem({
			frame = button,
			wx = at.X,
			wz = at.Y,
			dy = -38,
			layer = OVER,
			cat = "site",
			show = function()
				return MemoryBookRules.has(MemoryBook.entries(), "delve:" .. id)
			end,
			art = PhoneLayout.ART.hall,
		})
	end

	for _, shop in SHOPS do
		local button, art = iconButton("blank", PhoneLayout.ART.shop, 30)
		button.Name = shop.name
		if shop.icon then
			Icons.setBag(art, shop.icon)
		elseif shop.hud then
			Icons.setHud(art, shop.hud)
		end
		art.ImageColor3 = Theme.INK_TEXT
		local label = plate(shop.name, 14)
		label.AutomaticSize = Enum.AutomaticSize.None
		label.Size = UDim2.fromOffset(120, 24) -- wider and taller than the letters, so that none can be cut
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.new(0.5, 0, 0.5, 23) -- just under the mark; a phone moves it (placeShopNames)
		label.Parent = button
		table.insert(shops, { button = button :: GuiObject, label = label })
		table.insert(shopNames, PhoneLayout.name(PhoneLayout.ART.shop, 20)) -- the height the letters take
		onTap(button, function()
			openCard({
				title = shop.name,
				sub = regionOf(shop.at.X, shop.at.Y),
				at = shop.at,
				about = shop.about,
			})
		end)
		addItem({
			frame = button,
			wx = shop.at.X,
			wz = shop.at.Y,
			layer = OVER,
			cat = "site",
			zoomMin = REALM_ZOOM,
		})
	end

	for _, stone in WorldLayout.WAYSTONES do
		local button, art = iconButton(if stone.id == "Hub" then "hub" else "way", PhoneLayout.ART.way, 31)
		onTap(button, function()
			local on = open[stone.id] == true
			openCard({
				title = stone.label,
				sub = `Waystone  ·  {if stone.layer == UNDER then "Underground" else regionOf(stone.at.X, stone.at.Y)}`,
				at = stone.at,
				chip = if on then "Attuned" else "Not attuned: visit it to travel here",
				chipOn = on,
				about = if stone.layer == UNDER then UNDERWORLD else aboutRegion(stone.at.X, stone.at.Y),
				glyph = if stone.id == "Hub" then "hub" else "way",
				goLocked = not on,
				onGo = function()
					if not open[stone.id] then
						return
					end
					setOpen(false)
					Net.fireServer("Waystones.Travel", stone.id, true)
				end,
			})
		end)
		table.insert(stoneMarks, { id = stone.id, art = art })
		addItem({
			frame = button,
			wx = stone.at.X,
			wz = stone.at.Y,
			layer = stone.layer,
			cat = "way",
			art = PhoneLayout.ART.way,
		})
	end

	local beaconMark = MapArt.image(nil, "ring", 40) -- the tracked spot / sky beacon (Minimap)
	beaconMark.ZIndex = 33
	local wave = MapArt.image(beaconMark, "ring", 40) -- spreads from it and fades, over and over
	wave.Position = UDim2.fromScale(0.5, 0.5)
	wave.Size = UDim2.fromScale(1, 1)
	pulse = TweenService:Create(wave, PULSE, { Size = UDim2.fromScale(2.4, 2.4), ImageTransparency = 1 })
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

	huntMark = Minimap.huntArt(30) -- placed every frame: the hunt can change while the map is open
	huntMark.AnchorPoint = Vector2.new(0.5, 1) -- stands above the place's own icon
	huntMark.ZIndex = 32
	huntMark.Visible = false
	huntMark.Parent = view

	golem = MapArt.icon(view, "boss", 52)
	golem.ZIndex = 34
	golem.Visible = false

	you = Instance.new("Frame")
	you.Name = "You"
	you.AnchorPoint = Vector2.new(0.5, 0.5)
	you.Size = UDim2.fromOffset(YOU, YOU)
	you.BackgroundTransparency = 1
	you.ZIndex = 40
	pointer = Instance.new("Frame")
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.fromScale(0.5, 0.5)
	pointer.Size = UDim2.fromScale(1, 1)
	pointer.BackgroundTransparency = 1
	pointer.Parent = you
	MapArt.icon(pointer, "you", YOU).Position = UDim2.fromScale(0.5, 0.5 - 4 / 128) -- its disc is drawn 4 px low
	local face = Instance.new("ImageLabel") -- stays upright while the ring turns
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(0.54, 0.54)
	face.BackgroundTransparency = 1
	face.Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=100&h=100`
	face.ZIndex = 2
	Theme.corner(face, YOU)
	face.Parent = you
	you.Parent = view
end

-- A pin as an ink cross of two pen strokes, the second after the first when it is newly drawn.
local function crossPin(colour: Color3, drawn: boolean): TextButton
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(target(CROSS), target(CROSS))
	button.Text = ""
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	button.ZIndex = 32
	for i, angle in { 47, 131 } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(0.5, 0.5)
		line.Size = UDim2.fromOffset(PhoneLayout.ART.cross, 6)
		line.Rotation = angle
		line.BackgroundTransparency = 1
		line.Parent = button
		local stroke = Instance.new("Frame")
		stroke.Size = UDim2.fromScale(1, 1)
		stroke.BackgroundColor3 = colour
		stroke.BorderSizePixel = 0
		Theme.corner(stroke, 3)
		Theme.stroke(stroke, Theme.INK_TEXT, 1.5, 0)
		stroke.Parent = line
		if drawn and not GuiService.ReducedMotionEnabled then
			stroke.Size = UDim2.fromScale(0, 1)
			stroke.Visible = false
			task.delay((i - 1) * 0.2, function()
				stroke.Visible = true
				TweenService:Create(stroke, Theme.MOTION.quick, { Size = UDim2.fromScale(1, 1) }):Play()
			end)
		end
	end
	return button
end

local function rebuildPins()
	local before = #pinItems
	for _, item in pinItems do
		taps[item.frame] = nil
		item.frame:Destroy()
	end
	table.clear(pinItems)
	local pins = MapPinData.decode(player:GetAttribute("MapPins"))
	for i, pin in pins do
		local colour = MapArt.PIN_COLORS[pin.c] or Theme.PARCHMENT
		local at = Vector2.new(pin.x, pin.z)
		local button: TextButton
		local written: TextLabel?
		local isCross = (pin.i or 1) <= 1
		if not isCross then
			local art: ImageLabel
			button, art = pinButton(MapArt.pinGlyph(pin.i), PhoneLayout.ART.pin, 32)
			art.ImageColor3 = colour
		else
			button = crossPin(colour, isOpen and i == #pins and #pins > before) -- the server adds a new pin last
		end
		if pin.n and pin.n ~= "" then
			local label = plate(pin.n, 16)
			label.AnchorPoint = Vector2.new(0.5, 0)
			label.Position = UDim2.new(0.5, 0, 0.5, (if isCross then CROSS else PhoneLayout.ART.pin) / 2 + 2)
			label.Parent = button
			written = label
		end
		if tracking(at) then
			Minimap.setBeacon(at.X, at.Y, lookOf(nil, pin, ""))
		end
		local shown = cardSpec
		if shown and shown.pin and shown.at == at then
			shown.pin = pin
			refreshCard()
		end
		onTap(button, function()
			local spec: Card
			spec = {
				title = "Your pin",
				sub = `Waypoint  ·  {regionOf(at.X, at.Y)}`,
				at = at,
				pin = pin,
				onEdit = function(c, icon, note)
					pinColour = c or pinColour
					Net.fireServer("MapPins.Edit", pin.x, pin.z, c, icon, note)
					Sounds.play("PenScratch")
				end,
				onRemove = function()
					if tracking(at) then
						Minimap.setBeacon(nil, nil)
					end
					Net.fireServer("MapPins.Remove", pin.x, pin.z)
					openCard(nil)
				end,
			}
			openCard(spec)
		end)
		button.Parent = view
		local item: Item = { frame = button, wx = pin.x, wz = pin.z, layer = OVER, cat = "pin", named = written }
		item.art = if isCross then PhoneLayout.ART.cross else PhoneLayout.ART.pin
		table.insert(pinItems, item)
	end
	if isOpen then
		layout()
	end
end

local function newPin(at: Vector2)
	if layer ~= OVER or not filters.pin or math.abs(at.X) > HALF or math.abs(at.Y) > HALF then
		return
	end
	if #pinItems >= MAX_PINS then
		openCard({
			title = "No ink left",
			sub = `You have {MAX_PINS} pins. Remove one first.`,
			at = at,
			noTrack = true,
		})
		return
	end
	Net.fireServer("MapPins.Add", at.X, at.Y, pinColour)
	Sounds.play("PenScratch")
end

local function buildCard(small: boolean)
	card = Theme.panel(gui, "Card")
	card.AnchorPoint = Vector2.new(1, 0.5)
	local rows = if small then PhoneLayout.CARD.phone else PhoneLayout.CARD.wide
	local right, middle = if small then -72 else -136, if small then 0.5 else 0.45 -- clear of the hand and the map's seal
	card.Size = UDim2.fromOffset(332, 0)
	card.Active = true
	card.ZIndex = 300
	card.Visible = false
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		local any: any = pad
		any[side] = UDim.new(0, rows.pad)
	end
	pad.Parent = card
	-- The title and the buttons keep their places; on a sheet too low for the card, the rows between them scroll.
	local body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(-2, rows.head + rows.gap - 2) -- 2 px over all round: the rows' outlines stay uncut
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarImageColor3 = Theme.GOLD
	body.ScrollBarThickness = 4
	body.Parent = card
	cardBody = body
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, rows.gap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = body
	local room = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(room :: any)[side] = UDim.new(0, 2)
	end
	room.Parent = body
	local foot = Instance.new("Frame")
	foot.AnchorPoint = Vector2.new(0, 1)
	foot.BackgroundTransparency = 1
	foot.Position = UDim2.fromScale(0, 1)
	foot.Parent = card
	local footList = list:Clone()
	footList.Parent = foot
	function fitCard()
		local buttons = footList.AbsoluteContentSize.Y
		local height, at, left = PhoneLayout.card(gui.CanvasSize.Y, list.AbsoluteContentSize.Y, buttons, rows, middle)
		card.Size = UDim2.fromOffset(332, height)
		card.Position = UDim2.new(1, right, at, 0)
		body.Size = UDim2.new(1, 4, 0, left + 4)
		foot.Size = UDim2.new(1, 0, 0, buttons)
	end
	for _, layoutOf in { list, footList } do
		layoutOf:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitCard)
	end

	local function row(object: GuiObject, order: number)
		object.LayoutOrder = order
		object.Parent = body
	end
	local head = Instance.new("Frame")
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, rows.head)
	head.Parent = card
	cardTitle = Theme.label(head, "", { size = 22, title = true, color = Theme.PARCHMENT })
	cardTitle.Size = UDim2.new(1, -rows.seal, 1, 0)
	local shut = Theme.sealButton(head, rows.seal)
	shut.AnchorPoint = Vector2.new(1, 0.5)
	shut.Position = UDim2.fromScale(1, 0.5)
	shut.Activated:Connect(function()
		openCard(nil)
	end)
	cardSub = Theme.label(nil :: any, "", { size = 13, color = Theme.MUTED })
	cardSub.TextStrokeTransparency = 1
	cardSub.Size = UDim2.new(1, 0, 0, rows.sub)
	cardSub.TextScaled = true -- a long region name with its distance still fits the line
	row(cardSub, 2)
	cardChip =
		Theme.label(nil :: any, "", { size = 13, bold = true, color = Theme.INK, alignX = Enum.TextXAlignment.Center })
	cardChip.TextStrokeTransparency = 1
	cardChip.AutomaticSize = Enum.AutomaticSize.X
	cardChip.Size = UDim2.fromOffset(0, rows.chip)
	cardChip.BackgroundTransparency = 0
	cardChip.TextWrapped = false
	Theme.corner(cardChip, 11)
	local chipPad = Instance.new("UIPadding")
	chipPad.PaddingLeft = UDim.new(0, 9)
	chipPad.PaddingRight = UDim.new(0, 9)
	chipPad.Parent = cardChip
	row(cardChip, 3)
	cardAbout = Theme.label(nil :: any, "", { size = 14, color = Theme.TEXT })
	cardAbout.TextStrokeTransparency = 1
	cardAbout.Size = UDim2.new(1, 0, 0, rows.about)
	row(cardAbout, 4)

	-- A row of square buttons that each set one field of the pin to their number.
	local function choiceRow(key: string, order: number): (Frame, (value: number, face: Color3) -> TextButton)
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.new(1, 0, 0, rows.choice)
		local flow = Instance.new("UIListLayout")
		flow.FillDirection = Enum.FillDirection.Horizontal
		flow.HorizontalFlex = Enum.UIFlexAlignment.SpaceBetween
		flow.VerticalAlignment = Enum.VerticalAlignment.Center
		flow.SortOrder = Enum.SortOrder.LayoutOrder
		flow.Parent = frame
		row(frame, order)
		return frame,
			function(value: number, face: Color3): TextButton
				local button = Instance.new("TextButton")
				button.Size = UDim2.fromOffset(rows.choice, rows.choice)
				button.Text = ""
				button.BackgroundColor3 = face
				button.LayoutOrder = value
				Theme.corner(button)
				table.insert(choices, { stroke = Theme.stroke(button), key = key, value = value })
				button.Activated:Connect(function()
					local spec = cardSpec
					if spec and spec.pin and spec.onEdit then
						spec.onEdit(if key == "c" then value else nil, if key == "i" then value else nil)
					end
				end)
				button.Parent = frame
				return button
			end
	end
	local addColour, addIcon
	swatches, addColour = choiceRow("c", 5)
	for c, colour in MapArt.PIN_COLORS do
		addColour(c, colour)
	end
	iconRow, addIcon = choiceRow("i", 6)
	for i, glyph in MapPinData.ICONS do
		local button = addIcon(i, Theme.PAPER)
		if glyph == "cross" then
			button.Text = "X"
			button.FontFace = Theme.TITLE_FONT
			button.TextColor3 = Theme.INK_TEXT
			button.TextSize = 20
		else
			local art = MapArt.image(button, glyph, 26)
			art.ImageColor3 = Theme.INK_TEXT
			art.Position = UDim2.fromScale(0.5, 0.5)
		end
	end

	noteBox = Instance.new("TextBox")
	noteBox.Name = "Note"
	noteBox.Size = UDim2.new(1, 0, 0, rows.note)
	noteBox.BackgroundColor3 = Theme.PAPER
	noteBox.FontFace = Theme.BODY_FONT
	noteBox.PlaceholderText = "Write a note"
	noteBox.PlaceholderColor3 = Theme.INK_MUTED
	noteBox.Text = ""
	noteBox.TextColor3 = Theme.INK_TEXT
	noteBox.TextSize = 16
	noteBox.TextTruncate = Enum.TextTruncate.AtEnd
	noteBox.ClearTextOnFocus = false
	Theme.corner(noteBox)
	Theme.stroke(noteBox, Theme.INK_MUTED, 1, 0)
	row(noteBox, 7)
	local writing: Card? = nil -- the card may have closed by the time the box lets go
	noteBox.Focused:Connect(function()
		writing = cardSpec
	end)
	noteBox.FocusLost:Connect(function()
		local spec = writing
		writing = nil
		if not spec or not spec.pin or not spec.onEdit then
			return
		end
		local text = MapPinData.cleanNote(noteBox.Text)
		if text ~= spec.pin.n then
			spec.onEdit(nil, nil, text)
			task.delay(NOTE_WAIT, refreshCard) -- a note the server did not take gives way to the saved one
		end
	end)

	goButton = Theme.button(nil :: any, "Fast Travel", 16)
	goButton.Size = UDim2.new(1, 0, 0, rows.button)
	goButton.TextColor3 = Theme.INK
	goButton.TextStrokeTransparency = 1 -- a dark outline smears dark text on gold
	goButton.LayoutOrder = 1
	goButton.Parent = foot
	goButton.Activated:Connect(function()
		local spec = cardSpec
		if spec and spec.onGo and not spec.goLocked then
			spec.onGo()
		end
	end)
	local pair = Instance.new("Frame") -- Track and Remove, side by side
	pair.BackgroundTransparency = 1
	pair.LayoutOrder = 2
	pair.Size = UDim2.new(1, 0, 0, rows.button)
	pair.Parent = foot
	trackButton = Theme.button(pair, "Track", 16)
	trackButton.Activated:Connect(function()
		local spec = cardSpec
		if not spec then
			return
		end
		if tracking(spec.at) then
			Minimap.setBeacon(nil, nil)
		else
			Minimap.setBeacon(spec.at.X, spec.at.Y, lookOf(spec.glyph, spec.pin, spec.title))
		end
		refreshCard()
		layout()
	end)
	removeButton = Theme.button(pair, "Remove", 16)
	removeButton.AnchorPoint = Vector2.new(1, 0)
	removeButton.Position = UDim2.fromScale(1, 0)
	removeButton.Size = UDim2.new(0.5, -4, 1, 0)
	removeButton.Activated:Connect(function()
		local spec = cardSpec
		if spec and spec.onRemove then
			spec.onRemove()
		end
	end)
end

-- Sorts the places and waystones into the regions whose share explored the legend shows.
local function buildRegions()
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
end

-- The legend, printed on the paper. Its rows switch their marks on and off; "Explored" turns it to the list of regions.
local function buildLegend(margin: number, foot: number)
	legend = Instance.new("ScrollingFrame")
	legend.Name = "Legend"
	legend.Active = true
	legend:SetAttribute("Paper", true)
	legend.CanvasSize = UDim2.new()
	legend.AutomaticCanvasSize = Enum.AutomaticSize.Y
	legend.ScrollingDirection = Enum.ScrollingDirection.Y
	legend.ScrollBarThickness = 4
	legend.ScrollBarImageColor3 = Theme.INK_TEXT
	legend.BackgroundColor3 = Theme.PAPER
	legend.BorderSizePixel = 0
	legend.ZIndex = 250
	Theme.stroke(legend, Theme.INK_TEXT, 1.5, 0.15)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 8)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	pad.Parent = legend
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Wraps = true
	list.Parent = legend
	legend.Parent = gui

	local marks: { GuiObject } = {} -- the legend's own rows
	local shares: { GuiObject } = {} -- the regions
	local order = 0
	-- A row of ink text that can be pressed; icon is a MapArt icon.
	local function row(text: string, icon: string?, group: { GuiObject }?): TextButton
		order += 1
		local button = Instance.new("TextButton")
		button.BackgroundTransparency = 1
		button.AutoButtonColor = false
		button.FontFace = Theme.BODY_BOLD_FONT
		button.LayoutOrder = order
		button.Text = text
		button.TextColor3 = Theme.INK_TEXT
		button.TextSize = 16
		button.TextXAlignment = Enum.TextXAlignment.Left
		if icon then
			local art = MapArt.icon(button, icon, 28)
			art.Name = "Icon"
			art.Position = UDim2.new(0, -20, 0.5, 0)
		end
		if group then
			local inset = Instance.new("UIPadding")
			inset.PaddingLeft = UDim.new(0, 38)
			inset.Parent = button
		end
		button.Parent = legend
		if group then
			table.insert(group, button)
		end
		return button
	end

	local title = row("Legend")
	title.FontFace = Theme.TITLE_FONT
	title.TextSize = 20
	title.TextXAlignment = Enum.TextXAlignment.Center
	for _, entry in FILTERS do
		local key = entry[1]
		local button = row(entry[2], entry[3], marks)
		local art: any = button:FindFirstChild("Icon")
		if not art then
			art = Instance.new("CanvasGroup") -- fades the whole cross at once
			art.BackgroundTransparency = 1
			art.AnchorPoint = Vector2.new(0.5, 0.5)
			art.Position = UDim2.new(0, -20, 0.5, 0)
			art.Size = UDim2.fromOffset(28, 28)
			art.Parent = button
			local cross = crossPin(MapArt.PIN_COLORS[1], false)
			cross.Interactable = false
			cross.Position = UDim2.fromScale(0.5, 0.5)
			local shrink = Instance.new("UIScale")
			shrink.Scale = 0.62
			shrink.Parent = cross
			cross.Parent = art
		end
		button.Activated:Connect(function()
			filters[key] = not filters[key]
			local faint = if filters[key] then 0 else 0.6
			button.TextTransparency = faint
			art[if art:IsA("CanvasGroup") then "GroupTransparency" else "ImageTransparency"] = faint
			Sounds.play("UiClick")
			layout()
		end)
	end
	row("Unexplored", "blank", marks).Interactable = false
	underButton = row("Underground", "mine", marks)
	underButton.BackgroundColor3 = Theme.PAPER_SHADE
	underButton.Activated:Connect(function()
		setLayer(if layer == UNDER then OVER else UNDER)
		glide = Vector2.zero
		Sounds.play("UiClick")
		openCard(nil)
		layout()
	end)

	for _, region in regions do
		order += 1
		local line = Instance.new("Frame")
		line.BackgroundTransparency = 1
		line.LayoutOrder = order
		line.Size = UDim2.new(0.5, 0, 0, 22)
		line.Visible = false
		line.Parent = legend
		table.insert(shares, line)
		local name = Theme.label(line, region.name, { size = 13, color = Theme.INK_TEXT })
		name.TextStrokeTransparency = 1
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.Size = UDim2.new(1, -44, 1, 0)
		local pct = Theme.label(
			line,
			"0%",
			{ size = 13, bold = true, color = Theme.INK_GOLD, alignX = Enum.TextXAlignment.Right }
		)
		pct.TextStrokeTransparency = 1
		pct.AnchorPoint = Vector2.new(1, 0)
		pct.Position = UDim2.fromScale(1, 0)
		pct.Size = UDim2.new(0, 44, 1, 0)
		region.pct = pct
	end
	local function note(size: number, height: number): TextLabel
		order += 1
		local label = Theme.label(legend, "", { size = size, color = Theme.MUTED })
		label.LayoutOrder = order
		label.Size = UDim2.new(1, 0, 0, height)
		label.Visible = false
		table.insert(shares, label)
		return label
	end
	totals = note(12, 20)
	note(9, 24).Text = Icons.CREDIT

	local explored = row("")
	explored.TextColor3 = Theme.INK_GOLD
	overall = explored
	local last = explored.LayoutOrder
	local page = marks
	local folded, wasSmall = false, false
	local function size()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local canvas = gui.CanvasSize
		local small = PhoneLayout.small(touch, canvas.Y)
		local box, height = PhoneLayout.legend(canvas, small, folded, margin, foot, list.AbsoluteContentSize.Y + 14)
		legend.Position = UDim2.fromOffset(box.x, box.y)
		legend.Size = UDim2.fromOffset(box.w, box.h)
		return small, height
	end
	local function show()
		local small, rowHeight = size()
		title.Text = if folded then "Legend  +" else "Legend  –"
		title.LayoutOrder, explored.LayoutOrder = 0, if small then 1 else last -- a phone's column keeps it at the top
		local across = if small then 1 else 0.5 -- two columns on a wide sheet
		for _, button in { title, explored, underButton } do
			button.Size = UDim2.new(1, 0, 0, rowHeight)
		end
		for _, object in marks do
			if object ~= underButton then
				object.Size = UDim2.new(across, 0, 0, rowHeight)
			end
		end
		for _, object in shares do
			if object:IsA("Frame") then
				object.Size = UDim2.new(across, 0, 0, 22)
			end
		end
		for _, group in { marks, shares } do
			for _, object in group do
				object.Visible = group == page and not folded
			end
		end
		explored.Visible = not folded
		size()
	end
	-- A phone's paper is too small to keep the legend open: it is folded each time the map is opened. A PC keeps the fold
	-- the player left it in.
	function refitLegend(fold: boolean)
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local small = PhoneLayout.small(touch, gui.CanvasSize.Y)
		if (fold and small) or small ~= wasSmall then
			folded, wasSmall = small, small
			legend.CanvasPosition = Vector2.zero
		end
		show()
	end
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		size()
	end)
	title.Activated:Connect(function()
		folded = not folded
		show()
	end)
	explored.Activated:Connect(function()
		page = if page == marks then shares else marks
		Sounds.play("UiClick")
		show()
	end)
	refitLegend(true)
end

-- What else is printed on the sheet: border, folds, compass, scale bar, the line of controls and the seal that closes it.
local function buildPrint(small: boolean, margin: number, foot: number)
	local slice = if small then 0.6 else 0.9
	local border = Instance.new("ImageLabel")
	border.Name = "Border"
	border.Size = UDim2.fromScale(1, 1)
	border.BackgroundTransparency = 1
	border.Image = MapArt.FRAME
	border.ScaleType = Enum.ScaleType.Slice
	border.SliceCenter = Rect.new(96, 96, 416, 416)
	border.SliceScale = slice
	border.ZIndex = 150
	border.Parent = gui
	for _, side in { Vector2.new(0.5, 0), Vector2.new(0.5, 1), Vector2.new(0, 0.5), Vector2.new(1, 0.5) } do
		local inset = (Vector2.one - side * 2) * 20 * slice -- on the frame's two ink lines
		local diamond = Instance.new("Frame")
		diamond.AnchorPoint = Vector2.new(0.5, 0.5)
		diamond.Position = UDim2.new(side.X, inset.X, side.Y, inset.Y)
		diamond.Size = UDim2.fromOffset(9, 9)
		diamond.Rotation = 45
		diamond.BackgroundColor3 = Theme.INK_TEXT
		diamond.BorderSizePixel = 0
		diamond.Parent = border
		local level = side.X == 0.5
		local beads = Instance.new("ImageLabel") -- a line of beads along this side of the map
		beads.BackgroundTransparency = 1
		beads.Image = MapArt.BEAD
		beads.ScaleType = Enum.ScaleType.Tile
		beads.TileSize = UDim2.fromOffset(BEAD, BEAD)
		beads.Position = UDim2.new(
			0,
			if side.X == 1 then 0 else margin - BEAD,
			0,
			if side.Y == 1 then 0 else margin - BEAD
		) + UDim2.new(
			if side.X == 1 then 1 else 0,
			if side.X == 1 then -margin else 0,
			if side.Y == 1 then 1 else 0,
			if side.Y == 1 then -foot else 0
		)
		beads.Size = if level
			then UDim2.new(1, -2 * margin + 2 * BEAD, 0, BEAD)
			else UDim2.new(0, BEAD, 1, -margin - foot + 2 * BEAD)
		beads.Parent = border
	end
	for _, at in { 1 / 3, 2 / 3, 0 } do -- where the sheet was folded: twice across and once along
		local fold = Instance.new("Frame")
		fold.Position = if at > 0 then UDim2.fromScale(at, 0) else UDim2.fromScale(0, 0.5)
		fold.Size = if at > 0 then UDim2.new(0, 14, 1, 0) else UDim2.new(1, 0, 0, 14)
		fold.BackgroundColor3 = Theme.INK_TEXT
		fold.BorderSizePixel = 0
		fold.ZIndex = 140
		local shade = Instance.new("UIGradient")
		shade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.84),
			NumberSequenceKeypoint.new(0.51, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		shade.Rotation = if at > 0 then 0 else 90
		shade.Parent = fold
		fold.Parent = gui
	end

	local sealSize = if small then 62 else 96
	closeButton = Theme.sealButton(gui, sealSize)
	closeButton.Position = UDim2.new(1, -4, 0, 2)
	closeButton.ZIndex = 260
	closeButton.Activated:Connect(function()
		setOpen(false)
	end)

	local compass = MapArt.icon(gui, "compass", if small then 52 else 84)
	compass.Position = UDim2.new(1, if small then -56 else -86, 0, if small then 90 else 146)
	compass.ZIndex = 200

	local ruler = Instance.new("Frame")
	ruler.AnchorPoint = Vector2.new(if small then 0.5 else 0, 1)
	ruler.Position = UDim2.new(if small then 0.5 else 0, if small then 0 else margin + 16, 1, -foot - 12) -- clear of the thumbstick
	ruler.Size = UDim2.fromOffset(160, 38)
	ruler.BackgroundColor3 = Theme.PAPER
	ruler.BorderSizePixel = 0
	ruler.ZIndex = 200
	ruler:SetAttribute("Paper", true)
	Theme.stroke(ruler, Theme.INK_TEXT, 1, 0.3)
	ruler.Parent = gui
	scaleLine = Instance.new("Frame")
	scaleLine.Position = UDim2.fromOffset(12, 8)
	scaleLine.BackgroundColor3 = Theme.PAPER
	scaleLine.BorderSizePixel = 0
	Theme.stroke(scaleLine, Theme.INK_TEXT, 1.5, 0)
	scaleLine.Parent = ruler
	for _, x in { 0, 0.5 } do -- dark, light, dark, light
		local dark = Instance.new("Frame")
		dark.Position = UDim2.fromScale(x, 0)
		dark.Size = UDim2.fromScale(0.25, 1)
		dark.BackgroundColor3 = Theme.INK_TEXT
		dark.BorderSizePixel = 0
		dark.Parent = scaleLine
	end
	local zero = Theme.label(ruler, "0", { size = 13, title = true, color = Theme.INK_TEXT })
	zero.Position = UDim2.fromOffset(10, 18)
	zero.Size = UDim2.fromOffset(20, 16)
	scaleText = Theme.label(
		scaleLine,
		"",
		{ size = 13, title = true, color = Theme.INK_TEXT, alignX = Enum.TextXAlignment.Right }
	)
	scaleText.AnchorPoint = Vector2.new(1, 0)
	scaleText.Position = UDim2.new(1, 4, 0, 10)
	scaleText.Size = UDim2.fromOffset(80, 16)
	scaleText.TextStrokeTransparency = 1
	zero.TextStrokeTransparency = 1

	for i, entry in { { "-", 1 / ZOOM_STEP }, { "+", ZOOM_STEP } } :: { { any } } do
		local button = Instance.new("TextButton")
		button.Name = if i == 1 then "ZoomOut" else "ZoomIn"
		button.AnchorPoint = Vector2.new(0, 1)
		button.Position = UDim2.new(1, 8 + (i - 1) * (target(44) + 6), 1, 0)
		button.Size = UDim2.fromOffset(target(44), target(44))
		button.BackgroundColor3 = Theme.PAPER
		button.BorderSizePixel = 0
		button.FontFace = Theme.TITLE_FONT
		button.Text = entry[1]
		button.TextColor3 = Theme.INK_TEXT
		button.TextSize = 26
		Theme.stroke(button, Theme.INK_TEXT, 1, 0.3)
		button.Activated:Connect(function()
			Sounds.play("UiClick")
			zoomAt(entry[2], view.AbsoluteSize / 2)
		end)
		button.Parent = ruler
	end

	hints = Instance.new("Frame")
	hints.Name = "Hints"
	hints.AnchorPoint = Vector2.new(0.5, 1)
	hints.BackgroundTransparency = 1
	hints.Position = UDim2.new(0.46, 0, 1, -24 * slice) -- left of the thumb, above the ink lines
	hints.Size = UDim2.new(0.8, 0, 0, foot - BEAD - 24 * slice)
	hints.ZIndex = 200
	hints.Parent = gui
	local line = Instance.new("UIListLayout")
	line.FillDirection = Enum.FillDirection.Horizontal
	line.HorizontalAlignment = Enum.HorizontalAlignment.Center
	line.Padding = UDim.new(0, if small then 6 else 10)
	line.SortOrder = Enum.SortOrder.LayoutOrder
	line.Parent = hints

	quill = Instance.new("ImageLabel")
	quill.Name = "Quill"
	quill.AnchorPoint = Vector2.new(0.04, 0.96) -- the nib
	quill.Size = UDim2.fromOffset(84, 84)
	quill.BackgroundTransparency = 1
	quill.Image = QUILL
	quill.Visible = false
	quill.ZIndex = 290 -- over the legend, under the marker card
	quill.Parent = gui
end

local function build()
	paper = HeldPaper.new("WorldMap", function()
		setOpen(false)
	end, SHEET)
	gui = paper.surface
	local small = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	phone = small
	local margin = if small then MARGIN_SMALL else MARGIN
	local foot = if small then FOOT_SMALL else FOOT
	local sheet = Instance.new("Frame") -- the paper the map is painted on: a cream margin round it
	sheet.Name = "Sheet"
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BackgroundColor3 = SHEET
	sheet.BorderSizePixel = 0
	sheet.Parent = gui
	view = Instance.new("Frame")
	view.Name = "View"
	view.Position = UDim2.fromOffset(margin, margin)
	view.Size = UDim2.new(1, -2 * margin, 1, -margin - foot)
	view.BorderSizePixel = 0
	view.ClipsDescendants = true
	view.Active = true
	Theme.stroke(view, Theme.INK_TEXT, 2, 0.1)
	view.Parent = sheet
	buildWorld()
	buildRegions()
	buildPrint(small, margin, foot)
	buildLegend(margin, foot)
	buildCard(small)
	local function refit()
		refitLegend(false)
		fitCard()
	end
	gui:GetPropertyChangedSignal("CanvasSize"):Connect(refit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refit)
end

local function updateHint()
	local mode = UserInputService.PreferredInput
	local texts: { string } = if mode == Enum.PreferredInput.Touch
		then { "Drag: move", "Pinch: zoom", "Tap: pin", "Drag beside: look" }
		elseif mode == Enum.PreferredInput.Gamepad then { "Right stick: look", "RB / LB: zoom", "B: put away" }
		else { "Drag: move", "Scroll: zoom", "Click: pin", "Right-drag: look", "M: put away" }
	for _, old in hints:GetChildren() do
		if old:IsA("TextLabel") then
			old:Destroy()
		end
	end
	for order, text in texts do
		local badge = Theme.label(hints, text, { size = 15, color = Theme.PARCHMENT })
		badge.AutomaticSize = Enum.AutomaticSize.X
		badge.BackgroundColor3 = Theme.GLASS
		badge.BackgroundTransparency = Theme.GLASS_ALPHA
		badge.LayoutOrder = order
		badge.Size = UDim2.fromScale(0, 1)
		badge.TextWrapped = false
		Theme.corner(badge, 99)
		Theme.stroke(badge, Theme.EDGE, 1, Theme.EDGE_ALPHA)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
		pad.Parent = badge
	end
end

-- Whether this canvas point is on the open marker card.
local function onCard(at: Vector2): boolean
	local from = at - card.AbsolutePosition
	local size = card.AbsoluteSize
	return card.Visible and from.X >= 0 and from.Y >= 0 and from.X <= size.X and from.Y <= size.Y
end

-- The quill follows the mouse over the paper, in place of the arrow. The card is no paper: there the arrow is back.
local function moveQuill()
	local at: Vector2? = nil
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		at = paper.toCanvas(UserInputService:GetMouseLocation() - GuiService:GetGuiInset())
	end
	local size = gui.CanvasSize
	local over = at ~= nil and at.X >= 0 and at.Y >= 0 and at.X <= size.X and at.Y <= size.Y and not onCard(at)
	if quill.Visible ~= over then
		quill.Visible = over
		UserInputService.MouseIconEnabled = not over
	end
	if at and over then
		quill.Position = UDim2.fromOffset(at.X, at.Y)
		quill.Rotation = if dragInput then 8 else 0
	end
end

-- One frame of the paper's own movement: it follows the drag, then glides on and settles inside its edge.
local function slide(dt: number)
	local limit = limits()
	if dragInput then
		glide = glide:Lerp(dragged / math.max(dt, 1e-3), 0.35)
		dragged = Vector2.zero
		return
	end
	local x, speedX = MapPan.glide(center.X, glide.X, limit.X, dt)
	local y, speedY = MapPan.glide(center.Y, glide.Y, limit.Y, dt)
	glide = Vector2.new(speedX, speedY)
	if x ~= center.X or y ~= center.Y then
		center = Vector2.new(x, y)
		layout()
	end
end

local function live()
	local root = rootPart()
	if root then
		you.Visible = filters.you and (layer == UNDER) == isUnder(root.Position)
		if you.Visible then
			local at = toScreen(root.Position.X, root.Position.Z)
			you.Position = UDim2.fromOffset(at.X, at.Y)
			local look = root.CFrame.LookVector
			pointer.Rotation = math.deg(math.atan2(look.X, -look.Z))
		end
	else
		you.Visible = false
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
	local hunt = Minimap.hunt()
	huntMark.Visible = layer == OVER and hunt ~= nil
	if hunt then
		local s = toScreen(hunt.X, hunt.Y)
		huntMark.Position = UDim2.fromOffset(s.X, s.Y)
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
		if player:GetAttribute("IntroDone") and not noteBox:IsFocused() then -- not over the title screen or the cinematic
			setOpen(not isOpen)
		end
	end)

	closeContext = Instance.new("InputContext")
	closeContext.Name = "WorldMapClose"
	closeContext.Priority = MenuKeys.PRIORITY -- lower, B dashes as well and the D-pad reaches the minimap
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
	local function zoomAction(name: string, factor: number, codes: { Enum.KeyCode })
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		action.Parent = closeContext
		for _, code in codes do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = code
			binding.Parent = action
		end
		action.Pressed:Connect(function()
			if noteBox:IsFocused() then
				return
			end
			zoomAt(factor, view.AbsoluteSize / 2)
		end)
	end
	zoomAction("ZoomIn", ZOOM_STEP, { Enum.KeyCode.ButtonR1, Enum.KeyCode.Equals })
	zoomAction("ZoomOut", 1 / ZOOM_STEP, { Enum.KeyCode.ButtonL1, Enum.KeyCode.Minus })
	MenuKeys.dpad(closeContext, function()
		GuiService.SelectedObject = closeButton
	end)
	closeContext.Parent = ReplicatedStorage
	shut.Pressed:Connect(function()
		if noteBox:IsFocused() then
			noteBox:ReleaseFocus()
		elseif cardSpec then
			openCard(nil)
		else
			setOpen(false)
		end
	end)
end

-- A tap on the minimap opens the map on touch; the hint under it follows the input in use.
local function watchInput()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if hints then
			updateHint()
		end
	end)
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
	prompt.KeyboardKeyCode = Enum.KeyCode.T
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

-- Whether a mark on the map is under this canvas point (its own button handles the press).
local function onMark(at: Vector2): boolean
	for _, list in { items, pinItems } do
		for _, item in list do
			local frame = item.frame
			local from = at - frame.AbsolutePosition
			if
				frame:IsA("GuiButton")
				and frame.Visible
				and from.X >= 0
				and from.Y >= 0
				and from.X <= frame.AbsoluteSize.X
				and from.Y <= frame.AbsoluteSize.Y
			then
				return true
			end
		end
	end
	return false
end

local function drag(input: InputObject)
	local was = dragAt
	dragAt = point(input)
	if not was and input.UserInputType == Enum.UserInputType.Touch and HeldPaper.onControls(point(input)) then
		dragInput = nil -- a thumb walking or jumping, not one on the paper
		return
	end
	local from = if was then paper.toCanvas(was) else nil
	local to = paper.toCanvas(point(input))
	if not from or not to then
		return
	end
	local moved = to - from
	pressMoved += moved.Magnitude
	rustleMoved += moved.Magnitude
	if pressMoved < TAP_MOVE then
		return
	end
	if rustleMoved > RUSTLE_AFTER and os.clock() - rustleAt > RUSTLE_EVERY then
		rustleMoved, rustleAt = 0, os.clock()
		Sounds.play("PaperRustle", nil, 0.5)
	end
	local limit, slack = limits(), SLACK / scale
	local by = moved / -scale
	local next = Vector2.new(MapPan.drag(center.X, by.X, limit.X, slack), MapPan.drag(center.Y, by.Y, limit.Y, slack))
	dragged += next - center
	center = next
	layout()
end

function WorldMap.start()
	build()
	makeInput()
	watchInput()
	updateHint()
	rebuildPins()

	local tapAt: Vector2? = nil -- canvas point a click would pin
	view.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if dragInput or not (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
			return
		end
		pressAt = point(input)
		dragInput, dragAt = input, nil
		glide, dragged, zoomTarget = Vector2.zero, Vector2.zero, nil
		pressTime, pressMoved, rustleMoved = os.clock(), 0, 0
		tapAt = if onMark(point(input)) then nil else point(input)
	end)
	view.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoomAt(if input.Position.Z > 0 then 1.25 else 0.8, point(input) - view.AbsolutePosition)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local held = dragInput
		if held and (input == held or input.UserInputType == Enum.UserInputType.MouseMovement) then
			drag(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local held = dragInput
		if not held or (input ~= held and input.UserInputType ~= Enum.UserInputType.MouseButton1) then
			return
		end
		dragInput = nil
		local onPaper = held.UserInputType ~= Enum.UserInputType.Touch or not HeldPaper.onControls(point(input))
		if tapAt and onPaper and pressMoved < TAP_MOVE and os.clock() - pressTime < TAP_TIME then
			if cardSpec then
				openCard(nil)
			else
				newPin(toWorld(tapAt))
			end
		end
	end)
	UserInputService.TouchPinch:Connect(function(_, pinch, _, state)
		if not isOpen then
			return
		end
		tapAt = nil
		if state == Enum.UserInputState.Begin then
			pinchStart = scale
		else
			dragInput = nil
			zoomTo(pinchStart * pinch, view.AbsoluteSize / 2)
		end
	end)
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	player:GetAttributeChangedSignal("ZonesDiscovered"):Connect(function()
		paint()
		layout() -- turns a "?" into its icon and brings up the name while the map is open
	end)
	player:GetAttributeChangedSignal("WaystonesUnlocked"):Connect(paint)
	player:GetAttributeChangedSignal("MapPins"):Connect(rebuildPins)
	player:GetAttributeChangedSignal("MapFog"):Connect(function()
		-- An empty shownFog means the save has only now loaded: this is what the player already knows.
		if isOpen or shownFog == "" then
			showFog(0)
			layout() -- brings up any "?" the new ground reaches
		end
	end)
	showFog(0)
	eachFrame = function(dt: number)
		stepZoom(dt)
		slide(dt)
		moveQuill()
		live()
		placeShopNames()
		if scale == 0 or scale ~= scale then
			layout()
		end
	end

	CollectionService:GetInstanceAddedSignal("MapKiosk"):Connect(attachKiosk)
	for _, inst in CollectionService:GetTagged("MapKiosk") do
		attachKiosk(inst)
	end
	Minimap.openMap = WorldMap.toggle -- last: a tap needs all of the above
end

function WorldMap.toggle()
	setOpen(not isOpen)
end

return WorldMap
