--!strict
-- Shared build helpers for the MapBuilder modules (Edit-mode only, never shipped). Every part is Anchored, gets a
-- look from aev_materials (MaterialVariant + tint) and keeps collision unless told otherwise. Positions are world
-- studs: north = -Z, Y = 0 is the hub grass. Builders flush often (Kit.flush) so Studio never freezes.
local Kit = {}

local LOOKS: any = (require :: any)((game:GetService("ServerStorage") :: any).WorldTools.aev_materials:Clone())
Kit.LOOKS = LOOKS

-- Hub hero kit looks, keyed by the Blender material suffix of tools/blender_build_kit.py. Variants are made by the materials builder.
do
	local M = Enum.Material
	local function look(material: Enum.Material, variant: string?, r: number, g: number, b: number)
		return { material = material, variant = variant, color = Color3.fromRGB(r, g, b) }
	end
	local hero: { [string]: any } = {
		HStone = look(M.Limestone, "Aev_CarvedStone", 190, 182, 170),
		HMarble = look(M.Marble, "Aev_WeatheredMarble", 226, 220, 206),
		HRoof = look(M.RoofShingles, "Aev_SlateRoofTiles", 150, 160, 180),
		HTimber = look(M.WoodPlanks, "Aev_AgedTimber", 170, 140, 115),
		HRock = look(M.Rock, "Aev_MossyRock", 200, 205, 190),
		HGold = look(M.Metal, "Aev_TarnishedGold", 235, 190, 100),
		HObs = look(M.Basalt, "Aev_ObsidianCrimson", 120, 110, 120),
		HGlass = look(M.SmoothPlastic, nil, 28, 32, 44),
		HCloth = look(M.Fabric, nil, 130, 26, 36),
		HPaper = look(M.SmoothPlastic, nil, 232, 220, 190),
		HIron = look(M.Metal, nil, 50, 50, 58),
		BanIvory = look(M.Fabric, nil, 236, 228, 206),
		BanObs = look(M.Fabric, nil, 26, 22, 30),
		BanCrimson = look(M.Fabric, nil, 150, 28, 44),
		BanGreen = look(M.Fabric, nil, 46, 96, 60),
		BanBlack = look(M.Fabric, nil, 20, 20, 22),
		BanEmber = look(M.Fabric, nil, 230, 92, 30),
		BanBlue = look(M.Fabric, nil, 26, 44, 110),
		BanSilver = look(M.Fabric, nil, 196, 204, 216),
	}
	for k, v in hero do
		LOOKS[k] = v
	end
	LOOKS.HRune = look(M.Slate, "Aev_RuneStone2", 86, 116, 112) -- InlayTeal's matte tint on a carved stone photo
end

-- A fresh copy of a shared module (Studio caches require by instance, and Rojo edits the same instance). The whole
-- folder is cloned, because some modules require a sibling.
function Kit.shared(name: string): any
	return (require :: any)((game:GetService("ReplicatedStorage") :: any).Shared:Clone()[name])
end

local RUNE_PARTS: { [string]: string } = Kit.shared("PBRMaterialRegistry").RUNE_PARTS -- part name -> look for "Rune" parts
local SHADOW_MIN_SIZE: number = Kit.shared("VisualDirection").SHADOW_MIN_SIZE -- smaller parts cast no shadow

-- Workspace.Map.<area>, created with its Owner attribute if missing.
function Kit.area(name: string, owner: string): Folder
	local map: Instance? = workspace:FindFirstChild("Map")
	if not map then
		local new = Instance.new("Folder")
		new.Name = "Map"
		new.Parent = workspace
		map = new
	end
	local existing = (map :: Instance):FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f:SetAttribute("Owner", owner)
	f.Parent = map
	return f
end

function Kit.folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if f and f:IsA("Folder") then
		return f
	end
	local new = Instance.new("Folder")
	new.Name = name
	new.Parent = parent
	return new
end

function Kit.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- A place waiting for a mesh (docs/spec/MESH_PLACEHOLDERS.md). `pivot` is the middle of its footprint on the ground.
function Kit.slot(parent: Instance, name: string, pivot: CFrame): Model
	local m = Kit.model(parent, name .. "Slot")
	m:SetAttribute("MeshSlot", name)
	m.WorldPivot = pivot
	return m
