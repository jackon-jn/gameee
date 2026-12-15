--!strict
-- Aevrathos greybox (docs/design/REBUILD_PLAN.md §3-§4): every building of the spawn hub and the Week-1 meadows as
-- colour-coded blocks at real scale, every tag and attribute the code reads, six SpawnLocations, the frontier seals
-- and the far landmarks. Stands on aev_layout.height, so run aev_terrain first. Re-runnable: it rebuilds its own
-- areas (Workspace.Map.Aev*, Owner jackon-jn) and nothing else. Run in Edit through execute_luau:
--   return require(game.ServerStorage.WorldTools.aev_greybox:Clone())
-- Colour key: ivory = carved stone, tan = plaster, brown = timber, blue-grey = slate roof, red = terracotta roof,
-- gold = trim, royal blue = cloth, glass/neon = glow, invisible = gameplay volume.
local CS = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
-- a clone: Studio caches a required module, so the original would keep serving the layout from before an edit
local L = require(ServerStorage:WaitForChild("WorldTools"):WaitForChild("aev_layout"):Clone() :: ModuleScript) :: any
-- Blender kit models (tools/world/aev_assemble.luau); an asset without one keeps its greybox blocks
local KIT = ServerStorage:FindFirstChild("AevKit")

local OWNER = "jackon-jn"
local C = Color3.fromRGB
local M = Enum.Material
local V3 = Vector3.new

local IVORY = C(217, 207, 184)
local STONE = C(150, 143, 130)
local DARK_STONE = C(96, 92, 86)
local PLASTER = C(226, 214, 190)
local TIMBER = C(74, 47, 30)
local SLATE = C(75, 85, 99)
local TERRA = C(181, 82, 59)
local GOLD = C(201, 162, 39)
local BLUE = C(43, 76, 155)
local WARM = C(255, 200, 120)
local HEDGE = C(74, 110, 52)

local function gy(x: number, z: number): number
	return L.height(x, z)
end

local function make(
	class: string,
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	mat: Enum.Material,
	color: Color3
): BasePart
	local p = Instance.new(class) :: BasePart
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Material = mat
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	mat: Enum.Material,
	color: Color3
): BasePart
	return make("Part", parent, name, size, cf, mat, color)
end

