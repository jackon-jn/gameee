--!strict
-- Builds the colour-coded greybox of the Unwritten hub (docs/MVP-SPEC.md, "The Unwritten hub") in
-- workspace.Map.SpawnHub: eight district Folders (CentralAltar, SpawnTerrace, TrainingGround, ForgeAndMarket,
-- InnAndCafe, GuildHall, FortifiedGates, LandscapingAndProps) with the tags and attributes the code reads. Run it
-- after unwritten_archive.luau, once through Studio MCP execute_luau in Edit:
-- require(game.ServerStorage.WorldTools.unwritten_greybox:Clone()). It can run again: pieces carried over from the old
-- map (attribute Carried = true) go back to SpawnHub._Carry, the district folders are destroyed and rebuilt, and the
-- carried pieces are placed again. North is -Z; the terrain floor is y = 2. Returns a summary string.

local CS = game:GetService("CollectionService")

local hub = (workspace :: any).Map.SpawnHub :: Folder
local DISTRICTS = {
	"CentralAltar",
	"SpawnTerrace",
	"TrainingGround",
	"ForgeAndMarket",
	"InnAndCafe",
	"GuildHall",
	"FortifiedGates",
	"LandscapingAndProps",
}
local TAGS = {
	"Readable",
	"MarketStall",
	"Bouncy",
	"FinestPlinth",
	"ForgeAnvil",
	"ElementSource",
	"LightningRod",
	"WeatherCentre",
	"TrainingDummy",
	"NightGlow",
	"Waystone",
	"BigBell",
	"StarLanding",
	"IntroCamera",
	"HiddenRune",
}

local C = Color3.fromRGB
local M = Enum.Material
local GOLD = C(255, 200, 50)
-- the one gold of every floor inlay (rune rings, plaza channels, the forge path): metal, not Neon, which reads as paint
local INLAY = C(214, 170, 70)
local CYAN = C(120, 220, 255)
local BRASS = C(180, 140, 70)
local WOOD = C(150, 105, 65)
local DARKWOOD = C(110, 75, 45)
local LIMESTONE = C(200, 190, 170)
local MARBLE = C(235, 230, 220)
local SLATE = C(120, 130, 140)
local COBBLE = C(160, 150, 135)

-- Re-run: carried pieces leave the districts before they are destroyed. -----------------------------------------------

local missing: { string } = {}
local carry = hub:FindFirstChild("_Carry") :: Folder?
local rescued: { Instance } = {}
for _, name in DISTRICTS do
	local f = hub:FindFirstChild(name)
	if f then
		for _, d in f:GetDescendants() do
			if d:GetAttribute("Carried") == true then
				table.insert(rescued, d)
			end
		end
	end
end
if #rescued > 0 and not carry then
	local c = Instance.new("Folder")
	c.Name = "_Carry"
	c.Parent = hub
	carry = c
end
for _, d in rescued do
	d.Parent = carry
end
for _, name in DISTRICTS do
	local f = hub:FindFirstChild(name)
	if f then
		f:Destroy()
	end
end

-- Helpers -------------------------------------------------------------------------------------------------------------

