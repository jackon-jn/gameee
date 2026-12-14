--!strict
-- World QA for the four map rules: coplanar faces (z-fighting), props off the ground (floating or sunk, grounded by
-- raycast and tilted to the surface normal where the kind allows), solid props too close together or on a road, and
-- bindings (tag counts, ProximityPrompts boxed in). Each check returns a list a fix function acts on; fixes only move,
-- grow or archive (to ServerStorage.MapArchive.QA), never delete. The local Rojo project syncs it into
-- ServerStorage.WorldTools.qa_scan; run it from Studio MCP execute_luau in Edit (play mode for prompts made at runtime):
-- local Qa = require(game.ServerStorage.WorldTools.qa_scan:Clone()); local list = Qa.coplanar(workspace.Map) ...

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local Qa = {}

local EPS = 0.02 -- faces closer than this share a plane
local MIN_AREA = 0.25
local CELL = 64
local WALK = { [Enum.Material.Cobblestone] = true, [Enum.Material.Pavement] = true } -- road and paving terrain

-- Kinds by KitAsset prefix. solid: has a core other solids keep clear of; tilt: lean with the slope; embed: studs
-- sunk below the lowest ground under the core; sink: how far below the highest ground still reads as rooted.
type Kind = {
	solid: boolean,
	tilt: boolean,
	embed: number,
	sink: number,
	core: number,
	fix: boolean,
	water: boolean?,
	hard: boolean?, -- stands on built ground: measured at its centre only
}
local KINDS: { [string]: Kind } = {
	Oak = { solid = true, tilt = false, embed = 0.6, sink = 2.5, core = 0.3, fix = true },
	Pine = { solid = true, tilt = false, embed = 0.6, sink = 2.5, core = 0.3, fix = true },
	Autumn = { solid = true, tilt = false, embed = 0.6, sink = 2.5, core = 0.3, fix = true },
	Boulder = { solid = true, tilt = true, embed = 0.15, sink = 0.45, core = 0.35, fix = true },
	RockCluster = { solid = true, tilt = true, embed = 0.15, sink = 0.45, core = 0.35, fix = true },
	Stump = { solid = true, tilt = true, embed = 0.3, sink = 0.6, core = 0.35, fix = true },
	Bush = { solid = false, tilt = false, embed = 0.4, sink = 0.35, core = 0.25, fix = true },
	Flowers = { solid = false, tilt = true, embed = 0.1, sink = 0.5, core = 0.3, fix = true },
	GrassTuft = { solid = false, tilt = true, embed = 0.1, sink = 0.5, core = 0.3, fix = true },
	Mushrooms = { solid = false, tilt = true, embed = 0.1, sink = 0.4, core = 0.3, fix = true },
	Reeds = { solid = false, tilt = false, embed = 0.3, sink = 0.5, core = 0.3, fix = true },
	LilyPads = { solid = false, tilt = false, embed = 0.05, sink = 0.5, core = 0.3, fix = true, water = true },
	LampPost = { solid = true, tilt = false, embed = 0.2, sink = 0.08, core = 0.4, fix = true, hard = true },
	Brazier = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = true, hard = true },
	Statue = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = true, hard = true },
	House = { solid = true, tilt = false, embed = 0.5, sink = 0.08, core = 0.45, fix = false, hard = true },
	Tower = { solid = true, tilt = false, embed = 0.5, sink = 0.08, core = 0.45, fix = false, hard = true },
}

local function kindOf(model: Instance): (string?, Kind?)
	local kit = model:GetAttribute("KitAsset")
	if typeof(kit) ~= "string" then
		return nil, nil
	end
	local prefix = string.match(kit, "^(%a+)")
	return kit, if prefix then KINDS[prefix] else nil
end

local function archive(inst: Instance)
	local root: Instance = ServerStorage:FindFirstChild("MapArchive") or Instance.new("Folder")
	root.Name = "MapArchive"
	root.Parent = ServerStorage
	local qa: Instance = root:FindFirstChild("QA") or Instance.new("Folder")
	qa.Name = "QA"
	qa.Parent = root
	inst:SetAttribute("QaFrom", if inst.Parent then inst.Parent:GetFullName() else "?")
	inst.Parent = qa
end

-- Coplanar faces ---------------------------------------------------------------------------------------------------

export type Coplanar = { a: BasePart, b: BasePart, axis: number, sign: number, area: number, dup: boolean }

