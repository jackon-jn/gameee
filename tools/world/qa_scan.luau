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
	holds: string?, -- a kit that stands under it, at its centre: rays pass through that kit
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
	-- hub and field kits: ground_hub places and grounds them, so these only report
	Waystone = { solid = true, tilt = false, embed = 0.1, sink = 1, core = 0.35, fix = false },
	-- plinth 2 tall, 1.5 of it buried at the uphill inset corner; up to 2.5 at the extreme corner on the steepest passes
	FrontierPylon = { solid = true, tilt = false, embed = 0.1, sink = 2.5, core = 0.3, fix = false },
	Tent = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = false },
	HayBale = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = false },
	Trough = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = false },
	WeaponRack = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = false },
	NoticeBoard = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = false },
	LightningRod = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = false },
	MarketStall = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = false, hard = true },
	ForgePavilion = {
		solid = false,
		tilt = false,
		embed = 0.1,
		sink = 0.1,
		core = 0.4,
		fix = false,
		hard = true,
		holds = "Hearth",
	},
	Hearth = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = false, hard = true },
	Anvil = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = false, hard = true },
	QuenchBarrel = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = false, hard = true },
	ToolRack = { solid = true, tilt = false, embed = 0.1, sink = 0.1, core = 0.4, fix = false, hard = true },
	-- wilds props (swap_wilds settles them by raycast; these keep them in the QA passes)
	Barricade = { solid = true, tilt = false, embed = 0.15, sink = 0.15, core = 0.4, fix = true },
	RuinCover = { solid = true, tilt = false, embed = 0.15, sink = 0.15, core = 0.4, fix = true },
	Bones = { solid = false, tilt = true, embed = 0.05, sink = 0.5, core = 0.3, fix = true },
	WarningPost = { solid = true, tilt = false, embed = 0.3, sink = 0.1, core = 0.3, fix = true },
	QuestGiver = { solid = true, tilt = false, embed = 0.05, sink = 0.1, core = 0.4, fix = true },
	-- hidden on pillar tops and ledges, where the rays read the stone under them as a roof: report only
	Chest = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = false, hard = true },
	Pinwheel = { solid = true, tilt = false, embed = 0.3, sink = 0.1, core = 0.3, fix = true },
	Campfire = { solid = true, tilt = false, embed = 0.1, sink = 0.3, core = 0.4, fix = true },
	LogSeat = { solid = true, tilt = false, embed = 0.1, sink = 0.3, core = 0.4, fix = true },
	-- props kit and wilds features (Banner_A is left out: it hangs on walls and pillars, off the ground)
	Crates = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = true },
	Barrels = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = true },
	Bench = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = true },
	Cart = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = true },
	Well = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = true },
	Rubble = { solid = true, tilt = true, embed = 0.15, sink = 0.45, core = 0.35, fix = true },
	Column = { solid = true, tilt = true, embed = 0.15, sink = 0.45, core = 0.35, fix = true },
	EmberVent = { solid = false, tilt = true, embed = 0.1, sink = 0.5, core = 0.3, fix = true },
	-- kits over a gameplay model's hidden colliders (dummies, ore nodes): report only, never moved off them
	TrainingDummy = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = false },
	OreNode = { solid = true, tilt = false, embed = 0.15, sink = 0.45, core = 0.35, fix = false },
	Plinth = { solid = true, tilt = false, embed = 0.1, sink = 0.15, core = 0.4, fix = false },
	-- ruin, arena and castle structures stand on their greybox: report only, and their spacing is the layout's (a
	-- long wall is no circle), so not solid here
	Arch = { solid = false, tilt = false, embed = 0.3, sink = 0.3, core = 0.3, fix = false },
	ArenaWall = { solid = false, tilt = false, embed = 0.3, sink = 0.3, core = 0.3, fix = false },
	ArenaPillar = { solid = false, tilt = false, embed = 0.3, sink = 0.3, core = 0.3, fix = false },
	CurtainWall = { solid = false, tilt = false, embed = 0.3, sink = 0.3, core = 0.3, fix = false },
	Gatehouse = { solid = false, tilt = false, embed = 0.3, sink = 0.3, core = 0.3, fix = false },
	Watchtower = { solid = false, tilt = false, embed = 0.3, sink = 0.3, core = 0.3, fix = false },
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