local function district(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f:SetAttribute("Owner", "jackon-jn")
	f.Parent = hub
	return f
end

local function sub(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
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
	local p: any = Instance.new(class :: any)
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Material = mat
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	-- shadows only where they read: not glowing parts, small props, flat slabs or the hundreds of merlons (mobile cost)
	if mat == M.Neon or math.max(size.X, size.Y, size.Z) < 3 or size.Y < 1 or string.find(name, "Merlon") then
		p.CastShadow = false
	end
	p.Parent = parent
	return p
end

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, mat: Enum.Material, color: Color3)
	return make("Part", parent, name, size, cf, mat, color)
end

-- a block standing on y = yb (its bottom), centred at x, z, turned by yaw
local function on(
	parent: Instance,
	name: string,
	size: Vector3,
	x: number,
	yb: number,
	z: number,
	mat: Enum.Material,
	color: Color3,
	yaw: number?
): BasePart
	return make(
		"Part",
		parent,
		name,
		size,
		CFrame.new(x, yb + size.Y / 2, z) * CFrame.Angles(0, yaw or 0, 0),
		mat,
		color
	)
end

-- cylinder whose axis is the local X axis of cf
local function cylAt(
	parent: Instance,
	name: string,
	r: number,
	h: number,
	cf: CFrame,
	mat: Enum.Material,
	color: Color3
): BasePart
	local p = make("Part", parent, name, Vector3.new(h, 2 * r, 2 * r), cf, mat, color)
	local q: any = p
	q.Shape = Enum.PartType.Cylinder
	return p
end

-- vertical cylinder of radius r and height h, bottom at yb
local function cyl(
	parent: Instance,
	name: string,
	r: number,
	h: number,
	x: number,
	yb: number,
	z: number,
	mat: Enum.Material,
	color: Color3
): BasePart
	return cylAt(parent, name, r, h, CFrame.new(x, yb + h / 2, z) * CFrame.Angles(0, 0, math.pi / 2), mat, color)
end

local function ball(
	parent: Instance,
	name: string,
	d: number,
	x: number,
	y: number,
	z: number,
	mat: Enum.Material,
	color: Color3
)
	local p = make("Part", parent, name, Vector3.new(d, d, d), CFrame.new(x, y, z), mat, color)
	local q: any = p
	q.Shape = Enum.PartType.Ball
	return p
end

-- a square-section beam from p0 to p1 (not vertical)
local function beam(
	parent: Instance,
	name: string,
	p0: Vector3,
	p1: Vector3,
	t: number,
	mat: Enum.Material,
	color: Color3
): BasePart
	return make(
		"Part",
		parent,
		name,
		Vector3.new(t, t, (p1 - p0).Magnitude),
		CFrame.lookAt((p0 + p1) / 2, p1),
		mat,
		color
	)
end

local function tag(inst: Instance, name: string, attrs: { [string]: any }?)
	CS:AddTag(inst, name)
	if attrs then
		for k, v in attrs do
			inst:SetAttribute(k, v)
		end
	end
end

local function hover(inst: Instance)
	inst:SetAttribute("Hover", true)
end

local function light(parent: Instance, range: number, brightness: number, color: Color3)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Parent = parent
end

local function emitter(parent: Instance, color: Color3, rate: number, speed: number, life: number, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.Rate = rate
	e.Lifetime = NumberRange.new(life)
	e.Speed = NumberRange.new(speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = 1
	e.Size = NumberSequence.new(size)
	e.Parent = parent
end

local function sign(part: BasePart, text: string, faces: { Enum.NormalId })
	for _, face in faces do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 50
		g.Parent = part
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		t.Font = Enum.Font.Garamond
		t.TextColor3 = C(70, 40, 20)
		t.Parent = g
	end
end

local function pol(cx: number, cz: number, r: number, a: number): (number, number)
	return cx + r * math.cos(a), cz + r * math.sin(a)
end

-- CFrame at (x, y, z) whose front (-Z) looks at (tx, tz)
local function facing(x: number, y: number, z: number, tx: number, tz: number): CFrame
	return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(tx, y, tz))
end

-- lamp post: brass post of height h, glass head tagged NightGlow with a warm light
local function lamp(parent: Instance, name: string, x: number, yb: number, z: number, h: number)
	on(parent, name .. "Post", Vector3.new(0.8, h, 0.8), x, yb, z, M.Metal, BRASS)
	local head = on(parent, name .. "Head", Vector3.new(1.6, 1.6, 1.6), x, yb + h, z, M.Glass, C(255, 220, 160))
	head.CastShadow = false
	tag(head, "NightGlow", { GlowColor = C(255, 190, 110) })
	light(head, 16, 1.2, C(255, 190, 110))
end

local function brazier(parent: Instance, name: string, x: number, yb: number, z: number, r: number): BasePart
	on(parent, name .. "Stand", Vector3.new(1, 3, 1), x, yb, z, M.Metal, C(60, 60, 65))
	local bowl = cyl(parent, name .. "Bowl", r, 1.2, x, yb + 3, z, M.Metal, C(50, 50, 55))
	local f = Instance.new("Fire")
	f.Size = 5
	f.Heat = 8
	f.Parent = bowl
	light(bowl, 14, 1.2, C(255, 150, 60))
	return bowl
end

-- a neon ring on a surface at yTop, with a disc of the surface colour over it so only the rim shows
local function ring(
	parent: Instance,
	name: string,
	x: number,
	yTop: number,
	z: number,
	r: number,
	glow: Color3,
	mat: Enum.Material,
	color: Color3
)
	cyl(parent, name, r, 0.1, x, yTop, z, M.Neon, glow)
	cyl(parent, name .. "Disc", r - 0.6, 0.1, x, yTop + 0.1, z, mat, color)
end

-- gable roof of two wedges. Ridge along axis ("X" or "Z"); width is the span across the ridge, oh the overhang.
-- A wedge's slope rises toward its local +Z, so its front (-Z) looks outward and the tall side meets the ridge.
local function roof(
	parent: Instance,
	name: string,
	cx: number,
	yb: number,
	cz: number,
	width: number,
	len: number,
	rise: number,
	axis: string,
	oh: number,
	mat: Enum.Material,
	color: Color3
)
	local d = width / 2 + oh
	for _, s in { -1, 1 } do
		local dir = if axis == "Z" then Vector3.new(s, 0, 0) else Vector3.new(0, 0, s)
		local pos = Vector3.new(cx, yb + rise / 2, cz) + dir * (d / 2)
		make("WedgePart", parent, name, Vector3.new(len, rise, d), CFrame.lookAt(pos, pos + dir), mat, color)
	end
end

-- merlons every ~4 studs from p0 to p1 (centres); withEnd adds one at p1
local function crenel(
	parent: Instance,
	name: string,
	p0: Vector3,
	p1: Vector3,
	size: Vector3,
	mat: Enum.Material,
	color: Color3,
	withEnd: boolean
)
	local n = math.max(1, math.ceil((p1 - p0).Magnitude / 4))
	for i = 0, (if withEnd then n else n - 1) do
		block(parent, name, size, CFrame.new(p0:Lerp(p1, i / n)), mat, color)
	end
end

-- A hanging cloth banner: top is the centre of its top edge, front the direction its face looks; a contrasting
-- diamond for the emblem.
local function banner(
	parent: Instance,
	name: string,
	top: Vector3,
	front: Vector3,
	h: number,
	cloth: Color3,
	mark: Color3
)
	local cf = CFrame.lookAt(top, top + front)
	block(parent, name .. "Bar", Vector3.new(6, 0.4, 0.4), cf, M.WoodPlanks, DARKWOOD)
	block(parent, name, Vector3.new(5, h, 0.2), cf * CFrame.new(0, -h / 2, 0), M.Fabric, cloth)
	block(
		parent,
		name .. "Mark",
		Vector3.new(2, 2, 0.1),
		cf * CFrame.new(0, -h * 0.4, -0.15) * CFrame.Angles(0, 0, math.pi / 4),
		M.Fabric,
		mark
	)
end

local function take(name: string): Instance?
	local c = if carry then carry:FindFirstChild(name) else nil
	if not c then
		table.insert(missing, name)
	end
	return c
end

-- Moves a carried model or part into parent, its box centred on (x, z) with the bottom on groundY. rot sets the
-- facing; without it the piece keeps the one it has.
local function stand(item: Instance?, parent: Instance, x: number, z: number, groundY: number, rot: CFrame?)
	if not item then
		return
	end
	local pv = item :: PVInstance
	local r = rot or (pv:GetPivot() - pv:GetPivot().Position)
	pv:PivotTo(CFrame.new(x, 0, z) * r)
	local center: CFrame, size: Vector3
	if pv:IsA("Model") then
		center, size = pv:GetBoundingBox()
	else
		local b: any = pv
		center, size = b.CFrame, b.Size
	end
	pv:PivotTo(pv:GetPivot() + Vector3.new(x - center.X, groundY - (center.Y - size.Y / 2), z - center.Z))
	item.Parent = parent
end

-- 1. CentralAltar -----------------------------------------------------------------------------------------------------

local TCX, TCZ = -135, 80
local TD = Vector2.new(-TCX, -TCZ).Unit -- XZ direction from the terrace toward the altar

local function altar()
	local A = district("CentralAltar")
	cyl(A, "PavingKerb", 50, 0.4, 0, 1.75, 0, M.Cobblestone, C(150, 136, 118))
	cyl(A, "Paving", 48, 0.4, 0, 1.8, 0, M.Pavement, C(225, 205, 165))
	for k = 0, 7 do
		local a = math.rad(22.5 + 45 * k)
		local mid = Vector3.new(math.cos(a), 0, math.sin(a)) * 39.5
		block(
			A,
			"PavingJoint",
			Vector3.new(17, 0.1, 0.5),
			CFrame.new(mid.X, 2.22, mid.Z) * CFrame.Angles(0, -a, 0),
			M.Slate,
			C(150, 136, 118)
		)
	end
	local tiers: { { any } } = {
		{ 30, 2.2, M.Marble, MARBLE },
		{ 22, 3.4, M.Sandstone, C(225, 205, 165) },
		{ 14, 4.6, M.Marble, MARBLE },
	}
	for i, t in tiers do
		cyl(A, "Tier" .. i, t[1], 1.2, 0, t[2], 0, t[3], t[4])
	end
	-- gold channels, one stretch per tier so each stays visible
	for _, dv in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) } do
		for _, seg in { { 22, 30, 3.4 }, { 14, 22, 4.6 } } do
			local mid = dv * ((seg[1] + seg[2]) / 2)
			local size = if dv.X ~= 0 then Vector3.new(8, 0.15, 1.2) else Vector3.new(1.2, 0.15, 8)
			block(A, "GoldChannel", size, CFrame.new(mid.X, seg[3] + 0.075, mid.Z), M.Metal, INLAY)
		end
	end
	-- low, so it hides nothing; it carries the read prompt, which could not reach the book up high
	local pedestal = on(A, "Pedestal", Vector3.new(5, 3, 5), 0, 5.8, 0, M.Marble, MARBLE)
	tag(pedestal, "Readable", { Page = "NarratorBook" })

	-- the hub's title object: an open book, big and high enough to read from the spawn terrace 160 studs away, its
	-- pages turned toward the terrace. Spine along local Z; local +Z points at the terrace and the far edge is raised.
	local bookCF = CFrame.new(0, 24, 0)
		* CFrame.Angles(0, math.atan2(-TD.X, -TD.Y), 0)
		* CFrame.Angles(math.rad(35), 0, 0)
	-- Persistent: the intro's second shot falls into this book, so every client must have it
	local book = Instance.new("Model")
	book.Name = "OpenBook"
	book.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	book.Parent = A
	local page
	for _, side in { -1, 1 } do
		local half = bookCF * CFrame.Angles(0, 0, math.rad(8 * side))
		local cover = block(
			book,
			"BookCover",
			Vector3.new(10.5, 1, 15),
			half * CFrame.new(5.25 * side, 0, 0),
			M.Fabric,
			C(120, 50, 40)
		)
		page = block(
			book,
			"BookPage",
			Vector3.new(9.8, 1.2, 14),
			half * CFrame.new(5.1 * side, 1.1, 0),
			M.Neon,
			C(255, 235, 180)
		)
		hover(cover)
		hover(page)
		-- players jumping off the dais must not land on (and stand on) the floating book
		cover.CanCollide = false
		page.CanCollide = false
	end
	block(book, "BookSpine", Vector3.new(1.2, 1.2, 15.4), bookCF * CFrame.new(0, -0.4, 0), M.Fabric, C(90, 35, 30)).CanCollide =
		false
	light(page, 30, 2, C(255, 200, 80))
	emitter(page, C(255, 210, 90), 10, 1, 3, 0.3)

	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * 27, sz * 27
			local B = sub(A, "Basin")
			-- the rim is four walls round a bed, so the water at y 3.6 shows
			on(B, "RimN", Vector3.new(12, 2, 1), x, 2, z - 5.5, M.Limestone, LIMESTONE)
			on(B, "RimS", Vector3.new(12, 2, 1), x, 2, z + 5.5, M.Limestone, LIMESTONE)
			on(B, "RimW", Vector3.new(1, 2, 10), x - 5.5, 2, z, M.Limestone, LIMESTONE)
			on(B, "RimE", Vector3.new(1, 2, 10), x + 5.5, 2, z, M.Limestone, LIMESTONE)
			on(B, "Bed", Vector3.new(10, 1.5, 10), x, 2, z, M.Limestone, C(150, 145, 135))
			local water = block(B, "Water", Vector3.new(10, 0.2, 10), CFrame.new(x, 3.6, z), M.Glass, C(90, 160, 190))
			water.Transparency = 0.35
			for i, o in { Vector2.new(-2, 1), Vector2.new(1.5, -1.5), Vector2.new(2, 2.2) } do
				cyl(B, "LilyPad" .. i, 0.9, 0.1, x + o.X, 3.7, z + o.Y, M.Grass, C(70, 140, 60))
			end
		end
	end

	for k = 0, 7 do
		local x, z = pol(0, 0, 36, math.rad(22.5 + k * 45))
		lamp(A, "PlazaLamp" .. k, x, 2.2, z, 10)
	end

	-- due west on the paving, between the dais (r 30) and the paving edge, clear of the lamps at (-33, +-14) and the
	-- basins on the diagonals; travellers land east of it, toward the dais
	local ws = take("Waystone_Vista")
	stand(ws, A, -45, 0, 2.2)
	local stone = if ws then ws:FindFirstChild("Stone", true) else nil
	if stone then
		stone:SetAttribute("Label", "Narrator's Square")
		stone:SetAttribute("Landing", Vector3.new(-36, 2.3, 0))
	end

	-- the old plaza star landing sat inside the new dais: put it on open ground west of it (it stays in StarLandings)
	local landings = hub:FindFirstChild("StarLandings")
	local sl3 = if landings then landings:FindFirstChild("StarLanding3") else nil
	if sl3 and sl3:IsA("BasePart") then
		sl3.Position = Vector3.new(-60, 2 + sl3.Size.Y / 2, 10)
	end

	local wc = block(A, "WeatherCentre", Vector3.new(2, 2, 2), CFrame.new(0, 3, 0), M.Plastic, C(255, 255, 255))
	wc.Transparency = 1
	wc.CanCollide = false
	wc.CanQuery = false
	wc.CanTouch = false
	tag(wc, "WeatherCentre")

	local cams: { [string]: CFrame } = {
		IntroCamera1 = CFrame.lookAt(Vector3.new(-30, 140, 60), Vector3.new(0, 24, 0)),
		IntroCamera2 = CFrame.lookAt(Vector3.new(-21, 36, 12), Vector3.new(0, 24, 0)), -- along the page normal
		IntroCamera3 = CFrame.lookAt(Vector3.new(-128, 32, 104), Vector3.new(-10, 6, -30)),
	}
	-- Persistent, so a joining client always has all three: the first is far beyond the streaming radius of the spawn
	local camModel = Instance.new("Model")
	camModel.Name = "IntroCameras"
	camModel.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	camModel.Parent = A
	for name, cf in cams do
		local cam: any = take(name)
		if cam then
			cam.CFrame = cf
			cam.Parent = camModel
		end
	end
