--!strict
-- Spawn grove (2026-12-17): ancient trees, ground foliage, mossy ruins with ivy, ember braziers and dark gothic
-- silhouettes around the spawn gazebo and the Sanctuary Village. The south-south-east vista corridor (spawn pad ->
-- Meadowgate -> World Tree) stays clear, and tree silhouettes frame its edges. Canopies, grass, ferns, logs, small rocks
-- and ivy have CanCollide, CanTouch and CanQuery off; trunks, ruins, big boulders and braziers still collide.
-- Run through Studio MCP execute_luau in Edit. Each section sets its name as an attribute on Map.SpawnHub.SpawnGrove
-- and is skipped once set. Nothing that already exists is moved or removed; a spot is used only when no visible or
-- solid part is there.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local RUN = { "Frame", "Silhouettes", "Ruins", "Braziers", "Trees", "Clutter", "Flicker", "CrownGlow" }

local map: any = (workspace :: any).Map
local hub: any = map.SpawnHub
assert(hub:GetAttribute("Owner") == "jackon-jn", "SpawnHub is not ours to change")
local KIT: any = SS:WaitForChild("GameeeKit")
local terrain = workspace.Terrain
local rng = Random.new(20261217)

local root: Instance = hub:FindFirstChild("SpawnGrove")
	or (function()
		local f = Instance.new("Folder")
		f.Name = "SpawnGrove"
		f.Parent = hub
		return f
	end)()
local function folder(name: string): Instance
	local found = root:FindFirstChild(name)
	if found then
		return found
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = root
	return f
end

-- Geometry. Bearing b points along (sin b, 0, -cos b); north is -Z.
local PAD = Vector3.new(30, 0, 51) -- the south-south-east spawn pad (vista_hook.luau)
local W = Vector3.new(470, 0, 480) -- Meadowgate
local ROUTE = Vector3.new(W.X - PAD.X, 0, W.Z - PAD.Z).Unit -- the World Tree lies within 4 degrees of it
local RIGHT = Vector3.new(-ROUTE.Z, 0, ROUTE.X) -- right of the route, seen from the pad
local WEDGE = math.tan(math.rad(20)) -- half-width of the clear corridor
local GAZEBO_CLEAR = 64 -- studs from the origin: the gazebo and spawn pads
local PLAZA_R = 140 -- the round limestone plaza (Streets.Plaza); grass starts just past it
local HUB_HALF = 545 -- the hub square is 1,100 wide

local BARK = Color3.fromRGB(60, 46, 38)
local AMBER = {
	Color3.fromRGB(196, 128, 46),
	Color3.fromRGB(178, 104, 38),
	Color3.fromRGB(214, 156, 62),
	Color3.fromRGB(162, 112, 44),
	Color3.fromRGB(134, 120, 52), -- olive-gold, so the amber is not one flat colour
}
local GRASS = { Color3.fromRGB(176, 160, 84), Color3.fromRGB(150, 146, 70), Color3.fromRGB(196, 172, 98) }
local FERN = { Color3.fromRGB(52, 78, 46), Color3.fromRGB(64, 90, 50), Color3.fromRGB(46, 68, 42) }
local IVY = { Color3.fromRGB(50, 74, 42), Color3.fromRGB(62, 86, 46), Color3.fromRGB(44, 64, 40) }
local WEATHERED = Color3.fromRGB(96, 90, 84)
local SLATE = Color3.fromRGB(64, 62, 62)
local FIRE = Color3.fromRGB(255, 150, 70)
local GRASSY = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }

local KSIZE: { [string]: Vector3 } = {}
local function ksize(name: string): Vector3
	if not KSIZE[name] then
		KSIZE[name] = (KIT:WaitForChild(name) :: Model):GetExtentsSize()
	end
	return KSIZE[name]