local function axisAligned(cf: CFrame): boolean
	for _, v in { cf.XVector, cf.YVector, cf.ZVector } do
		if math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) < 0.9995 then
			return false
		end
	end
	return true
end

local function worldHalf(part: BasePart): Vector3
	local cf, h = part.CFrame, part.Size / 2
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	return Vector3.new(
		math.abs(x.X) * h.X + math.abs(y.X) * h.Y + math.abs(z.X) * h.Z,
		math.abs(x.Y) * h.X + math.abs(y.Y) * h.Y + math.abs(z.Y) * h.Z,
		math.abs(x.Z) * h.X + math.abs(y.Z) * h.Y + math.abs(z.Z) * h.Z
	)
end

local function comp(v: Vector3, k: number): number
	return if k == 1 then v.X elseif k == 2 then v.Y else v.Z
end

-- Faces of b that share a plane and an outward normal with a face of a, measured in a's frame.
local function compare(a: BasePart, b: BasePart, out: { Coplanar })
	local rel = a.CFrame:ToObjectSpace(b.CFrame)
	if not axisAligned(rel) then
		return
	end
	local ah = a.Size / 2
	local bh = worldHalf({ CFrame = rel, Size = b.Size } :: any)
	local c = rel.Position
	local dup = c.Magnitude < EPS and (ah - bh).Magnitude < EPS
	for k = 1, 3 do
		for _, s in { 1, -1 } do
			if math.abs(s * comp(ah, k) - (comp(c, k) + s * comp(bh, k))) < EPS then
				local area = 1
				for u = 1, 3 do
					if u ~= k then
						local lo = math.max(-comp(ah, u), comp(c, u) - comp(bh, u))
						local hi = math.min(comp(ah, u), comp(c, u) + comp(bh, u))
						area *= math.max(0, hi - lo)
					end
				end
				if area > MIN_AREA then
					table.insert(out, { a = a, b = b, axis = k, sign = s, area = area, dup = dup })
				end
			end
		end
	end
end

function Qa.coplanar(root: Instance): { Coplanar }
	local parts: { BasePart } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Part") and d.Shape == Enum.PartType.Block and d.Transparency < 1 then
			table.insert(parts, d)
		end
	end
	local grid: { [number]: { number } } = {}
	local boxes: { { lo: Vector3, hi: Vector3 } } = {}
	for i, p in parts do
		local h = worldHalf(p)
		local lo, hi = p.Position - h, p.Position + h
		boxes[i] = { lo = lo, hi = hi }
		for gx = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
			for gz = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
				local key = gx * 100003 + gz
				local list = grid[key] or {}
				grid[key] = list
				table.insert(list, i)
			end
		end
	end
	local seen: { [number]: boolean } = {}
	local out: { Coplanar } = {}
	for _, list in grid do
		for x = 1, #list do
			for y = x + 1, #list do
				local i, j = math.min(list[x], list[y]), math.max(list[x], list[y])
				local key = i * 1000003 + j
				if not seen[key] then
					seen[key] = true
					local p, q = boxes[i], boxes[j]
					if
						p.lo.X <= q.hi.X + EPS
						and q.lo.X <= p.hi.X + EPS
						and p.lo.Y <= q.hi.Y + EPS
						and q.lo.Y <= p.hi.Y + EPS
						and p.lo.Z <= q.hi.Z + EPS
						and q.lo.Z <= p.hi.Z + EPS
					then
						compare(parts[i], parts[j], out)
					end
				end
			end
		end
	end
	return out
end

-- The local axis of p closest to a world direction, as 1, 2 or 3.
local function axisOf(p: BasePart, dir: Vector3): number
	local axes = { p.CFrame.XVector, p.CFrame.YVector, p.CFrame.ZVector }
	local k = 1
	for i = 2, 3 do
		if math.abs(axes[i]:Dot(dir)) > math.abs(axes[k]:Dot(dir)) then
			k = i
		end
	end
	return k
end

local function unit(k: number): Vector3
	return if k == 1 then Vector3.xAxis elseif k == 2 then Vector3.yAxis else Vector3.zAxis
end