end

-- 2. SpawnTerrace -----------------------------------------------------------------------------------------------------

local NORTH_FLIGHT = math.rad(-75) -- the terrace's north stairs, east of the storyteller stage's benches

local function terrace()
	local T = district("SpawnTerrace")
	local cx, cz = TCX, TCZ
	local dx, dz = TD.X, TD.Y -- toward the altar
	local da = math.atan2(dz, dx)
	cyl(T, "Body", 28, 10, cx, 2, cz, M.Limestone, C(215, 205, 185))
	cyl(T, "Cap", 28, 0.4, cx, 12, cz, M.Marble, C(240, 235, 225))

	for _, deg in { 90, 210, 330 } do
		local x, z = pol(cx, cz, 9, math.rad(deg))
		-- a gold metal inlay, not Neon: a glowing yellow band round a spawn pad reads as a UI selection ring
		cyl(T, "RuneRing", 4.5, 0.1, x, 12.4, z, M.Metal, INLAY)
		cyl(T, "RuneRingDisc", 3.9, 0.1, x, 12.5, z, M.Marble, C(245, 240, 230))
		-- eight runes inside the ring, a bar and a diamond in turn
		for k = 0, 7 do
			local rx, rz = pol(x, z, 3.3, math.rad(k * 45))
			local size = if k % 2 == 0 then Vector3.new(0.3, 0.04, 1) else Vector3.new(0.5, 0.04, 0.5)
			local turn = if k % 2 == 0 then -math.rad(k * 45) else math.rad(45)
			block(T, "SpawnRune", size, CFrame.new(rx, 12.62, rz) * CFrame.Angles(0, turn, 0), M.Metal, INLAY)
		end
		local sp: any = make(
			"SpawnLocation",
			T,
			"SpawnLocation",
			Vector3.new(6, 0.2, 6),
			-- 22 degrees east of north: the first frame after the intro holds the anvil, the Book and the north gate
			CFrame.new(x, 12.6, z) * CFrame.Angles(0, math.rad(-22), 0),
			M.Marble,
			C(245, 240, 230)
		)
		sp.Neutral = true
		-- invisible, 0.1 over the disc: the marble disc and its runes are the pad
		sp.Transparency = 1
		sp.Duration = 0
		sp.AllowTeamChangeOnTouch = false
	end

	-- two flights: the main one toward the altar, and a north one that lands a short walk south of the forge, which
	-- is the first thing a new player is sent to (players spawn facing north)
	local flights: { { name: string, angle: number } } =
		{ { name = "Step", angle = da }, { name = "NorthStep", angle = NORTH_FLIGHT } }
	for _, f in flights do
		local fx, fz = math.cos(f.angle), math.sin(f.angle)
		for i = 0, 9 do
			local top = 11.4 - i
			local r = 29 + 2 * i
			local px, pz = cx + fx * r, cz + fz * r
			local y = 2 + (top - 2) / 2
			block(
				T,
				f.name .. i,
				Vector3.new(20, top - 2, 2),
				CFrame.lookAt(Vector3.new(px, y, pz), Vector3.new(px + fx, y, pz + fz)),
				M.Limestone,
				C(205, 195, 175)
			)
		end
		-- side rails: the two flights splay apart, and stepping off a side would drop up to 10 studs
		for _, s in { -1, 1 } do
			local ox, oz = -fz * 10.45 * s, fx * 10.45 * s
			local p0 = Vector3.new(cx + fx * 28 + ox, 12.4, cz + fz * 28 + oz)
			local p1 = Vector3.new(cx + fx * 47 + ox, 2.9, cz + fz * 47 + oz)
			local len = (p1 - p0).Magnitude
			block(
				T,
				f.name .. "Rail",
				Vector3.new(0.8, 3, len),
				CFrame.lookAt(p0, p1) * CFrame.new(0, 1.5, -len / 2),
				M.Marble,
				MARBLE
			)
		end
	end

	local function gapOf(a: number, b: number): number
		return math.abs((a - b + math.pi) % (2 * math.pi) - math.pi)
	end
	for k = 0, 44 do
		local a = math.rad(k * 8)
		if gapOf(a, da) >= math.rad(22) and gapOf(a, NORTH_FLIGHT) >= math.rad(22) then
			local x, z = pol(cx, cz, 27.5, a)
			block(
				T,
				"Baluster" .. k,
				Vector3.new(1, 3, 4.6),
				CFrame.lookAt(Vector3.new(x, 13.9, z), Vector3.new(x - math.sin(a), 13.9, z + math.cos(a))),
				M.Marble,
				MARBLE
			)
		end
	end

	local sx, sz = cx + dx * 52, cz + dz * 52
	on(T, "SignPost", Vector3.new(1, 13, 1), sx, 2, sz, M.WoodPlanks, DARKWOOD)
	local arms: { { any } } = {
		{ 5.5, -125, -20, "To the Forge" },
		{ 7, 0, 0, "To Narrator's Altar" },
		{ 8.5, 105, 65, "To Training Ground" },
		{ 10, 170, 95, "To Wind Shrine" },
		{ 11.5, 0, -80, "To Town Gate" },
	}
	for i, a in arms do
		local dirv = Vector3.new(a[2] - sx, 0, a[3] - sz).Unit
		local pos = Vector3.new(sx, 2 + a[1], sz) + dirv * 3.5
		local arm = block(
			T,
			"SignArm" .. i,
			Vector3.new(6, 1, 0.4),
			CFrame.lookAt(pos, pos + dirv) * CFrame.Angles(0, math.pi / 2, 0),
			M.WoodPlanks,
			C(170, 125, 80)
		)
		sign(arm, a[4], { Enum.NormalId.Front, Enum.NormalId.Back })
	end

	-- map easel, front toward the altar... no: toward the centre of the terrace so a reader on the cap sees it
	local ex, ez = cx + dx * 20, cz + dz * 20
	local base = facing(ex, 0, ez, cx, cz)
	for _, lx in { -1.5, 1.5 } do
		block(T, "EaselLeg", Vector3.new(0.5, 3, 0.5), base * CFrame.new(lx, 12.4 + 1.5, 0), M.WoodPlanks, DARKWOOD)
	end
	-- a waist-high map table, tilted toward the reader: an upright board hid the altar from a spawn pad
	local board = block(
		T,
		"EaselBoard",
		Vector3.new(4, 0.4, 3),
		base * CFrame.new(0, 15.6, 0) * CFrame.Angles(math.rad(-25), 0, 0),
		M.WoodPlanks,
		C(190, 150, 100)
	)
	tag(board, "Readable", { Page = "TownMap" })

	for i, off in { 90, -90, 150, -150 } do
		local x, z = pol(cx, cz, 20, da + math.rad(off))
		block(T, "Bench" .. i, Vector3.new(6, 1.5, 2), facing(x, 13.15, z, cx, cz), M.WoodPlanks, WOOD)
	end
	for i, off in { 40, 140, -140 } do -- no planter at -40: that is the head of the north stairs
		local x, z = pol(cx, cz, 24, da + math.rad(off))
		on(T, "Planter" .. i, Vector3.new(4, 2, 4), x, 12.4, z, M.Limestone, LIMESTONE)
		on(T, "PlanterTop" .. i, Vector3.new(3.6, 1, 3.6), x, 14.4, z, M.Grass, C(80, 130, 60))
	end
	for i, off in { 25, -25, 165, -165 } do
		local x, z = pol(cx, cz, 25, da + math.rad(off))
		lamp(T, "TerraceLamp" .. i, x, 12.4, z, 7)
	end
	-- the -25 lamp already stands at one side of the north stair head; this one mirrors it
	local lx, lz = pol(cx, cz, 25, 2 * NORTH_FLIGHT - (da - math.rad(25)))
	lamp(T, "TerraceLamp5", lx, 12.4, lz, 7)

	-- straight cobbled path with a gold inlay from the foot of the north stairs to the forge forecourt, so the anvil
	-- (x -122) stays in view the whole way
	local foot = Vector3.new(cx + math.cos(NORTH_FLIGHT) * 49, 2.1, cz + math.sin(NORTH_FLIGHT) * 49)
	local forecourt = Vector3.new(foot.X, 2.1, -6)
	local len = (forecourt - foot).Magnitude
	local pathCF = CFrame.lookAt((foot + forecourt) / 2, forecourt)
	block(T, "ForgePath", Vector3.new(8, 0.3, len), pathCF, M.Cobblestone, COBBLE)
	block(T, "ForgePathInlay", Vector3.new(0.8, 0.3, len), pathCF + Vector3.new(0, 0.05, 0), M.Metal, INLAY)