end

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end
local function weighted(list: { any }): any
	local total = 0
	for _, e in list do
		total += e.weight
	end
	local roll = rng:NextNumber(0, total)
	for _, e in list do
		roll -= e.weight
		if roll <= 0 then
			return e
		end
	end
	return list[#list]
end
local function polar(r: number, deg: number): Vector3
	return Vector3.new(r * math.sin(math.rad(deg)), 0, -r * math.cos(math.rad(deg)))
end

-- Occupancy: axis-aligned boxes of every visible or solid part near the hub, in 16-stud cells. Parts that skip
-- spatial queries (CanQuery off) count too, which is why this is not GetPartBoundsInBox.
local CELL = 16
type Box = { lo: Vector3, hi: Vector3 }
local cells: { [number]: { Box } } = {}
local function key(cx: number, cz: number): number
	return (cx + 2048) * 4096 + (cz + 2048)
end
local function addBox(lo: Vector3, hi: Vector3)
	local box = { lo = lo, hi = hi }
	for cx = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
		for cz = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
			local k = key(cx, cz)
			local list = cells[k]
			if not list then
				list = {}
				cells[k] = list
			end
			table.insert(list, box)
		end
	end
end
local function extents(cf: CFrame, s: Vector3): (Vector3, Vector3)
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	local h = Vector3.new(
		math.abs(x.X) * s.X + math.abs(y.X) * s.Y + math.abs(z.X) * s.Z,
		math.abs(x.Y) * s.X + math.abs(y.Y) * s.Y + math.abs(z.Y) * s.Z,
		math.abs(x.Z) * s.X + math.abs(y.Z) * s.Y + math.abs(z.Z) * s.Z
	) / 2
	return cf.Position - h, cf.Position + h
end
local function addPart(p: BasePart)
	if p.Transparency >= 0.95 and not p.CanCollide then
		return -- zone volumes, sound anchors, markers
	end
	if math.abs(p.Position.X) > 800 or math.abs(p.Position.Z) > 800 then
		return
	end
	local lo, hi = extents(p.CFrame, p.Size)
	if hi.X - lo.X > 400 or hi.Z - lo.Z > 400 then
		return
	end
	addBox(lo, hi)
end
-- true when a visible or solid part is inside the box: half-width r round `at`, heights y0..y1 above at.Y
local function blocked(at: Vector3, r: number, y0: number, y1: number): boolean
	local lo = Vector3.new(at.X - r, at.Y + y0, at.Z - r)
	local hi = Vector3.new(at.X + r, at.Y + y1, at.Z + r)
	for cx = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
		for cz = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
			for _, b in cells[key(cx, cz)] or ({} :: { Box }) do
				if
					b.lo.X < hi.X
					and b.hi.X > lo.X
					and b.lo.Y < hi.Y
					and b.hi.Y > lo.Y
					and b.lo.Z < hi.Z
					and b.hi.Z > lo.Z
				then
					return true
				end
			end
		end
	end
	return false
end
-- A grove tree books its trunk and a narrow canopy core, so clutter fits under it and canopies may overlap a little.
local function addPlaced(m: Model)
	local trunk = m:GetAttribute("GroveTrunk")
	if typeof(trunk) == "number" then
		local at = m:GetPivot().Position
		addBox(at - Vector3.new(trunk, 0, trunk), at + Vector3.new(trunk, 12, trunk))
		local cf, size = m:GetBoundingBox()
		local c = m:GetAttribute("GroveCanopy") :: number
		addBox(Vector3.new(cf.X - c, at.Y + 14, cf.Z - c), Vector3.new(cf.X + c, cf.Y + size.Y / 2, cf.Z + c))
		return
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			addPart(p)
		end
	end
end

local scanned = 0
local function scan(container: Instance)
	if container:IsA("BasePart") then
		addPart(container)
	end
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") then
			addPart(d)
			scanned += 1
			if scanned % 8000 == 0 then
				task.wait()
			end
		end
	end
end
for _, child in workspace:GetChildren() do
	if child == map then
		for _, area in map:GetChildren() do
			if area.Name == "ZoneRegions" then
				continue
			elseif area == hub then
				for _, c in hub:GetChildren() do
					if c ~= root then
						scan(c)
					end
				end
			else
				scan(area)
			end
		end
	elseif child ~= terrain and not child:IsA("Camera") then
		scan(child)
	end
end
for _, f in root:GetChildren() do
	for _, m in f:GetChildren() do
		if m:IsA("Model") then
			addPlaced(m)
		end
	end
end

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { terrain }
-- The grassy terrain point under (x, z), or nil on paths, water, rock, steep ground, the spawn plaza or past the hub.
local function spot(x: number, z: number, anywhere: boolean?): Vector3?
	if Vector2.new(x, z).Magnitude < GAZEBO_CLEAR then
		return nil
	end
	if not anywhere and (math.abs(x) > HUB_HALF or math.abs(z) > HUB_HALF) then
		return nil
	end
	local hit = workspace:Raycast(Vector3.new(x, 1200, z), Vector3.new(0, -1600, 0), terrainOnly)
	if not hit or not GRASSY[hit.Material] or hit.Normal.Y < 0.88 then
		return nil
	end
	return hit.Position
end
-- The top of the plaza paving at (x, z), or nil off the plaza.
local plazaPart: BasePart = hub.Streets.Plaza
local plazaOnly = RaycastParams.new()
plazaOnly.FilterType = Enum.RaycastFilterType.Include
plazaOnly.FilterDescendantsInstances = { plazaPart }
local function paving(x: number, z: number): Vector3?
	local hit = workspace:Raycast(Vector3.new(x, 1200, z), Vector3.new(0, -1600, 0), plazaOnly)
	return if hit and hit.Normal.Y > 0.88 then hit.Position else nil
end
local function inCorridor(p: Vector3, margin: number): boolean
	local rel = Vector3.new(p.X - PAD.X, 0, p.Z - PAD.Z)
	local along = rel:Dot(ROUTE)
	if along < -25 - margin then
		return false
	end
	return (rel - ROUTE * along).Magnitude < math.max(28, along * WEDGE) + margin
end
-- Points on a widening spiral round `base`, the first one `base` itself.
local function spiral(base: Vector3, reach: number, steps: number): { Vector3 }
	local out = { base }
	for k = 1, steps do
		local d = reach * k / steps
		local a = k * 2.4
		table.insert(out, base + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
	end
	return out
end

local function part(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end
local function emitter(props: { [string]: any }, parent: Instance)
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
end
local function kit(name: string, scale: number, cf: CFrame, parent: Instance): Model
	local m = (KIT:WaitForChild(name) :: Model):Clone()
	m:SetAttribute("KitAsset", name)
	if scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanTouch = false
			if math.max(p.Size.X, p.Size.Y, p.Size.Z) < 4 then
				p.CastShadow = false
			end
		end
	end
	m.Parent = parent
	return m
end
local function dressing(m: Instance)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
		end
	end
end
local function weather(m: Instance, toward: Color3, amount: number)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Moss" and p.Name ~= "Ivy" then
			p.Color = p.Color:Lerp(toward, amount)
		end
	end
end
local function upright(p: Vector3, yaw: number, sink: number): CFrame
	return CFrame.new(p - Vector3.new(0, sink, 0)) * CFrame.Angles(0, yaw, 0)
end

-- Ivy: thin leafy strips from the ground up the side faces of a ruin, found by rays at the model from outside.
local function ivy(m: Model, count: number, wide: number): number
	local cf, size = m:GetBoundingBox()
	local base = m:GetPivot().Position.Y
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { m }
	local reach = math.max(size.X, size.Z) + 6
	local made = 0
	for _ = 1, count * 4 do
		if made >= count then
			break
		end
		local a = rng:NextNumber(0, 2 * math.pi)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local h = size.Y * rng:NextNumber(0.35, 0.8)
		local y = base + h / 2
		local hit = workspace:Raycast(Vector3.new(cf.X, y, cf.Z) + dir * reach, -dir * reach * 2, params)
		if hit and math.abs(hit.Normal.Y) < 0.45 then
			local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit
			local pos = Vector3.new(hit.Position.X, y, hit.Position.Z) + n * 0.15
			part({
				Name = "Ivy",
				Size = Vector3.new(rng:NextNumber(1.4, 3) * wide, h, 0.3),
				CFrame = CFrame.lookAt(pos, pos + n),
				Material = Enum.Material.SmoothPlastic,
				Color = pick(IVY),
			}, m)
			made += 1
		end
	end
	return made
end

local TREES = {
	{ name = "Autumn_A", lo = 1.3, hi = 1.8, weight = 40 },
	{ name = "Oak_A", lo = 1.3, hi = 1.7, weight = 25 },
	{ name = "Oak_C", lo = 1.2, hi = 1.5, weight = 15 },
	{ name = "DeadTree_A", lo = 1.9, hi = 2.5, weight = 20 }, -- the gnarled silhouettes
}
-- frame: the tree may lean its canopy into the corridor (it frames the view); its trunk stays out.
local function tryTree(name: string, scale: number, p: Vector3, parent: Instance, frame: boolean): Model?
	local size = ksize(name) * scale
	local half = math.max(size.X, size.Z) / 2
	local trunk = (if name == "DeadTree_A" then 2.5 else 3.5) * scale
	local canopy = half * 0.5
	if inCorridor(p, if frame then trunk + 4 else half * 0.7) then
		return nil
	end
	if blocked(p, trunk + 4, -0.5, 12) or blocked(p, canopy, 14, size.Y) then
		return nil
	end
	local cf = upright(p, rng:NextNumber(0, 2 * math.pi), 0.6 * scale)
	if name == "DeadTree_A" then
		cf *= CFrame.Angles(math.rad(rng:NextNumber(-4, 4)), 0, math.rad(rng:NextNumber(-4, 4)))
	end
	local m = kit(name, scale, cf, parent)
	m.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM -- a cheap stand-in once streamed out, so the framing holds from afar
	m:SetAttribute("GroveTrunk", trunk)
	m:SetAttribute("GroveCanopy", canopy)
	local leaf = pick(AMBER)
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			if q.Name:find("Leaf") then
				q.CanCollide = false
				q.CanQuery = false
				q.Color = if q.Name == "LeafDark" then leaf:Lerp(Color3.fromRGB(70, 46, 26), 0.35) else leaf
			elseif q.Name == "Bark" then
				q.Color = BARK:Lerp(Color3.fromRGB(30, 26, 24), rng:NextNumber(0, 0.3))
			end
		end
	end
	addPlaced(m)
	return m
end

local sections: { [string]: () -> string } = {}

-- Tree silhouettes on both edges of the corridor, 95 to 240 studs down the route (just past the plaza rim to the
-- terrace wall), 27 to 30 degrees off it.
function sections.Frame(): string
	local parent = folder("Frame")
	local plan: { { any } } = {
		{ 95, 27, "DeadTree_A", 2.4 },
		{ 140, 29, "Autumn_A", 1.7 },
		{ 185, 28, "Oak_A", 1.7 },
		{ 230, 30, "DeadTree_A", 2.6 },
	}
	local placed = 0
	for _, side in { -1, 1 } do
		for i, row in plan do
			local mirror = plan[#plan + 1 - i] -- the right side runs the kits in reverse, so the sides differ
			local name: string = if side > 0 then mirror[3] else row[3]
			local scale: number = if side > 0 then mirror[4] else row[4]
			local along = row[1] + (if side > 0 then 10 else 0)
			local base = PAD + ROUTE * along + RIGHT * side * along * math.tan(math.rad(row[2]))
			for _, q in spiral(base, 24, 24) do
				local p = spot(q.X, q.Z)
				if p and tryTree(name, scale, p, parent, true) then
					placed += 1
					break
				end
			end
		end
	end
	return `frame: {placed}/8 trees`
end

-- Huge dark ruins on the far flanks of the view and round the hub: arch, broken pillars, a wall.
function sections.Silhouettes(): string
	local parent = folder("Silhouettes")
	local plan: { { any } } = {
		{ PAD + ROUTE * 330 - RIGHT * 330 * math.tan(math.rad(40)), "Arch_Ruin_A", 3.0 },
		{ PAD + ROUTE * 300 + RIGHT * 300 * math.tan(math.rad(38)), "Pillar_Broken_A", 3.4 },
		{ PAD + ROUTE * 470 - RIGHT * 470 * math.tan(math.rad(44)), "Wall_Ruin_A", 2.8 },
		{ PAD + ROUTE * 450 + RIGHT * 450 * math.tan(math.rad(42)), "Pillar_Broken_A", 3.0 },
		{ polar(430, 300), "Arch_Ruin_A", 2.6 },
		{ polar(420, 20), "Pillar_Broken_A", 3.2 },
	}
	local placed, vines = 0, 0
	for _, row in plan do
		local name: string, scale: number = row[2], row[3]
		local size = ksize(name) * scale
		local half = math.max(size.X, size.Z) / 2
		for _, q in spiral(row[1], 60, 40) do
			local p = spot(q.X, q.Z, true)
			if p and not inCorridor(p, half) and not blocked(p, half * 0.8, -0.5, size.Y) then
				local face = CFrame.lookAt(p, Vector3.new(PAD.X, p.Y, PAD.Z)) -- the broad face toward the spawn
				local m = kit(name, scale, face - Vector3.new(0, 1.5, 0), parent)
				m.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
				weather(m, SLATE, 0.75)
				vines += ivy(m, 5, 2.2)
				addPlaced(m)
				placed += 1
				break
			end
		end
	end
	return `silhouettes: {placed}/{#plan}, {vines} ivy strips`
end

-- Five or six small ruin clusters in the village lawns: an anchor (wall, arch or pillar) with fallen columns,
-- broken pillars and rubble round it, darkened and hung with ivy.
function sections.Ruins(): string
	local parent = folder("Ruins")
	local bands = { { 70, 150 }, { 150, 300 }, { 150, 300 }, { 300, 520 }, { 300, 520 }, { 200, 450 } }
	local centres: { Vector3 } = {}
	local pieces, vines = 0, 0
	for _, band in bands do
		for _ = 1, 500 do
			local q = polar(rng:NextNumber(band[1], band[2]), rng:NextNumber(0, 360))
			local p = spot(q.X, q.Z)
			local far = true
			if p then
				for _, c in centres do
					if (c - p).Magnitude < 110 then
						far = false
						break
					end
				end
			end
			if p and far and not inCorridor(p, 30) and not blocked(p, 16, -0.5, 18) then
				table.insert(centres, p)
				local anchorName: string = pick({ "Wall_Ruin_A", "Arch_Ruin_A", "Pillar_Broken_A" })
				local anchor =
					kit(anchorName, rng:NextNumber(1.0, 1.3), upright(p, rng:NextNumber(0, 2 * math.pi), 0.8), parent)
				anchor:SetAttribute("GroveAnchor", true)
				weather(anchor, WEATHERED, 0.35)
				vines += ivy(anchor, 3, 1)
				addPlaced(anchor)
				pieces += 1
				for _, extra in { "Column_Fallen_A", "Pillar_Broken_A", "Rubble_A" } do
					for _ = 1, 12 do
						local a = rng:NextNumber(0, 2 * math.pi)
						local d = rng:NextNumber(10, 20)
						local e = spot(p.X + math.cos(a) * d, p.Z + math.sin(a) * d)
						local scale = if extra == "Pillar_Broken_A"
							then rng:NextNumber(0.8, 1.2)
							else rng:NextNumber(1.0, 1.4)
						local size = ksize(extra) * scale
						if
							e
							and not inCorridor(e, 6)
							and not blocked(e, math.max(size.X, size.Z) * 0.45, -0.5, size.Y)
						then
							local cf = upright(e, rng:NextNumber(0, 2 * math.pi), 0.4)
								* CFrame.Angles(math.rad(rng:NextNumber(-3, 3)), 0, math.rad(rng:NextNumber(-3, 3)))
							local m = kit(extra, scale, cf, parent)
							weather(m, WEATHERED, 0.35)
							if extra == "Rubble_A" then
								dressing(m) -- knee-high debris: walk through it
							else
								vines += ivy(m, if extra == "Pillar_Broken_A" then 2 else 1, 0.8)
							end
							addPlaced(m)
							pieces += 1
							break
						end
					end
				end
				break
			end
		end
	end
	return `ruins: {#centres} clusters, {pieces} pieces, {vines} ivy strips`
end

-- Iron braziers with a flickering warm light (tag TorchFlicker), flames, rising embers and the fire loop.
local function brazier(p: Vector3, parent: Instance): Model
	local m = kit("Brazier_A", 1.15, upright(p, rng:NextNumber(0, 2 * math.pi), 0.2), parent)
	local glow = m:FindFirstChild("Glow", true) :: BasePart
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Brightness = 1.6
	light.Color = FIRE
	light.Shadows = false
	light.Parent = glow
	CS:AddTag(light, "TorchFlicker")
	local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	emitter({
		Name = "Flames",
		Texture = "rbxasset://textures/particles/fire_main.dds",
		Rate = 16,
		Lifetime = NumberRange.new(0.45, 0.8),
		Speed = NumberRange.new(2, 3.5),
		SpreadAngle = Vector2.new(8, 8),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0.2) }),
		Color = ColorSequence.new(Color3.fromRGB(255, 176, 80), Color3.fromRGB(255, 84, 24)),
		LightEmission = 0.8,
		Transparency = fade,
		EmissionDirection = Enum.NormalId.Top,
	}, glow)
	emitter({
		Name = "Embers",
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 4,
		Lifetime = NumberRange.new(1.2, 2.4),
		Speed = NumberRange.new(2, 4.5),
		SpreadAngle = Vector2.new(22, 22),
		Acceleration = Vector3.new(0, 1.5, 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) }),
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 90, 30)),
		LightEmission = 1,
		Transparency = fade,
		EmissionDirection = Enum.NormalId.Top,
	}, glow)
	glow:SetAttribute("Loop", "FireLoop")
	glow:SetAttribute("Range", 34)
	CS:AddTag(glow, "AmbientLoop")
	addPlaced(m)
	return m