-- Sets p's extent along world direction dir (one of its axes) to [lo, hi], measured from its centre along dir.
local function setExtent(p: BasePart, dir: Vector3, lo: number, hi: number)
	local k = axisOf(p, dir)
	local cf, size = p.CFrame, p.Size
	p.Size = size + unit(k) * ((hi - lo) - comp(size, k))
	p.CFrame = cf + dir * ((lo + hi) / 2)
end

-- If b lies inside a on two of a's axes and runs out of a on one side of the third, cut b back to a's face there.
-- The union of the two stays the same (stacked stair blocks, overlapping wall runs), and the shared faces go away.
local function trim(a: BasePart, b: BasePart): boolean
	local rel = a.CFrame:ToObjectSpace(b.CFrame)
	if not axisAligned(rel) then
		return false
	end
	local ah = a.Size / 2
	local bh = worldHalf({ CFrame = rel, Size = b.Size } :: any)
	local c = rel.Position
	for k = 1, 3 do
		local inside = true
		for u = 1, 3 do
			if
				u ~= k
				and (comp(c, u) - comp(bh, u) < -comp(ah, u) - EPS or comp(c, u) + comp(bh, u) > comp(ah, u) + EPS)
			then
				inside = false
			end
		end
		if inside then
			local lo, hi, half = comp(c, k) - comp(bh, k), comp(c, k) + comp(bh, k), comp(ah, k)
			local newLo, newHi
			if lo >= -half - EPS and lo < half - EPS and hi > half + EPS then
				newLo, newHi = half, hi
			elseif hi <= half + EPS and hi > -half + EPS and lo < -half - EPS then
				newLo, newHi = lo, -half
			end
			if newLo and newHi - newLo > 0.05 then
				local dir = (a.CFrame - a.Position):VectorToWorldSpace(unit(k))
				setExtent(b, dir, newLo - comp(c, k), newHi - comp(c, k))
				return true
			end
		end
	end
	return false
end

local function plain(p: BasePart): boolean
	return #p:GetTags() == 0 and #p:GetChildren() == 0
end

-- Fixes coplanar faces in passes until none change: archive exact duplicates, trim where one part runs out of the
-- other, else grow the smaller face out along its normal (more far from the plaza, where depth precision falls off).
-- Faces pointing down are left (they sit on the ground). Tagged parts and parts with children are never changed.
-- Returns archived, trimmed, grown, and the pairs left.
function Qa.fixCoplanar(root: Instance, passes: number): (number, number, number, number)
	local archived, trimmed, grown, left = 0, 0, 0, 0
	local growCount: { [BasePart]: number } = {}
	for _ = 1, passes do
		local touched: { [BasePart]: boolean } = {}
		local changed = 0
		left = 0
		for _, item in Qa.coplanar(root) do
			local a, b = item.a, item.b
			local axisA = if item.axis == 1
				then a.CFrame.XVector
				elseif item.axis == 2 then a.CFrame.YVector
				else a.CFrame.ZVector
			local normal = axisA * item.sign
			if normal.Y < -0.7 and not item.dup then
				continue
			end
			left += 1
			if touched[a] or touched[b] or not a.Parent or not b.Parent then
				continue
			end
			if item.dup then
				local drop = if plain(b) then b elseif plain(a) then a else nil
				if drop then
					archive(drop)
					archived += 1
					touched[drop] = true
					changed += 1
				end
			elseif (plain(b) and trim(a, b)) or (plain(a) and trim(b, a)) then
				touched[a], touched[b] = true, true
				trimmed += 1
				changed += 1
			else
				local function face(p: BasePart): number
					local s, k = p.Size, axisOf(p, normal)
					return if k == 1 then s.Y * s.Z elseif k == 2 then s.X * s.Z else s.X * s.Y
				end
				local mover = if plain(b) and (face(b) <= face(a) or not plain(a)) then b elseif plain(a) then a else nil
				if mover and (growCount[mover] or 0) < 4 then
					local grow = math.max(0.05, mover.Position.Magnitude * 0.0004)
					local k = axisOf(mover, normal)
					local half = comp(mover.Size, k) / 2
					setExtent(mover, normal, -half, half + grow)
					growCount[mover] = (growCount[mover] or 0) + 1
					touched[a], touched[b] = true, true
					grown += 1
					changed += 1
				end
			end
		end
		if changed == 0 then
			break
		end
	end
	return archived, trimmed, grown, left
end

-- Grounding ---------------------------------------------------------------------------------------------------------