end

-- 3. TrainingGround ---------------------------------------------------------------------------------------------------

local function training()
	local G = district("TrainingGround")
	on(G, "YardFloor", Vector3.new(70, 0.3, 50), 105, 2, 65, M.Ground, C(130, 100, 70))

	local function run(x1: number, z1: number, x2: number, z2: number)
		local n = math.ceil(Vector2.new(x2 - x1, z2 - z1).Magnitude / 7)
		for i = 0, n do
			on(
				G,
				"FencePost",
				Vector3.new(1, 4, 1),
				x1 + (x2 - x1) * i / n,
				2.3,
				z1 + (z2 - z1) * i / n,
				M.WoodPlanks,
				DARKWOOD
			)
		end
		for _, y in { 3, 4.5 } do
			beam(G, "FenceRail", Vector3.new(x1, y, z1), Vector3.new(x2, y, z2), 0.4, M.WoodPlanks, WOOD)
		end
	end
	run(70, 40, 140, 40)
	run(70, 90, 140, 90)
	run(140, 40, 140, 78) -- the east gap (z 78 to 90) lines up with the west gate gap and the shrine steps
	run(70, 40, 70, 55) -- the gate gap is z 55 to 67
	run(70, 67, 70, 90)

	local faceW = CFrame.lookAt(Vector3.zero, Vector3.new(-1, 0, 0))
	for i, x in { 92, 104, 116, 128 } do
		local d = take(if i == 4 then "DummyCounter" else "Dummy" .. i)
		stand(d, G, x, 50, 2.3, faceW)
		if d and d:IsA("Model") then
			d.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- a dummy never streams in half-built
		end
	end

	-- archery targets along the south fence, facing north, out of the line from the west gap to the shrine
	for i, x in { 100, 108, 116 } do
		local z = 84
		cylAt(
			G,
			"TargetDisc" .. i,
			2.5,
			0.5,
			CFrame.new(x, 7.3, z) * CFrame.Angles(0, math.pi / 2, 0),
			M.Fabric,
			C(200, 60, 50)
		)
		local top = Vector3.new(x, 8, z + 0.4)
		for _, foot in
			{ Vector3.new(x - 2.5, 2.3, z + 3.5), Vector3.new(x + 2.5, 2.3, z + 3.5), Vector3.new(x, 2.3, z + 5) }
		do
			beam(G, "TargetLeg", foot, top, 0.5, M.WoodPlanks, DARKWOOD)
		end
	end

	for i, p in { Vector3.new(72.5, 0, 47), Vector3.new(75, 0, 76), Vector3.new(110, 0, 43), Vector3.new(125, 0, 87) } do
		on(G, "HayBale" .. i, Vector3.new(4, 3, 3), p.X, 2.3, p.Z, M.Fabric, C(215, 185, 100), math.rad(i * 9))
	end

	local rack = block(G, "WeaponRack", Vector3.new(8, 5, 1.5), facing(80, 4.8, 72, 81, 72), M.WoodPlanks, WOOD)
	tag(rack, "Readable", { Page = "YardRack" })

	local bowl = brazier(G, "Brazier", 78, 2.3, 46, 1.7)
	tag(bowl, "ElementSource", { Element = "Pyro", Radius = 8 })

	on(G, "Trough", Vector3.new(6, 2, 2.4), 78, 2.3, 84, M.WoodPlanks, WOOD)
	local water = on(G, "TroughWater", Vector3.new(5.4, 0.1, 2), 78, 4.3, 84, M.Glass, C(70, 140, 200))
	water.Transparency = 0.3
	tag(water, "ElementSource", { Element = "Hydro", Radius = 6 })

	on(G, "RodMast", Vector3.new(1, 20, 1), 136, 2.3, 44, M.Metal, C(90, 90, 95))
	local tip = on(G, "Tip", Vector3.new(0.6, 1.6, 0.6), 136, 22.3, 44, M.Neon, C(150, 200, 255))
	tag(tip, "ElementSource", { Element = "Electro", Radius = 8 })
	tag(tip, "LightningRod")

	-- Wind Shrine
	local W = sub(G, "WindShrine")
	local sx, sz = 170, 95
	local tierList: { { any } } = {
		{ 20, 2, M.Slate, SLATE, 18.5 },
		{ 14, 3.5, M.Marble, MARBLE, 12.5 },
		{ 8, 5, M.Marble, MARBLE, 6.5 },
	}
	for i, t in tierList do
		cyl(W, "ShrineTier" .. i, t[1], 1.5, sx, t[2], sz, t[3], t[4])
		ring(W, "ShrineRing" .. i, sx, t[2] + 1.5, sz, t[5], CYAN, t[3], t[4])
	end
	for j = 0, 2 do
		local top = 2.5 + j * 0.5
		on(W, "ShrineStep" .. j, Vector3.new(1.5, top - 2, 8), 150.5 - 1.5 * (2 - j), 2, sz, M.Slate, SLATE)
	end
	for i, deg in { 45, 135, 225, 315 } do
		local x, z = pol(sx, sz, 17, math.rad(deg))
		-- 30 tall: tops at y 33.5, clear of the east wall (y 16) and its towers behind
		local cf = facing(x, 18.5, z, sx, sz)
		block(W, "Monolith" .. i, Vector3.new(3, 30, 2), cf, M.Slate, C(100, 110, 120))
		block(W, "MonolithStrip" .. i, Vector3.new(1, 24, 0.2), cf * CFrame.new(0, 0, -1.1), M.Neon, CYAN)
		for k, o in { -0.8, 0.8 } do
			local frag = block(
				W,
				"MonolithFragment" .. i .. k,
				Vector3.new(1.5, 2, 1),
				cf * CFrame.new(o, 16.5 + k * 2, 0) * CFrame.Angles(0.3 * k, 0.5, 0.2),
				M.Slate,
				C(100, 110, 120)
			)
			hover(frag)
		end
	end
	local stoneBlock = on(W, "ShrineStone", Vector3.new(3, 3, 3), sx, 6.5, sz, M.Marble, MARBLE)
	tag(stoneBlock, "Readable", { Page = "WindShrine" })
	local crystal = block(
		W,
		"CrystalCore",
		Vector3.new(5, 10, 5),
		CFrame.new(sx, 34, sz) * CFrame.Angles(0, math.pi / 4, 0), -- above the tree canopies on the line from spawn
		M.Neon,
		CYAN
	)
	hover(crystal)
	light(crystal, 30, 2, CYAN)
	emitter(crystal, CYAN, 10, 6, 2, 0.4)
