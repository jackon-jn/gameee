--!strict
-- Overworld foliage from ServerStorage.FoliageKit (tools/blender_foliage_kit.py): Bridson Poisson-disk cluster centres per
-- 256 stud cell, thinned by a grove noise field so dense groves (25-45 stud tree spacing) sit beside open meadows, then biome
-- themed by kingdom region. Cluster = 1-2 mature trees + 1 sapling + ferns + grass / flowers + boulders, each snapped to the
-- terrain with a downward raycast. Never on roads, pads, water, steep ground or the hub. One Model per cell (Atomic, SLIM).
--   WorldFoliage "clear"          -- empties FoliageClusters and RoadsideProps
--   WorldFoliage "rows a b"       -- cell rows a..b of 48 (north to south)
--   WorldFoliage "count a b"      -- same walk, places nothing, returns the cluster count (tunes GROVE_K)
--   WorldFoliage "roadside" [i]   -- broken walls, vine pillars, lantern posts and wildflowers along every main road (or
--                                    road i only); a road's previous set is archived to ServerStorage.MapArchive.QA
local CELL = 256
local CELLS = 48
local SPACING = 34 -- Poisson-disk radius for cluster centres
local GROVE_K = 0.75 -- global acceptance scale

type Biome = { trees: { string }, grass: { string }, fern: { string }, rocks: { string }, rockCount: number }
local BIOMES: { [string]: Biome } = {
	Dawn = {
		trees = { "GnarledOak_A", "GnarledOak_B", "WindsweptPine", "GnarledOak_A", "WindsweptPine" },
		grass = { "GoldenTallGrass", "WildflowerPatch", "GoldenTallGrass" },
		fern = { "FernBush" },
		rocks = { "MossyBoulderCluster" },
		rockCount = 1,
	},
	Noctis = {
		trees = { "Deadwood", "Deadwood", "GnarledOak_B", "Deadwood" },
		grass = { "NightBloom", "NightBloom", "GoldenTallGrass" },
		fern = { "FernBush" },
		rocks = { "MossyBoulderCluster", "BasaltBoulder" },
		rockCount = 1,
	},
	Sylvana = {
		trees = { "GoldenMaple_L", "GoldenMaple_M", "GoldenMaple_L" },
		grass = { "SpiritLanternFlora", "WildflowerPatch", "SpiritLanternFlora" },
		fern = { "FernBush" },
		rocks = { "MossyBoulderCluster" },
		rockCount = 1,
	},
	Ashfall = {
		trees = { "CharredTrunk", "CharredTrunk", "Deadwood" },
		grass = { "GoldenTallGrass" },
		fern = { "BasaltBoulder" },
		rocks = { "BasaltBoulder" },
		rockCount = 2,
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
	local side = Kit.folder(area, "RoadsideProps")
	Kit.folder(area, "POIs")
	Kit.folder(area, "BackgroundVista")
	if mode == "clear" then
		Kit.clear(root)
		Kit.clear(side)
		for biome in BIOMES do
			root:SetAttribute(`Clusters_{biome}`, nil)
		end
		return "foliage cleared"
	end

	local kit = game:GetService("ServerStorage"):WaitForChild("FoliageKit")
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { workspace.Terrain }

	-- Terrain height under (x, z) by a downward ray (falls back to the analytic height when the ray misses).
	local function ground(x: number, z: number): number
		local est = (H.sample(x, z))
		local hit = workspace:Raycast(Vector3.new(x, est + 60, z), Vector3.new(0, -160, 0), rayParams)
		return if hit then hit.Position.Y else est
	end

	local function place(parent: Instance, name: string, x: number, z: number, scale: number, rng: Random, yaw: number?)
		local src = kit:FindFirstChild(name)
		assert(src and src:IsA("Model"), `WorldFoliage: no FoliageKit model {name}`)
		local m = src:Clone()
		m:ScaleTo(scale)
		m:PivotTo(CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, yaw or rng:NextNumber(0, math.pi * 2), 0))
		m.Parent = parent
	end

	-- Flat enough, dry, not hub / pad / road / the Golem's road, below the snow line.
	local function ok(x: number, z: number, margin: number): boolean
		if math.abs(x) > W.HALF - 80 or math.abs(z) > W.HALF - 80 or H.blocked(x, z, margin) then
			return false
		end
		for _, f in W.LANDMARKS do
			if (x - f.c.X) ^ 2 + (z - f.c.Y) ^ 2 < (f.r + margin) ^ 2 then
				return false
			end
		end
		local h, liq = H.sample(x, z)
		if liq > h - 0.5 or h > 280 or H.circuitDistance(x, z) < 30 then
			return false
		end
		local hx = H.sample(x + 8, z)
		local hz = H.sample(x, z + 8)
		return math.abs(hx - h) <= 5 and math.abs(hz - h) <= 5
	end

	-- Kingdom region of a point (edges warped by noise so they are not straight lines).
	local function biomeAt(x: number, z: number): string
		local wx = x + math.noise(x / 500, z / 500, 0.31) * 500
		local wz = z + math.noise(x / 500, z / 500, 7.7) * 500
		local c = W.POI.cinderhold
		if (wx - c.X) ^ 2 + (wz - c.Y) ^ 2 < 1700 ^ 2 then
			return "Ashfall"
		elseif wx > 2300 then
			return "Sylvana"
		elseif wx < -2300 then
			return "Noctis"
		end
		return "Dawn"
	end

	-- 0..1: how likely a cluster centre is kept. Groves are noise blobs; meadows keep a thin scatter.
	local function density(x: number, z: number): number
		local g = smooth(0.27, 0.40, math.noise(x / 420, z / 420, 3.17) + 0.22 * math.noise(x / 170, z / 170, 8.3))
		local d = 0.012 + 0.95 * g + 0.12 * H.forest(x, z)
		local r = math.sqrt(x * x + z * z)
		if r > 4200 then
			d *= 0.6
		end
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
	local tally: { [string]: number } = { Dawn = 0, Noctis = 0, Sylvana = 0, Ashfall = 0 }
	local clusters = 0
	for row = math.max(a, 1), math.min(b, CELLS) do
		for col = 1, CELLS do
			local x0, z0 = -W.HALF + (col - 1) * CELL, -W.HALF + (row - 1) * CELL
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
				if rng:NextNumber() >= density(x, z) or not ok(x, z, 22) then
					continue
				end
				local biome = biomeAt(x, z)
				tally[biome] += 1
				here += 1
				if counting then
					continue
				end
				local B = BIOMES[biome]
				local function around(minR: number, maxR: number): (number, number)
					local ang, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(minR, maxR)
					return x + math.cos(ang) * d, z + math.sin(ang) * d
				end
				local mature = pick(B.trees, rng)
				for t = 1, if rng:NextNumber() < 0.5 then 2 else 1 do
					local tx, tz = around(0, if t == 1 then 3 else 8)
					place(cell, if t == 1 then mature else pick(B.trees, rng), tx, tz, rng:NextNumber(0.95, 1.6), rng)
				end
				local sx, sz = around(9, 14)
				place(cell, mature, sx, sz, rng:NextNumber(0.35, 0.5), rng) -- sapling
				for _ = 1, rng:NextInteger(3, 4) do
					local fx, fz = around(5, 13)
					place(cell, pick(B.fern, rng), fx, fz, rng:NextNumber(0.9, 1.5), rng)
				end
				for _ = 1, rng:NextInteger(4, 5) do
					local gx, gz = around(4, 17)
					place(cell, pick(B.grass, rng), gx, gz, rng:NextNumber(0.9, 1.6), rng)
				end
				for _ = 1, rng:NextInteger(1, B.rockCount) do
					local rx, rz = around(10, 18)
					place(cell, pick(B.rocks, rng), rx, rz, rng:NextNumber(0.8, 1.6), rng)
				end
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
	return `{mode} rows {a}-{b}: {clusters} clusters (Dawn {tally.Dawn}, Noctis {tally.Noctis}, Sylvana {tally.Sylvana}, Ashfall {tally.Ashfall})`
end