end

-- Where a meadow wood keeps WorldTerrain's dirt and leaf patches: on its flat floor, 200 studs clear of any village.
-- On hillsides, round villages and on open meadow (which the callers leave out themselves) they read as stains.
local villages = Kit.shared("Villages")
function Kit.woodFloor(x: number, z: number, slope: number): boolean
	for _, village in villages do
		if (Vector2.new(x, z) - village.centre).Magnitude < 200 then
			return false
		end
	end
	return slope < 0.25
end

-- Small detail: no shadow, and the lower quality tiers may hide it far away (tag FarCull).
function Kit.small(folder: Instance, part: BasePart): BasePart
	-- detail of a mesh slot stays inside it, so swapping the slot for its mesh takes the detail along
	local home = part.Parent
	local small = Kit.folder(if home and home:GetAttribute("MeshSlot") then home else folder, "Small")
	small:AddTag("FarCull")
	part.CastShadow = false
	part.Parent = small
	return part
end

-- Where flat meadow and Sylvana ground stays a dirt patch, for WorldTerrain and WorldGrass alike. `patch` is their
-- noise at scale 70; the fine term ragges the edge, which was a round blob without it.
function Kit.dirtPatch(x: number, z: number, patch: number): boolean
	return patch + 0.15 * math.noise(x / 17, z / 17, 1.7) > 0.45
end

-- How steep (rise over run) a meadow hill stays green, for WorldTerrain and WorldGrass alike; steeper ground is bare
-- cliff. The hills round the capital are the first thing a new player sees, and at 45 degrees they read as grey heaps.
-- The noise breaks a cliff's edge into ribs.
function Kit.grassSlope(x: number, z: number): number
	return 2.2 + math.noise(x / 40, z / 40, 5.9)
end

-- What a village shows in the first 30 s: a paved square round its waystone, a counter in front of each stall keeper,
-- a bench beside each work spot and a notice board by the meeting place. `box` paints and parents like the builder's
-- own; `ground` gives the standing height at a world X, Z. The square is painted; VillageGround widens it, adds lanes.
function Kit.furnish(
	village: any,
	ground: (number, number) -> number,
	box: (Vector3, CFrame, number, boolean) -> BasePart
)
	local function at(p: Vector2): Vector3
		return Vector3.new(p.X, ground(p.X, p.Y), p.Y)
	end
	local centre: Vector2, meeting: Vector2 = village.centre, village.meeting
	-- the ground of the square takes the road's cobbles: material only, heights stay. A rerun repaints the same columns.
	local y = ground(centre.X, centre.Y)
	for x = math.floor((centre.X - 24) / 4) * 4, centre.X + 24, 4 do
		for z = math.floor((centre.Y - 24) / 4) * 4, centre.Y + 24, 4 do
			if (Vector2.new(x + 2, z + 2) - centre).Magnitude <= 21 + 4 * math.noise(x / 9, z / 9, 0.5) then
				local column = Region3.new(Vector3.new(x, y - 16, z), Vector3.new(x + 4, y + 16, z + 4)):ExpandToGrid(4)
				for _, soft in { Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground } do
					workspace.Terrain:ReplaceMaterial(column, 4, soft, Enum.Material.Cobblestone)
				end
			end
		end
	end
	for _, spot in village.stalls :: { Vector2 } do
		local foot = at(spot + (meeting - spot).Unit * 4.6) -- clear of everyone who comes to stand round the spot
		local look = Vector3.new(meeting.X, foot.Y, meeting.Y)
		box(Vector3.new(7, 3, 2), CFrame.lookAt(foot, look) + Vector3.yAxis * 1.5, 128, true)
	end
	for _, spot in village.work :: { Vector2 } do
		local away = (spot - meeting).Unit
		local foot = at(spot + Vector2.new(-away.Y, away.X) * 4)
		local look = Vector3.new(spot.X, foot.Y, spot.Y)
		box(Vector3.new(5, 3, 2), CFrame.lookAt(foot, look) + Vector3.yAxis * 1.5, 128, false) -- may sit on a walk
	end
	local foot = at(meeting + (meeting - centre).Unit * 4)
	local facing = CFrame.lookAt(foot, Vector3.new(meeting.X, foot.Y, meeting.Y))
	for _, x in { -2.5, 2.5 } do
		box(Vector3.new(0.5, 6, 0.7), facing * CFrame.new(x, 3, 0), 90, false).CastShadow = false
	end
	box(Vector3.new(6, 3.4, 0.5), facing * CFrame.new(0, 4.4, 0), 205, false)