end

-- 4. ForgeAndMarket ---------------------------------------------------------------------------------------------------

local function stall(F: Instance, id: string, x: number, z: number, toRoad: number)
	local S = sub(F, "Stall_" .. id)
	local base = CFrame.lookAt(Vector3.new(x, 2, z), Vector3.new(x, 2, z + toRoad)) -- front (-Z) faces the road
	for _, px in { -5.7, 5.7 } do
		for _, pz in { -3.7, 3.7 } do
			block(S, "Post", Vector3.new(0.6, 7, 0.6), base * CFrame.new(px, 3.5, pz), M.WoodPlanks, DARKWOOD)
		end
	end
	local counter = block(S, "Counter", Vector3.new(9, 3, 1.6), base * CFrame.new(0, 1.5, -3), M.WoodPlanks, WOOD)
	tag(counter, "MarketStall", { StallId = id })
	block(S, "BackShelf", Vector3.new(10, 4, 1), base * CFrame.new(0, 2, 3.5), M.WoodPlanks, DARKWOOD)
	local awn = base * CFrame.new(0, 7.2, 0) * CFrame.Angles(-math.rad(10), 0, 0) -- lower at the front
	local w = 12.4 / 6
	for i = 1, 6 do
		local col = if i % 2 == 1 then C(200, 60, 60) else C(235, 225, 200)
		block(S, "Awning" .. i, Vector3.new(w, 0.3, 8.4), awn * CFrame.new(-6.2 + w * (i - 0.5), 0, 0), M.Fabric, col)
	end
	local coll = block(
		S,
		"AwningCollider",
		Vector3.new(11.4, 0.3, 8.4),
		awn * CFrame.new(0, 0.3, 0),
		M.Plastic,
		C(255, 255, 255)
	)
	coll.Transparency = 1
	coll.CastShadow = false
	tag(coll, "Bouncy", { Power = 85 })
end

local function forge()
	local F = district("ForgeAndMarket")
	local STONE = C(150, 140, 130)
	on(F, "Forecourt", Vector3.new(28, 0.3, 28), -125, 2, -20, M.Cobblestone, COBBLE)

	-- forge building: x -170 to -140, z -46 to -10; the east wall has a 14 x 12 opening centred on z -28
	on(F, "ForgeWallW", Vector3.new(2, 18, 32), -169, 2, -28, M.Limestone, STONE)
	on(F, "ForgeWallN", Vector3.new(30, 18, 2), -155, 2, -45, M.Limestone, STONE)
	on(F, "ForgeWallS", Vector3.new(30, 18, 2), -155, 2, -11, M.Limestone, STONE)
	on(F, "ForgeWallEN", Vector3.new(2, 18, 9), -141, 2, -39.5, M.Limestone, STONE)
	on(F, "ForgeWallES", Vector3.new(2, 18, 9), -141, 2, -16.5, M.Limestone, STONE)
	on(F, "ForgeLintel", Vector3.new(2, 6, 14), -141, 14, -28, M.Limestone, STONE)
	on(F, "ForgeUpper", Vector3.new(30, 10, 36), -155, 20, -28, M.WoodPlanks, C(140, 100, 60))
	roof(F, "ForgeRoof", -155, 30, -28, 30, 36, 12, "Z", 1, M.Slate, C(110, 60, 50))
	on(F, "Chimney", Vector3.new(6, 56, 6), -165, 2, -40, M.Brick, C(120, 90, 80)) -- top y 58, above the roof ridge
	local smoke =
		block(F, "SmokeEmitter", Vector3.new(1, 1, 1), CFrame.new(-165, 58.5, -40), M.Plastic, C(255, 255, 255))
	smoke.Transparency = 1
	smoke.CanCollide = false
	smoke.CanQuery = false
	smoke.CanTouch = false
	-- a tall plume and a glowing chimney mouth, so the forge reads from the spawn terrace
	local plume = Instance.new("Smoke")
	plume.Size = 6
	plume.RiseVelocity = 8
	plume.Opacity = 0.25
	plume.Color = C(90, 85, 80)
	plume.Parent = smoke
	local flame = Instance.new("Fire")
	flame.Size = 4
	flame.Heat = 12
	flame.Parent = smoke
	light(smoke, 30, 2, C(255, 140, 60))
	on(F, "Furnace", Vector3.new(8, 6, 6), -148, 2, -28, M.Brick, C(120, 90, 80))
	local mouth = on(F, "FurnaceMouth", Vector3.new(0.2, 3, 4), -143.9, 2.5, -28, M.Neon, C(255, 120, 40))
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 8
	fire.Parent = mouth
	on(F, "Bellows", Vector3.new(3, 2, 4), -146, 2, -36, M.Fabric, C(110, 80, 50))

	-- Persistent: the forge's remotes name the anvil, and a client it has streamed out of would drop them (the
	-- legendary toast is for the whole server)
	local anvil = Instance.new("Model")
	anvil.Name = "Anvil"
	anvil.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	anvil.Parent = F
	-- a two-step stone dais, so a crowd can gather round and watch, and the anvil reads from further away
	cyl(F, "AnvilDais1", 9, 0.6, -122, 2.3, -20, M.Limestone, LIMESTONE)
	cyl(F, "AnvilDais2", 6, 0.6, -122, 2.9, -20, M.Limestone, LIMESTONE)
	on(anvil, "AnvilBase", Vector3.new(2, 3, 2), -122, 3.5, -20, M.Metal, C(60, 60, 65))
	local top = on(anvil, "AnvilTop", Vector3.new(3.2, 0.9, 1.6), -122, 6.5, -20, M.Metal, C(60, 60, 65))
	tag(top, "ForgeAnvil")
	cyl(F, "QuenchBarrel", 1.5, 3, -112, 2.3, -28, M.WoodPlanks, DARKWOOD)
	cyl(F, "QuenchWater", 1.3, 0.1, -112, 5.3, -28, M.Glass, C(70, 120, 170))
	on(F, "CoalHeap", Vector3.new(4, 1.5, 4), -132, 2.3, -30, M.Slate, C(30, 30, 30))
	for _, x in { -131, -113 } do -- either side of the lane from the forge path to the anvil
		local rack = block(F, "WeaponRack", Vector3.new(8, 5, 1.5), facing(x, 4.8, -9, x, -8), M.WoodPlanks, WOOD)
		tag(rack, "Readable", { Page = "ForgeRack" })
	end
	stand(take("StarLanding2"), F, -150, -2, 2) -- open grass south of the forge, out of the anvil queue

	local plinths: { { any } } = { { -130, 1, 5 }, { -137, 2, 4 }, { -113, 3, 3.5 } } -- clear of the path (x -126.3 to -118.3)
	for _, p in plinths do
		on(F, "PlinthBase" .. p[2], Vector3.new(6, 1, 6), p[1], 2, -4, M.Limestone, LIMESTONE)
		local pl = on(F, "Plinth" .. p[2], Vector3.new(4, p[3], 4), p[1], 3, -4, M.Marble, MARBLE)
		tag(pl, "FinestPlinth", { Place = p[2], ItemName = "", Rarity = "", Mutation = "", Forger = "" })
	end

	stall(F, "Weaponsmith", -68, -33, 1)
	stall(F, "Alchemist", -92, -33, 1)
	stall(F, "Provisioner", -68, -7, -1)
	stall(F, "Curio", -92, -7, -1)
end

-- 5. InnAndCafe -------------------------------------------------------------------------------------------------------

