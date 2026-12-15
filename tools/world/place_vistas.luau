--!strict
-- Places the far vista landmarks, one per kingdom, as greybox until Blender meshes replace them (KitAsset
-- "Vista_<name>"). Each is a Persistent model tagged Skyline (docs/MVP-SPEC.md), so streaming never drops it and
-- low graphics quality draws its impostor. Scenery only: no collision, queries, touch or shadows. The landmarks that
-- face the hub clear the highest ridge on the line from the spawn (0, 44, 178) by 3 degrees or more. Puts them in
-- Map.Week1_MythWorld.Vistas (myth kingdoms) and Map.Week2_CyberInfiltration.Vistas (cyber spire), and creates the
-- Week3/Week4 areas empty. Run once through Studio MCP execute_luau in Edit.

local CS = game:GetService("CollectionService")
local map = workspace:WaitForChild("Map")
local OWNER = "jackon-jn"

local STONE = Enum.Material.Limestone
local NEON = Enum.Material.Neon
local METAL = Enum.Material.Metal
local SLATE = Enum.Material.Slate
local WOOD = Enum.Material.Wood
local UP = CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's axis is X; this stands it up
local ALONG = CFrame.Angles(0, math.pi / 2, 0) -- turns a Cylinder's axis onto a lookAt frame's forward
local CITADEL_SCALE = 1.6 -- at 1 the citadel read small over the twin peaks in front of it from the spawn
-- Gate 1 raycasts: at 1 the spawn saw only the lighthouse's tip (10%) and the rift's top shards (40%)
local LIGHTHOUSE_SCALE = 2
local RIFT_SCALE = 1.5

local function area(name: string): Instance
	local found = map:FindFirstChild(name)
	if found then
		assert(found:GetAttribute("Owner") == OWNER, name .. " is not owned by " .. OWNER)
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder:SetAttribute("Owner", OWNER)
	folder.Parent = map
	return folder
end

local function vistas(areaName: string): Folder
	local owner = area(areaName)
	assert(not owner:FindFirstChild("Vistas"), areaName .. ".Vistas already placed")
	local folder = Instance.new("Folder")
	folder.Name = "Vistas"
	folder.Parent = owner
	return folder
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }

local function ground(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -3200, 0), rayParams)
	return if hit then hit.Position.Y else 0
end

-- Lowest and highest ground in a disc of radius r around (x, z).
local function span(x: number, z: number, r: number): (number, number)
	local lo = ground(x, z)
	local hi = lo
	for i = 0, 11 do
		local a = i * math.pi / 6
		for _, d in { r * 0.5, r } do
			local y = ground(x + math.cos(a) * d, z + math.sin(a) * d)
			lo, hi = math.min(lo, y), math.max(hi, y)
		end
	end
	return lo, hi
end