end

-- Removes every child of a folder so a builder can run again from scratch.
function Kit.clear(folder: Instance)
	for i, c in folder:GetChildren() do
		c:Destroy()
		if i % 200 == 0 then
			task.wait()
		end
	end
end

-- What a builder made, for its report: parts, triangles (box 12, wedge 8, cylinder 96, ball 400) and lights.
function Kit.tally(folder: Instance): string
	local parts, triangles, lights = 0, 0, 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			local shape = if d:IsA("Part") then d.Shape else nil
			triangles += d:GetAttribute("Tris") or if d:IsA("WedgePart")
				then 8
				elseif shape == Enum.PartType.Cylinder then 96
				elseif shape == Enum.PartType.Ball then 400
				else 12
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	return `{parts} parts, about {triangles} triangles, {lights} lights`
end

local pending = 0
-- Yields once every `every` parts so a long build never blocks Studio's main thread.
function Kit.flush(every: number?)
	pending += 1
	if pending >= (every or 150) then
		pending = 0
		task.wait()
	end
end

function Kit.apply(part: BasePart, lookName: string)
	if lookName == "Rune" then
		lookName = RUNE_PARTS[part.Name] or lookName -- kerbs, decks and pads each take their own stone
	end
	local look = LOOKS[lookName]
	assert(look, `Kit: unknown look {lookName}`)
	part.Material = look.material
	part.MaterialVariant = look.variant or ""
	part.Color = look.color
end

local PLAIN_STONE: any = Kit.shared("PBRMaterialRegistry").PLAIN_STONE

-- A visible stone part that names no variant shows the terrain's photo: it takes the registry's stone of the same
-- material and a colour as much lighter. Returns whether it did; a second call finds the variant and does nothing.
function Kit.stone(part: BasePart): boolean
	local stone = PLAIN_STONE[part.Material.Name]
	if not stone or part.MaterialVariant ~= "" or part.Transparency >= 1 then
		return false
	end
	local c, lift = part.Color, stone.lift
	part.MaterialVariant = stone.variant
	part.Color = Color3.new(math.min(1, c.R * lift), math.min(1, c.G * lift), math.min(1, c.B * lift))
	return true
end

-- Masonry on a part that was flat paint: the registry's ashlar, `color` lifted by what the map takes away (its mean is
-- about 0.6 grey), so the wall is as light as the paint was. A colour too light for that keeps its hue.
function Kit.masonry(part: BasePart, color: Color3)
	local r, g, b = color.R / 0.62, color.G / 0.6, color.B / 0.6
	local over = math.max(1, r, g, b)
	part.Material, part.MaterialVariant = Enum.Material.Limestone, PLAIN_STONE.Limestone.variant
	part.Color = Color3.new(r / over, g / over, b / over)
end

-- the parts of Sunder Gorge's ruined bridge (SurfaceArt) that are stone: all but its slate roofs and its plants
function Kit.isBridgeStone(name: string): boolean
	return name == "PillarBreak" or name ~= "BridgeRoof" and (name:match("^Bridge") or name:match("^Pier")) ~= nil
end

local function finish(
	p: BasePart,
	parent: Instance,
	name: string,
	cf: CFrame,
	lookName: string,
	collide: boolean?
): BasePart
	p.Name = name
	p.Anchored = true
	p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	Kit.apply(p, lookName)
	if math.max(p.Size.X, p.Size.Y, p.Size.Z) < SHADOW_MIN_SIZE then
		p.CastShadow = false
	end
	if collide == false then
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
	end
	p.Parent = parent
	Kit.flush()
	return p
end

function Kit.part(parent: Instance, name: string, size: Vector3, cf: CFrame, lookName: string, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Size = size
	return finish(p, parent, name, cf, lookName, collide) :: Part
end

-- A box from its min and max corners (axis aligned).
function Kit.box(parent: Instance, name: string, min: Vector3, max: Vector3, lookName: string, collide: boolean?): Part
	return Kit.part(parent, name, max - min, CFrame.new((min + max) / 2), lookName, collide)
end

function Kit.wedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	lookName: string,
	collide: boolean?
): WedgePart
	local p = Instance.new("WedgePart")
	p.Size = size
	return finish(p, parent, name, cf, lookName, collide) :: WedgePart