local function inn()
	local I = district("InnAndCafe")
	on(I, "InnGround", Vector3.new(36, 12, 24), -60, 2, -60, M.Limestone, C(200, 190, 170))
	on(I, "InnUpper", Vector3.new(38, 10, 26), -60, 14, -60, M.WoodPlanks, C(170, 130, 90))
	roof(I, "InnRoof", -60, 24, -60, 26, 38, 10, "X", 1, M.ClayRoofTiles, C(150, 70, 50))
	local glowWindow = function(name: string, size: Vector3, x: number, y: number, z: number)
		local w = block(I, name, size, CFrame.new(x, y, z), M.Glass, C(90, 110, 130))
		tag(w, "NightGlow", { GlowColor = C(255, 180, 100) })
	end
	for _, lv in { { 8, -41.8 }, { 19, -40.8 } } do
		for _, z in { -66, -50 } do
			glowWindow("WindowE", Vector3.new(0.3, 4, 3), lv[2], lv[1], z)
		end
	end
	for _, x in { -70, -50 } do
		glowWindow("WindowS", Vector3.new(3, 4, 0.3), x, 8, -47.8)
	end
	block(I, "SignBracket", Vector3.new(6, 0.4, 0.4), CFrame.new(-38, 16.2, -56), M.Metal, C(60, 60, 65))
	for _, x in { -40.6, -35.4 } do
		block(I, "SignChain", Vector3.new(0.2, 0.5, 0.2), CFrame.new(x, 16, -56), M.Metal, C(60, 60, 65))
	end
	local board = block(I, "InnSign", Vector3.new(6, 3, 0.4), CFrame.new(-38, 14.3, -56), M.WoodPlanks, C(170, 125, 80))
	sign(board, "The Traveler's Inn", { Enum.NormalId.Front, Enum.NormalId.Back })

	on(I, "PatioDeck", Vector3.new(14, 0.4, 20), -34, 2, -60, M.WoodPlanks, WOOD)
	for i, z in { -66, -60, -54 } do
		cyl(I, "PatioTableLeg" .. i, 0.4, 2.5, -33, 2.4, z, M.WoodPlanks, DARKWOOD)
		cyl(I, "PatioTable" .. i, 2, 0.3, -33, 4.9, z, M.WoodPlanks, WOOD)
	end

	local cx, cz = -20, -62
	for _, px in { -6, 6 } do
		for _, pz in { -5, 5 } do
			on(I, "PergolaPost", Vector3.new(1, 9, 1), cx + px, 2, cz + pz, M.WoodPlanks, DARKWOOD)
		end
	end
	for i = 0, 4 do
		on(I, "PergolaBeam", Vector3.new(14, 0.8, 0.8), cx, 11, cz - 5 + 2.5 * i, M.WoodPlanks, WOOD)
	end
	on(I, "CafeCounter", Vector3.new(8, 3.5, 2), cx, 2, cz - 3, M.WoodPlanks, WOOD)
	for i, x in { -24, -16 } do
		cyl(I, "CafeTableLeg" .. i, 0.4, 2.5, x, 2, cz + 2.5, M.WoodPlanks, DARKWOOD)
		cyl(I, "CafeTable" .. i, 1.5, 0.3, x, 4.5, cz + 2.5, M.WoodPlanks, WOOD)
	end
	local cafeSign =
		block(I, "CafeSign", Vector3.new(8, 2, 0.4), CFrame.new(cx, 9.4, cz + 5), M.WoodPlanks, C(170, 125, 80))
	sign(cafeSign, "Alche-Tech Cafe", { Enum.NormalId.Front, Enum.NormalId.Back })
	local lampBulb =
		block(I, "CafeLamp", Vector3.new(0.8, 0.8, 0.8), CFrame.new(cx, 10.2, cz), M.Neon, C(255, 200, 120))
	tag(lampBulb, "NightGlow", { GlowColor = C(255, 190, 110) })

	on(I, "Mailbox", Vector3.new(2, 4, 2), -42, 2, -40, M.Metal, C(60, 80, 140))
	local shelves = on(I, "VaultShelves", Vector3.new(8, 6, 2), -34, 2, -40, M.Metal, C(70, 70, 75))
	tag(shelves, "Readable", { Page = "Storage" })
	for i = 0, 5 do
		on(I, "VaultBox" .. i, Vector3.new(1.2, 1.2, 1.2), -34 + (i - 2.5) * 1.3, 8, -40, M.Metal, C(95, 95, 100))
	end
end

-- 6. GuildHall --------------------------------------------------------------------------------------------------------

local function guild()
	local H = district("GuildHall")
	on(H, "HallGround", Vector3.new(44, 14, 30), 140, 2, -20, M.Limestone, C(190, 185, 175))
	on(H, "HallUpper", Vector3.new(44, 12, 30), 140, 16, -20, M.WoodPlanks, C(120, 90, 70))
	roof(H, "HallRoof", 140, 28, -20, 30, 44, 11, "X", 1, M.Slate, C(70, 80, 100))
	on(H, "PorchFloor", Vector3.new(6, 1, 20), 115, 2, -20, M.Limestone, LIMESTONE)
	for i = 0, 3 do
		on(H, "PorchColumn" .. i, Vector3.new(1.5, 12, 1.5), 113.25, 3, -20 + (i - 1.5) * 6, M.Marble, MARBLE)
	end
	on(H, "PorchRoof", Vector3.new(7, 1, 22), 115, 15, -20, M.Slate, C(70, 80, 100))
	stand(take("BellFrame"), H, 100, -20, 2)

	-- bell tower
	on(H, "TowerShaft", Vector3.new(12, 38, 12), 124, 2, -40, M.Limestone, LIMESTONE)
	for _, px in { -5, 5 } do
		for _, pz in { -5, 5 } do
			on(H, "BelfryPost", Vector3.new(2, 12, 2), 124 + px, 40, -40 + pz, M.Limestone, LIMESTONE)
		end
	end
	on(H, "BellBeam", Vector3.new(10, 0.6, 0.6), 124, 51, -40, M.WoodPlanks, DARKWOOD)
	cyl(H, "TowerBell", 2, 4, 124, 46, -40, M.Metal, C(200, 160, 60))
	roof(H, "BelfryRoof", 124, 52, -40, 14, 14, 10, "X", 1, M.Slate, C(70, 80, 100))
	cylAt(H, "ClockFace", 3, 0.4, CFrame.new(117.8, 34, -40), M.Marble, MARBLE)

	-- on the hall front under the porch roof, between the two north columns: a board on posts in the porch walk
	-- stopped players walking along it
	local club = block(
		H,
		"BookClubBoard",
		Vector3.new(8, 6, 0.6),
		CFrame.lookAt(Vector3.new(117.6, 8, -26), Vector3.new(116, 8, -26)),
		M.WoodPlanks,
		C(190, 150, 100)
	)
	tag(club, "Readable", { Page = "BookClub" })

	-- library square
	on(H, "LibraryPaving", Vector3.new(34, 0.3, 24), 60, 2, -55, M.Cobblestone, COBBLE)
	for i, x in { 44, 52, 60, 68, 76 } do
		on(H, "LedgerPlinth" .. i, Vector3.new(3, 3, 3), x, 2.3, -64, M.Marble, MARBLE)
		on(H, "LedgerFigure" .. i, Vector3.new(2, 7, 2), x, 5.3, -64, M.Marble, C(225, 220, 210))
	end
	on(H, "LibraryTower", Vector3.new(10, 30, 10), 92, 2, -66, M.Limestone, LIMESTONE)
	for _, w in { { 97.1, -66, 0.2, 2 }, { 86.9, -66, 0.2, 2 }, { 92, -71.1, 2, 0.2 }, { 92, -60.9, 2, 0.2 } } do
		local win =
			block(H, "LibraryWindow", Vector3.new(w[3], 4, w[4]), CFrame.new(w[1], 24, w[2]), M.Neon, C(255, 215, 140))
		tag(win, "NightGlow", { GlowColor = C(255, 200, 110) })
	end

	local qb = CFrame.lookAt(Vector3.new(24, 0, -56), Vector3.new(23, 0, -56))
	for _, lx in { -4, 4 } do
		block(H, "QuestPost", Vector3.new(0.8, 10, 0.8), qb * CFrame.new(lx, 7, 0.5), M.WoodPlanks, DARKWOOD)
	end
	local quest =
		block(H, "QuestBoard", Vector3.new(10, 7, 0.8), qb * CFrame.new(0, 7.5, 0), M.WoodPlanks, C(190, 150, 100))
	tag(quest, "Readable", { Page = "QuestBoard" })
	roof(H, "QuestRoof", 24, 12, -56, 3, 12, 1.5, "Z", 0.3, M.Slate, C(70, 80, 100))
end

-- 7. FortifiedGates ---------------------------------------------------------------------------------------------------