local function cyl(
	parent: Instance,
	name: string,
	dia: number,
	h: number,
	base: Vector3,
	mat: Enum.Material,
	color: Color3
): BasePart
	local p = block(
		parent,
		name,
		V3(h, dia, dia),
		CFrame.new(base + V3(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		mat,
		color
	);
	(p :: Part).Shape = Enum.PartType.Cylinder
	return p
end

local function ball(
	parent: Instance,
	name: string,
	dia: number,
	at: Vector3,
	mat: Enum.Material,
	color: Color3
): BasePart
	local p = block(parent, name, V3(dia, dia, dia), CFrame.new(at), mat, color);
	(p :: Part).Shape = Enum.PartType.Ball
	return p
end

local function beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	thick: number,
	mat: Enum.Material,
	color: Color3
): BasePart
	return block(parent, name, V3(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), mat, color)
end

local function hidden(p: BasePart): BasePart
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function tag(inst: Instance, name: string, attrs: { [string]: any }?): Instance
	CS:AddTag(inst, name)
	if attrs then
		for k, v in attrs do
			inst:SetAttribute(k, v)
		end
	end
	return inst
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function model(parent: Instance, name: string, mode: Enum.ModelStreamingMode?): Model
	local m = Instance.new("Model")
	m.Name = name
	if mode then
		m.ModelStreamingMode = mode
	end
	m.Parent = parent
	return m
end

-- Ground frame at (x, z) facing yaw degrees clockwise from north (0 = -Z, 90 = +X). Local -Z is the front.
local function site(x: number, z: number, yaw: number, y: number?): CFrame
	return CFrame.new(x, y or gy(x, z), z) * CFrame.Angles(0, -math.rad(yaw), 0)
end

local function yawTo(x: number, z: number, tx: number, tz: number): number
	return math.deg(math.atan2(tx - x, -(tz - z)))
end

local function rel(o: CFrame, x: number, y: number, z: number): CFrame
	return o * CFrame.new(x, y, z)
end

-- A copy of the kit model `name` with its pivot (the asset's base centre, front = local -Z) at o, or nil when the
-- asset has no kit yet and the caller builds its greybox.
local function kit(parent: Instance, name: string, o: CFrame): Model?
	local src = KIT and KIT:FindFirstChild(name)
	if not (src and src:IsA("Model")) then
		return nil
	end
	local m = src:Clone()
	m:PivotTo(o)
	for _, p in m:GetDescendants() do -- glass panes light up at night (Ambience NightGlow)
		if p:IsA("BasePart") and p.Name == "Glass" then
			tag(p, "NightGlow", { GlowColor = WARM })
		end
	end
	m.Parent = parent
	return m
end

-- Gable roof over a w (local X) by d (local Z) footprint, ridge along local X, eaves at baseY.
-- A kit model whose Canvas cloth takes the given colour (market carts share one mesh, three canopy colours).
local function tinted(parent: Instance, name: string, o: CFrame, color: Color3): boolean
	local m = kit(parent, name, o)
	local cloth = m and m:FindFirstChild("Canvas")
	if cloth and cloth:IsA("BasePart") then
		cloth.Color = color
	end
	return m ~= nil
end

local function roof(parent: Instance, o: CFrame, w: number, d: number, baseY: number, color: Color3, pitch: number?)
	local oh = 2
	local half = d / 2 + oh
	local rise = half * math.tan(math.rad(pitch or 52))
	local size = V3(w + 2 * oh, rise, half)
	local mat = if color == SLATE then M.Slate else M.Brick
	make("WedgePart", parent, "RoofA", size, rel(o, 0, baseY + rise / 2, -half / 2), mat, color)
	make(
		"WedgePart",
		parent,
		"RoofB",
		size,
		rel(o, 0, baseY + rise / 2, half / 2) * CFrame.Angles(0, math.pi, 0),
		mat,
		color
	)
end

-- Terrain grass blades poke through a kit's 1-stud floor: flatten the footprint and make it bare ground.
local function bare(o: CFrame, w: number, d: number)
	workspace.Terrain:FillBlock(rel(o, 0, 4, 0), V3(w + 2, 8, d + 2), Enum.Material.Air)
	workspace.Terrain:FillBlock(rel(o, 0, -1.5, 0), V3(w + 2, 3, d + 2), Enum.Material.Ground)
end

-- A greybox building: sunk foundation, stone ground storey, optional timber upper storey, gable roof, door on the
-- front (local -Z), warm windows that glow at night.
local function building(
	parent: Instance,
	name: string,
	o: CFrame,
	w: number,
	d: number,
	h1: number,
	h2: number,
	roofColor: Color3
): Model
	local m = model(parent, name)
	if kit(m, name, o) then
		bare(o, w, d)
		-- Ground stays as an invisible part: tags and rune placements hang on it
		hidden(block(m, "Ground", V3(w, h1, d), rel(o, 0, 1 + h1 / 2, 0), M.Limestone, IVORY))
		return m
	end
	block(m, "Foundation", V3(w + 1, 7, d + 1), rel(o, 0, -2.5, 0), M.Cobblestone, DARK_STONE)
	block(m, "Ground", V3(w, h1, d), rel(o, 0, 1 + h1 / 2, 0), M.Limestone, IVORY)
	local top = 1 + h1
	if h2 > 0 then
		block(m, "Upper", V3(w + 1, h2, d + 1), rel(o, 0, top + h2 / 2, 0), M.Plaster, PLASTER)
		for _, x in { -w / 2, w / 2 } do
			block(m, "Post", V3(1, h2, 1), rel(o, x, top + h2 / 2, -d / 2 - 0.6), M.WoodPlanks, TIMBER)
		end
		block(m, "Beam", V3(w + 1.4, 1, 1), rel(o, 0, top, -d / 2 - 0.6), M.WoodPlanks, TIMBER)
		top += h2
	end
	roof(m, o, w + 1, d + 1, top, roofColor)
	block(m, "Door", V3(4, 8, 0.6), rel(o, 0, 5, -d / 2 - 0.25), M.WoodPlanks, TIMBER)
	for _, x in { -w / 2 + 3, w / 2 - 3 } do
		local win = block(m, "Window", V3(2.4, 3, 0.4), rel(o, x, 1 + h1 * 0.55, -d / 2 - 0.2), M.SmoothPlastic, WARM)
		tag(win, "NightGlow", { GlowColor = WARM })
	end
	return m
end

local function lamp(parent: Instance, x: number, z: number)
	local y = gy(x, z)
	if kit(parent, "StreetLamp", CFrame.new(x, y, z)) then
		return
	end
	cyl(parent, "LampPost", 0.6, 9, V3(x, y - 0.5, z), M.Metal, C(40, 38, 36))
	local head = block(parent, "Lantern", V3(1.3, 1.6, 1.3), CFrame.new(x, y + 9.3, z), M.SmoothPlastic, WARM)
	tag(head, "NightGlow", { GlowColor = WARM })
end

local function brazier(parent: Instance, x: number, z: number, y: number?): BasePart
	local base = y or gy(x, z)
	if not kit(parent, "Brazier", CFrame.new(x, base, z)) then
		cyl(parent, "BrazierStand", 1.4, 3.4, V3(x, base, z), M.Metal, C(50, 45, 40))
		cyl(parent, "BrazierBowl", 3.2, 0.9, V3(x, base + 3.4, z), M.Metal, GOLD)
	end
	local flame = ball(parent, "Flame", 2, V3(x, base + 4.9, z), M.Neon, C(255, 150, 60))
	tag(flame, "NightGlow", { GlowColor = C(255, 160, 70) })
	return flame
end

local function marker(parent: Instance, name: string, at: Vector3, tagName: string, attrs: { [string]: any }): BasePart
	local p = hidden(block(parent, name, V3(2, 1, 2), CFrame.new(at), M.SmoothPlastic, C(255, 0, 255)))
	tag(p, tagName, attrs)
	return p
end

local function rune(parent: Instance, index: number, cf: CFrame, golden: boolean?)
	local p = block(parent, "HiddenRune" .. index, V3(1.6, 1.6, 0.25), cf, M.Neon, C(120, 200, 255))
	p.Transparency = 0.35
	tag(p, "HiddenRune", { Index = index, GoldenHour = golden == true })
end

local function waystone(
	parent: Instance,
	name: string,
	x: number,
	z: number,
	id: string,
	label: string,
	landing: Vector3
)
	local m = model(parent, name, Enum.ModelStreamingMode.Persistent)
	local y = gy(x, z)
	block(m, "Base", V3(5, 1.6, 5), CFrame.new(x, y + 0.3, z), M.Cobblestone, DARK_STONE)
	local stone = block(m, "Waystone", V3(3, 9, 2), CFrame.new(x, y + 5.6, z), M.Limestone, IVORY)
	block(m, "Rune", V3(1.8, 1.8, 0.2), CFrame.new(x, y + 7, z - 1.05), M.Neon, C(120, 200, 255))
	tag(stone, "Waystone", { WaystoneId = id, Label = label, Hub = false, Landing = landing })
	m.PrimaryPart = stone
end

local function signpost(parent: Instance, x: number, z: number, yaw: number)
	local o = site(x, z, yaw)
	if kit(parent, "SignPost", o) then
		return
	end
	block(parent, "SignPost", V3(0.8, 9, 0.8), rel(o, 0, 3.5, 0), M.WoodPlanks, TIMBER)
	block(parent, "SignBoardA", V3(5, 1.2, 0.3), rel(o, 2, 6.5, 0), M.WoodPlanks, C(140, 100, 60))
	block(
		parent,
		"SignBoardB",
		V3(5, 1.2, 0.3),
		rel(o, -2, 5, 0) * CFrame.Angles(0, math.rad(25), 0),
		M.WoodPlanks,
		C(140, 100, 60)
	)
end

---------------------------------------------------------------------------------------------------------------- areas
local map = workspace:FindFirstChild("Map") or folder(workspace, "Map")
local function area(name: string): Folder
	local old = map:FindFirstChild(name)
	if old then
		assert(old:GetAttribute("Owner") == OWNER, name .. " is not owned by " .. OWNER)
		old:Destroy()
	end
	local f = folder(map, name)
	f:SetAttribute("Owner", OWNER)
	return f
end

local hub = area("AevHub")
local meadows = area("AevMeadows")
local bounds = area("AevBounds")
local skyline = area("AevSkyline")

---------------------------------------------------------------------------------------------------------------- hub
local HY = L.HUB_Y

do -- gazebo, narrator book, hub waystone
	local g = folder(hub, "Gazebo")
	local top = HY + 2.4
	local centre = CFrame.new(0, HY, 0)
	local function columnAt(i: number): Vector3
		local a = math.rad(i * 45 + 22.5)
		return V3(8.6 * math.sin(a), top, -8.6 * math.cos(a))
	end
	if not kit(g, "GazeboDais", centre) then
		for i, dia in { 27, 24, 21 } do
			local p = block(
				g,
				"Dais" .. i,
				V3(0.8, dia, dia),
				CFrame.new(0, HY + 0.4 + (i - 1) * 0.8, 0) * CFrame.Angles(0, 0, math.pi / 2),
				M.Marble,
				IVORY
			);
			(p :: Part).Shape = Enum.PartType.Cylinder
		end
	end
	if not kit(g, "GazeboColumns", centre) then
		for i = 0, 7 do
			cyl(g, "Column", 1.8, 13, columnAt(i), M.Marble, IVORY)
		end
	end
	if not kit(g, "GazeboCrown", centre) then
		for i = 0, 7 do
			beam(
				g,
				"Entablature",
				columnAt(i) + V3(0, 13.8, 0),
				columnAt((i + 1) % 8) + V3(0, 13.8, 0),
				1.6,
				M.Metal,
				GOLD
			)
		end
		for _, dir in { V3(1, 0, 0), V3(0, 0, 1) } do -- two crossed gold arches
			local last: Vector3? = nil
			for s = 0, 10 do
				local t = math.pi * s / 10
				local p = V3(0, top + 13.8, 0) + dir * (8.6 * math.cos(t)) + V3(0, 7 * math.sin(t), 0)
				if last then
					beam(g, "Arch", last, p, 0.9, M.Metal, GOLD)
				end
				last = p
			end
		end
		for i = 0, 3 do -- World-Tree banners on the entablature
			local a = math.rad(i * 90 + 45)
			local at = V3(9.4 * math.sin(a), top + 9.5, -9.4 * math.cos(a))
			block(g, "Banner", V3(3, 7, 0.2), CFrame.lookAt(at, at * 2 - V3(0, at.Y, 0)), M.Fabric, BLUE)
		end
	end
	local book = model(g, "NarratorBook", Enum.ModelStreamingMode.Atomic)
	local left = block(
		book,
		"PageL",
		V3(3, 0.4, 4),
		CFrame.new(-1.45, top + 8, 0) * CFrame.Angles(0, 0, math.rad(12)),
		M.SmoothPlastic,
		C(240, 230, 205)
	)
	block(
		book,
		"PageR",
		V3(3, 0.4, 4),
		CFrame.new(1.45, top + 8, 0) * CFrame.Angles(0, 0, math.rad(-12)),
		M.SmoothPlastic,
		C(240, 230, 205)
	)
	block(book, "Spine", V3(0.6, 0.6, 4.2), CFrame.new(0, top + 7.7, 0), M.Leather, C(90, 40, 30))
	book.PrimaryPart = left
	tag(book, "Hover", { HoverAmp = 0.8, HoverPeriod = 5, Spin = 0 })
	tag(left, "Readable", { Page = "NarratorBook" })

	local ws = model(g, "HubWaystone", Enum.ModelStreamingMode.Persistent)
	if not kit(ws, "GrimoirePedestal", centre) then
		cyl(ws, "Pedestal", 2.4, 3, V3(0, top, 0), M.Marble, IVORY)
	end
	local grimoire = block(
		ws,
		"Grimoire",
		V3(2.6, 0.7, 2),
		CFrame.new(0, top + 3.4, 0) * CFrame.Angles(math.rad(-15), 0, 0),
		M.Leather,
		BLUE
	)
	tag(grimoire, "Waystone", { WaystoneId = "Hub", Label = "Spawn Gazebo", Hub = true, Landing = V3(0, HY + 3.5, 19) })
	ws.PrimaryPart = grimoire
	tag(
		hidden(block(g, "WeatherCentre", V3(2, 2, 2), CFrame.new(0, top + 16, 0), M.SmoothPlastic, IVORY)),
		"WeatherCentre"
	)
end

do -- spawn pads in a 2x3 block south of the gazebo, facing north: Intro hands the camera over looking at the grimoire,
	-- so from here the gazebo, the book tower and the gate are ahead and the forge on the left, as the hint says
	local f = folder(hub, "SpawnPads")
	-- Gate 1: a 2x3 block east of the axis; west of x 3 the gazebo columns hide the gate, east of x 18 the hedge and
	-- yard crowd the pads (raycast scan: every pad here sees >= 6/7 gate samples from its handover camera)
	for i, xz in { { 6, 24 }, { 15, 24 }, { 6, 33 }, { 15, 33 }, { 6, 42 }, { 15, 42 } } do
		local at = V3(xz[1], HY, xz[2])
		local ring = block(
			f,
			"PadRing",
			V3(0.3, 8, 8),
			CFrame.new(at + V3(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			M.Metal,
			GOLD
		);
		(ring :: Part).Shape = Enum.PartType.Cylinder
		local glyph = block(
			f,
			"PadRune",
			V3(0.32, 6, 6),
			CFrame.new(at + V3(0, 0.17, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			M.Neon,
			C(255, 225, 150)
		);
		(glyph :: Part).Shape = Enum.PartType.Cylinder
		glyph.Transparency = 0.3
		tag(glyph, "Pulse", { PulseLow = 0.15, PulseHigh = 0.6, PulsePeriod = 3 })
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Spawn" .. i
		spawn.Anchored = true
		spawn.Size = V3(6, 1, 6)
		spawn.CFrame = CFrame.lookAt(at - V3(0, 0.4, 0), at - V3(0, 0.4, 1))
		spawn.Duration = 0
		spawn.Neutral = true
		spawn.Parent = f
		hidden(spawn)
	end
end

do -- plaza: braziers at the dais corners, hedge ring with gaps for the avenues, lamps along the avenues
	local f = folder(hub, "Plaza")
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		brazier(f, 16 * math.sin(a), -16 * math.cos(a), HY)
	end
	local gaps = {}
	for _, avenue in L.AVENUES do
		local cross = avenue[1]
		for s = 0, 1, 0.02 do
			cross = avenue[1]:Lerp(avenue[2], s)
			if cross.Magnitude >= 44 then
				break
			end
		end
		table.insert(gaps, yawTo(0, 0, cross.X, cross.Y))
	end
	table.insert(gaps, 155) -- open toward the training yard
	for i, deg in { 113, 225, 315 } do -- cart 1 off the x 18 pads
		local a = math.rad(deg)
		local o = site(34 * math.sin(a), -34 * math.cos(a), deg + 90, HY)
		local canopy = ({ BLUE, C(190, 60, 50), C(70, 130, 80) })[i]
		if not tinted(f, "MarketCart", o, canopy) then
			block(f, "Cart" .. i, V3(6, 3, 4), rel(o, 0, 1.5, 0), M.WoodPlanks, TIMBER)
			for _, x in { -2.6, 2.6 } do
				block(f, "CartPost", V3(0.4, 4, 0.4), rel(o, x, 5, 1.6), M.WoodPlanks, TIMBER)
			end
			block(f, "CartCanopy" .. i, V3(7, 0.4, 5), rel(o, 0, 7, 0), M.Fabric, canopy)
		end
	end
	for s = 0, 35 do
		local deg = s * 10 + 5
		local open = false
		for _, g in gaps do
			local diff = math.abs((deg - g + 180) % 360 - 180)
			open = open or diff < 13
		end
		if not open then
			local a = math.rad(deg)
			local at = V3(44 * math.sin(a), HY + 1.5, -44 * math.cos(a))
			if not kit(f, "Hedge", CFrame.lookAt(V3(at.X, HY, at.Z), V3(0, HY, 0))) then
				block(f, "Hedge", V3(7.8, 3, 2.6), CFrame.lookAt(at, V3(0, HY + 1.5, 0)), M.LeafyGrass, HEDGE)
			end
		end
	end
	for _, avenue in L.AVENUES do
		local a, b = avenue[1], avenue[2]
		local dir = (b - a).Unit
		local side = Vector2.new(-dir.Y, dir.X) * 6
		for t = 8, (b - a).Magnitude, 18 do
			local p = a + dir * t
			lamp(f, p.X + side.X, p.Y + side.Y)
			lamp(f, p.X - side.X, p.Y - side.Y)
		end
	end
end

do -- south avenue: map kiosk, curio cart, the overlook with the intro camera and the photo spot
	local f = folder(hub, "SouthAvenue")
	local k = site(L.POI.kiosk.X, L.POI.kiosk.Y, 0, HY)
	local kiosk = kit(f, "MapKiosk", k)
	if not kiosk then
		block(f, "KioskBase", V3(8, 1, 6), rel(k, 0, 0.5, 0), M.Cobblestone, DARK_STONE)
		for _, x in { -3.5, 3.5 } do
			block(f, "KioskPost", V3(0.8, 8, 0.8), rel(k, x, 5, 2.5), M.WoodPlanks, TIMBER)
		end
	end
	local board = block(f, "MapBoard", V3(7, 4.5, 0.5), rel(k, 0, 5.2, 2.5), M.WoodPlanks, C(140, 100, 60))
	tag(board, "Readable", { Page = "Bulletin" })
	if not kiosk then
		roof(f, rel(k, 0, 0, 2.5), 8, 3, HY + 9 - k.Y, SLATE, 35)
	end
	local cart = site(14, 60, 300, HY)
	if not tinted(f, "MarketCart", cart, BLUE) then
		block(f, "CurioCart", V3(6, 3, 4), rel(cart, 0, 1.5, 0), M.WoodPlanks, TIMBER)
		block(f, "CurioCanopy", V3(7, 0.4, 5), rel(cart, 0, 6.5, 0), M.Fabric, BLUE)
	end
	local counter = block(f, "CurioCounter", V3(6, 0.6, 1.5), rel(cart, 0, 3.3, -2.6), M.WoodPlanks, C(140, 100, 60))
	tag(counter, "MarketStall", { StallId = "Curio" })

	local o = L.POI.overlook
	for x = -39, 39, 3 do
		cyl(f, "Baluster", 0.8, 3, V3(x, HY, o.Y + 5), M.Marble, IVORY)
	end
	block(f, "Rail", V3(80, 0.6, 1.2), CFrame.new(0, HY + 3.3, o.Y + 5), M.Marble, IVORY)
	lamp(f, -41, o.Y + 3)
	lamp(f, 41, o.Y + 3)
	-- the drop to the south lake is a long swim back, so the whole cliff top is fenced
	local fence =
		hidden(block(f, "CliffFence", V3(220, 24, 1), CFrame.new(0, HY + 8, L.HUB_FLAT - 1.5), M.SmoothPlastic, IVORY))
	fence.CanCollide = true
	marker(f, "PhotoSpot", V3(0, HY + 0.6, o.Y - 1), "PhotoSpot", { Label = "South Overlook" })
	rune(f, 1, CFrame.new(10, HY + 1.2, o.Y + 5.8))
	local steps = {
		CFrame.lookAt(V3(70, 120, 330), V3(0, 30, 0)),
		CFrame.lookAt(V3(0, 58, 190), V3(0, 26, 0)),
		CFrame.lookAt(V3(0, HY + 9, o.Y + 2), V3(0, HY + 6, 10)),
	}
	local intro = model(f, "IntroCamera", Enum.ModelStreamingMode.Persistent) -- Intro gives up if a step never streams in
	for i, cf in steps do
		local p = hidden(block(intro, "IntroStep" .. i, V3(1, 1, 1), cf, M.SmoothPlastic, IVORY))
		tag(p, "IntroCamera", { Step = i })
	end
end

do -- west quarter: forge with anvil and plinths, potion shop, quest board
	local f = folder(hub, "WestQuarter")
	local fx, fz = L.POI.forge.X, L.POI.forge.Y
	local o = site(fx, fz, yawTo(fx, fz, 0, 0), HY)
	local forge = model(f, "Forge")
	local w, d, h = 22, 18, 12
	if kit(forge, "Forge", o) then
		bare(o, w, d)
	else
		block(forge, "Floor", V3(w + 1, 7, d + 1), rel(o, 0, -2.5, 0), M.Cobblestone, DARK_STONE)
		block(forge, "BackWall", V3(w, h, 1.6), rel(o, 0, 1 + h / 2, d / 2 - 0.8), M.Limestone, IVORY)
		for _, x in { -w / 2 + 0.8, w / 2 - 0.8 } do
			block(forge, "SideWall", V3(1.6, h, d), rel(o, x, 1 + h / 2, 0), M.Limestone, IVORY)
		end
		for _, x in { -w / 2 + 0.8, 0, w / 2 - 0.8 } do
			block(forge, "FrontPost", V3(1.4, h, 1.4), rel(o, x, 1 + h / 2, -d / 2 + 0.7), M.WoodPlanks, TIMBER)
		end
		block(forge, "FrontBeam", V3(w, 1.4, 1.4), rel(o, 0, 1 + h, -d / 2 + 0.7), M.WoodPlanks, TIMBER)
		roof(forge, o, w + 1, d + 1, 1 + h + 0.7, SLATE)
		block(forge, "Furnace", V3(7, 7, 4), rel(o, -5, 4.5, d / 2 - 3), M.Brick, C(110, 70, 55))
		block(forge, "Chimney", V3(4, 16, 4), rel(o, -5, 1 + h + 8, d / 2 - 2.5), M.Brick, C(110, 70, 55))
	end
	local fire = block(forge, "FurnaceFire", V3(3.5, 2.5, 0.4), rel(o, -5, 4, d / 2 - 5.1), M.Neon, C(255, 140, 50))
	tag(fire, "NightGlow", { GlowColor = C(255, 150, 60) })
	tag(fire, "AmbientLoop", { Loop = "FireLoop" })
	local anvil = block(forge, "Anvil", V3(3.2, 2.6, 1.6), rel(o, 2, 2.3, -2), M.Metal, C(55, 55, 60))
	tag(anvil, "ForgeAnvil")
	local rack = block(forge, "WeaponRack", V3(6, 5, 1), rel(o, 6, 3.5, d / 2 - 2.4), M.WoodPlanks, TIMBER)
	tag(rack, "Readable", { Page = "ForgeRack" })
	cyl(forge, "EnchantPedestal", 2, 3.5, (rel(o, -7, 1, -3)).Position, M.Marble, IVORY)
	local purple = ball(forge, "EnchantFlame", 1.6, (rel(o, -7, 5.4, -3)).Position, M.Neon, C(170, 90, 255))
	tag(purple, "NightGlow", { GlowColor = C(170, 90, 255) })
	local stall =
		block(forge, "WeaponsmithCounter", V3(6, 3, 2), rel(o, w / 2 + 4, 1.5, -d / 2 - 3), M.WoodPlanks, TIMBER)
	tag(stall, "MarketStall", { StallId = "Weaponsmith" })
	rune(forge, 2, rel(o, 4, 4, d / 2 + 0.15))
	for place, spot in { { -48, 34, 3 }, { -54, 37, 2.2 }, { -42, 37, 1.6 } } do
		local p = block(
			f,
			"FinestPlinth" .. place,
			V3(3, spot[3], 3),
			CFrame.new(spot[1], HY + spot[3] / 2, spot[2]),
			M.Marble,
			IVORY
		)
		tag(p, "FinestPlinth", { Place = place })
	end

	local px, pz = L.POI.potion.X, L.POI.potion.Y
	local po = site(px, pz, yawTo(px, pz, 0, 0), HY)
	local shop = building(f, "PotionShop", po, 14, 12, 10, 7, SLATE)
	ball(shop, "BottleSign", 2.4, (rel(po, 8.5, 12, -6.5)).Position, M.Neon, C(80, 220, 120))
	local alch = block(shop, "AlchemistCounter", V3(6, 3, 2), rel(po, 0, 1.5, -6 - 3), M.WoodPlanks, TIMBER)
	tag(alch, "MarketStall", { StallId = "Alchemist" })

	local qx, qz = L.POI.questBoard.X, L.POI.questBoard.Y
	local qo = site(qx, qz, yawTo(qx, qz, 0, 0), HY)
	for _, x in { -3.6, 3.6 } do
		block(f, "QuestPost", V3(0.8, 8, 0.8), rel(qo, x, 4, 0), M.WoodPlanks, TIMBER)
	end
	local qb = block(f, "QuestBoard", V3(7, 5, 0.5), rel(qo, 0, 5, 0), M.WoodPlanks, C(140, 100, 60))
	tag(qb, "Readable", { Page = "QuestBoard" })
	roof(f, qo, 8, 2, 9, SLATE, 30)
end

do -- east quarter: tavern, guild hall with the bell, training yard
	local f = folder(hub, "EastQuarter")
	local tx, tz = L.POI.tavern.X, L.POI.tavern.Y
	local to = site(tx, tz, yawTo(tx, tz, 0, 0), HY)
	local tavern = building(f, "Tavern", to, 24, 18, 12, 10, TERRA)
	tag(tavern:FindFirstChild("Ground") :: Instance, "AmbientLoop", { Loop = "CrowdLoop" })
	for i, x in { -7, 0, 7 } do
		block(tavern, "TerraceTable" .. i, V3(4, 3, 4), rel(to, x, 1.5, -9 - 6), M.WoodPlanks, TIMBER)
	end
	block(tavern, "RoastSign", V3(4, 3, 0.3), rel(to, 13.5, 10, -9.5), M.WoodPlanks, C(160, 110, 60))
	local prov = block(tavern, "ProvisionerCounter", V3(6, 3, 2), rel(to, 7, 1.5, -9 - 2.5), M.WoodPlanks, TIMBER)
	tag(prov, "MarketStall", { StallId = "Provisioner" })
	local awning = block(
		tavern,
		"Awning",
		V3(9, 0.6, 5),
		rel(to, -7, 8, -9 - 3) * CFrame.Angles(math.rad(-12), 0, 0),
		M.Fabric,
		C(190, 60, 50)
	)
	tag(awning, "Bouncy", { Power = 70 })
	for i, y in { 1.5, 4.5 } do
		local at = (rel(to, -10, y - 1.5, -9 - 6)).Position
		if not kit(tavern, "Barrel", CFrame.new(at)) then
			cyl(tavern, "Barrel" .. i, 3, 3, at, M.WoodPlanks, C(120, 80, 45))
		end
	end

	local gx, gz = L.POI.guild.X, L.POI.guild.Y
	local go = site(gx, gz, yawTo(gx, gz, 0, 0), HY)
	local guild = building(f, "GuildHall", go, 30, 26, 14, 10, TERRA)
	local tower = rel(go, 10, 0, 8)
	if not guild:FindFirstChildWhichIsA("Model") then -- no kit: greybox porch steps and bell tower
		for i = 1, 4 do
			block(guild, "Stair" .. i, V3(10, 1, 2), rel(go, 0, i - 0.5 - 1, -13 - 2 * (5 - i)), M.Marble, IVORY)
		end
		block(guild, "BellTower", V3(9, 38, 9), tower * CFrame.new(0, 19, 0), M.Limestone, IVORY)
		block(guild, "Belfry", V3(9.6, 1, 9.6), tower * CFrame.new(0, 47, 0), M.Slate, SLATE)
		roof(guild, tower, 10, 10, 47.5, TERRA, 60)
	end
	ball(guild, "BookCrest", 2.8, (rel(go, 0, 13.45, -13.2)).Position, M.Metal, GOLD) -- sits in the kit's 3x3 crest frame
	local lectern = block(guild, "Lectern", V3(2, 3.5, 1.5), rel(go, -7, 1.75, -16), M.WoodPlanks, TIMBER)
	tag(lectern, "Readable", { Page = "BookClub" })
	local chest = block(guild, "StorageChest", V3(4, 2.4, 2.4), rel(go, 8, 1.2, -16), M.WoodPlanks, C(120, 80, 45))
	tag(chest, "Readable", { Page = "Storage" })
	local bell = block(guild, "Bell", V3(3.5, 3.5, 3.5), tower * CFrame.new(0, 42, 0), M.Metal, GOLD)
	tag(bell, "BigBell")

	local yx, yz = L.POI.yard.X, L.POI.yard.Y
	local yard = folder(f, "TrainingYard")
	block(yard, "YardDirt", V3(44, 0.3, 30), CFrame.new(yx, HY + 0.15, yz), M.Ground, C(120, 95, 70))
	local function fence(ax: number, az: number, bx: number, bz: number)
		local a, b = V3(ax, HY, az), V3(bx, HY, bz)
		if KIT and KIT:FindFirstChild("FencePanel") then
			local panels = math.ceil((b - a).Magnitude / 4) -- 4-stud panels; neighbours overlap a little
			for i = 1, panels do
				kit(yard, "FencePanel", CFrame.fromMatrix(a:Lerp(b, (i - 0.5) / panels), (b - a).Unit, Vector3.yAxis))
			end
			return
		end
		local n = math.max(1, math.floor((b - a).Magnitude / 4))
		for i = 0, n do
			cyl(yard, "FencePost", 0.6, 3.6, a:Lerp(b, i / n), M.WoodPlanks, TIMBER)
		end
		for _, y in { 1.6, 3 } do
			beam(yard, "FenceRail", a + V3(0, y, 0), b + V3(0, y, 0), 0.4, M.WoodPlanks, TIMBER)
		end
	end
	local x0, x1, z0, z1 = yx - 22, yx + 22, yz - 15, yz + 15
	fence(x0, z0, yx - 6, z0) -- the gap (yx-6 .. yx+6) on the north side faces the plaza
	fence(yx + 6, z0, x1, z0)
	fence(x1, z0, x1, z1)
	fence(x1, z1, x0, z1)
	fence(x0, z1, x0, z0)
	local rack = block(yard, "YardRack", V3(1.2, 5, 7), CFrame.new(x0 + 2, HY + 2.8, yz + 6), M.WoodPlanks, TIMBER)
	tag(rack, "Readable", { Page = "YardRack" })
	for i, z in { yz - 8, yz, yz + 8 } do
		local disc =
			block(yard, "Target" .. i, V3(0.5, 5, 5), CFrame.new(x1 - 2, HY + 4.5, z), M.Fabric, C(200, 60, 50));
		(disc :: Part).Shape = Enum.PartType.Cylinder
		block(yard, "TargetLeg" .. i, V3(0.5, 4, 0.5), CFrame.new(x1 - 1.6, HY + 2, z), M.WoodPlanks, TIMBER)
	end
	-- dummies: the old map's working TrainingDummy models (Humanoid, HumanoidRootPart, Head), copied from the archive
	local mapArchive = ServerStorage:FindFirstChild("MapArchive")
	local archive = mapArchive and mapArchive:FindFirstChild("PreAevrathos_20261215") -- the old hub yard only, not the vista copies
	local found = {}
	for _, d in if archive then archive:GetDescendants() else {} do
		local tags = d:GetAttribute("ArchivedTags")
		if d:IsA("Model") and type(tags) == "string" and string.find(tags, "TrainingDummy", 1, true) then
			table.insert(found, d)
		end
	end
	table.sort(found, function(a, b)
		return a.Name < b.Name
	end)
	for i, d in found do
		local c = d:Clone()
		for _, inst in { c :: Instance, unpack(c:GetDescendants()) } do
			local tags = inst:GetAttribute("ArchivedTags")
			if type(tags) == "string" then
				for t in string.gmatch(tags, "[^,]+") do
					CS:AddTag(inst, t)
				end
				inst:SetAttribute("ArchivedTags", nil)
			end
		end
		local box, size = c:GetBoundingBox()
		local lift = c:GetPivot().Position.Y - (box.Position.Y - size.Y / 2)
		local x = x0 + 8 + (i - 1) * 9
		c:PivotTo(CFrame.new(x, HY + 0.3 + lift, yz + 2) * CFrame.Angles(0, 0, 0))
		c.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		c.Parent = yard
	end
end

do -- north-east gate with the lightning rod, the bridge over the river, the book tower
	local f = folder(hub, "Gate")
	local gx, gz = L.POI.gate.X, L.POI.gate.Y
	local o = site(gx, gz, yawTo(gx, gz, L.POI.bridgeB.X, L.POI.bridgeB.Y), HY)
	local towers = not kit(f, "NorthEastGate", o)
	for _, x in { -8.5, 8.5 } do
		if towers then
			block(f, "GateTower", V3(7, 38, 7), rel(o, x, 17, 0), M.Limestone, IVORY)
			roof(f, rel(o, x, 0, 0), 7, 7, 36, SLATE, 60)
			block(f, "Banner", V3(4, 14, 0.3), rel(o, x, 24, 3.65), M.Fabric, BLUE)
		end
		local l = block(f, "TowerLantern", V3(1.4, 1.8, 1.4), rel(o, x * 0.78, 9, -3.8), M.SmoothPlastic, WARM)
		tag(l, "NightGlow", { GlowColor = WARM })
	end
	if towers then
		block(f, "Lintel", V3(10, 5, 6), rel(o, 0, 22.5, 0), M.Limestone, IVORY)
		block(f, "LintelTrim", V3(10.4, 0.8, 6.4), rel(o, 0, 25.4, 0), M.Metal, GOLD)
	end
	cyl(f, "RodMast", 0.5, 12, (rel(o, -8.5, 42, 0)).Position, M.Metal, C(90, 90, 95))
	local tip = block(f, "RodTip", V3(0.6, 1.6, 0.6), rel(o, -8.5, 54.8, 0), M.Neon, C(150, 200, 255))
	tag(tip, "LightningRod")
	local sx, sz = (rel(o, 9, 0, -10)).X, (rel(o, 9, 0, -10)).Z
	signpost(f, sx, sz, yawTo(gx, gz, L.POI.bridgeB.X, L.POI.bridgeB.Y))

	local b = folder(hub, "Bridge")
	local A, B = L.POI.bridgeA, L.POI.bridgeB
	local function deck(t: number): Vector3
		local p = A:Lerp(B, t)
		return V3(p.X, HY + (16 - HY) * t + 5 * math.sin(math.pi * t), p.Y)
	end
	local dir = (B - A).Unit
	local side = V3(-dir.Y, 0, dir.X)
	for i = 0, 7 do
		local a, c = deck(i / 8), deck((i + 1) / 8)
		beam(b, "Deck", a - V3(0, 0.6, 0), c - V3(0, 0.6, 0), 1.2, M.Cobblestone, STONE).Size =
			V3(14, 1.2, (c - a).Magnitude + 0.4)
		for _, s in { -7, 7 } do
			beam(b, "Parapet", a + side * s + V3(0, 1.2, 0), c + side * s + V3(0, 1.2, 0), 1, M.Limestone, IVORY)
		end
	end
	for i, t in { 0.36, 0.64 } do
		local p = deck(t)
		local h = p.Y - (L.BED_Y - 4)
		local pier = block(
			b,
			"Pier" .. i,
			V3(6, h, 14),
			CFrame.lookAt(V3(p.X, p.Y - 1.2 - h / 2, p.Z), V3(p.X + dir.X, p.Y - 1.2 - h / 2, p.Z + dir.Y)),
			M.Limestone,
			IVORY
		)
		if i == 1 then
			rune(b, 3, pier.CFrame * CFrame.new(3.15, -h / 2 + 7, 0) * CFrame.Angles(0, math.pi / 2, 0))
			tag(
				hidden(block(b, "RiverSound", V3(2, 2, 2), CFrame.new(p.X, L.WATER_Y + 1, p.Z), M.SmoothPlastic, IVORY)),
				"AmbientLoop",
				{ Loop = "FountainLoop", Range = 70 }
			)
		end
	end

	local wx, wz = B.X + dir.X * 4 - dir.Y * 10, B.Y + dir.Y * 4 + dir.X * 10
	local wy = gy(wx, wz)
	block(b, "WaymarkBase", V3(6, 3, 6), CFrame.new(wx, wy + 0.5, wz), M.Cobblestone, DARK_STONE)
	block(b, "Waymark", V3(3.5, 26, 3.5), CFrame.new(wx, wy + 15, wz), M.Limestone, IVORY)
	block(b, "WaymarkBand", V3(3.9, 1, 3.9), CFrame.new(wx, wy + 24, wz), M.Metal, GOLD)
	block(b, "WaymarkBanner", V3(0.3, 12, 4), CFrame.new(wx + 1.9, wy + 17, wz), M.Fabric, BLUE)
	local beacon = ball(b, "WaymarkLight", 3, V3(wx, wy + 29.5, wz), M.Neon, C(255, 210, 120))
	tag(beacon, "NightGlow", { GlowColor = WARM })

	local t = folder(hub, "BookTower")
	local bx, bz = L.POI.bookTower.X, L.POI.bookTower.Y
	local by = HY + 4 -- the terrace top is by + 2
	local tower = model(t, "BookTower", Enum.ModelStreamingMode.Persistent)
	local shell = not kit(tower, "BookTower", CFrame.new(bx, HY, bz))
	for _, part in { "BookTowerTier1", "BookTowerTier2", "BookTowerTier3", "BookTowerSpire" } do
		kit(tower, part, CFrame.new(bx, HY, bz))
	end
	if shell then
		block(tower, "Plinth", V3(36, 8, 36), CFrame.new(bx, by - 2, bz), M.Cobblestone, DARK_STONE)
		for i = 1, 6 do
			local top = by + 2 - i
			block(
				tower,
				"Stair" .. i,
				V3(14, top - (HY - 2), 2),
				CFrame.new(bx, (top + HY - 2) / 2, bz + 17 + 2 * i),
				M.Marble,
				IVORY
			)
		end
		local y = by + 2
		for i, tier in { { 30, 50 }, { 25, 45 }, { 20, 38 } } do
			cyl(tower, "Tier" .. i, tier[1], tier[2], V3(bx, y, bz), M.Limestone, IVORY)
			y += tier[2]
			cyl(tower, "Band" .. i, tier[1] + 1.6, 1.6, V3(bx, y - 0.8, bz), M.Metal, GOLD)
		end
		for i, dia in { 14, 10, 6, 2.5 } do
			cyl(tower, "Spire" .. i, dia, 9, V3(bx, y + (i - 1) * 9, bz), M.Slate, SLATE)
		end
		local door = block(tower, "Door", V3(6, 10, 1), CFrame.new(bx, by + 7, bz + 15.2), M.WoodPlanks, TIMBER)
		tag(door, "NightGlow", { GlowColor = WARM })
	end
	local seal = hidden(block(t, "DoorSeal", V3(8, 12, 2), CFrame.new(bx, by + 8, bz + 16.5), M.SmoothPlastic, IVORY))
	seal.CanCollide = true
	tag(seal, "FrontierSeal", { Region = "astral", ShowSign = false })
	local lectern =
		block(t, "MemoryLectern", V3(2, 3.5, 1.5), CFrame.new(bx + 12, by + 3.75, bz + 15), M.WoodPlanks, TIMBER)
	tag(lectern, "Readable", { Page = "MemoryBook" })
	for _, x in { -9, 9 } do
		if shell then
			block(t, "Statue", V3(3, 9, 3), CFrame.new(bx + x, by + 6.5, bz + 15), M.Marble, IVORY)
		end
	end
	marker(t, "StarLandingHub", V3(-40, gy(-40, -70) + 0.5, -70), "StarLanding", { Label = "Hub Lawn" })
end

---------------------------------------------------------------------------------------------------------------- meadows
do -- road lamps and signposts at the forks
	local f = folder(meadows, "Road")
	local main = L.ROADS[1]
	for i = 1, #main - 1, 2 do
		local p = main[i]:Lerp(main[i + 1], 0.5)
		lamp(f, p.X + 6, p.Y)
	end
	signpost(f, 158, -322, 300)
	signpost(f, 145, -452, 60)
	signpost(f, 70, -604, 20)

	local wo = site(134, -500, 270)
	block(f, "WayshrineBase", V3(8, 1.5, 8), rel(wo, 0, 0.25, 0), M.Cobblestone, DARK_STONE)
	for _, x in { -2.8, 2.8 } do
		block(f, "WayshrinePillar", V3(1.6, 12, 1.6), rel(wo, x, 6.5, 0), M.Limestone, IVORY)
	end
	block(f, "WayshrineArch", V3(8, 1.6, 2.2), rel(wo, 0, 13.2, 0), M.Limestone, IVORY)
	local wl = ball(f, "WayshrineLight", 2, (rel(wo, 0, 10, 0)).Position, M.Neon, C(120, 200, 255))
	tag(wl, "NightGlow", { GlowColor = C(120, 200, 255) })

	local ty = gy(74, -560)
	local great = kit(f, "OakA", CFrame.new(74, ty, -560))
	if great then
		great.Name = "GreatTree"
		great:ScaleTo(2.5)
	else
		cyl(f, "GreatTrunk", 6, 30, V3(74, ty - 1, -560), M.Wood, C(95, 70, 50))
		ball(f, "GreatCanopy1", 34, V3(74, ty + 36, -560), M.LeafyGrass, C(80, 130, 60))
		ball(f, "GreatCanopy2", 24, V3(86, ty + 30, -552), M.LeafyGrass, C(90, 140, 65))
		ball(f, "GreatCanopy3", 22, V3(64, ty + 32, -568), M.LeafyGrass, C(70, 120, 55))
	end
	block(f, "TreeBanner", V3(0.3, 10, 3), CFrame.new(77.2, ty + 12, -560), M.Fabric, BLUE)
end

do -- riverside farm and mill
	local f = folder(meadows, "Farm")
	local roofRed = C(165, 60, 45)
	building(f, "Farmhouse1", site(212, -252, 200), 16, 12, 9, 7, roofRed)
	building(f, "Farmhouse2", site(248, -266, 160), 12, 10, 8, 0, roofRed)
	building(f, "Barn", site(204, -214, 250), 18, 14, 14, 0, roofRed)
	local mill = building(f, "Mill", site(252, -208, 20), 10, 10, 14, 0, roofRed)
	local wheel = block(f, "MillWheel", V3(2, 12, 12), CFrame.new(257, 8, -195), M.WoodPlanks, TIMBER);
	(wheel :: Part).Shape = Enum.PartType.Cylinder
	rune(
		mill,
		4,
		(mill:FindFirstChild("Ground") :: BasePart).CFrame * CFrame.new(5.15, 1, 0) * CFrame.Angles(0, math.pi / 2, 0)
	)
	local wm = site(262, -280, yawTo(262, -280, L.POI.bridgeB.X, L.POI.bridgeB.Y))
	cyl(f, "WindmillTower", 10, 24, (rel(wm, 0, -1, 0)).Position, M.Limestone, IVORY)
	cyl(f, "WindmillUpper", 8, 8, (rel(wm, 0, 23, 0)).Position, M.Plaster, PLASTER)
	ball(f, "WindmillCap", 9, (rel(wm, 0, 31, 0)).Position, M.Slate, roofRed)
	local sails = rel(wm, 0, 27, -5.5)
	block(f, "SailHub", V3(1.6, 1.6, 2), sails, M.WoodPlanks, TIMBER)
	for i = 0, 1 do
		block(
			f,
			"Sail",
			V3(2.4, 30, 0.4),
			sails * CFrame.Angles(0, 0, math.rad(25 + 90 * i)),
			M.Fabric,
			C(235, 225, 200)
		)
	end
	local fields: { { any } } =
		{ { 205, -272, C(214, 184, 90) }, { 236, -284, C(120, 150, 60) }, { 262, -246, C(214, 184, 90) } }
	for i, spot in fields do
		block(
			f,
			"Field" .. i,
			V3(26, 0.4, 16),
			CFrame.new(spot[1], gy(spot[1], spot[2]) + 0.2, spot[2]),
			M.Grass,
			spot[3]
		)
	end
	tag(
		hidden(block(f, "Birds", V3(2, 2, 2), CFrame.new(230, 20, -240), M.SmoothPlastic, IVORY)),
		"AmbientLoop",
		{ Loop = "BirdsLoop" }
	)
end

do -- hunter camp with waystone 2
	local f = folder(meadows, "HunterCamp")
	local cx, cz = L.POI.camp.X, L.POI.camp.Y
	local cy = gy(cx, cz)
	for i, t in { { cx - 30, cz + 8, 30 }, { cx + 12, cz + 12, 320 }, { cx + 6, cz - 16, 190 } } do
		local o = site(t[1], t[2], t[3], cy)
		if not kit(f, "Tent", o) then
			local size = V3(7, 5, 4.5)
			make("WedgePart", f, "Tent" .. i, size, rel(o, 0, 2.5, -2.25), M.Fabric, C(150, 120, 80))
			make(
				"WedgePart",
				f,
				"Tent" .. i,
				size,
				rel(o, 0, 2.5, 2.25) * CFrame.Angles(0, math.pi, 0),
				M.Fabric,
				C(150, 120, 80)
			)
		end
	end
	for i = 0, if kit(f, "Campfire", CFrame.new(cx, cy, cz)) then -1 else 7 do
		local a = math.rad(i * 45)
		block(
			f,
			"FireStone",
			V3(1.2, 0.8, 1.2),
			CFrame.new(cx + 2.4 * math.sin(a), cy + 0.4, cz + 2.4 * math.cos(a)),
			M.Slate,
			DARK_STONE
		)
	end
	local fire = ball(f, "Campfire", 2.2, V3(cx, cy + 1, cz), M.Neon, C(255, 140, 50))
	tag(fire, "NightGlow", { GlowColor = C(255, 150, 60) })
	tag(fire, "AmbientLoop", { Loop = "FireLoop" })
	for i, x in { cx - 10, cx + 14 } do
		local o = site(x, cz - 4, 90, cy)
		for _, s in { -2.5, 2.5 } do
			block(f, "RackPost", V3(0.5, 5, 0.5), rel(o, s, 2.5, 0), M.WoodPlanks, TIMBER)
		end
		local bar = block(f, "RackBar" .. i, V3(5.6, 0.4, 0.4), rel(o, 0, 4.6, 0), M.WoodPlanks, TIMBER)
		if i == 1 then
			rune(f, 5, bar.CFrame * CFrame.new(0, -1.4, 0.4))
		end
	end
	waystone(f, "CampWaystone", 174, -358, "Camp", "Hunter Camp", V3(174, gy(174, -350) + 3.5, -350))
	marker(f, "StarLandingCamp", V3(128, gy(128, -346) + 0.5, -346), "StarLanding", { Label = "Hunter Camp" })
end

do -- standing stones, the rune door, the golden-hour rune
	local f = folder(meadows, "StandingStones")
	local sx, sz = L.POI.stones.X, L.POI.stones.Y
	local sy = gy(sx, sz)
	local rng = Random.new(9)
	for i = 0, 8 do
		local a = math.rad(i * 40 + 10)
		local at = V3(sx + 14 * math.sin(a), sy, sz - 14 * math.cos(a))
		local h = rng:NextNumber(8, 12)
		local cf = CFrame.lookAt(at, V3(sx, sy, sz)) * CFrame.new(0, h / 2 - 1, 0)
		if i == 6 then
			cf = cf * CFrame.new(0, -h / 2 + 1.6, 0) * CFrame.Angles(math.rad(80), 0, 0) -- the fallen one
		end
		block(f, "Stone" .. i, V3(2.6, h, 1.6), cf, M.Slate, C(120, 120, 115))
	end
	local altar = block(f, "Altar", V3(5, 2.5, 3), CFrame.new(sx, sy + 1.25, sz), M.Slate, C(120, 120, 115))
	rune(f, 7, altar.CFrame * CFrame.new(0, 1.3, 0) * CFrame.Angles(math.rad(-90), 0, 0), true)
	local mono = block(
		f,
		"Monolith",
		V3(4, 26, 3),
		CFrame.new(sx - 9, sy + 12, sz) * CFrame.Angles(0, math.pi / 2, 0),
		M.Slate,
		C(95, 100, 110)
	)
	local band = block(f, "MonolithRunes", V3(4.2, 1.4, 3.2), mono.CFrame * CFrame.new(0, 6, 0), M.Slate, C(70, 80, 95))
	tag(band, "NightGlow", { GlowColor = C(120, 200, 255) })
	waystone(f, "StonesWaystone", -120, -440, "Stones", "Standing Stones", V3(-120, gy(-120, -432) + 3.5, -432))
	local bo = site(sx, sz + 26, 0) -- south of the ring: the watchtower road leaves to the north
	block(f, "Barrow", V3(16, 8, 10), rel(bo, 0, 3, 3), M.Rock, C(105, 110, 95))
	local door = block(f, "RuneDoor", V3(5, 7, 1), rel(bo, 0, 3.5, -2.2), M.Slate, DARK_STONE)
	tag(door, "RuneDoor")
	tag(
		hidden(block(f, "Birds", V3(2, 2, 2), CFrame.new(sx, sy + 8, sz), M.SmoothPlastic, IVORY)),
		"AmbientLoop",
		{ Loop = "BirdsLoop", Range = 120 }
	)
	marker(f, "StarLandingStones", V3(-130, gy(-130, -470) + 0.5, -470), "StarLanding", { Label = "Standing Stones" })
end

do -- watchtower ruin: updraft inside, photo spot and zipline on top, wind shrine at the foot
	local f = folder(meadows, "Watchtower")
	local wx, wz = L.POI.watchtower.X, L.POI.watchtower.Y
	local wy = gy(wx, wz)
	local H = 30
	block(f, "WallN", V3(14, H, 2), CFrame.new(wx, wy + H / 2, wz - 6), M.Limestone, IVORY)
	block(f, "WallE", V3(2, H, 14), CFrame.new(wx + 6, wy + H / 2, wz), M.Limestone, IVORY)
	block(f, "WallW", V3(2, H - 8, 14), CFrame.new(wx - 6, wy + (H - 8) / 2, wz), M.Limestone, IVORY) -- broken
	for _, x in { -5.5, 5.5 } do -- south wall with an 8-wide doorway
		block(f, "WallS", V3(3, H, 2), CFrame.new(wx + x, wy + H / 2, wz + 6), M.Limestone, IVORY)
	end
	local top = wy + H
	block(f, "LedgeN", V3(14, 1, 4), CFrame.new(wx, top + 0.5, wz - 5), M.WoodPlanks, TIMBER)
	block(f, "LedgeS", V3(14, 1, 4), CFrame.new(wx, top + 0.5, wz + 5), M.WoodPlanks, TIMBER)
	block(f, "LedgeE", V3(5, 1, 8), CFrame.new(wx + 6.5, top + 0.5, wz), M.WoodPlanks, TIMBER)
	brazier(f, wx - 5.5, wz - 5.5, top + 1)
	local draft =
		hidden(block(f, "Updraft", V3(8, H + 6, 8), CFrame.new(wx, wy + (H + 6) / 2, wz), M.SmoothPlastic, IVORY))
	tag(draft, "Updraft", { Power = 60 })
	marker(f, "PhotoSpot", V3(wx, top + 1.6, wz - 5.5), "PhotoSpot", { Label = "Watchtower" })
	local zip = block(f, "ZiplineStart", V3(1.5, 1.5, 1.5), CFrame.new(wx + 5.5, top + 2.5, wz + 2), M.Metal, GOLD)
	tag(zip, "Zipline", { EndAt = V3(-172, gy(-172, -436) + 3, -436) })
	rune(f, 6, CFrame.new(wx + 4.9, wy + 6, wz) * CFrame.Angles(0, -math.pi / 2, 0))
	local shrine =
		block(f, "WindShrine", V3(3, 4, 3), CFrame.new(wx + 14, gy(wx + 14, wz + 14) + 2, wz + 14), M.Marble, IVORY)
	tag(shrine, "Readable", { Page = "WindShrine" })
end

do -- crystal grove and ore
	local f = folder(meadows, "CrystalGrove")
	local gx, gz = L.POI.grove.X, L.POI.grove.Y
	local rng = Random.new(31)
	-- A kit cluster scaled to `h` studs tall, its crystals tinted and lit at night; nil without the kit.
	local function cluster(name: string, kitName: string, h: number, full: number, o: CFrame, color: Color3?): Model?
		local m = kit(f, kitName, o)
		if not m then
			return nil
		end
		m.Name = name
		m:ScaleTo(h / full)
		local glass = m:FindFirstChild("Crystal")
		if color and glass and glass:IsA("BasePart") then
			glass.Color = color
			tag(glass, "NightGlow", { GlowColor = color })
		end
		return m
	end
	for i = 1, 10 do
		local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(4, 26)
		local x, z = gx + r * math.cos(a), gz + r * math.sin(a)
		local h = rng:NextNumber(3, 9)
		local color = if i % 2 == 0 then C(120, 170, 255) else C(170, 120, 255)
		local tilt = CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3))
		if not cluster("Crystal" .. i, "CrystalShard", h, 5.9, CFrame.new(x, gy(x, z) - 0.3, z) * tilt, color) then
			local c = block(
				f,
				"Crystal" .. i,
				V3(h * 0.35, h, h * 0.35),
				CFrame.new(x, gy(x, z) + h / 2 - 0.5, z) * tilt,
				M.Glass,
				color
			)
			tag(c, "NightGlow", { GlowColor = color })
		end
	end
	local spireColor = C(150, 140, 255)
	if
		not cluster(
			"CrystalSpire",
			"CrystalSpire",
			30,
			30,
			CFrame.new(gx, gy(gx, gz) - 0.5, gz) * CFrame.Angles(0, 0.6, 0),
			spireColor
		)
	then
		local spire = block(
			f,
			"CrystalSpire",
			V3(7, 30, 7),
			CFrame.new(gx, gy(gx, gz) + 13, gz) * CFrame.Angles(0.08, 0.6, -0.05),
			M.Glass,
			spireColor
		)
		tag(spire, "NightGlow", { GlowColor = spireColor })
	end
	for i = 1, 5 do
		local a = rng:NextNumber(0, 2 * math.pi)
		local x, z = gx + 30 * math.cos(a), gz + 30 * math.sin(a)
		local o = CFrame.new(x, gy(x, z), z) * CFrame.Angles(0, a, 0)
		if not cluster("OreNode" .. i, "OreNode", 3.5, 3.4, o * CFrame.new(0, -0.4, 0), nil) then
			block(f, "OreNode" .. i, V3(4, 3, 3.5), o * CFrame.new(0, 1, 0), M.Rock, C(90, 85, 80))
		end
	end
	marker(
		f,
		"StarLandingGrove",
		V3(gx - 25, gy(gx - 25, gz + 30) + 0.5, gz + 30),
		"StarLanding",
		{ Label = "Crystal Grove" }
	)
end

do -- boss arena: a broken ring colosseum in the bowl, waystone 3 at its south gate
	local f = folder(meadows, "BossArena")
	local ax, az = L.POI.arena.X, L.POI.arena.Y
	local rng = Random.new(77)
	local n = 28
	for i = 0, n - 1 do
		local deg = (i + 0.5) * 360 / n
		local south = math.abs((deg - 180 + 180) % 360 - 180) < 14
		if not south and rng:NextNumber() > 0.12 then
			local a = math.rad(deg)
			local at = V3(ax + 64 * math.sin(a), 0, az - 64 * math.cos(a))
			local h = rng:NextNumber(10, 22)
			local base = gy(at.X, at.Z) - 2
			block(
				f,
				"RingWall",
				V3(14.6, h, 4),
				CFrame.lookAt(V3(at.X, base + h / 2, at.Z), V3(ax, base + h / 2, az)),
				M.Limestone,
				C(200, 190, 168)
			)
		end
	end
	for i = 0, 11 do
		local a = math.rad(i * 30 + 15)
		local x, z = ax + 74 * math.sin(a), az - 74 * math.cos(a)
		cyl(f, "OuterColumn", 3, rng:NextNumber(12, 26), V3(x, gy(x, z) - 1, z), M.Marble, IVORY)
	end
	local gate = site(ax, az + 66, 0)
	for _, x in { -7, 7 } do
		block(f, "GatePier", V3(4, 18, 5), rel(gate, x, 7, 0), M.Limestone, IVORY)
	end
	block(f, "GateLintel", V3(18, 3, 5), rel(gate, 0, 17.5, 0), M.Limestone, IVORY)
	waystone(f, "ArenaWaystone", 84, -636, "Arena", "Old Colosseum", V3(84, gy(84, -628) + 3.5, -628))
end

do -- broken castle bridge: the north edge of Week 1
	local f = folder(meadows, "BrokenBridge")
	local bx, bz = L.POI.brokenBridge.X, L.POI.brokenBridge.Y
	local y = gy(bx, bz) + 2
	for i, seg in { { bx + 4, bx + 20 }, { bx + 20, bx + 44 }, { bx + 70, bx + 88 } } do
		block(
			f,
			"Deck" .. i,
			V3(seg[2] - seg[1], 1.4, 10),
			CFrame.new((seg[1] + seg[2]) / 2, y, bz),
			M.Cobblestone,
			STONE
		)
	end
	for _, x in { bx + 20, bx + 70 } do
		block(f, "Pier", V3(6, y - L.BED_Y + 4, 10), CFrame.new(x, (y + L.BED_Y - 4) / 2, bz), M.Limestone, IVORY)
	end
	local seal = hidden(block(f, "Seal", V3(4, 24, 14), CFrame.new(bx + 46, y + 11, bz), M.SmoothPlastic, IVORY))
	seal.CanCollide = true
	tag(seal, "FrontierSeal", { Region = "solarian", ShowSign = true })
	marker(f, "PhotoSpot", V3(bx + 8, y + 1.5, bz), "PhotoSpot", { Label = "Broken Bridge" })
end

do -- greybox trees: clumps along the roads and round the hub, off roads, water, pads, landmarks and the zipline
	local f = folder(meadows, "Trees")
	local rng = Random.new(4242)
	local keep = { -- waystones, star landings and meadow landmarks
		Vector2.new(-120, -440),
		Vector2.new(174, -358),
		Vector2.new(84, -636),
		Vector2.new(128, -346),
		Vector2.new(275, -530),
		Vector2.new(-130, -470),
		Vector2.new(134, -500),
		Vector2.new(74, -560),
		Vector2.new(262, -280),
	}
	local zipline = { L.POI.watchtower, Vector2.new(-172, -436) }
	local placed: { Vector2 } = {}
	local function free(p: Vector2): boolean
		local ok = p.Magnitude > 112
			and (L.roadDistance(p) < 70 or p.Magnitude < 220)
			and L.roadDistance(p) > 12
			and L.riverDistance(p) > 40
			and (p - L.POI.arena).Magnitude > 100
			and L.lineDistance(p, zipline) > 14
			and L.lineDistance(p, L.GATE_SIGHT) > 20
		for _, c in L.CLEARINGS do
			ok = ok and (p - c).Magnitude > L.CLEARING_R + 8
		end
		for _, pad in L.PADS do
			ok = ok and (p - pad.c).Magnitude > pad.r + 14
		end
		for _, q in keep do
			ok = ok and (p - q).Magnitude > 18
		end
		return ok
	end
	local function scatter(name: string, p: Vector2, scale: number)
		local m = kit(f, name, CFrame.new(p.X, gy(p.X, p.Y), p.Y) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0))
		if m then
			m:ScaleTo(scale)
		end
		return m ~= nil
	end
	local TREES = { "OakA", "OakA", "OakB", "OakC", "BirchA", "PineA" }
	local tries = 0
	while #placed < 60 and tries < 6000 do
		tries += 1
		local p = Vector2.new(rng:NextNumber(-380, 480), rng:NextNumber(-980, 90))
		local ok = free(p)
		for _, q in placed do
			ok = ok and (p - q).Magnitude > 16
		end
		if ok and scatter(TREES[rng:NextInteger(1, #TREES)], p, rng:NextNumber(0.85, 1.3)) then
			table.insert(placed, p)
			for _, extra in { "BushA", "BushB", "RockA", "RockC" } do -- undergrowth so the meadow edge is not bare
				local a = rng:NextNumber(0, 2 * math.pi)
				local q = p + Vector2.new(math.cos(a), math.sin(a)) * rng:NextNumber(6, 11)
				if rng:NextNumber() < 0.45 and free(q) then
					scatter(extra, q, rng:NextNumber(0.8, 1.3))
				end
			end
		elseif ok then
			table.insert(placed, p)
			local y = gy(p.X, p.Y)
			local h = rng:NextNumber(9, 15)
			cyl(f, "Trunk", rng:NextNumber(1.8, 2.6), h, V3(p.X, y - 1, p.Y), M.Wood, C(100, 75, 55))
			local d = rng:NextNumber(11, 17)
			local green = C(70 + rng:NextInteger(0, 30), 120 + rng:NextInteger(0, 30), 55 + rng:NextInteger(0, 15))
			ball(f, "Canopy", d, V3(p.X, y + h + d * 0.2, p.Y), M.LeafyGrass, green)
			if rng:NextNumber() < 0.5 then
				local at = V3(p.X + rng:NextNumber(-3, 3), y + h + d * 0.55, p.Y + rng:NextNumber(-3, 3))
				ball(f, "Canopy", d * 0.7, at, M.LeafyGrass, green)
			end
		end
	end
end

do -- tree belt inside the hub island walls at x = +-215, so the edge reads as woods, not a cut
	local f = folder(meadows, "TreeBelt")
	local rng = Random.new(77)
	for _, side in { -1, 1 } do
		for z = -100, 200, 20 do
			local x, tz = side * rng:NextNumber(196, 202), z + rng:NextNumber(-6, 6)
			local y = gy(x, tz)
			local belt: Model? = nil
			if y > L.WATER_Y + 1 then
				local spin = CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
				belt = kit(f, rng:NextNumber() < 0.6 and "PineA" or "OakB", CFrame.new(x, y, tz) * spin)
			end
			if belt then
				belt:ScaleTo(rng:NextNumber(1, 1.35))
			elseif y > L.WATER_Y + 1 then
				local h = rng:NextNumber(10, 16)
				cyl(f, "Trunk", rng:NextNumber(1.8, 2.6), h, V3(x, y - 1, tz), M.Wood, C(100, 75, 55))
				local d = rng:NextNumber(12, 16)
				ball(f, "Canopy", d, V3(x, y + h + d * 0.2, tz), M.LeafyGrass, C(64, 112, 56))
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------- bounds
do -- invisible frontier walls in one Persistent model; the Frontier system makes a seal solid while its region is closed
	local walls = model(bounds, "FrontierWalls", Enum.ModelStreamingMode.Persistent)
	local function wall(name: string, size: Vector3, cf: CFrame, region: string, sign: boolean)
		local p = hidden(block(walls, name, size, cf, M.SmoothPlastic, IVORY))
		p.CanCollide = true
		tag(p, "FrontierSeal", { Region = region, ShowSign = sign })
	end
	-- one 12-thick wall per segment of the layout's lines (overlapping at the corners), and the sign seals
	for _, w in L.WALLS do
		for i = 1, #w.line - 1 do
			local a, b = w.line[i], w.line[i + 1]
			local mid = (a + b) / 2
			local cf = CFrame.lookAt(V3(mid.X, 80, mid.Y), V3(b.X, 80, b.Y))
			wall(`Wall_{w.region}{i}`, V3(12, 240, (b - a).Magnitude + 12), cf, w.region, false)
		end
	end
	for i, sign in L.SIGNS do
		local at = V3(sign.at.X, math.max(gy(sign.at.X, sign.at.Y), L.WATER_Y) + 12, sign.at.Y)
		wall(
			`Sign_{sign.region}{i}`,
			if sign.wide then V3(40, 24, 2) else V3(2, 24, 40),
			CFrame.new(at),
			sign.region,
			true
		)
	end
end

---------------------------------------------------------------------------------------------------------------- skyline
do -- far landmarks: Persistent Skyline models
	local function landmark(name: string): Model
		local m = model(skyline, name, Enum.ModelStreamingMode.Persistent)
		tag(m, "Skyline")
		return m
	end
	-- With a kit mesh the greybox stays, hidden, as the low-quality Skyline impostor's source (see Skyline.luau).
	local function dress(m: Model, name: string, o: CFrame)
		if not (KIT and KIT:FindFirstChild(name)) then
			return
		end
		local impostor = folder(m, "Impostor")
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") then
				p:SetAttribute("Transparency", p.Transparency)
				p.Transparency = 1
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.Parent = impostor
			end
		end
		kit(m, name, o)
	end
	local v = landmark("Volcano")
	local vx, vz = L.POI.volcano.X, L.POI.volcano.Y
	local y = 30
	for i, dia in { 1040, 880, 720, 580, 450, 340, 250, 180 } do
		cyl(v, "Slope" .. i, dia, 50, V3(vx, y, vz), M.Basalt, C(70, 55, 50))
		y += 50
	end
	cyl(v, "Lava", 150, 2, V3(vx, y, vz), M.Neon, C(255, 110, 40))
	dress(v, "Volcano", CFrame.new(vx, 30, vz)) -- the kit's lava flows face local (+X, +Z), towards the hub

	local c = landmark("Castle")
	local cx, cz, cy = L.POI.castle.X, L.POI.castle.Y, 132
	block(c, "Keep", V3(50, 70, 50), CFrame.new(cx, cy + 35, cz), M.Limestone, IVORY)
	for _, s in { { 0, -60, 120, 6 }, { 0, 60, 120, 6 }, { -60, 0, 6, 120 }, { 60, 0, 6, 120 } } do
		block(c, "CurtainWall", V3(s[3], 24, s[4]), CFrame.new(cx + s[1], cy + 12, cz + s[2]), M.Limestone, IVORY)
	end
	local spires = { { cx, cz, cy + 70, 20 } }
	for _, x in { -60, 60 } do
		for _, z in { -60, 60 } do
			cyl(c, "Tower", 16, 60, V3(cx + x, cy, cz + z), M.Limestone, IVORY)
			table.insert(spires, { cx + x, cz + z, cy + 60, 18 })
		end
	end
	for _, s in spires do
		for i, k in { 1, 0.66, 0.33 } do
			cyl(c, "Spire", s[4] * k, 12, V3(s[1], s[3] + (i - 1) * 12, s[2]), M.Slate, BLUE)
		end
	end
	-- the gate (local -Z) faces the hub
	dress(c, "Castle", CFrame.lookAt(V3(cx, cy, cz), V3(0, cy, 0)))
	local w = landmark("Waterfall")
	local wf = L.POI.waterfall
	local fall = block(w, "Waterfall", V3(30, 128, 3), CFrame.new(wf.X, 68, wf.Y + 6), M.Glass, C(170, 215, 240))
	fall.Transparency = 0.25
	local foam = ball(w, "Foam", 36, V3(wf.X, 6, wf.Y + 16), M.Glass, C(240, 248, 255))
	foam.Transparency = 0.4

	local t = landmark("WorldTree")
	local tx, tz = L.POI.worldTree.X, L.POI.worldTree.Y
	cyl(t, "Trunk", 80, 380, V3(tx, 90, tz), M.Wood, C(95, 70, 50))
	local rng = Random.new(5)
	for i = 1, 7 do
		local a = rng:NextNumber(0, 2 * math.pi)
		local r = rng:NextNumber(40, 150)
		ball(
			t,
			"Canopy" .. i,
			rng:NextNumber(220, 320),
			V3(tx + r * math.cos(a), 470 + rng:NextNumber(-40, 60), tz + r * math.sin(a)),
			M.LeafyGrass,
			C(70, 120, 60)
		)
	end
	for i = 1, 3 do
		local a = rng:NextNumber(0, 2 * math.pi)
		block(
			t,
			"FloatingRuin" .. i,
			V3(40, 30, 40),
			CFrame.new(tx + 260 * math.cos(a), 380 + i * 50, tz + 260 * math.sin(a)) * CFrame.Angles(0, a, 0.2),
			M.Limestone,
			IVORY
		)
	end
	dress(t, "WorldTree", CFrame.new(tx, 100, tz)) -- the outer shelf here is flat at y 106; roots sink 6
	local crown = t:FindFirstChild("WorldTree") and (t :: any).WorldTree:FindFirstChild("LeafGold")
	if crown and crown:IsA("BasePart") then -- the shared LeafGold look (birch) reads beige at skyline range
		crown.Material = Enum.Material.Foil -- keeps its shading; plastic went pink in the haze, Neon went flat
		crown.Color = C(255, 190, 40)
	end

	-- mountain ring: diamond slabs facing the play area, drawn as peaks by the low-quality Skyline copy (Peak 1 rock, 2 snow)
	local centre = V3(40, 0, -490)
	local ringRng = Random.new(2026)
	local sector: Model? = nil
	for i = 0, 59 do
		if i % 6 == 0 then
			sector = landmark(string.format("Range_%03d", i * 6))
		end
		local deg = i * 6 + ringRng:NextNumber(-2, 2)
		local a = math.rad(deg)
		local dist = ringRng:NextNumber(2450, 2750)
		local s = ringRng:NextNumber(650, 900)
		local pos = centre + V3(math.sin(a), 0, -math.cos(a)) * dist
		local y0 = 30 - 0.1 * s
		local face = CFrame.lookAt(V3(pos.X, y0, pos.Z), V3(centre.X, y0, centre.Z)) * CFrame.Angles(0, 0, math.rad(45))
		local rock = block(sector :: Model, "Peak", V3(s, s, 220), face, M.Rock, C(110, 114, 122))
		rock:SetAttribute("Peak", 1)
		rock.CastShadow = false
		local cap = 0.3 * s
		local capAt = V3(pos.X, y0 + 0.707 * s - 0.707 * cap, pos.Z)
		local snow = block(
			sector :: Model,
			"Snow",
			V3(cap, cap, 224),
			CFrame.lookAt(capAt, V3(centre.X, capAt.Y, centre.Z)) * CFrame.Angles(0, 0, math.rad(45)),
			M.Snow,
			C(235, 238, 242)
		)
		snow:SetAttribute("Peak", 2)
		snow.CastShadow = false
	end
end

---------------------------------------------------------------------------------------------------------------- report
local counts = {}
for _, a in { hub, meadows, bounds, skyline } do
	for _, d in a:GetDescendants() do
		for _, t in d:GetTags() do
			counts[t] = (counts[t] or 0) + 1
		end
	end
end
local lines = {}
for t, n in counts do
	table.insert(lines, t .. "=" .. n)
end
table.sort(lines)
local parts = 0
for _, a in { hub, meadows, bounds, skyline } do
	for _, d in a:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
end
return string.format("greybox built: %d parts; tags: %s", parts, table.concat(lines, ", "))