-- Faces of b that share a plane and an outward normal with a face of a, measured in a's frame. A mesh's box is not
-- its surface, so a MeshPart only counts as the exact copy of another one: same mesh, size, place and turn.
local function compare(a: BasePart, b: BasePart, out: { Coplanar })
	local rel = a.CFrame:ToObjectSpace(b.CFrame)
	if a:IsA("MeshPart") or b:IsA("MeshPart") then
		if
			a:IsA("MeshPart")
			and b:IsA("MeshPart")
			and a.MeshId == b.MeshId
			and rel.Position.Magnitude < EPS
			and (a.Size - b.Size).Magnitude < EPS
			and rel.XVector.X > 0.9995
			and rel.YVector.Y > 0.9995
		then
			local copy: Coplanar = { a = a, b = b, axis = 2, sign = 1, area = a.Size.X * a.Size.Z, dup = true }
			table.insert(out, copy)
		end
		return
	end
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
		if (d:IsA("Part") and d.Shape == Enum.PartType.Block or d:IsA("MeshPart")) and d.Transparency < 1 then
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

-- Whether a downward pair of faces sits on or in something (ground, a floor, a base), so nobody sees it from below:
-- the middle of the smaller part's face, checked a little way down past both parts.
function Qa.resting(item: Coplanar): boolean
	local a, b = item.a, item.b
	local normal = (
		if item.axis == 1 then a.CFrame.XVector elseif item.axis == 2 then a.CFrame.YVector else a.CFrame.ZVector
	) * item.sign
	local function face(p: BasePart): number
		local sz, k = p.Size, axisOf(p, normal)
		return if k == 1 then sz.Y * sz.Z elseif k == 2 then sz.X * sz.Z else sz.X * sz.Y
	end
	local small = if face(a) <= face(b) then a else b
	local at = small.Position + normal * (comp(small.Size, axisOf(small, normal)) / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { a, b }
	params.RespectCanCollide = false
	if workspace:Raycast(at - normal * 0.05, normal * 0.3, params) then
		return true
	end
	-- set into the ground: a ray that starts inside terrain hits nothing, so look for its surface from above
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { workspace.Terrain }
	return workspace:Raycast(at - normal * 6, normal * 6.3, ground) ~= nil
end

-- Fixes coplanar faces in passes until none change: archive exact duplicates, trim where one part runs out of the
-- other, else grow the smaller face out along its normal (more far from the plaza, where depth precision falls off).
-- Faces pointing down that rest on something are left (nobody sees them). Tagged parts and parts with children are
-- never changed.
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
			if normal.Y < -0.7 and not item.dup and Qa.resting(item) then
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

-- The first surface below (x, z) that is not part of self, from lift (default 60) above top.
local function groundAt(
	x: number,
	z: number,
	top: number,
	params: RaycastParams,
	self: Instance?,
	lift: number?
): RaycastResult?
	local y = top + (lift or 60)
	for _ = 1, 8 do
		local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, -600, 0), params)
		if not hit or not self or not hit.Instance:IsDescendantOf(self) then
			return hit
		end
		y = hit.Position.Y - 0.05
	end
	return nil
end

-- The same filter with the model left out too: stepping through its own faces can start a ray inside terrain that
-- meets the model's base, and that ray then misses the ground.
local function without(base: RaycastParams, model: Model): RaycastParams
	local own = RaycastParams.new()
	own.FilterType = base.FilterType
	own.FilterDescendantsInstances = base.FilterDescendantsInstances
	own.RespectCanCollide = base.RespectCanCollide
	own.IgnoreWater = base.IgnoreWater
	own:AddToFilter(model)
	return own
end

