--!strict
-- Carves the seven frontier passes through the ring of hills around the Central Meadows. Each pass is a polyline
-- (start in the meadows, seal point, end inside the region) with a 40-stud floor and a 12-stud cobbled road, cut or
-- filled to a piecewise-linear height profile; the banks blend back into the old ground at about 45 degrees.
-- Load it as a ModuleScript (ServerStorage.WorldTools.Passes) and call it from Studio MCP execute_luau in Edit:
-- require(module)(passName, firstTile, seconds, paintOnly?) carves tiles from firstTile on for about `seconds` and
-- returns the next tile to carve (nil when the pass is done) plus a log line. Carve each pass once: it reads the
-- ground it changes. paintOnly repaints the road and floor and can run any number of times.
-- Polylines and heights come from a terrain survey on 2026-12-14; seal points match src/shared/Frontier.luau.

local RES = 4
local HALF_ROAD, HALF_FLOOR = 6, 20
local BANK_PER_STUD, MIN_BANK, MAX_BANK = 1.5, 16, 360
local TILE = 128
local Y_LO, Y_HI = -40, 520

-- heights: { arc length, road height }; seal: arc length of the seal point; beyond: floor material past it
type Pass = { points: { Vector2 }, heights: { { number } }, seal: number, beyond: Enum.Material }