export type Ground = {
	model: Model,
	kit: string,
	kind: Kind,
	bottom: number,
	minG: number,
	maxG: number,
	normal: Vector3,
	road: boolean,
	wet: boolean,
	status: string,
}

local function props(root: Instance): { Model }
	local out: { Model } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Model") then
			local _, kind = kindOf(d)
			if kind then
				table.insert(out, d)
			end
		end
	end
	return out
end

local function rayParams(ignore: { Instance }, water: boolean): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	params.IgnoreWater = not water
	return params
end

-- The first surface below (x, z) that is not part of self.
local function groundAt(x: number, z: number, top: number, params: RaycastParams, self: Instance?): RaycastResult?
	local y = top + 60
	for _ = 1, 8 do
		local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, -600, 0), params)
		if not hit or not self or not hit.Instance:IsDescendantOf(self) then
			return hit
		end
		y = hit.Position.Y - 0.05
	end
	return nil
end

local function measure(model: Model, params: RaycastParams, wetParams: RaycastParams): Ground?
	local kit, kind = kindOf(model)
	if not kit or not kind then
		return nil
	end
	local cf, size = model:GetBoundingBox()
	local bottom = cf.Y - size.Y / 2
	local p = model:GetPivot().Position
	local r = math.max(0.5, kind.core * math.min(size.X, size.Z))
	local top = cf.Y + size.Y / 2
	local center = groundAt(p.X, p.Z, top, if kind.water then wetParams else params, model)
	if not center then
		return {
			model = model,
			kit = kit,
			kind = kind,
			bottom = bottom,
			minG = 0,
			maxG = 0,
			normal = Vector3.yAxis,
			road = false,
			wet = false,
			status = "noground",
		}
	end
	local h0 = center.Position.Y
	local road = center.Instance == workspace.Terrain and WALK[center.Material] == true
	-- Edge samples that drop off a step or a ledge say nothing about where the prop stands; they count as level.
	local heights: { number } = { h0 }
	local edges = 0
	for _, o in { Vector2.new(r, 0), Vector2.new(-r, 0), Vector2.new(0, r), Vector2.new(0, -r) } do
		local hit = groundAt(p.X + o.X, p.Z + o.Y, top, if kind.water then wetParams else params, model)
		local h = if hit then hit.Position.Y else h0
		local flat = math.abs(h - h0) <= math.max(3, 0.8 * r)
		edges += if flat then 0 else 1
		table.insert(heights, if flat then h else h0)
	end
	local minG, maxG = math.min(table.unpack(heights)), math.max(table.unpack(heights))
	if kind.hard then
		minG, maxG = h0, h0
	end
	local normal = Vector3.new(-(heights[2] - heights[3]) / (2 * r), 1, -(heights[4] - heights[5]) / (2 * r)).Unit
	local wet = false
	if not kind.water then
		local w = groundAt(p.X, p.Z, top, wetParams, model)
		wet = w ~= nil and w.Material == Enum.Material.Water and w.Position.Y > h0 + 1
	end
	-- steep: an upright prop over a drop or on a slope it cannot stand on; it moves rather than sinks into the hill.
	local status = "ok"
	local base = if kind.tilt then (minG + maxG) / 2 else minG -- a tilted prop's bottom follows the slope
	if not kind.hard and not kind.tilt and (edges > 0 or maxG - minG > 1.4 * r) then
		status = "steep"
	elseif bottom > base + 0.25 then
		status = "float"
	elseif bottom < base - math.max(kind.embed + 0.6, kind.sink * (if kind.sink < 1 then size.Y else 1)) then
		status = "sunk"
	end
	return {
		model = model,
		kit = kit,
		kind = kind,
		bottom = bottom,
		minG = minG,
		maxG = maxG,
		normal = normal,
		road = road,
		wet = wet,
		status = status,
	}
end

local function natureIgnore(root: Instance): { Instance }
	local ignore: { Instance } = {}
	for _, m in props(root) do
		local _, kind = kindOf(m)
		if kind and kind.fix then
			table.insert(ignore, m)
		end
	end
	for _, m in CollectionService:GetTagged("Skyline") do
		table.insert(ignore, m)
	end
	return ignore
end

function Qa.grounding(root: Instance): { Ground }
	local ignore = natureIgnore(root)
	local params, wetParams = rayParams(ignore, false), rayParams(ignore, true)
	local out: { Ground } = {}
	for _, m in props(root) do
		local g = measure(m, params, wetParams)
		if g then
			table.insert(out, g)
		end
	end
	return out