local function measure(model: Model, sharedParams: RaycastParams, sharedWet: RaycastParams): Ground?
	local kit, kind = kindOf(model)
	if not kit or not kind then
		return nil
	end
	local params, wetParams = without(sharedParams, model), without(sharedWet, model)
	if kind.holds and model.Parent then
		for _, m in model.Parent:GetChildren() do
			local k = m:GetAttribute("KitAsset")
			if typeof(k) == "string" and k:sub(1, #kind.holds + 1) == kind.holds .. "_" then
				params:AddToFilter(m)
				wetParams:AddToFilter(m)
			end
		end
	end
	local cf, size = model:GetBoundingBox()
	-- a kit that skins hidden colliders (an ore node, a training dummy's parts) stands on the ground under them
	local reach = math.max(size.X, size.Z) + 1
	for _, hidden in workspace:GetPartBoundsInBox(cf, size) do
		if hidden.Transparency == 1 and math.max(hidden.Size.X, hidden.Size.Z) <= reach then
			params:AddToFilter(hidden)
			wetParams:AddToFilter(hidden)
		end
	end
	local bottom = cf.Y - size.Y / 2
	local p = model:GetPivot().Position
	local r = math.max(0.5, kind.core * math.min(size.X, size.Z))
	-- Built kits are read from just above their base, so a roof, lintel or awning over them is never taken for their
	-- ground; nature props from their own top, since a tree on a slope stands with its centre deep in the hill.
	local top = if kind.fix then cf.Y + size.Y / 2 else bottom + 3
	local lift = if kind.fix then nil else 0
	local center = groundAt(p.X, p.Z, top, if kind.water then wetParams else params, model, lift)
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
		local hit = groundAt(p.X + o.X, p.Z + o.Y, top, if kind.water then wetParams else params, model, lift)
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
		local w = groundAt(p.X, p.Z, top, wetParams, model, lift)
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

-- How many of 8 points at reach around (x, z) are road or paving: solid props keep that ring clear for walking.
local function walkHits(x: number, z: number, reach: number, top: number, params: RaycastParams, self: Instance): number
	local n = 0
	for step = 0, 7 do
		local a = step * math.pi / 4
		local hit = groundAt(x + math.cos(a) * reach, z + math.sin(a) * reach, top, params, self)
		if hit and hit.Instance == workspace.Terrain and WALK[hit.Material] then
			n += 1
		end
	end
	return n
end

-- Studs of open ground beside a prop, from r outward along dir in 1-stud steps, up to reach: flat terrain or part tops
-- no more than a step above or below the last point (walls, drops and water end it). Also whether the first stud is
-- road, paving or a deck.
local function walkRun(
	p: Vector3,
	dir: Vector3,
	r: number,
	reach: number,
	top: number,
	params: RaycastParams,
	self: Instance
): (number, boolean)
	local y, paved = p.Y, false
	for step = 0, reach do
		local at = p + dir * (r + step + 0.5)
		local hit = groundAt(at.X, at.Z, top, params, self)
		if not hit or math.abs(hit.Position.Y - y) > 1.5 or hit.Normal.Y < 0.7 then
			return step, paved
		end
		if step == 0 then
			paved = hit.Instance ~= workspace.Terrain or WALK[hit.Material] == true
		end
		y = hit.Position.Y
	end
	return reach, paved
end

-- Solid nature props that stand inside the clear zone of a road, and small built props (lamps, braziers, statues) that
-- split a walkway: paving on both sides of the footprint along one of 4 directions, and less than lane studs of open
-- ground on either. Houses and towers are left out: the gaps between them are streets or cracks too narrow to enter.
function Qa.roadside(root: Instance, gap: number, lane: number?): { Model }
	local ignore = natureIgnore(root)
	local params = rayParams(ignore, false)
	local width = lane or 8
	local out: { Model } = {}
	for _, m in props(root) do
		local _, kind = kindOf(m)
		if kind and kind.solid then
			local p, r = core(m, kind)
			local cf, size = m:GetBoundingBox()
			local top = p.Y + size.Y
			local hit = false
			if (kind.hard or m:GetAttribute("OnPaving")) and kind.fix then -- yard pieces set on paving on purpose
				-- from the footprint edge and its base, so a plinth or a low lamp arm is part of what blocks the way
				local c = Vector3.new(cf.X, cf.Y - size.Y / 2, cf.Z)
				for i = 0, 3 do
					local dir = Vector3.new(math.cos(i * math.pi / 4), 0, math.sin(i * math.pi / 4))
					local o = cf:VectorToObjectSpace(dir)
					local edge = math.abs(o.X) * size.X / 2 + math.abs(o.Y) * size.Y / 2 + math.abs(o.Z) * size.Z / 2
					local a, pa = walkRun(c, dir, edge, width, top, params, m)
					local b, pb = walkRun(c, -dir, edge, width, top, params, m)
					if pa and pb and math.max(a, b) < width then
						hit = true
						break
					end
				end
			else
				hit = kind.fix and walkHits(p.X, p.Z, r + gap, top, params, m) > 0
			end
			if hit then
				table.insert(out, m)
			end
		end
	end
	return out
end

-- Props (kit models, greybox posts, chests, signs, crates; top-level models and loose visible parts) whose
-- footprint is at most maxSize studs, touch no other part, and have nothing under them at any of 5 points (centre and
-- four corners at 30% in; any queryable part, terrain or water counts): floating. Reported, not fixed: the tool cannot
-- tell what each one is meant to stand on.
export type Float = { item: PVInstance, gap: number }

-- Inside a model below root (Workspace is itself a Model, so the walk stops at root), or under a folder marked Hover
-- (meant to float, like the runes over the giant book), or tagged Hover (bobs and spins by design).
local function skipFloat(d: Instance, root: Instance): boolean
	if d:GetAttribute("Hover") == true or d:HasTag("Hover") then
		return true
	end
	local p = d.Parent
	while p and p ~= root do
		if p:IsA("Model") or p:GetAttribute("Hover") == true then
			return true
		end
		p = p.Parent
	end
	return false
end

function Qa.floating(root: Instance, maxSize: number): { Float }
	-- parts with CanQuery off, by grid cell: spatial queries cannot see them, so contact with them is checked by box
	local quiet: { [number]: { BasePart } } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and not d.CanQuery then
			local h = worldHalf(d)
			for gx = math.floor((d.Position.X - h.X) / CELL), math.floor((d.Position.X + h.X) / CELL) do
				for gz = math.floor((d.Position.Z - h.Z) / CELL), math.floor((d.Position.Z + h.Z) / CELL) do
					local key = gx * 100003 + gz
					local list = quiet[key] or {}
					quiet[key] = list
					table.insert(list, d)
				end
			end
		end
	end
	local function touchesQuiet(item: Instance, at: Vector3, h: Vector3): boolean
		for gx = math.floor((at.X - h.X) / CELL), math.floor((at.X + h.X) / CELL) do
			for gz = math.floor((at.Z - h.Z) / CELL), math.floor((at.Z + h.Z) / CELL) do
				local list: { BasePart } = quiet[gx * 100003 + gz] or {}
				for _, p in list do
					local ph, d = worldHalf(p), (p.Position - at):Abs()
					if
						p ~= item
						and not p:IsDescendantOf(item)
						and d.X <= h.X + ph.X
						and d.Y <= h.Y + ph.Y
						and d.Z <= h.Z + ph.Z
					then
						return true
					end
				end
			end
		end
		return false
	end
	local out: { Float } = {}
	for _, d in root:GetDescendants() do
		local prop = d:IsA("Model") and d:FindFirstChildWhichIsA("BasePart", true) ~= nil
			or d:IsA("BasePart") and d.Transparency < 1
		if not prop or skipFloat(d, root) then
			continue
		end
		local item = d :: PVInstance
		local cf: CFrame, size: Vector3
		if d:IsA("Model") then
			cf, size = d:GetBoundingBox()
		else
			cf, size = (d :: BasePart).CFrame, (d :: BasePart).Size
		end
		local half = worldHalf({ CFrame = cf, Size = size } :: any)
		if math.max(half.X, half.Z) * 2 > maxSize then
			continue
		end
		-- touching another part (boxes a quarter stud apart or closer) means it hangs on or rests on something
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = { item }
		if
			#workspace:GetPartBoundsInBox(cf, size + Vector3.one * 0.5, overlap) > 0
			or touchesQuiet(item, cf.Position, half + Vector3.one * 0.25)
		then
			continue
		end
		local bottom, top = cf.Y - half.Y, cf.Y + half.Y
		-- from its own top down, so a roof or canopy over it is never taken for its ground
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { item }
		params.RespectCanCollide = false
		params.IgnoreWater = false
		local gap = math.huge
		for _, o in
			{
				Vector2.zero,
				Vector2.new(0.3, 0.3),
				Vector2.new(-0.3, 0.3),
				Vector2.new(0.3, -0.3),
				Vector2.new(-0.3, -0.3),
			}
		do
			local hit = workspace:Raycast(
				Vector3.new(cf.X + o.X * 2 * half.X, top + 0.1, cf.Z + o.Y * 2 * half.Z),
				Vector3.new(0, -600, 0),
				params
			)
			gap = math.min(gap, if hit then bottom - hit.Position.Y else math.huge)
		end
		if gap > 0.5 and gap < math.huge then -- no hit at all: the ray started inside terrain, so it is set into it
			table.insert(out, { item = item, gap = gap })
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
						and not (kind.solid and walkHits(x, z, r + gap, from.Y + 40, params, m) > 0)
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

-- Collidable parts a player cannot see (Transparency >= 0.9), except mesh colliders (named ...Collider, or kit
-- collision boxes marked Collision = true, cut from their visible mesh in Blender and walk-checked there), whose top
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
		if part.Name:match("Collider$") or part:GetAttribute("Collision") == true then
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

-- Walk routes ---------------------------------------------------------------------------------------------------------

export type WalkRules = {
	corridor: number, -- studs either side of the guide line the search may use
	reach: number, -- done within this many studs (flat) of the guide's last point
	maxDeg: number, -- steepest ground a step may climb or descend
	step: number, -- extra rise any step may take on top of the slope (kerbs; stairs on foot)
	clear: Vector3, -- box that must touch nothing solid, from 1.5 above the ground
	ignore: { Instance }, -- never obstacles or ground (gameplay seals, the probe's own folder)
}
export type Walk = {
	reached: boolean,
	length: number,
	steepest: number,
	steepestAt: Vector3,
	expanded: number,
	closest: Vector3,
}

local WALK_CELL = 6
local WALK_LIMIT = 250000

local function guideDistance(guide: { Vector2 }, p: Vector2): number
	local best = math.huge
	for i = 1, #guide - 1 do
		local a, ab = guide[i], guide[i + 1] - guide[i]
		local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
		best = math.min(best, (p - (a + ab * t)).Magnitude)
	end
	return best
end

-- A* on a 6-stud grid inside `corridor` of the guide line, from `from` until within `reach` of the guide's end. Each
-- cell's ground is the first surface a ray finds within one step of its neighbour's height, so the walk follows
-- bridges, decks and floors and passes under roofs. A cell is open when that ground is not water deeper than 3 and
-- the clearance box above it touches no collidable part; a step is open when its rise or drop is at most
-- run * tan(maxDeg) + step.
function Qa.walk(from: Vector3, guide: { Vector2 }, rules: WalkRules): Walk
	local slope = math.tan(math.rad(rules.maxDeg))
	local goal = guide[#guide]
	local surface = RaycastParams.new() -- terrain only, water included: where the water's surface is
	surface.FilterType = Enum.RaycastFilterType.Include
	surface.FilterDescendantsInstances = { workspace.Terrain }
	local dry = RaycastParams.new()
	dry.FilterType = Enum.RaycastFilterType.Exclude
	dry.FilterDescendantsInstances = rules.ignore
	dry.RespectCanCollide = true
	dry.IgnoreWater = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.RespectCanCollide = true
	local probe = Instance.new("Part")
	probe.Anchored, probe.CanCollide, probe.CanQuery, probe.CanTouch = true, false, false, false
	probe.Transparency, probe.Size = 1, rules.clear
	local ignore = table.clone(rules.ignore)
	table.insert(ignore, workspace.Terrain) -- ground is the rays' job; terrain under the box is not a wall
	table.insert(ignore, probe)
	overlap.FilterDescendantsInstances = ignore
	probe.Parent = workspace

	-- the walkable surface at (x, z) a step of `run` away from height y, or nil (a wall, a cliff, deep water)
	local function groundFrom(x: number, z: number, y: number, run: number): number?
		local up = run * slope + rules.step
		local hit = workspace:Raycast(Vector3.new(x, y + up + 0.5, z), Vector3.new(0, -2 * up - 0.5, 0), dry)
		if not hit or math.abs(hit.Position.Y - y) > up then
			return nil
		end
		local gy = hit.Position.Y
		-- from well above, so a ray never starts under the water it is measuring
		local top = workspace:Raycast(Vector3.new(x, gy + 60, z), Vector3.new(0, -60, 0), surface)
		if top and top.Material == Enum.Material.Water and top.Position.Y - gy > 3 then
			return nil -- swimming, not walking
		end
		probe.CFrame = CFrame.new(x, gy + 1.5 + rules.clear.Y / 2, z)
		if #workspace:GetPartsInPart(probe, overlap) > 0 then
			return nil
		end
		return gy
	end

	local start = workspace:Raycast(from + Vector3.new(0, 2, 0), Vector3.new(0, -20, 0), dry)
	assert(start, "Qa.walk: no ground under the start")
	local ox, oz = from.X, from.Z
	local function keyOf(ix: number, iz: number, y: number): string
		return `{ix},{iz},{math.floor(y / 12 + 0.5)}`
	end
	type Node = { f: number, g: number, ix: number, iz: number, y: number, key: string, parent: Node? }
	local heap: { Node } = {}
	local function push(n: Node)
		table.insert(heap, n)
		local i = #heap
		while i > 1 and heap[i // 2].f > heap[i].f do
			heap[i], heap[i // 2] = heap[i // 2], heap[i]
			i //= 2
		end
	end
	local function pop(): Node
		local top = heap[1]
		heap[1] = heap[#heap]
		heap[#heap] = nil
		local i = 1
		while true do
			local l, r, m = 2 * i, 2 * i + 1, i
			if heap[l] and heap[l].f < heap[m].f then
				m = l
			end
			if heap[r] and heap[r].f < heap[m].f then
				m = r
			end
			if m == i then
				break
			end
			heap[i], heap[m] = heap[m], heap[i]
			i = m
		end
		return top
	end
	local function flat(n: Node): Vector2
		return Vector2.new(ox + n.ix * WALK_CELL, oz + n.iz * WALK_CELL)
	end

	local best: { [string]: number } = {}
	local first: Node = { f = 0, g = 0, ix = 0, iz = 0, y = start.Position.Y, key = keyOf(0, 0, start.Position.Y) }
	first.f = (flat(first) - goal).Magnitude
	push(first)
	best[first.key] = 0
	local closest, expanded, found = first, 0, nil :: Node?
	while #heap > 0 and expanded < WALK_LIMIT do
		local n = pop()
		if n.g > best[n.key] then
			continue
		end
		expanded += 1
		if expanded % 400 == 0 then
			task.wait()
		end
		local here = flat(n)
		if (here - goal).Magnitude < (flat(closest) - goal).Magnitude then
			closest = n
		end
		if (here - goal).Magnitude <= rules.reach then
			found = n
			break
		end
		for dx = -1, 1 do
			for dz = -1, 1 do
				if dx == 0 and dz == 0 then
					continue
				end
				local ix, iz = n.ix + dx, n.iz + dz
				local p = Vector2.new(ox + ix * WALK_CELL, oz + iz * WALK_CELL)
				if guideDistance(guide, p) > rules.corridor then
					continue
				end
				local run = WALK_CELL * math.sqrt(dx * dx + dz * dz)
				local gy = groundFrom(p.X, p.Y, n.y, run)
				if gy then
					local key = keyOf(ix, iz, gy)
					local g = n.g + run
					if g < (best[key] or math.huge) then
						best[key] = g
						push({ f = g + (p - goal).Magnitude, g = g, ix = ix, iz = iz, y = gy, key = key, parent = n })
					end
				end
			end
		end
	end
	probe:Destroy()

	-- the ground's gradient along the path, over three steps so a kerb or a stair nosing does not count as a slope
	local steepest, steepestAt = 0, Vector3.zero
	local node = found
	while node do
		local back = node
		for _ = 1, 3 do
			back = back.parent or back
		end
		local run = (flat(node) - flat(back)).Magnitude
		local angle = if run > 0 then math.deg(math.atan2(math.abs(node.y - back.y), run)) else 0
		if angle > steepest then
			local at = flat(node)
			steepest, steepestAt = angle, Vector3.new(at.X, node.y, at.Y)
		end
		node = node.parent
	end
	local c = flat(closest)
	return {
		reached = found ~= nil,
		length = if found then found.g else 0,
		steepest = steepest,
		steepestAt = steepestAt,
		expanded = expanded,
		closest = Vector3.new(c.X, closest.y, c.Y),
	}
end

-- Markers --------------------------------------------------------------------------------------------------------------

local SPAWN_TAGS = { "EnemySpawn_Patrol", "EnemySpawn_Camp", "RoamingBoss_Arena" }
local NPC_ROLES =
	{ Blacksmith = true, Potions = true, Inn = true, BloodlineAltar = true, Outpost = true, Townsfolk = true }

-- Problems with the attributes of the marker parts (docs/MVP-SPEC.md, "Tags"): enemy spawns and boss arenas, NPC
-- anchors, story trigger zones (LineId must be a Chronicle line; needs Shared in ReplicatedStorage, as in Studio) and
-- vista landmarks. Reported only.
function Qa.markers(): { string }
	local issues: { string } = {}
	local function bad(inst: Instance, why: string)
		table.insert(issues, inst:GetFullName() .. ": " .. why)
	end
	for _, tag in SPAWN_TAGS do
		for _, inst in CollectionService:GetTagged(tag) do
			if type(inst:GetAttribute("FactionId")) ~= "string" then
				bad(inst, tag .. " needs FactionId (string)")
			end
			local aggro, leash = inst:GetAttribute("AggroRadius"), inst:GetAttribute("LeashRadius")
			if type(aggro) ~= "number" or type(leash) ~= "number" then
				bad(inst, tag .. " needs AggroRadius and LeashRadius (numbers)")
			elseif leash <= aggro then
				bad(inst, tag .. " LeashRadius must be greater than AggroRadius")
			end
			local stage = inst:GetAttribute("CyberisationStage")
			if type(stage) ~= "number" or stage < 0 or stage > 0.5 then
				bad(inst, tag .. " needs CyberisationStage between 0 and 0.5")
			end
			if tag == "RoamingBoss_Arena" then
				if type(inst:GetAttribute("BossId")) ~= "string" then
					bad(inst, tag .. " needs BossId (string)")
				end
				if type(inst:GetAttribute("Radius")) ~= "number" then
					bad(inst, tag .. " needs Radius (number)")
				end
			end
		end
	end
	for _, inst in CollectionService:GetTagged("NPC_Anchor") do
		local role = inst:GetAttribute("Role")
		if type(role) ~= "string" or not NPC_ROLES[role] then
			bad(inst, "NPC_Anchor Role is not one of Blacksmith, Potions, Inn, BloodlineAltar, Outpost, Townsfolk")
		end
	end
	local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
	local chronicleModule = if shared then shared:FindFirstChild("Chronicle") else nil
	local lines: { [string]: any }? = if chronicleModule and chronicleModule:IsA("ModuleScript")
		then (require(chronicleModule) :: any).LINES
		else nil
	for _, inst in CollectionService:GetTagged("StoryTriggerZone") do
		local lineId = inst:GetAttribute("LineId")
		-- a readable with its own text (Entry) needs no LineId
		if
			type(inst:GetAttribute("Entry")) ~= "string" and (type(lineId) ~= "string" or (lines and not lines[lineId]))
		then
			bad(inst, "StoryTriggerZone LineId is not a Chronicle.LINES key")
		end
	end
	for _, inst in CollectionService:GetTagged("VistaLandmark") do
		for _, name in { "RevealBy", "Label", "Hint" } do
			if type(inst:GetAttribute(name)) ~= "string" then
				bad(inst, "VistaLandmark needs " .. name .. " (string)")
			end
		end
	end
	return issues
end

return Qa
