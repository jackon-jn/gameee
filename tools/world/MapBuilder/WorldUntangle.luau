--!strict
-- QA untangle pass (Edit mode), run after WorldFoliage, WorldKitDress and WorldPoi. Those place trees, rocks and props
-- by circles and offsets; this measures the real meshes and removes the smaller piece wherever one cuts into another:
--   WorldUntangle "trees" a b  cells a..b of FoliageClusters (sorted by name): a tree whose trunk outline (rays in 24
--                              directions) cuts more than CUT studs into another's, or whose trunk core stands in a
--                              visible built part, is removed; a cluster rock in a trunk goes instead of the tree
--   WorldUntangle "scan" a b   the same test, counting only
--   WorldUntangle "props" [0]  roadside walls, pillars and lanterns standing in a structure or in each other (0: count)
-- Example: require(game.ServerStorage.WorldTools.MapBuilder:Clone())("WorldUntangle", "scan", 1, 200)
local CUT = 0.5 -- studs two trunks may touch by before one goes
local ROCK_CUT = 1 -- a rock nestled against roots stays; one deeper in a trunk goes
local REACH = 16 -- trunk ray start, studs from the centre at scale 1 (the widest root flare measured 11.7)
local HEIGHTS = { 1, 2.5 } -- above each item's pivot (its ground point)
local DIRS = 24
local ROCKS: { [string]: boolean } = {
	BasaltBoulder = true,
	Boulder_B = true,
	Boulder_C = true,
	Boulder_D = true,
	MossyBoulderCluster = true,
	RockCluster_A = true,
}
local SKIP: { [string]: boolean } =
	{ FoliageClusters = true, ValleyMist = true, LavaRivers = true, Barriers = true, BackgroundVista = true }
local PROPS: { [string]: boolean } = { BrokenStoneWall = true, VinePillar = true, LanternPost = true }

type Item = {
	m: Model,
	c: Vector3,
	s: number,
	trunk: { Instance },
	rock: boolean,
	prof: { { number } }?,
	rMax: number?,
}