end

local function tiltTo(cf: CFrame, normal: Vector3): CFrame
	local y = normal
	if y.Y < math.cos(math.rad(25)) then -- no more lean than 25 degrees
		local flat = Vector3.new(y.X, 0, y.Z).Unit
		y = (flat * math.sin(math.rad(25)) + Vector3.yAxis * math.cos(math.rad(25))).Unit
	end
	local x = cf.XVector - y * cf.XVector:Dot(y)
	if x.Magnitude < 0.1 then
		x = cf.ZVector:Cross(y)
	end
	x = x.Unit
	return CFrame.fromMatrix(cf.Position, x, y, x:Cross(y))
end

-- Puts the bottom of the prop at the lowest ground under its core minus its embed, tilting the kinds that lean.
function Qa.ground(g: Ground)
	local m = g.model
	local pivot = m:GetPivot()
	if g.kind.tilt then
		m:PivotTo(tiltTo(pivot, g.normal))
	end
	local cf, size = m:GetBoundingBox()
	local bottom = (cf * CFrame.new(0, -size.Y / 2, 0)).Y
	local target = (if g.kind.tilt then (g.minG + g.maxG) / 2 else g.minG) - g.kind.embed
	m:PivotTo(m:GetPivot() + Vector3.new(0, target - bottom, 0))
end

function Qa.fixGrounding(list: { Ground }): number
	local n = 0
	for _, g in list do
		if g.kind.fix and (g.status == "float" or g.status == "sunk") then
			Qa.ground(g)
			n += 1
		end
	end
	return n
end

-- Clearance -----------------------------------------------------------------------------------------------------------

export type Clash = { keep: Model, move: Model, dist: number, need: number }

local function core(m: Model, kind: Kind): (Vector3, number)
	local _, size = m:GetBoundingBox()
	return m:GetPivot().Position, math.max(0.5, kind.core * math.min(size.X, size.Z))
end

-- Whether road or paving lies within reach of (x, z): solid props keep that ring clear for walking.
local function nearWalk(
	x: number,
	z: number,
	reach: number,
	top: number,
	params: RaycastParams,
	self: Instance
): boolean
	for step = 0, 7 do
		local a = step * math.pi / 4
		local hit = groundAt(x + math.cos(a) * reach, z + math.sin(a) * reach, top, params, self)
		if hit and hit.Instance == workspace.Terrain and WALK[hit.Material] then
			return true
		end
	end
	return false
end

-- Solid nature props that stand inside the clear zone of a road.
function Qa.roadside(root: Instance, gap: number): { Model }
	local ignore = natureIgnore(root)
	local params = rayParams(ignore, false)
	local out: { Model } = {}
	for _, m in props(root) do
		local _, kind = kindOf(m)
		if kind and kind.solid and kind.fix and not kind.hard then
			local p, r = core(m, kind)
			local _, size = m:GetBoundingBox()
			if nearWalk(p.X, p.Z, r + gap, p.Y + size.Y, params, m) then
				table.insert(out, m)
			end
		end
	end
	return out
end

-- Pairs of solid props whose cores sit closer than both radii plus gap. The larger prop is kept.
function Qa.clearance(root: Instance, gap: number): { Clash }
	local solids: { { m: Model, p: Vector3, r: number, vol: number } } = {}
	for _, m in props(root) do
		local _, kind = kindOf(m)
		if kind and kind.solid then
			local p, r = core(m, kind)
			local _, size = m:GetBoundingBox()
			table.insert(solids, { m = m, p = p, r = r, vol = size.X * size.Y * size.Z })
		end
	end
	local out: { Clash } = {}
	for i = 1, #solids do
		for j = i + 1, #solids do
			local a, b = solids[i], solids[j]
			local d = Vector2.new(a.p.X - b.p.X, a.p.Z - b.p.Z).Magnitude
			local need = a.r + b.r + gap
			if d < need and math.abs(a.p.Y - b.p.Y) < 40 then
				local keep, move = if a.vol >= b.vol then a.m else b.m, if a.vol >= b.vol then b.m else a.m
				table.insert(out, { keep = keep, move = move, dist = d, need = need })
			end
		end
	end
	return out
end