local function gates()
	local W = district("FortifiedGates")
	local ST = C(196, 178, 148) -- the kit towers' limestone, so the walls and the Tower_A dressing match
	local COURSE = C(112, 104, 96)
	for _, sx in { -16, 16 } do
		on(W, "GateFooting", Vector3.new(12, 16, 12), sx, -14, -80, M.Limestone, ST)
		on(W, "GateTower", Vector3.new(12, 34, 12), sx, 2, -80, M.Limestone, ST)
		on(W, "GatePlinth", Vector3.new(12.8, 4, 12.8), sx, 0.5, -80, M.Slate, COURSE)
		on(W, "GateCoping", Vector3.new(12.6, 0.6, 12.6), sx, 35.45, -80, M.Slate, COURSE)
		local o = Vector3.new(sx, 37, -80)
		for _, e in { { -5, -5, 5, -5 }, { 5, -5, 5, 5 }, { 5, 5, -5, 5 }, { -5, 5, -5, -5 } } do
			crenel(
				W,
				"GateMerlon",
				o + Vector3.new(e[1], 0, e[2]),
				o + Vector3.new(e[3], 0, e[4]),
				Vector3.new(2, 2, 2),
				M.Limestone,
				ST,
				false
			)
		end
	end
	on(W, "GateLintel", Vector3.new(20, 8, 12), 0, 22, -80, M.Limestone, ST)
	for _, z in { -85, -75 } do
		crenel(
			W,
			"LintelMerlon",
			Vector3.new(-9, 31, z),
			Vector3.new(9, 31, z),
			Vector3.new(2, 2, 2),
			M.Limestone,
			ST,
			true
		)
	end
	-- open doors, hinged at x +-10 on the town face and swung 100 degrees into the town
	for _, s in { -1, 1 } do
		local phi = math.rad(100)
		local dirv = Vector3.new(-s * math.cos(phi), 0, math.sin(phi)) -- closed toward the centre, swung to +Z
		local hinge = Vector3.new(s * 10, 12, -74)
		local pos = hinge + dirv * 5
		block(
			W,
			"GateDoor",
			Vector3.new(10, 20, 1),
			CFrame.fromMatrix(pos, dirv, Vector3.yAxis),
			M.WoodPlanks,
			C(110, 75, 45)
		)
	end

	local function wall(x1: number, z1: number, x2: number, z2: number, out: number)
		local horizontal = z1 == z2
		local n = math.ceil(Vector2.new(x2 - x1, z2 - z1).Magnitude / 40)
		for i = 1, n do
			local a = Vector3.new(x1, 0, z1):Lerp(Vector3.new(x2, 0, z2), (i - 1) / n)
			local b = Vector3.new(x1, 0, z1):Lerp(Vector3.new(x2, 0, z2), i / n)
			local mid = (a + b) / 2
			local len = (b - a).Magnitude
			local size = if horizontal then Vector3.new(len, 32, 6) else Vector3.new(6, 32, len)
			block(W, "Wall", size, CFrame.new(mid.X, 0, mid.Z), M.Limestone, ST)
			local course = if horizontal then Vector3.new(0, 0, 0.8) else Vector3.new(0.8, 0, 0) -- overhang, both faces
			block(
				W,
				"WallPlinth",
				size + course + Vector3.new(0, 4 - 32, 0),
				CFrame.new(mid.X, 2.5, mid.Z),
				M.Slate,
				COURSE
			)
			-- 0.05 over the wall top so the walk has one surface, not two that flicker
			block(
				W,
				"WallCoping",
				size + course * 0.75 + Vector3.new(0, 0.6 - 32, 0),
				CFrame.new(mid.X, 15.75, mid.Z),
				M.Slate,
				COURSE
			)
			local off = if horizontal then Vector3.new(0, 17.5, out * 2.5) else Vector3.new(out * 2.5, 17.5, 0)
			local msize = if horizontal then Vector3.new(2, 3, 1) else Vector3.new(1, 3, 2)
			crenel(W, "WallMerlon", a + off, b + off, msize, M.Limestone, ST, i == n)
		end
	end
	wall(-200, -80, -22, -80, -1)
	-- the east run leaves postern gaps over the old stairs down to the riverside dock (S12 at x 60, S13 at x 156)
	wall(22, -80, 50, -80, -1)
	wall(70, -80, 146, -80, -1)
	wall(166, -80, 200, -80, -1)
	-- one stair up to the wall walk (top y 16) against the inner face east of the gate: a view over the bridge and the
	-- Wilds, and the hub's first climb
	for i = 0, 13 do
		local top = 3 + i
		on(W, "WallStair" .. i, Vector3.new(1.5, top - 2, 4), 47.25 - 1.5 * i, 2, -75, M.Limestone, ST)
	end
	for _, px in { 60, 156 } do
		on(W, "PosternLintel", Vector3.new(20, 8, 6), px, 8, -80, M.Limestone, ST)
		crenel(
			W,
			"WallMerlon",
			Vector3.new(px - 9, 17.5, -82.5),
			Vector3.new(px + 9, 17.5, -82.5),
			Vector3.new(2, 3, 1),
			M.Limestone,
			ST,
			true
		)
	end
	wall(-202, -80, -202, 122, -1)
	wall(202, -80, 202, 122, 1)

	local towers = {
		Vector2.new(-100, -80),
		Vector2.new(100, -80),
		Vector2.new(-200, -80),
		Vector2.new(200, -80),
		Vector2.new(-202, 25),
		Vector2.new(202, 25),
		Vector2.new(-202, 120),
		Vector2.new(202, 120),
	}
	for _, t in towers do
		cyl(W, "RoundTower", 7, 40, t.X, -16, t.Y, M.Limestone, ST)
		for k = 0, 7 do
			local x, z = pol(t.X, t.Y, 6, math.rad(k * 45))
			block(W, "TowerMerlon", Vector3.new(2, 2, 2), CFrame.new(x, 25, z), M.Limestone, ST)
		end
	end

	-- the five kingdoms' banners in a row on the town face of the gatehouse (towers and lintel, y 22 to 30), west to
	-- east: Noctis lies west, the Sanctum in the centre
	local kingdoms: { { any } } = {
		{ "Noctis", C(70, 30, 90), C(200, 40, 60) },
		{ "Sylvana", C(50, 110, 60), C(230, 210, 120) },
		{ "Solarian", C(245, 235, 210), C(230, 170, 40) },
		{ "Draconic", C(150, 35, 30), C(30, 25, 25) },
		{ "Astral", C(30, 50, 110), C(150, 220, 230) },
	}
	for i, k in kingdoms do
		banner(W, "Banner" .. k[1], Vector3.new(-30 + 10 * i, 30, -73.7), Vector3.new(0, 0, 1), 8, k[2], k[3])
	end
end

-- 8. LandscapingAndProps ----------------------------------------------------------------------------------------------