end

-- Upright cylinder standing on `base` (centre of its bottom face).
function Kit.column(
	parent: Instance,
	name: string,
	base: Vector3,
	height: number,
	diameter: number,
	lookName: string,
	collide: boolean?
): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, diameter, diameter)
	local cf = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	return finish(p, parent, name, cf, lookName, collide) :: Part
end

-- Flat disc lying on the ground: top face at y.
function Kit.disc(
	parent: Instance,
	name: string,
	centre: Vector2,
	y: number,
	diameter: number,
	thickness: number,
	lookName: string,
	collide: boolean?
): Part
	return Kit.column(
		parent,
		name,
		Vector3.new(centre.X, y - thickness, centre.Y),
		thickness,
		diameter,
		lookName,
		collide
	)
end

function Kit.ball(
	parent: Instance,
	name: string,
	centre: Vector3,
	diameter: number,
	lookName: string,
	collide: boolean?
): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * diameter
	return finish(p, parent, name, CFrame.new(centre), lookName, collide) :: Part
end

export type Opening = { at: number, w: number, h: number, sill: number? }

-- A straight wall from a to b (bottom centre-line points, same Y), `height` tall and `thick` deep, with door or
-- window openings. Each opening's `at` is its centre's distance from a along the wall, `sill` its bottom above the
-- wall base (0 for doors). Solid pieces fill around every opening, so collision matches what is drawn.
function Kit.wall(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	height: number,
	thick: number,
	lookName: string,
	openings: { Opening }?
): { Part }
	local length = (b - a).Magnitude
	local dir = (b - a).Unit
	local frame = CFrame.lookAt(a, a + dir) -- -Z along the wall, so distance d is at frame * (0, 0, -d)
	local parts: { Part } = {}
	local function piece(d0: number, d1: number, y0: number, y1: number)
		if d1 - d0 < 0.05 or y1 - y0 < 0.05 then
			return
		end
		local cf = frame * CFrame.new(0, (y0 + y1) / 2, -(d0 + d1) / 2)
		table.insert(parts, Kit.part(parent, name, Vector3.new(thick, y1 - y0, d1 - d0), cf, lookName))
	end
	local cuts: { Opening } = table.clone(openings or {})
	table.sort(cuts, function(x: Opening, y: Opening)
		return x.at < y.at
	end)
	local cursor = 0
	for _, o in cuts do
		local d0, d1 = o.at - o.w / 2, o.at + o.w / 2
		assert(d0 >= cursor - 0.01 and d1 <= length + 0.01, `Kit.wall {name}: opening at {o.at} does not fit`)
		local sill = o.sill or 0
		piece(cursor, d0, 0, height)
		piece(d0, d1, 0, sill)
		piece(d0, d1, sill + o.h, height)
		cursor = d1
	end
	piece(cursor, length, 0, height)
	return parts
end

-- Four walls of a rectangular room from its min corner (x0, y, z0) to (x1, z1); walls sit inside the rectangle.
-- `openings` per side: N (z0), S (z1), W (x0), E (x1); `at` is measured from the west end (N/S) or north end (W/E).
function Kit.room(
	parent: Instance,
	name: string,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y: number,
	height: number,
	thick: number,
	lookName: string,
	openings: { N: { Opening }?, S: { Opening }?, W: { Opening }?, E: { Opening }? }?
)
	local o: any = openings or {}
	local h = thick / 2
	Kit.wall(parent, name .. "N", Vector3.new(x0, y, z0 + h), Vector3.new(x1, y, z0 + h), height, thick, lookName, o.N)
	Kit.wall(parent, name .. "S", Vector3.new(x0, y, z1 - h), Vector3.new(x1, y, z1 - h), height, thick, lookName, o.S)
	Kit.wall(
		parent,
		name .. "W",
		Vector3.new(x0 + h, y, z0 + thick),
		Vector3.new(x0 + h, y, z1 - thick),
		height,
		thick,
		lookName,
		o.W
	)
	Kit.wall(
		parent,
		name .. "E",
		Vector3.new(x1 - h, y, z0 + thick),
		Vector3.new(x1 - h, y, z1 - thick),
		height,
		thick,
		lookName,
		o.E
	)