local function v(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

local M = Enum.Material
local PASSES: { [string]: Pass } = {
	N = {
		points = { v(72, -860), v(72, -1250), v(72, -1500) },
		heights = { { 0, 29 }, { 640, 294 } },
		seal = 390,
		beyond = M.Snow,
	},
	NW = {
		points = { v(-200, -840), v(-635, -971), v(-860, -1110) },
		heights = { { 0, 17 }, { 240, 19 }, { 454, 110 }, { 718, 98 } },
		seal = 454,
		beyond = M.LeafyGrass,
	},
	NE = {
		points = { v(452, -889), v(779, -971), v(1000, -1120) },
		heights = { { 0, 3 }, { 300, 24 }, { 603, 48 } },
		seal = 337,
		beyond = M.Basalt,
	},
	E = {
		points = { v(400, -60), v(1060, -130), v(1420, -160) },
		heights = { { 0, 8 }, { 663, 60 }, { 1024, 30 } },
		seal = 663,
		beyond = M.Asphalt,
	},
	W = {
		points = { v(-440, 0), v(-930, -100), v(-1250, -140) },
		heights = { { 0, 48 }, { 500, 130 }, { 660, 150 }, { 822, 158 } },
		seal = 500,
		beyond = M.Ground,
	},
	SE = {
		points = { v(400, 150), v(780, 440), v(980, 600) },
		heights = { { 0, 43 }, { 478, 140 }, { 734, 176 } },
		seal = 478,
		beyond = M.Salt,
	},
	SW = {
		points = { v(-300, 120), v(-635, 443), v(-860, 640) },
		heights = { { 0, 12 }, { 465, 100 }, { 764, 34 } },
		seal = 465,
		beyond = M.Grass,
	},
}

local function profile(heights: { { number } }, s: number): number
	if s <= heights[1][1] then
		return heights[1][2]
	end
	for i = 2, #heights do
		local a, b = heights[i - 1], heights[i]
		if s <= b[1] then
			return a[2] + (b[2] - a[2]) * (s - a[1]) / (b[1] - a[1])
		end
	end
	return heights[#heights][2]
end

-- Distance from p to the polyline and the arc length of the nearest point on it.
local function nearest(points: { Vector2 }, p: Vector2): (number, number)
	local best, bestS, acc = math.huge, 0, 0
	for i = 1, #points - 1 do
		local a, ab = points[i], points[i + 1] - points[i]
		local len = ab.Magnitude
		local t = math.clamp((p - a):Dot(ab) / (len * len), 0, 1)
		local d = (p - (a + ab * t)).Magnitude
		if d < best then
			best, bestS = d, acc + t * len
		end
		acc += len
	end
	return best, bestS
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local terrain = workspace.Terrain

local function tiles(pass: Pass): { Vector2 }
	local reach = HALF_FLOOR + MAX_BANK + TILE
	local mn, mx = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, p in pass.points do
		mn, mx = mn:Min(p), mx:Max(p)
	end
	local list = {}
	for x = math.floor((mn.X - reach) / TILE) * TILE, mx.X + reach, TILE do
		for z = math.floor((mn.Y - reach) / TILE) * TILE, mx.Y + reach, TILE do
			local centre = Vector2.new(x + TILE / 2, z + TILE / 2)
			if nearest(pass.points, centre) < HALF_FLOOR + MAX_BANK + TILE * 0.71 then
				table.insert(list, Vector2.new(x, z))
			end
		end
	end
	return list
end

local function floorMaterial(pass: Pass, dist: number, s: number): Enum.Material
	return if dist <= HALF_ROAD then M.Cobblestone elseif s > pass.seal then pass.beyond else M.Grass
end

-- paintOnly: repaint the road and floor surface without changing the ground's shape.
local function carveTile(pass: Pass, corner: Vector2, paintOnly: boolean): number
	local region =
		Region3.new(Vector3.new(corner.X, Y_LO, corner.Y), Vector3.new(corner.X + TILE, Y_HI, corner.Y + TILE))
	local mats, occs = terrain:ReadVoxels(region, RES)
	local n, ny = TILE // RES, (Y_HI - Y_LO) // RES
	local changed = 0
	for i = 1, n do
		for k = 1, n do
			local x, z = corner.X + (i - 1) * RES + 2, corner.Y + (k - 1) * RES + 2
			local dist, s = nearest(pass.points, Vector2.new(x, z))
			if dist > HALF_FLOOR + MAX_BANK then
				continue
			end
			-- old surface: the top solid voxel, and its material
			local h0, top = Y_LO, M.Grass
			for j = ny, 1, -1 do
				local mat = mats[i][j][k]
				if mat ~= M.Air and mat ~= M.Water then
					h0, top = Y_LO + (j - 1) * RES + occs[i][j][k] * RES, mat
					break
				end
			end
			if paintOnly then
				if dist <= HALF_FLOOR then
					changed += 1
					local floor = floorMaterial(pass, dist, s)
					for j = 1, ny do
						local mat = mats[i][j][k]
						if mat ~= M.Air and mat ~= M.Water and h0 - (Y_LO + j * RES) <= 8 then
							mats[i][j][k] = floor
						end
					end
				end
				continue
			end
			local road = profile(pass.heights, s)
			local w = 1
			if dist > HALF_FLOOR then
				local bank = math.clamp(math.abs(h0 - road) * BANK_PER_STUD, MIN_BANK, MAX_BANK)
				w = 1 - smooth((dist - HALF_FLOOR) / bank)
			end
			if w <= 0 then
				continue
			end
			local hn = h0 + (road - h0) * w
			local surface = if dist <= HALF_FLOOR
				then floorMaterial(pass, dist, s)
				elseif math.abs(hn - h0) > 6 then M.Rock
				else top
			changed += 1
			for j = 1, ny do
				local vy = Y_LO + (j - 1) * RES
				local o = math.clamp((hn - vy) / RES, 0, 1)
				local old = mats[i][j][k]
				if o > 0 then
					if hn - (vy + RES) <= 8 then
						mats[i][j][k] = surface
					elseif old == M.Air or old == M.Water then
						mats[i][j][k] = M.Rock
					end
					occs[i][j][k] = o
				elseif old ~= M.Water then
					mats[i][j][k], occs[i][j][k] = M.Air, 0
				end
			end
		end
	end
	if changed > 0 then
		terrain:WriteVoxels(region, RES, mats, occs)
	end
	return changed
end

return function(name: string, firstTile: number, seconds: number, paintOnly: boolean?): (number?, string)
	local pass = PASSES[name]
	assert(pass, "unknown pass " .. name)
	local list = tiles(pass)
	local started = os.clock()
	local columns = 0
	for t = firstTile, #list do
		columns += carveTile(pass, list[t], paintOnly == true)
		task.wait()
		if os.clock() - started > seconds and t < #list then
			return t + 1,
				("%s: tiles %d..%d of %d, %d columns, %.1f s"):format(
					name,
					firstTile,
					t,
					#list,
					columns,
					os.clock() - started
				)
		end
	end
	return nil,
		("%s: tiles %d..%d done, %d columns, %.1f s"):format(name, firstTile, #list, columns, os.clock() - started)
end