local function landscaping()
	local L = district("LandscapingAndProps")
	local R = sub(L, "Roads")
	local function road(name: string, size: Vector3, x: number, z: number)
		on(R, name, size, x, 1.95, z, M.Cobblestone, COBBLE)
	end
	road("GateRoad", Vector3.new(14, 0.3, 24), 0, -62)
	road("ArchwayRoad", Vector3.new(14, 0.3, 72), 0, 86)
	road("WestRoad", Vector3.new(64, 0.3, 14), -80, -20)
	road("EastRoad", Vector3.new(64, 0.3, 14), 80, -20)
	road("LibrarySpur", Vector3.new(36, 0.3, 10), 25, -55)
	-- spawn road: from (-40, 28) to the foot of the terrace stairs
	local roadA = Vector2.new(-40, 28)
	local roadB = Vector2.new(TCX, TCZ) + TD * 48
	local roadPerp = Vector2.new(-(roadB - roadA).Y, (roadB - roadA).X).Unit
	if roadPerp.Y < 0 then
		roadPerp = -roadPerp -- points toward +Z
	end
	local roads: { { any } } = {
		{ "SpawnRoad", roadA.X, roadA.Y, roadB.X, roadB.Y },
		{ "YardRoad", 36, 36, 70, 61 },
	}
	for _, r in roads do
		local a, b = Vector3.new(r[2], 2.1, r[3]), Vector3.new(r[4], 2.1, r[5])
		block(R, r[1], Vector3.new(14, 0.3, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), M.Cobblestone, COBBLE)
	end

	-- Sanctuary Archway; nothing at |x| 12 to 28 beyond z 112 (two rills come down the cliff there)
	for _, x in { -9.5, 9.5 } do
		on(L, "ArchPier", Vector3.new(4, 28, 6), x, 2, 126, M.Limestone, LIMESTONE)
		brazier(L, "ArchBrazier", x, 2, 117, 1.4)
	end
	on(L, "ArchTop", Vector3.new(23, 6, 6), 0, 28, 126, M.Limestone, LIMESTONE)

	-- event bulletin at (26, 100), front toward -X (the road)
	local bb = CFrame.lookAt(Vector3.new(26, 0, 100), Vector3.new(25, 0, 100))
	for i, lz in { -7, 0, 7 } do
		local at = bb * CFrame.new(-lz, 0, 0) -- local X runs along world -Z
		for _, lx in { -2.6, 2.6 } do
			block(L, "BulletinPost", Vector3.new(0.8, 11, 0.8), at * CFrame.new(lx, 7.5, 0.5), M.WoodPlanks, DARKWOOD)
		end
		local panel = block(
			L,
			"BulletinPanel" .. i,
			Vector3.new(6, 7, 0.6),
			at * CFrame.new(0, 7.5, 0),
			M.WoodPlanks,
			C(190, 150, 100)
		)
		if i == 2 then
			tag(panel, "Readable", { Page = "Bulletin" })
		end
		local top = (at * CFrame.new(0, 13, 0.25)).Position
		roof(L, "BulletinRoof", top.X, top.Y, top.Z, 2.4, 6.8, 1.2, "Z", 0.3, M.Slate, C(70, 80, 100))
	end

	-- Memory Book
	-- Memory Book: beside the gold path at the foot of the north stairs (on the terrace it hid the anvil from a pad)
	local mp = Vector2.new(TCX + math.cos(NORTH_FLIGHT) * 49 - 8.5, 26) -- 4 studs south of the north flight's rail
	local lectern = on(L, "Lectern", Vector3.new(3, 4, 2), mp.X, 2, mp.Y, M.Limestone, LIMESTONE)
	tag(lectern, "Readable", { Page = "MemoryBook" })
	on(L, "MemoryBook", Vector3.new(4, 0.6, 3), mp.X, 6, mp.Y, M.Fabric, C(80, 40, 30))
	local mpage = on(L, "MemoryPage", Vector3.new(3.8, 0.2, 2.8), mp.X, 6.6, mp.Y, M.Neon, C(255, 220, 130))
	light(mpage, 10, 1, C(255, 210, 110))

	-- Bloodline ring
	on(L, "BloodlinePedestal", Vector3.new(5, 3, 5), 40, 2, 80, M.Marble, MARBLE)
	local crystals = { C(220, 60, 60), C(70, 120, 255), C(80, 200, 110), C(170, 90, 230), C(255, 200, 50) }
	for i, col in crystals do
		local x, z = pol(40, 80, 9, math.rad(-90 + (i - 1) * 72))
		on(L, "BloodlineBase" .. i, Vector3.new(3, 1, 3), x, 2, z, M.Slate, C(90, 95, 105))
		on(L, "BloodlineCrystal" .. i, Vector3.new(1.6, 7, 1.6), x, 3, z, M.Neon, col)
	end

	-- storyteller stage
	cyl(L, "StageDeck", 8, 1.5, -160, 2, 30, M.WoodPlanks, WOOD)
	for ri, r in { 14, 18, 22 } do
		local n = math.floor(2 * math.pi * r / 3 / 7) + 1
		for i = 0, n - 1 do
			local a = math.rad(-60 + 120 * i / (n - 1))
			local x, z = pol(-160, 30, r, a)
			block(
				L,
				"StageBench" .. ri .. i,
				Vector3.new(6, 1.5, 2),
				facing(x, 2.75, z, -160, 30),
				M.WoodPlanks,
				DARKWOOD
			)
		end
	end

	-- two banners behind the deck, facing the benches and the path from the terrace's north stairs
	for i, z in { 24, 36 } do
		on(L, "StagePole" .. i, Vector3.new(0.8, 16, 0.8), -171, 2, z, M.WoodPlanks, DARKWOOD)
		banner(L, "StageBanner" .. i, Vector3.new(-170.4, 17, z), Vector3.new(1, 0, 0), 9, C(120, 35, 45), GOLD)
	end

	-- Club Court, east of the Guild Hall: where Book Clubs will raise their banners (blank for now)
	on(L, "ClubCourt", Vector3.new(28, 0.3, 36), 183, 1.95, -24, M.Cobblestone, COBBLE)
	on(L, "ClubStone", Vector3.new(4, 3, 4), 183, 2.25, -24, M.Marble, MARBLE)
	for i, p in { Vector2.new(171, -40), Vector2.new(195, -40), Vector2.new(171, -8), Vector2.new(195, -8) } do
		on(L, "ClubPole" .. i, Vector3.new(0.8, 16, 0.8), p.X, 2, p.Y, M.WoodPlanks, DARKWOOD)
		local front = Vector3.new(183 - p.X, 0, -24 - p.Y).Unit
		local top = Vector3.new(p.X, 17, p.Y) + front * 0.6
		banner(L, "ClubBanner" .. i, top, front, 9, C(225, 215, 190), C(200, 190, 165))
	end

	-- well and garden
	cyl(L, "Well", 3, 3, 55, 2, 108, M.Limestone, LIMESTONE)
	cyl(L, "WellWater", 2.4, 0.1, 55, 4.9, 108, M.Glass, C(40, 80, 120))
	for _, x in { 51.6, 58.4 } do
		on(L, "WellPost", Vector3.new(0.5, 6, 0.5), x, 2, 108, M.WoodPlanks, DARKWOOD)
	end
	roof(L, "WellRoof", 55, 8, 108, 8, 4, 2.5, "Z", 0.5, M.WoodPlanks, C(130, 80, 55))
	for i, p in { Vector3.new(55, 0, 101), Vector3.new(55, 0, 115), Vector3.new(47, 0, 108), Vector3.new(63, 0, 108) } do
		local size = if i <= 2 then Vector3.new(6, 1, 3) else Vector3.new(3, 1, 6)
		on(L, "FlowerBed" .. i, size, p.X, 2, p.Z, M.Grass, C(90, 140, 70))
	end

	local trees = {
		Vector2.new(104, -58),
		Vector2.new(115, -68),
		Vector2.new(175, -68),
		Vector2.new(190, -60),
		Vector2.new(-95, -68),
		Vector2.new(-115, -68),
		Vector2.new(-175, -68),
		Vector2.new(-190, -60),
		Vector2.new(-188, 0),
		Vector2.new(-188, 50),
		Vector2.new(-188, 75),
		Vector2.new(-188, 100),
		Vector2.new(188, 0),
		Vector2.new(188, 25),
		Vector2.new(188, 50),
		Vector2.new(40, 90),
		Vector2.new(-30, 95),
		Vector2.new(85, 112),
	}
	for i, t in trees do
		on(L, "TreeTrunk" .. i, Vector3.new(2, 10, 2), t.X, 2, t.Y, M.Wood, C(110, 80, 55))
		ball(L, "TreeCanopy" .. i, 12, t.X, 15, t.Y, M.Grass, C(80, 120, 60))
	end

	local lamps = {
		Vector2.new(-9, -62),
		Vector2.new(9, -62),
		Vector2.new(-9, 70),
		Vector2.new(9, 70),
		Vector2.new(-9, 100),
		Vector2.new(9, 100),
		Vector2.new(-52, -29),
		Vector2.new(-52, -11),
		Vector2.new(-108, -29),
		Vector2.new(60, -29),
		Vector2.new(60, -11),
		Vector2.new(100, -29),
		Vector2.new(100, -11),
	}
	for i, t in { 0.3, 0.7 } do
		local p = roadA:Lerp(roadB, t) + roadPerp * (if i == 1 then 9 else -9)
		table.insert(lamps, Vector2.new(p.X, p.Y))
	end
	for i, p in lamps do
		lamp(L, "RoadLamp" .. i, p.X, 2, p.Y, 10)
	end
end

-- Run -----------------------------------------------------------------------------------------------------------------

altar()
terrace()
training()
forge()
inn()
guild()
gates()
landscaping()

if carry and #carry:GetChildren() == 0 then
	carry:Destroy()
end

local lines: { string } = {}
for _, name in DISTRICTS do
	local f = hub:FindFirstChild(name)
	local n = 0
	if f then
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
	end
	table.insert(lines, name .. "=" .. n)
end
local spawns = 0
for _, d in workspace:GetDescendants() do
	if d:IsA("SpawnLocation") then
		spawns += 1
	end
end
local tagLines: { string } = {}
for _, t in TAGS do
	local n = 0
	for _, inst in CS:GetTagged(t) do
		if inst:IsDescendantOf(hub) then
			n += 1
		end
	end
	table.insert(tagLines, t .. "=" .. n)
end
return string.format(
	"parts: %s | SpawnLocations under workspace: %d (want 3) | tags under SpawnHub: %s | missing carried: %s",
	table.concat(lines, " "),
	spawns,
	table.concat(tagLines, " "),
	if #missing > 0 then table.concat(missing, ", ") else "none"
)