end

export type Rect = { x0: number, z0: number, x1: number, z1: number }

-- A horizontal slab with its top at `top`, covering the rectangle minus one optional rectangular hole (a stairwell).
function Kit.slab(parent: Instance, name: string, r: Rect, top: number, thick: number, lookName: string, hole: Rect?)
	local y0 = top - thick
	local function rect(x0: number, z0: number, x1: number, z1: number)
		if x1 - x0 > 0.05 and z1 - z0 > 0.05 then
			Kit.box(parent, name, Vector3.new(x0, y0, z0), Vector3.new(x1, top, z1), lookName)
		end
	end
	if not hole then
		rect(r.x0, r.z0, r.x1, r.z1)
		return
	end
	rect(r.x0, r.z0, r.x1, hole.z0) -- north strip
	rect(r.x0, hole.z1, r.x1, r.z1) -- south strip
	rect(r.x0, hole.z0, hole.x0, hole.z1) -- west of the hole
	rect(hole.x1, hole.z0, r.x1, hole.z1) -- east of the hole
end

-- A straight flight of solid steps. `foot` is the centre of the bottom step's front edge on the floor, `dir` the
-- horizontal climb direction, `rise` the total height. Steps are 1 stud high and `run` deep (default 1.6), each a
-- full block down to the floor so nothing can slip under them.
function Kit.stairs(
	parent: Instance,
	name: string,
	foot: Vector3,
	dir: Vector3,
	rise: number,
	width: number,
	lookName: string,
	run: number?
): number
	local r = run or 1.6
	local steps = math.max(1, math.round(rise))
	local h = rise / steps
	local flat = Vector3.new(dir.X, 0, dir.Z).Unit
	local frame = CFrame.lookAt(foot, foot + flat)
	for i = 1, steps do
		local top = h * i
		Kit.part(parent, name, Vector3.new(width, top, r), frame * CFrame.new(0, top / 2, -(i - 0.5) * r), lookName)
	end
	return steps * r -- horizontal length of the flight
end

-- Gabled roof over a rectangle: two sloped wedge halves meeting at the ridge along the long axis.
function Kit.gable(
	parent: Instance,
	name: string,
	r: Rect,
	eaveY: number,
	ridgeRise: number,
	overhang: number,
	lookName: string
)
	local x0, z0, x1, z1 = r.x0 - overhang, r.z0 - overhang, r.x1 + overhang, r.z1 + overhang
	local w, d = x1 - x0, z1 - z0
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	if w >= d then -- ridge runs east-west: slopes face north and south
		Kit.wedge(
			parent,
			name,
			Vector3.new(w, ridgeRise, d / 2),
			CFrame.new(cx, eaveY + ridgeRise / 2, cz - d / 4),
			lookName
		)
		Kit.wedge(
			parent,
			name,
			Vector3.new(w, ridgeRise, d / 2),
			CFrame.new(cx, eaveY + ridgeRise / 2, cz + d / 4) * CFrame.Angles(0, math.pi, 0),
			lookName
		)
	else -- ridge runs north-south (a wedge is high at its +Z end: turned +90 it is high at +X)
		Kit.wedge(
			parent,
			name,
			Vector3.new(d, ridgeRise, w / 2),
			CFrame.new(cx - w / 4, eaveY + ridgeRise / 2, cz) * CFrame.Angles(0, math.pi / 2, 0),
			lookName
		)
		Kit.wedge(
			parent,
			name,
			Vector3.new(d, ridgeRise, w / 2),
			CFrame.new(cx + w / 4, eaveY + ridgeRise / 2, cz) * CFrame.Angles(0, -math.pi / 2, 0),
			lookName
		)
	end
end

-- Tags an instance and sets its attributes (the systems find world objects only by tag and attribute).
function Kit.tag(inst: Instance, tag: string, attrs: { [string]: any }?): Instance
	inst:AddTag(tag)
	for k, v in (attrs or {}) :: { [string]: any } do
		inst:SetAttribute(k, v)
	end
	return inst
end

function Kit.light(part: BasePart, color: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = part
	return l
end

return Kit