-- Whether ground around (x, z) at radius r stays within what an upright prop can stand on (the same test as steep).
local function level(
	x: number,
	z: number,
	h: number,
	r: number,
	top: number,
	params: RaycastParams,
	self: Instance
): boolean
	local lo, hi = h, h
	for _, o in { Vector2.new(r, 0), Vector2.new(-r, 0), Vector2.new(0, r), Vector2.new(0, -r) } do
		local e = groundAt(x + o.X, z + o.Y, top, params, self)
		if not e or math.abs(e.Position.Y - h) > math.max(3, 0.8 * r) then
			return false
		end
		lo, hi = math.min(lo, e.Position.Y), math.max(hi, e.Position.Y)
	end
	return hi - lo <= 1.4 * r
end

-- Moves each clashing prop (or a soft prop on a road) to the nearest free, dry, gentle spot of ground within reach;
-- archives it when none is found. Returns moved, archived.
function Qa.relocate(root: Instance, models: { Model }, gap: number, reach: number): (number, number)
	local ignore = natureIgnore(root)
	local params, wetParams = rayParams(ignore, false), rayParams(ignore, true)
	local movers: { [Model]: boolean } = {}
	for _, m in models do
		movers[m] = true
	end
	local solids: { { m: Model, p: Vector3, r: number } } = {}
	for _, m in props(root) do
		local _, kind = kindOf(m)
		if kind and kind.solid and not movers[m] then
			local p, r = core(m, kind)
			table.insert(solids, { m = m, p = p, r = r })
		end
	end
	local moved, archived = 0, 0
	for _, m in models do
		local _, kind = kindOf(m)
		if not kind or not kind.fix or not m.Parent then
			continue
		end
		local from, r = core(m, kind)
		local spot: Vector3? = nil
		for ring = 1, math.ceil(reach / 4) do
			local dist = ring * 4
			for step = 0, 11 do
				local angle = (step + ring * 0.5) * math.pi / 6
				local x, z = from.X + math.cos(angle) * dist, from.Z + math.sin(angle) * dist
				local free = true
				if kind.solid then
					for _, s in solids do
						if Vector2.new(s.p.X - x, s.p.Z - z).Magnitude < s.r + r + gap then
							free = false
							break
						end
					end
				end
				if free then
					local hit = groundAt(x, z, from.Y + 40, params, m)
					local wet = groundAt(x, z, from.Y + 40, wetParams, m)
					if
						hit
						and hit.Instance == workspace.Terrain
						and hit.Normal.Y > 0.82
						and not WALK[hit.Material]
						and not (kind.solid and nearWalk(x, z, r + gap, from.Y + 40, params, m))
						and math.abs(hit.Position.Y - from.Y) < 12
						and not (wet and wet.Material == Enum.Material.Water and wet.Position.Y > hit.Position.Y + 0.5)
						and (kind.tilt or level(x, z, hit.Position.Y, r, from.Y + 40, params, m))
					then
						spot = hit.Position
						break
					end
				end
			end
			if spot then
				break
			end
		end
		if spot then
			local pivot = m:GetPivot()
			m:PivotTo(pivot + Vector3.new(spot.X - from.X, spot.Y - pivot.Y, spot.Z - from.Z))
			local g = measure(m, params, wetParams)
			if g and g.status ~= "noground" then
				Qa.ground(g)
			end
			if kind.solid then
				table.insert(solids, { m = m, p = m:GetPivot().Position, r = r })
			end
			moved += 1
		else
			archive(m)
			archived += 1
		end
	end
	return moved, archived
end

-- Invisible walls -----------------------------------------------------------------------------------------------------