end

function sections.Braziers(): string
	local parent = folder("Braziers")
	local made = 0
	local anchors: { { at: Vector3, r: number } } = {}
	for _, m in folder("Ruins"):GetChildren() do
		if m:IsA("Model") and m:GetAttribute("GroveAnchor") then
			local size = m:GetExtentsSize()
			table.insert(anchors, { at = m:GetPivot().Position, r = math.max(size.X, size.Z) / 2 })
		end
	end
	local function near(base: Vector3, lo: number, hi: number, onPlaza: boolean?): boolean
		for _ = 1, 40 do
			local a = rng:NextNumber(0, 2 * math.pi)
			local d = rng:NextNumber(lo, hi)
			local x, z = base.X + math.cos(a) * d, base.Z + math.sin(a) * d
			local p = if onPlaza then paving(x, z) else spot(x, z)
			-- on the paving the box starts just above it, so the plaza itself does not count
			if p and not inCorridor(p, 4) and not blocked(p, 3.5, if onPlaza then 0.3 else -0.5, 8) then
				brazier(p, parent)
				made += 1
				return true
			end
		end
		return false
	end
	for i, a in anchors do
		if i <= 5 then
			near(a.at, a.r + 3, a.r + 10)
		end
	end
	-- four on the plaza rim: two flank the corridor where it leaves the plaza, two face the other avenues
	for _, deg in { 104, 164, 250, 330 } do
		near(polar(PLAZA_R - 9, deg), 0, 6, true)
	end
	return `braziers: {made}`