local function piece(
	model: Model,
	shape: Enum.PartType,
	size: Vector3,
	cf: CFrame,
	colour: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = material
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function block(model: Model, size: Vector3, cf: CFrame, colour: Color3, material: Enum.Material): Part
	return piece(model, Enum.PartType.Block, size, cf, colour, material)
end

-- A standing cylinder of diameter d from y0 up h.
local function column(
	model: Model,
	x: number,
	z: number,
	y0: number,
	h: number,
	d: number,
	colour: Color3,
	material: Enum.Material
): Part
	return piece(
		model,
		Enum.PartType.Cylinder,
		Vector3.new(h, d, d),
		CFrame.new(x, y0 + h / 2, z) * UP,
		colour,
		material
	)
end

local function ball(
	model: Model,
	at: Vector3,
	d: number,
	colour: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	return piece(model, Enum.PartType.Ball, Vector3.one * d, CFrame.new(at), colour, material, transparency)
end

-- A cylinder of diameter d from a to b.
local function limb(model: Model, a: Vector3, b: Vector3, d: number, colour: Color3, material: Enum.Material): Part
	local cf = CFrame.lookAt((a + b) / 2, b) * ALONG
	return piece(model, Enum.PartType.Cylinder, Vector3.new((b - a).Magnitude, d, d), cf, colour, material)
end

local placed = {}

local function landmark(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("KitAsset", "Vista_" .. name)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	return m
end

local function finish(m: Model, folder: Folder, x: number, y: number, z: number)
	m.WorldPivot = CFrame.new(x, y, z)
	CS:AddTag(m, "Skyline")
	m.Parent = folder
	local cf, size = m:GetBoundingBox()
	table.insert(placed, string.format("%s parts %d top %.0f", m.Name, #m:GetChildren(), cf.Position.Y + size.Y / 2))
end

local myth = vistas("Week1_MythWorld")
local cyber = vistas("Week2_CyberInfiltration")
area("Week3_HybridConvergence")
area("Week4_UnwrittenRift")

-- Solarian Citadel, far north on the snow peak: white tiers, a gold-capped spire and a sun disc behind it.
do
	local x, z = 72, -2700
	local lo, hi = span(x, z, 160 * CITADEL_SCALE)
	local m = landmark("SolarianCitadel")
	local white = Color3.fromRGB(236, 230, 214)
	local gold = Color3.fromRGB(255, 196, 70)
	local roof = Color3.fromRGB(214, 168, 64)
	local y = hi + 15
	column(m, x, z, lo - 10, y - lo + 10, 320, white, STONE)
	column(m, x, z, y, 30, 250, white, STONE)
	y += 30
	local terrace = y
	column(m, x, z, y, 30, 170, white, STONE)
	y += 30
	block(m, Vector3.new(100, 170, 100), CFrame.new(x, y + 85, z), white, STONE)
	for _, up in { 60, 110 } do -- window bands on the face toward the hub
		block(m, Vector3.new(60, 5, 2), CFrame.new(x, y + up, z + 50.5), gold, NEON)
	end
	y += 170
	block(m, Vector3.new(108, 8, 108), CFrame.new(x, y + 4, z), roof, METAL)
	y += 8
	column(m, x, z, y, 260, 44, white, STONE)
	y += 260
	column(m, x, z, y, 6, 52, roof, METAL)
	y += 6
	column(m, x, z, y, 120, 26, white, STONE)
	y += 120
	ball(m, Vector3.new(x, y + 14, z), 36, gold, NEON)
	piece(m, Enum.PartType.Cylinder, Vector3.new(2, 220, 220), CFrame.new(x, y - 60, z - 40) * ALONG, gold, NEON, 0.3)
	for _, o in { { 76, 76 }, { -76, 76 }, { 76, -76 }, { -76, -76 } } do
		local tx, tz = x + o[1], z + o[2]
		column(m, tx, tz, terrace, 220, 28, white, STONE)
		column(m, tx, tz, terrace + 220, 4, 34, roof, METAL)
		ball(m, Vector3.new(tx, terrace + 238, tz), 30, gold, NEON)
	end
	local rim = terrace - 30 -- plinth top
	for i = 0, 7 do -- curtain wall ring: widens the silhouette that shows above the ridge in front
		local a, b = i * math.pi / 4, (i + 1) * math.pi / 4
		local p = Vector3.new(x + math.cos(a) * 140, rim, z + math.sin(a) * 140)
		local q = Vector3.new(x + math.cos(b) * 140, rim, z + math.sin(b) * 140)
		column(m, p.X, p.Z, rim - 2, 152, 26, white, STONE) -- sunk 2 so no face sits flush on the plinth top
		ball(m, p + Vector3.new(0, 161, 0), 22, gold, NEON)
		local up = Vector3.new(0, 44, 0)
		block(m, Vector3.new(12, 90, (q - p).Magnitude), CFrame.lookAt((p + q) / 2 + up, q + up), white, STONE)
	end
	m.WorldPivot = CFrame.new(x, lo, z) -- scale about the foot, so the base stays sunk below the lowest ground
	m:ScaleTo(CITADEL_SCALE)
	finish(m, myth, x, lo, z)
end

-- Cyber spire, east at the end of the gorge: stacked dark blocks turning 45 degrees, cyan edges, violet bands.
do
	local x, z = 2500, -264
	local lo, hi = span(x, z, 120)
	local m = landmark("CyberSpire")
	local body = Color3.fromRGB(26, 28, 40)
	local cyan = Color3.fromRGB(40, 230, 255)
	local violet = Color3.fromRGB(170, 70, 255)
	block(m, Vector3.new(300, hi - lo + 50, 300), CFrame.new(x, (lo + hi + 30) / 2, z), body, METAL)
	local y = hi + 40
	local ringAt = 0
	for i, s in { { 150, 340, 0 }, { 120, 310, 45 }, { 95, 270, 0 }, { 68, 220, 45 }, { 46, 160, 0 } } do
		local w, h = s[1], s[2]
		local turn = CFrame.Angles(0, math.rad(s[3]), 0)
		local mid = CFrame.new(x, y + h / 2, z) * turn
		block(m, Vector3.new(w, h, w), mid, body, METAL)
		for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			block(m, Vector3.new(7, h, 7), mid * CFrame.new(c[1] * w / 2, 0, c[2] * w / 2), cyan, NEON)
		end
		block(m, Vector3.new(w + 10, 8, w + 10), CFrame.new(x, y + h, z) * turn, violet, NEON)
		if i == 3 then
			ringAt = y + h / 2
		end
		y += h
	end
	column(m, x, z, y, 240, 10, body, METAL)
	ball(m, Vector3.new(x, y + 252, z), 30, cyan, NEON)
	piece(m, Enum.PartType.Cylinder, Vector3.new(1.5, 420, 420), CFrame.new(x, ringAt, z) * UP, cyan, NEON, 0.6)
	-- a skyline cluster spread north-south, across the line of sight from the hub, so it reads wide
	for _, t in
		{
			{ -130, 120, 680, 40 },
			{ 90, -150, 520, 34 },
			{ -60, 300, 500, 46 },
			{ 40, -330, 600, 40 },
			{ -100, 470, 340, 36 },
			{ 60, -520, 390, 32 },
		}
	do
		local tx, tz, h, w = x + t[1], z + t[2], t[3], t[4]
		local tlo, thi = span(tx, tz, w)
		block(m, Vector3.new(w, thi - tlo + 10 + h, w), CFrame.new(tx, (tlo - 10 + thi + h) / 2, tz), body, METAL)
		for _, c in { 1, -1 } do -- edges on the side facing the hub (west)
			block(m, Vector3.new(4, h, 4), CFrame.new(tx - w / 2, thi + h / 2, tz + c * w / 2), cyan, NEON)
		end
		block(m, Vector3.new(w + 6, 6, w + 6), CFrame.new(tx, thi + h, tz), violet, NEON)
	end
	finish(m, cyber, x, lo, z)
end

-- Noctis castle, west: dark keep and needle spires with red-violet slits facing the hub (east).
do
	local x, z = -2400, -264
	local lo, hi = span(x, z, 120)
	local m = landmark("NoctisCastle")
	local stone = Color3.fromRGB(34, 28, 44)
	local cap = Color3.fromRGB(56, 30, 66)
	local glow = Color3.fromRGB(210, 50, 150)
	local base = hi + 60
	block(m, Vector3.new(200, base - lo + 10, 140), CFrame.new(x, (lo - 10 + base) / 2, z), stone, SLATE)
	block(m, Vector3.new(80, 200, 80), CFrame.new(x, base + 100, z), stone, SLATE)
	block(m, Vector3.new(34, 280, 34), CFrame.new(x, base + 340, z), stone, SLATE)
	block(m, Vector3.new(12, 110, 12), CFrame.new(x, base + 535, z), cap, SLATE)
	for i = 0, 2 do
		block(m, Vector3.new(2, 36, 6), CFrame.new(x + 40.5, base + 40 + i * 55, z + (i - 1) * 22), glow, NEON)
	end
	block(m, Vector3.new(2, 50, 8), CFrame.new(x + 17.5, base + 300, z), glow, NEON)
	for _, o in { { 80, 50, 260 }, { 80, -50, 300 }, { -80, 50, 220 }, { -80, -50, 240 } } do
		local sx, sz, h = x + o[1], z + o[2], o[3]
		block(m, Vector3.new(24, h, 24), CFrame.new(sx, base + h / 2, sz), stone, SLATE)
		block(m, Vector3.new(8, 70, 8), CFrame.new(sx, base + h + 35, sz), cap, SLATE)
		block(m, Vector3.new(2, 30, 5), CFrame.new(sx + 12.5, base + h - 50, sz), glow, NEON)
	end
	finish(m, myth, x, lo, z)
end

-- World Tree, Sylvana in the north-west: a tapering trunk on four roots, four limbs, a canopy with glowing motes.
do
	local x, z = -1900, -2100
	local lo, hi = span(x, z, 120)
	local m = landmark("WorldTree")
	local bark = Color3.fromRGB(92, 70, 52)
	local leaf = Color3.fromRGB(78, 150, 58) -- warmer than it looks up close: the blue haze cools it at 2.8k studs
	local glow = Color3.fromRGB(140, 255, 210)
	local y = lo - 20
	for _, s in { { 140, hi + 230 - y }, { 112, 250 }, { 92, 230 }, { 74, 190 } } do
		column(m, x, z, y, s[2], s[1], bark, WOOD)
		y += s[2]
	end
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local foot = Vector3.new(x, 0, z) + dir * 230
		limb(
			m,
			Vector3.new(x, hi + 50, z) + dir * 40,
			foot + Vector3.new(0, ground(foot.X, foot.Z) - 15, 0),
			54,
			bark,
			WOOD
		)
		limb(m, Vector3.new(x, y - 120, z) + dir * 30, Vector3.new(x, y + 40, z) + dir * 230, 44, bark, WOOD)
		ball(m, Vector3.new(x, y + 40, z) + dir * 230, 340, leaf, Enum.Material.Grass)
	end
	local crown = Vector3.new(x, y + 120, z)
	ball(m, crown, 520, leaf, Enum.Material.Grass)
	ball(m, Vector3.new(x + 30, y + 330, z - 20), 300, leaf, Enum.Material.Grass)
	local rng = Random.new(11)
	for _ = 1, 8 do -- motes on the crown's side facing the hub (south-east)
		local dir = Vector3.new(rng:NextNumber(0.1, 1), rng:NextNumber(-0.2, 0.8), rng:NextNumber(0.1, 1)).Unit
		ball(m, crown + dir * 262, 34, glow, NEON)
	end
	finish(m, myth, x, lo, z)
end

-- Draconic volcano, north-east: the terrain cone gets a glowing summit, a leaning smoke plume and lava runs.
do
	-- the crater centre and floor of continent_terrain's cone; searching for the highest ground found a spike
	local px, pz, peak = 2150, -2350, 416
	local m = landmark("DraconicVolcano")
	local lava = Color3.fromRGB(255, 100, 30)
	ball(m, Vector3.new(px, peak, pz), 90, lava, NEON)
	local smoke = Random.new(5)
	for i = 0, 9 do -- overlapping puffs from the summit up, leaning east (away from the hub)
		local d = 110 + i * 22 + smoke:NextNumber(-25, 25)
		local tone = Color3.fromRGB(96, 62, 48):Lerp(Color3.fromRGB(58, 54, 58), i / 9)
		local at = Vector3.new(
			px + i * 30 + smoke:NextNumber(-45, 45),
			peak + 30 + i * 72 + smoke:NextNumber(-12, 12),
			pz - i * 8 + smoke:NextNumber(-45, 45)
		)
		ball(m, at, d, tone, Enum.Material.SmoothPlastic, i * 0.03)
		if i <= 3 then
			ball(m, at + Vector3.new(-0.6, 0.3, 0.75).Unit * (d / 2 + 4), 14, lava, NEON)
		end
	end
	local toHub = Vector3.new(-px, 0, -pz).Unit
	for _, k in { -1, 1 } do -- down the flanks, not straight at the hub, where a run reads as a vertical line
		local dir = CFrame.Angles(0, math.rad(k * 45), 0):VectorToWorldSpace(toHub)
		local prev: Vector3? = nil
		for s = 0, 5 do
			local q = Vector3.new(px, 0, pz) + dir * (40 + s * 90)
			local point = Vector3.new(q.X, ground(q.X, q.Z) + 0.8, q.Z)
			if prev then
				local len = (point - prev).Magnitude
				block(m, Vector3.new(24, 2, len), CFrame.lookAt((prev + point) / 2, point), lava, NEON)
			end
			prev = point
		end
	end
	finish(m, myth, px, peak, pz)
end

-- Astral & Abyssal rift, south-east: a violet rift on the ground with crystal shards floating over it.
do
	local x, z = 1700, 1400
	local lo, hi = span(x, z, 120)
	local m = landmark("AstralRift")
	local h = hi - lo + 4
	piece(
		m,
		Enum.PartType.Cylinder,
		Vector3.new(h, 240, 240),
		CFrame.new(x, lo - 2 + h / 2, z) * UP,
		Color3.fromRGB(110, 40, 200),
		NEON
	)
	piece(
		m,
		Enum.PartType.Cylinder,
		Vector3.new(h + 0.6, 160, 160),
		CFrame.new(x, lo - 2 + h / 2 + 0.3, z) * UP,
		Color3.fromRGB(20, 10, 35),
		SLATE
	)
	local rng = Random.new(7)
	for i = 1, 9 do
		local a = math.rad(i * 137.5)
		local r = 60 + (i % 3) * 40
		local tall = rng:NextNumber(120, 300)
		local wide = rng:NextNumber(22, 46)
		local cf = CFrame.new(x + math.cos(a) * r, hi + 160 + i * 55, z + math.sin(a) * r)
			* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, math.pi), rng:NextNumber(-0.4, 0.4))
		local lit = i % 3 == 0
		block(
			m,
			Vector3.new(wide, tall, wide * 0.7),
			cf,
			if lit then Color3.fromRGB(160, 130, 255) else Color3.fromRGB(205, 195, 255),
			if lit then NEON else Enum.Material.Ice
		)
	end
	m.WorldPivot = CFrame.new(x, lo, z)
	m:ScaleTo(RIFT_SCALE)
	finish(m, myth, x, lo, z)
end

-- Harbour lighthouse, south-west: banded tower on a rock with a lit lantern.
do
	local x, z = -1700, 1500
	local lo, hi = span(x, z, 60)
	local m = landmark("HarbourLighthouse")
	local white = Color3.fromRGB(240, 238, 230)
	local red = Color3.fromRGB(190, 50, 45)
	column(m, x, z, lo - 15, hi - lo + 50, 120, Color3.fromRGB(100, 96, 90), Enum.Material.Rock)
	local y = hi + 35
	for i, s in { { 60, 130 }, { 54, 12 }, { 52, 120 }, { 48, 12 }, { 46, 90 } } do -- even rows are red bands
		column(m, x, z, y, s[2], s[1], if i % 2 == 0 then red else white, Enum.Material.SmoothPlastic)
		y += s[2]
	end
	column(m, x, z, y, 6, 64, Color3.fromRGB(50, 46, 44), METAL)
	y += 6
	column(m, x, z, y, 34, 36, Color3.fromRGB(255, 225, 150), NEON)
	y += 34
	ball(m, Vector3.new(x, y + 4, z), 42, red, Enum.Material.SmoothPlastic)
	m.WorldPivot = CFrame.new(x, lo, z)
	m:ScaleTo(LIGHTHOUSE_SCALE)
	finish(m, myth, x, lo, z)
end

game:GetService("ChangeHistoryService"):SetWaypoint("Place vista landmarks")
return table.concat(placed, "\n")