-- Collidable parts a player cannot see (Transparency >= 0.9), except mesh colliders (named ...Collider), whose top
-- stands more than 1.5 studs above the visible surface below it at any of 49 sample points (set 5% in from the
-- edges): invisible walls or floors.
-- Ground is terrain (not water) and visible collidable parts; visible art with CanQuery off (it lets rays reach the
-- collider under it) counts by its bounding box; see-through decoration (leaves, glyphs: queryable, not collidable)
-- does not count.
function Qa.invisible(root: Instance): { BasePart }
	local hidden: { Instance } = {}
	local skip: { Instance } = {}
	local art: { BasePart } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Transparency >= 0.9 then
				if d.CanCollide then
					table.insert(hidden, d)
					table.insert(skip, d)
				end
			elseif not d.CanQuery then
				table.insert(art, d)
			elseif not d.CanCollide then
				table.insert(skip, d)
			end
		end
	end
	local visible = RaycastParams.new()
	visible.FilterType = Enum.RaycastFilterType.Exclude
	visible.FilterDescendantsInstances = skip
	visible.IgnoreWater = true
	local out: { BasePart } = {}
	for _, h in hidden do
		local part = h :: BasePart
		if part.Name:match("Collider$") then
			continue
		end
		local half = worldHalf(part) + Vector3.new(2, 2, 2)
		local near: { BasePart } = {}
		for _, a in art do
			local d, ah = (a.Position - part.Position):Abs(), worldHalf(a)
			if d.X <= half.X + ah.X and d.Y <= half.Y + ah.Y and d.Z <= half.Z + ah.Z then
				table.insert(near, a)
			end
		end
		local only = RaycastParams.new()
		only.FilterType = Enum.RaycastFilterType.Include
		only.FilterDescendantsInstances = { part }
		local hx, hz = part.Size.X / 2, part.Size.Z / 2
		local exposed = false
		for i = 0, 48 do
			local p = part.CFrame * Vector3.new(hx * 0.95 * ((i % 7) / 3 - 1), 0, hz * 0.95 * ((i // 7) / 3 - 1))
			local top = workspace:Raycast(Vector3.new(p.X, p.Y + 200, p.Z), Vector3.new(0, -400, 0), only)
			if top then
				local below = workspace:Raycast(top.Position + Vector3.new(0, 30, 0), Vector3.new(0, -400, 0), visible)
				local surface = if below then below.Position.Y else -math.huge
				for _, a in near do
					local ah = worldHalf(a)
					local d = top.Position - a.Position
					if
						math.abs(d.X) <= ah.X
						and math.abs(d.Z) <= ah.Z
						and a.Position.Y + ah.Y <= top.Position.Y + 30
					then
						surface = math.max(surface, a.Position.Y + ah.Y)
					end
				end
				if top.Position.Y - surface > 1.5 then
					exposed = true
					break
				end
			end
		end
		if exposed then
			table.insert(out, part)
		end
	end
	return out
end

function Qa.fixInvisible(parts: { BasePart }): number
	for _, part in parts do
		archive(part)
		part:SetAttribute("QaWhy", "invisible wall: collidable and transparent, above the visible ground")
	end
	return #parts
end

-- Bindings ------------------------------------------------------------------------------------------------------------

-- Tag counts, and every ProximityPrompt that is off, has no part to sit on, or is walled in on all eight sides.
function Qa.bindings(tags: { string }): ({ [string]: number }, { string })
	local counts: { [string]: number } = {}
	for _, t in tags do
		counts[t] = #CollectionService:GetTagged(t)
	end
	local issues: { string } = {}
	for _, prompt in workspace:GetDescendants() do
		if not prompt:IsA("ProximityPrompt") then
			continue
		end
		local parent = prompt.Parent
		local pos: Vector3? = if parent and parent:IsA("BasePart")
			then parent.Position
			elseif parent and parent:IsA("Attachment") then parent.WorldPosition
			elseif parent and parent:IsA("Model") and parent.PrimaryPart then parent.PrimaryPart.Position
			else nil
		if not pos then
			table.insert(issues, prompt:GetFullName() .. ": no part or attachment")
			continue
		end
		if not prompt.Enabled then
			table.insert(issues, prompt:GetFullName() .. ": disabled")
		end
		local owner = parent :: Instance
		while owner.Parent and owner.Parent ~= workspace and not owner.Parent:IsA("Folder") do
			owner = owner.Parent
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { owner }
		params.RespectCanCollide = true
		local reach = math.max(2, prompt.MaxActivationDistance - 1)
		local blocked = 0
		for i = 0, 7 do
			local dir = Vector3.new(math.cos(i * math.pi / 4), 0, math.sin(i * math.pi / 4))
			local start = pos + dir * reach + Vector3.new(0, 1, 0)
			if workspace:Raycast(start, (pos + Vector3.new(0, 1, 0)) - start, params) then
				blocked += 1
			end
		end
		if blocked == 8 then
			table.insert(issues, prompt:GetFullName() .. ": walled in on all sides")
		end
	end
	return counts, issues
end

return Qa
