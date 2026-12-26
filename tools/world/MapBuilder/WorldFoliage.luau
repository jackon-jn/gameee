--!strict
-- Overworld foliage from ServerStorage.FoliageKit and GameeeKit: Bridson Poisson-disk cluster centres per 256 stud
-- cell (32 x 32 cells over the 8,192 world, play square only), thinned by a grove noise field so dense groves sit beside
-- open meadows, then biome themed by kingdom (Dawn, Sylvana, Solarian, Noctis, Ashfall). Cluster = 1-2 mature trees + a
-- sapling + ferns + grass / flowers + boulders, each snapped to the terrain with a downward raycast. A tree is dropped
-- when its trunk circle (measured mesh radius, 2 stud gap) touches one already placed here or in a neighbouring cell.
-- Never on roads, pads, water, steep ground or the hub. One Model per cell (Atomic, SLIM).
--   WorldFoliage "clear"          -- empties FoliageClusters and RoadsideProps
--   WorldFoliage "rows a b"       -- cell rows a..b of 32 (north to south)
--   WorldFoliage "count a b"      -- same walk, places nothing, returns the cluster count (tunes GROVE_K)
--   WorldFoliage "roadside" [i]   -- broken walls, vine pillars, lantern posts and wildflowers along every main road (or
--                                    road i only); a road's previous set is archived to ServerStorage.MapArchive.QA
local CELL = 256
local SPACING = 26 -- Poisson-disk radius for cluster centres
local GROVE_K = 1 -- global acceptance scale
local GAP = 2 -- studs between two trunk circles
local SS = game:GetService("ServerStorage")

-- Trunk circle radius at scale 1, measured by horizontal raycasts on each mesh 1-3 studs above its base.
local TRUNK: { [string]: number } = {
	GnarledOak_A = 12,
	GnarledOak_B = 12, -- root flare; 6.7 let neighbours grow into it (QA gate 2026-12-16)
	WindsweptPine = 7.8,
	Deadwood = 11.3,
	GoldenMaple_L = 10.3,
	GoldenMaple_M = 8.4,
	CharredTrunk = 8.6,
	Pine_A = 4.7,
	Pine_B = 5.2,
	Autumn_A = 7.2,
	DeadTree_A = 5.6,
	Oak_B = 8,
	Oak_C = 8.3,
}