return function(Kit: any, mode: string, a: number?, b: number?): string
	local area = Kit.area("OpenWorld", "jackon-jn")
	local counting = mode == "scan" or (mode == "props" and a == 0)

	-- every visible built part outside the foliage answers queries for this call only
	local restore: { [BasePart]: boolean } = {}
	local roots: { Instance } = {}
	local function queryable(p: BasePart)
		if not p.CanQuery then
			restore[p] = false
			p.CanQuery = true
		end
	end
	for _, f in area:GetChildren() do
		if not SKIP[f.Name] then
			table.insert(roots, f)
			for _, p in f:GetDescendants() do
				if p:IsA("BasePart") then
					queryable(p)
				end
			end
		end
	end
	local function done(text: string): string
		for p, v in restore do
			p.CanQuery = v
		end
		return text
	end
	local probe = Instance.new("Part")
	probe.Shape = Enum.PartType.Cylinder
	probe.Anchored, probe.CanCollide, probe.CanQuery, probe.Transparency = true, false, false, 1
	probe.Parent = workspace
	local function solid(p: BasePart): boolean
		return p.Transparency < 1 or p.Name == "Collider"
	end
	local function owner(p: Instance): string
		local top, model = p, p
		while top.Parent and top.Parent ~= area do
			if top:IsA("Model") then
				model = top
			end
			top = top.Parent :: Instance
		end
		return `{top.Name}.{model.Name}`
	end

	if mode == "props" then
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include
		op.FilterDescendantsInstances = roots
		local hits, removed = {}, 0
		for _, road in area.RoadsideProps:GetChildren() do
			for _, piece in road:GetChildren() do
				if not (piece:IsA("Model") and PROPS[piece.Name]) then
					continue
				end
				local base = piece:GetPivot().Position.Y
				local hit: string? = nil
				for _, p in piece:GetDescendants() do
					if p:IsA("BasePart") and hit == nil then
						for _, q in workspace:GetPartsInPart(p, op) do
							local top = q.Position.Y + q.Size.Y / 2
							if not q:IsDescendantOf(piece) and solid(q) and top > base + 1 then
								local other = q:FindFirstAncestorWhichIsA("Model")
								if not (other and other.Name == "WildflowerPatch") then
									hit = owner(q)
									break
								end
							end
						end
					end
				end
				if hit then
					table.insert(
						hits,
						`{road.Name}.{piece.Name}@{math.floor(piece:GetPivot().X)},{math.floor(piece:GetPivot().Z)}>{hit}`
					)
					if not counting then
						piece:Destroy()
						removed += 1
					end
				end
			end
		end
		probe:Destroy()
		return done(`props: {#hits} in something, {removed} removed: {table.concat(hits, " ")}`)
	end

	assert((mode == "trees" or mode == "scan") and a and b, "WorldUntangle: trees|scan a b, or props")
	local cells = area.FoliageClusters:GetChildren()
	table.sort(cells, function(x: Instance, y: Instance)
		return x.Name < y.Name
	end)

	-- every tree and cluster rock in a 64-stud hash (neighbours across chunk edges count too)
	local hash: { [string]: { Item } } = {}
	local chunk: { Item } = {}
	for i, cell in cells do
		for _, m in cell:GetChildren() do
			local rock = ROCKS[m.Name] == true
			if not (m:IsA("Model") and (rock or m:GetAttribute("TR"))) then
				continue
			end
			local t: Item = { m = m, c = m:GetPivot().Position, s = m:GetScale(), trunk = {}, rock = rock }
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") and p.CanCollide then
					queryable(p)
					table.insert(t.trunk, p)
				end
			end
			local k = `{math.floor(t.c.X / 64)},{math.floor(t.c.Z / 64)}`
			hash[k] = hash[k] or {}
			table.insert(hash[k], t)
			if not rock and i >= a and i <= b then
				table.insert(chunk, t)
			end
		end
	end

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	-- the item's outline: how far its solid parts reach from its centre in DIRS directions, at each of HEIGHTS
	local function profile(t: Item): ({ { number } }, number)
		if not t.prof then
			rp.FilterDescendantsInstances = t.trunk
			local prof, rMax, r = {}, 0, REACH * t.s
			for hi, h in HEIGHTS do
				prof[hi] = {}
				for k = 1, DIRS do
					local ang = (k - 1) / DIRS * math.pi * 2
					local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
					local hit = workspace:Raycast(Vector3.new(t.c.X, t.c.Y + h, t.c.Z) + dir * r, -dir * r, rp)
					prof[hi][k] = if hit then r - hit.Distance else 0
					rMax = math.max(rMax, prof[hi][k])
				end
			end
			t.prof, t.rMax = prof, rMax
		end
		return t.prof :: { { number } }, t.rMax :: number
	end
	-- how deep the tips of a's outline reach into b's outline (interpolated between b's directions)
	local function depth(x: Item, y: Item, hi: number): number
		local px, py = (profile(x)), (profile(y))
		local worst = -math.huge
		for k = 1, DIRS do
			local ang = (k - 1) / DIRS * math.pi * 2
			local v = Vector2.new(x.c.X - y.c.X + math.cos(ang) * px[hi][k], x.c.Z - y.c.Z + math.sin(ang) * px[hi][k])
			local f = (math.atan2(v.Y, v.X) % (math.pi * 2)) / (math.pi * 2) * DIRS
			local i0 = math.floor(f) % DIRS + 1
			local w = f - math.floor(f)
			worst = math.max(worst, py[hi][i0] * (1 - w) + py[hi][i0 % DIRS + 1] * w - v.Magnitude)
		end
		return worst
	end

	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = roots
	local pairCuts, inPart, rocks, worst = 0, 0, 0, 0
	local why: { [string]: number } = {}
	local gone: { [Model]: boolean } = {}
	local function drop(m: Model)
		gone[m] = true
		if not counting then
			m:Destroy()
		end
	end
	for n, t in chunk do
		if gone[t.m] then
			continue
		end
		local _, rA = profile(t)
		local bx, bz = math.floor(t.c.X / 64), math.floor(t.c.Z / 64)
		for ix = bx - 1, bx + 1 do
			for iz = bz - 1, bz + 1 do
				for _, o in hash[`{ix},{iz}`] or {} :: { Item } do
					if o == t or gone[o.m] or gone[t.m] then
						continue
					end
					local _, rB = profile(o)
					if Vector2.new(o.c.X - t.c.X, o.c.Z - t.c.Z).Magnitude >= rA + rB then
						continue
					end
					local cut = -math.huge
					for hi in HEIGHTS do
						cut = math.max(cut, depth(t, o, hi), depth(o, t, hi))
					end
					if o.rock and cut > ROCK_CUT then
						rocks += 1
						drop(o.m)
					elseif not o.rock and cut > CUT then
						pairCuts += 1
						worst = math.max(worst, cut)
						drop(if rB < rA then o.m else t.m)
					end
				end
			end
		end
		if gone[t.m] then
			continue
		end
		-- trunk core (the median of its outline) against built parts
		local prof = profile(t)
		local es = table.clone(prof[1])
		table.sort(es)
		local core = math.max(es[DIRS // 2], 0.8)
		probe.Size = Vector3.new(2.5, core * 2, core * 2)
		probe.CFrame = CFrame.new(t.c + Vector3.new(0, 2.25, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		for _, q in workspace:GetPartsInPart(probe, op) do
			if solid(q) then
				inPart += 1
				local key = owner(q)
				why[key] = (why[key] or 0) + 1
				drop(t.m)
				break
			end
		end
		if n % 50 == 0 then
			task.wait()
		end
	end
	probe:Destroy()
	local list = {}
	for k, v in why do
		table.insert(list, `{k}={v}`)
	end
	table.sort(list)
	return done(
		`{mode} cells {a}-{b} ({#chunk} trees): {pairCuts} trunk pairs cut > {CUT} (worst {math.floor(worst * 10) / 10}), {inPart} trees in built parts, {rocks} rocks > {ROCK_CUT} into trunks{if counting
			then ""
			else " (removed)"}; parts hit: {table.concat(list, " ")}`
	)
end