end

function sections.Trees(): string
	local parent = folder("Trees")
	local candidates: { Vector3 } = {}
	for x = -HUB_HALF, HUB_HALF, 12 do
		for z = -HUB_HALF, HUB_HALF, 12 do
			local q = Vector3.new(x + rng:NextNumber(-5, 5), 0, z + rng:NextNumber(-5, 5))
			if Vector2.new(q.X, q.Z).Magnitude >= PLAZA_R then
				table.insert(candidates, q)
			end
		end
	end
	for i = #candidates, 2, -1 do
		local j = rng:NextInteger(1, i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end
	local INNER_MAX, OUTER_MAX = 16, 36 -- inner: the ring just past the plaza rim
	local inner, outer = 0, 0
	for i, q in candidates do
		if inner >= INNER_MAX and outer >= OUTER_MAX then
			break
		end
		local isInner = Vector2.new(q.X, q.Z).Magnitude < PLAZA_R + 70
		if (isInner and inner < INNER_MAX) or (not isInner and outer < OUTER_MAX) then
			local p = spot(q.X, q.Z)
			if p then
				local kind = weighted(TREES)
				local scale = rng:NextNumber(kind.lo, kind.hi) * (if isInner then 0.9 else 1)
				if tryTree(kind.name, scale, p, parent, false) then
					if isInner then
						inner += 1
					else
						outer += 1
					end
				end
			end
		end
		if i % 400 == 0 then
			task.wait()
		end
	end
	return `trees: {inner} round the gazebo, {outer} in the village`
end

local CLUTTER = {
	{ name = "GrassTuft_A", lo = 2.0, hi = 2.8, weight = 30, kind = "grass" },
	{ name = "GrassTuft_B", lo = 2.2, hi = 3.0, weight = 22, kind = "grass" },
	{ name = "Bush_A", lo = 1.3, hi = 2.0, weight = 26, kind = "fern" },
	{ name = "Boulder_D", lo = 0.4, hi = 0.9, weight = 9, kind = "rock" },
	{ name = "RockCluster_A", lo = 0.5, hi = 0.8, weight = 6, kind = "rock" },
	{ name = "Stump_A", lo = 0.7, hi = 1.0, weight = 3, kind = "wood" },
	{ name = "FallenLog_A", lo = 0.8, hi = 1.1, weight = 4, kind = "wood" },
}
local LAWN = { CLUTTER[1], CLUTTER[2], CLUTTER[3] }
local counts: { [string]: number } = { grass = 0, fern = 0, rock = 0, wood = 0 }
local function clutter(p: Vector3, parent: Instance, list: { any }): boolean
	local c = weighted(list)
	local scale = rng:NextNumber(c.lo, c.hi)
	local size = ksize(c.name) * scale
	if blocked(p, math.max(size.X, size.Z) * 0.45, -0.5, size.Y) then
		return false
	end
	local sink = if c.kind == "rock" then size.Y * 0.2 else 0.25
	local m = kit(c.name, scale, upright(p, rng:NextNumber(0, 2 * math.pi), sink), parent)
	if not (c.kind == "rock" and size.Y >= 5) then
		dressing(m) -- only boulders taller than a step stay solid
	end
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			if c.kind == "grass" then
				q.Color = pick(GRASS)
				CS:AddTag(q, "WindSway")
			elseif c.kind == "fern" then
				local leaf = pick(FERN)
				q.Color = if q.Name == "LeafDark" then leaf:Lerp(Color3.fromRGB(20, 30, 20), 0.3) else leaf
				CS:AddTag(q, "WindSway")
			elseif c.kind == "rock" and q.Name ~= "Moss" then
				q.Color = q.Color:Lerp(Color3.fromRGB(80, 78, 74), 0.25)
			end
		end
	end
	addPlaced(m)
	counts[c.kind] += 1
	return true
end

-- Grass, ferns, mossy rocks and logs in the shade of every tree and ruin, then extra tall grass and ferns on the lawns
-- ringing the plaza.
function sections.Clutter(): string
	local parent = folder("Clutter")
	local anchors: { { at: Vector3, n: number, lo: number, hi: number } } = {}
	for _, f in { "Frame", "Trees", "Ruins", "Silhouettes" } do
		for _, m in folder(f):GetChildren() do
			if m:IsA("Model") then
				local big = f == "Silhouettes"
				table.insert(anchors, {
					at = m:GetPivot().Position,
					n = if big then 7 elseif f == "Ruins" then 3 else 4,
					lo = if big then 15 else 6,
					hi = if big then 40 else 22,
				})
			end
		end
	end
	for i, a in anchors do
		for _ = 1, a.n do
			for _ = 1, 6 do
				local ang = rng:NextNumber(0, 2 * math.pi)
				local d = rng:NextNumber(a.lo, a.hi)
				local p = spot(a.at.X + math.cos(ang) * d, a.at.Z + math.sin(ang) * d, true)
				if p and not inCorridor(p, 2) and clutter(p, parent, CLUTTER) then
					break
				end
			end
		end
		if i % 20 == 0 then
			task.wait()
		end
	end
	local lawn = 0
	for _ = 1, 400 do
		if lawn >= 60 then
			break
		end
		local q = polar(rng:NextNumber(PLAZA_R + 3, PLAZA_R + 90), rng:NextNumber(0, 360))
		local p = spot(q.X, q.Z)
		if p and not inCorridor(p, 2) and clutter(p, parent, LAWN) then
			lawn += 1
		end
	end
	return `clutter: {counts.grass} grass, {counts.fern} ferns, {counts.rock} rocks, {counts.wood} logs/stumps`
end

-- The fires that were already there (gazebo braziers, forge and tavern hearths) flicker too.
function sections.Flicker(): string
	local n = 0
	for _, l in hub:GetDescendants() do
		if
			l:IsA("PointLight")
			and l.Parent
			and (l.Parent.Name == "BrazierFlame" or l.Parent.Name == "HearthFire")
			and l.Name ~= "FillLight" -- WorldHearth's wide fill stays steady; only the core flickers
			and not CS:HasTag(l, "TorchFlicker")
		then
			CS:AddTag(l, "TorchFlicker")
			n += 1
		end
	end
	return `flicker: {n} existing fire lights tagged`
end

-- The World Tree's gold crown carries FarGlow: Ambience (client) turns it Neon in GlowColor only from afar, so it glows
-- through the hub's mist and keeps its leaf look up close.
function sections.CrownGlow(): string
	local landmarks = map:FindFirstChild("OpenWorld") and map.OpenWorld:FindFirstChild("Landmarks")
	local tree = landmarks and landmarks:FindFirstChild("WorldTree")
	if not tree then
		return "crown glow: no WorldTree landmark"
	end
	assert(map.OpenWorld:GetAttribute("Owner") == "jackon-jn", "OpenWorld is not ours to change")
	-- one gold per crown (GlowConfig.CROWN_TONES), so the far silhouette keeps its volume
	local tones = (require :: any)((game:GetService("ReplicatedStorage") :: any).Shared.GlowConfig:Clone()).CROWN_TONES
	local n = 0
	for _, p in tree:GetDescendants() do
		if p:IsA("BasePart") and p.Name:find("LeafGold") then
			p:SetAttribute("GlowColor", tones[string.match(p.Name, "^(WtCrown%u)") or ""] or tones.WtCrownC)
			CS:AddTag(p, "FarGlow")
			n += 1
		end
	end
	return `crown glow: {n} crown parts tagged FarGlow`
end

local report = { `scanned {scanned} parts` }
for _, name in RUN do
	if root:GetAttribute(name) then
		table.insert(report, name .. ": already done")
		continue
	end
	local ok, result = pcall(sections[name])
	if not ok then
		table.insert(report, name .. " FAILED: " .. tostring(result))
		break
	end
	root:SetAttribute(name, true)
	table.insert(report, name .. ": " .. result)
	task.wait()
end
local partsN, lights, emitters = 0, 0, 0
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") then
		partsN += 1
	elseif d:IsA("PointLight") then
		lights += 1
	elseif d:IsA("ParticleEmitter") then
		emitters += 1
	end
end
table.insert(report, `grove total: {partsN} parts, {lights} lights, {emitters} emitters`)
game:GetService("ChangeHistoryService"):SetWaypoint("Spawn grove build")
return table.concat(report, "\n")