type Biome = {
	trees: { string },
	grass: { string },
	fern: { string },
	rocks: { string },
	tree2: number, -- chance of a second mature tree
	sapling: number, -- chance of a sapling
	ferns: { number },
	grasses: { number },
	rockMax: number,
	mult: number, -- density scale of the grove field
	floor: number, -- density kept in open ground
	tint: { [string]: Color3 }?, -- per kit model colour
}
local PALE = Color3.fromRGB(226, 220, 176)
local WHITE = Color3.fromRGB(234, 232, 224)
local CHAR = Color3.fromRGB(72, 62, 58)
local BIOMES: { [string]: Biome } = {
	-- oaks only (one tree family in the arrival view), golden grass and wildflowers, open meadows between groves
	Dawn = {
		trees = { "GnarledOak_A", "GnarledOak_B", "Oak_B", "Oak_B", "Oak_B" },
		grass = { "GoldenTallGrass", "WildflowerPatch", "GoldenTallGrass", "GoldenTallGrass" },
		fern = { "FernBush" },
		rocks = { "MossyBoulderCluster" },
		tree2 = 0.4,
		sapling = 0.5,
		ferns = { 1, 2 },
		grasses = { 2, 3 },
		rockMax = 1,
		mult = 1.3,
		floor = 0.06,
	},
	-- dense lush forest, golden and autumn canopies: the densest
	Sylvana = {
		trees = { "GoldenMaple_L", "GoldenMaple_M", "Autumn_A", "GoldenMaple_L", "Autumn_A", "Oak_C" },
		grass = { "SpiritLanternFlora", "WildflowerPatch", "GoldenTallGrass" },
		fern = { "FernBush" },
		rocks = { "MossyBoulderCluster" },
		tree2 = 0.6,
		sapling = 0.5,
		ferns = { 1, 2 },
		grasses = { 1, 2 },
		rockMax = 1,
		mult = 1.6,
		floor = 0.55,
	},
	-- sparse and manicured: slim pines, pale grass, white stone
	Solarian = {
		trees = { "Pine_A", "Pine_B", "Pine_A", "Pine_A" },
		grass = { "GrassTuft_A", "GrassTuft_B", "Flowers_A" },
		fern = { "Bush_C" },
		rocks = { "Boulder_B", "Boulder_C", "RockCluster_A" },
		tree2 = 0.15,
		sapling = 0.15,
		ferns = { 0, 1 },
		grasses = { 1, 2 },
		rockMax = 1,
		mult = 0.4,
		floor = 0.2,
		tint = { GrassTuft_A = PALE, GrassTuft_B = PALE, Boulder_B = WHITE, Boulder_C = WHITE, RockCluster_A = WHITE },
	},
	-- deadwood, night blooms and boggy reeds
	Noctis = {
		trees = { "Deadwood", "DeadTree_A", "Deadwood", "DeadTree_A", "GnarledOak_B" },
		grass = { "NightBloom", "NightBloom", "Reeds_A", "Mushrooms_A" },
		fern = { "FernBush", "Reeds_A" },
		rocks = { "MossyBoulderCluster", "BasaltBoulder" },
		tree2 = 0.45,
		sapling = 0.3,
		ferns = { 1, 2 },
		grasses = { 2, 3 },
		rockMax = 1,
		mult = 1.1,
		floor = 0.06,
	},
	-- charred and sparse, basalt boulders
	Ashfall = {
		trees = { "CharredTrunk", "CharredTrunk", "DeadTree_A" },
		grass = { "GrassTuft_B" },
		fern = { "BasaltBoulder" },
		rocks = { "BasaltBoulder", "Boulder_D" },
		tree2 = 0.2,
		sapling = 0.1,
		ferns = { 0, 1 },
		grasses = { 0, 1 },
		rockMax = 3,
		mult = 0.8,
		floor = 0.12,
		tint = { GrassTuft_B = CHAR, Boulder_D = CHAR },
	},
}

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function pick(list: { string }, rng: Random): string
	return list[rng:NextInteger(1, #list)]
end

-- Bridson Poisson-disk sampling inside [x0, x0 + w] x [z0, z0 + h]: no two points closer than r.
local function poisson(rng: Random, x0: number, z0: number, w: number, h: number, r: number): { Vector2 }
	local cs = r / math.sqrt(2)
	local gw, gh = math.ceil(w / cs), math.ceil(h / cs)
	local grid: { [number]: number } = {}
	local pts: { Vector2 } = {}
	local active: { number } = {}
	local function add(p: Vector2)
		table.insert(pts, p)
		table.insert(active, #pts)
		grid[math.floor((p.Y - z0) / cs) * gw + math.floor((p.X - x0) / cs)] = #pts
	end
	add(Vector2.new(x0 + rng:NextNumber(0, w), z0 + rng:NextNumber(0, h)))
	while #active > 0 do
		local ai = rng:NextInteger(1, #active)
		local base = pts[active[ai]]
		local found = false
		for _ = 1, 20 do
			local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(r, 2 * r)
			local x, z = base.X + math.cos(a) * d, base.Y + math.sin(a) * d
			if x < x0 or x > x0 + w or z < z0 or z > z0 + h then
				continue
			end
			local gx, gz = math.floor((x - x0) / cs), math.floor((z - z0) / cs)
			local clear = true
			for iz = math.max(gz - 2, 0), math.min(gz + 2, gh - 1) do
				for ix = math.max(gx - 2, 0), math.min(gx + 2, gw - 1) do
					local j = grid[iz * gw + ix]
					if j and (pts[j].X - x) ^ 2 + (pts[j].Y - z) ^ 2 < r * r then
						clear = false
					end
				end
			end
			if clear then
				add(Vector2.new(x, z))
				found = true
				break
			end
		end
		if not found then
			active[ai] = active[#active]
			table.remove(active)
		end
	end
	return pts
end

return function(Kit: any, mode: string, a: number?, b: number?): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local root = Kit.folder(area, "FoliageClusters")
	root:AddTag("FarCullPlants") -- the client may fade its small plants far away (Quality); trees stay
	local side = Kit.folder(area, "RoadsideProps")
	Kit.folder(area, "POIs")
	if mode == "clear" then
		Kit.clear(root)
		Kit.clear(side)
		for biome in BIOMES do
			root:SetAttribute(`Clusters_{biome}`, nil)
		end
		return "foliage cleared"
	end

	local kits = { SS:WaitForChild("FoliageKit"), SS:WaitForChild("GameeeKit") }
	local CELLS = math.floor(2 * W.HALF / CELL)
	local LIMIT = W.PLAY_HALF - 40
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { workspace.Terrain }

	-- Terrain height under (x, z) by a downward ray (falls back to the analytic height when the ray misses).
	local function ground(x: number, z: number): number
		local est = (H.sample(x, z))
		local hit = workspace:Raycast(Vector3.new(x, est + 60, z), Vector3.new(0, -160, 0), rayParams)
		return if hit then hit.Position.Y else est
	end

	local function place(
		parent: Instance,
		name: string,
		x: number,
		z: number,
		scale: number,
		rng: Random,
		yaw: number?,
		tint: Color3?
	): Model
		local src
		for _, kit in kits do
			src = src or kit:FindFirstChild(name)
		end
		assert(src and src:IsA("Model"), `WorldFoliage: no kit model {name}`)
		local m = src:Clone()
		m:ScaleTo(scale)
		m:PivotTo(CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, yaw or rng:NextNumber(0, math.pi * 2), 0))
		if tint then
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					p.Color = tint
				end
			end
		end
		m.Parent = parent
		return m
	end

	-- Trunk circles of every tree placed so far, in 64 stud buckets.
	local trunks: { [number]: { { number } } } = {}
	local function bucket(ix: number, iz: number): number
		return ix * 100003 + iz
	end
	local function trunkFree(x: number, z: number, r: number): boolean
		local bx, bz = math.floor(x / 64), math.floor(z / 64)
		for ix = bx - 1, bx + 1 do
			for iz = bz - 1, bz + 1 do
				for _, t in trunks[bucket(ix, iz)] or {} do
					if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 < (t[3] + r + GAP) ^ 2 then
						return false
					end
				end
			end
		end
		return true
	end
	local function trunkAdd(x: number, z: number, r: number)
		local k = bucket(math.floor(x / 64), math.floor(z / 64))
		trunks[k] = trunks[k] or {}
		table.insert(trunks[k], { x, z, r })
	end

	local ok = H.open
	local function biomeAt(x: number, z: number): string
		return if H.realm(x, z) == "solarian" then "Solarian" else H.biome(x, z)
	end

	-- 0..1: how likely a cluster centre is kept. Groves are noise blobs; meadows keep a thin scatter.
	local function density(x: number, z: number, B: Biome): number
		local g = smooth(0.27, 0.40, math.noise(x / 420, z / 420, 3.17) + 0.22 * math.noise(x / 170, z / 170, 8.3))
		local d = (0.012 + 0.95 * g + 0.12 * H.forest(x, z)) * B.mult + B.floor
		return math.clamp(d, 0, 1) * GROVE_K
	end

	local function seedOf(row: number, col: number): number
		return row * 7919 + col * 104729 + 13
	end

	if mode == "roadside" then
		local n = 0
		local pieces =
			{ "BrokenStoneWall", "BrokenStoneWall", "VinePillar", "LanternPost", "WildflowerPatch", "WildflowerPatch" }
		for ri, road in W.ROADS do
			if a and ri ~= a then
				continue
			end
			local previous = side:FindFirstChild(`Road{ri}`)
			if previous then
				previous.Name = `Road{ri}_replaced`
				previous:SetAttribute("QaFrom", "OpenWorld.RoadsideProps (rebuilt by WorldFoliage roadside)")
				previous.Parent = game:GetService("ServerStorage"):WaitForChild("MapArchive"):WaitForChild("QA")
			end
			local rng = Random.new(500 + ri)
			local model = Instance.new("Model")
			model.Name = `Road{ri}`
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			for i = 1, #road.points - 1 do
				local p0, p1 = road.points[i], road.points[i + 1]
				local len = (p1 - p0).Magnitude
				local dir = (p1 - p0).Unit
				local nrm = Vector2.new(-dir.Y, dir.X)
				local yaw = math.atan2(-dir.Y, dir.X)
				local s = rng:NextNumber(10, 30)
				while s < len do
					local c = p0 + dir * s
					local sign = if rng:NextNumber() < 0.5 then 1 else -1
					local off = road.width / 2 + rng:NextNumber(9, 16)
					local pos = c + nrm * off * sign
					local name = pick(pieces, rng)
					if name == "LanternPost" then
						pos = c + nrm * (road.width / 2 + 4) * sign
					end
					if ok(pos.X, pos.Y, 0) then
						place(
							model,
							name,
							pos.X,
							pos.Y,
							rng:NextNumber(0.9, 1.25),
							rng,
							if name == "WildflowerPatch" then nil else yaw
						)
						n += 1
					end
					s += rng:NextNumber(30, 60)
					Kit.flush(60)
				end
			end
			model.Parent = side
			task.wait()
		end
		return `roadside: {n} pieces`
	end

	assert(
		(mode == "rows" or mode == "count") and a and b,
		"WorldFoliage: mode clear | rows a b | count a b | roadside"
	)
	local counting = mode == "count"
	local tally: { [string]: number } = { Dawn = 0, Noctis = 0, Sylvana = 0, Solarian = 0, Ashfall = 0 }
	local clusters, treesPlaced, rejected = 0, 0, 0
	if a and a > 1 and not counting then -- trunks of the row above, so a chunk starts clear of it
		for _, cell in root:GetChildren() do
			local _, row = string.match(cell.Name, "^Cluster_(%d+)_(%d+)$")
			if tonumber(row) == a - 1 then
				for _, m in cell:GetChildren() do
					local r = m:GetAttribute("TR")
					if r then
						local p = (m :: Model):GetPivot().Position
						trunkAdd(p.X, p.Z, r)
					end
				end
			end
		end
	end
	for row = math.max(a, 1), math.min(b, CELLS) do
		for col = 1, CELLS do
			local x0, z0 = -W.HALF + (col - 1) * CELL, -W.HALF + (row - 1) * CELL
			if math.abs(x0 + CELL / 2) > LIMIT + CELL / 2 or math.abs(z0 + CELL / 2) > LIMIT + CELL / 2 then
				continue
			end
			local rng = Random.new(seedOf(row, col))
			local cell = Instance.new("Model")
			cell.Name = `Cluster_{col}_{row}`
			cell.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			pcall(function()
				cell.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
			end)
			local inset = SPACING / 2
			local centres = poisson(rng, x0 + inset, z0 + inset, CELL - SPACING, CELL - SPACING, SPACING)
			local here = 0
			for _, p in centres do
				local x, z = p.X, p.Y
				if math.abs(x) > LIMIT or math.abs(z) > LIMIT then
					continue
				end
				local biome = biomeAt(x, z)
				local B = BIOMES[biome]
				if rng:NextNumber() >= density(x, z, B) or not ok(x, z, 22) then
					continue
				end
				tally[biome] += 1
				here += 1
				if counting then
					continue
				end
				local function around(minR: number, maxR: number): (number, number)
					local ang, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(minR, maxR)
					return x + math.cos(ang) * d, z + math.sin(ang) * d
				end
				-- one tree: up to 8 tries at (cx, cz) plus a ring, kept when its trunk circle is clear and the ground open
				local function tree(name: string, scale: number, cx: number, cz: number, ring: number)
					local r = TRUNK[name] * scale
					for k = 1, 8 do
						local tx, tz = cx, cz
						if k > 1 then
							local ang, d = rng:NextNumber(0, math.pi * 2), ring + rng:NextNumber(0, 3 * k)
							tx, tz = cx + math.cos(ang) * d, cz + math.sin(ang) * d
						end
						if trunkFree(tx, tz, r) and ok(tx, tz, r + 4) then
							trunkAdd(tx, tz, r)
							local m = place(cell, name, tx, tz, scale, rng)
							m:SetAttribute("TR", r)
							treesPlaced += 1
							return tx, tz
						end
					end
					rejected += 1
					return nil, nil
				end
				local mature = pick(B.trees, rng)
				local ms = rng:NextNumber(0.9, 1.35)
				local mx, mz = tree(mature, ms, x, z, 2)
				if mx and mz then
					if rng:NextNumber() < B.tree2 then
						local other = pick(B.trees, rng)
						tree(other, rng:NextNumber(0.9, 1.35), mx, mz, TRUNK[mature] * ms + TRUNK[other] + GAP + 2)
					end
					if rng:NextNumber() < B.sapling then
						tree(mature, rng:NextNumber(0.3, 0.45), mx, mz, TRUNK[mature] * ms + GAP + 4)
					end
				end
				local function dress(
					list: { string },
					lo: number,
					hi: number,
					minR: number,
					maxR: number,
					s0: number,
					s1: number
				)
					for _ = 1, rng:NextInteger(lo, hi) do
						local fx, fz = around(minR, maxR)
						local name = pick(list, rng)
						local m = place(
							cell,
							name,
							fx,
							fz,
							rng:NextNumber(s0, s1),
							rng,
							nil,
							if B.tint then B.tint[name] else nil
						)
						local ext = m:GetExtentsSize()
						if list == B.rocks and not trunkFree(fx, fz, math.min(ext.X, ext.Z) * 0.4) then
							m:Destroy() -- a rock never grows through a trunk
						end
					end
				end
				dress(B.fern, B.ferns[1], B.ferns[2], 5, 14, 0.9, 1.5)
				dress(B.grass, B.grasses[1], B.grasses[2], 4, 17, 0.9, 1.6)
				dress(B.rocks, if B.rockMax > 1 then 1 else 0, B.rockMax, 10, 18, 0.8, 1.6)
			end
			clusters += here
			if not counting and here > 0 then
				cell:SetAttribute("Clusters", here)
				cell.Parent = root
			else
				cell:Destroy()
			end
			Kit.flush(1)
		end
	end
	if not counting then
		for biome, n in tally do
			root:SetAttribute(`Clusters_{biome}`, (root:GetAttribute(`Clusters_{biome}`) or 0) + n)
		end
	end
	return `{mode} rows {a}-{b}: {clusters} clusters (Dawn {tally.Dawn}, Noctis {tally.Noctis}, Sylvana {tally.Sylvana}, Solarian {tally.Solarian}, Ashfall {tally.Ashfall}), {treesPlaced} trees, {rejected} tree tries dropped`
end
