--!strict
-- Generates the continent's terrain (8192 x 8192) around the Central Meadows: one height function per region,
-- blended across region edges, a southern coast, edge mountains and flat pads for landmarks. Meadows terrain is
-- kept as it is; within BAND studs of the meadows edge new terrain is merged with the old (the higher wins).
-- Load it as a ModuleScript (ServerStorage.WorldTools.ContinentTerrain) and call it from Studio MCP execute_luau in
-- Edit, a batch of chunk rows per call: require(module)(firstRow, lastRow), rows 0..31 from north to south.
-- Region seeds must match src/shared/Frontier.luau.

local HALF, CHUNK, RES = 4096, 256, 4
local SEA = -8
local BAND = 260
local Y_LO = -104
local OLD_TOP = 640 -- the old terrain stops below this inside OLD_EXTENT
local OLD_EXTENT = 2200

local noise = math.noise
local function fbm(x: number, z: number, s: number): number
	return noise(x / s, z / s, 0.37)
		+ 0.5 * noise(x / s * 2.03, z / s * 2.03, 1.7)
		+ 0.25 * noise(x / s * 4.1, z / s * 4.1, 3.3)
end
local function ridge(x: number, z: number, s: number): number
	return 1 - math.min(1, math.abs(noise(x / s, z / s, 5.1)) * 1.6)
end
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

type Region = { id: string, seed: Vector2, height: (number, number) -> number }

local function volcano(x: number, z: number): number
	local d = math.sqrt((x - 2150) ^ 2 + (z + 2350) ^ 2)
	if d >= 900 then
		return -math.huge
	elseif d < 170 then
		return 400 + 122 * (d / 170) ^ 2 -- crater floor up to the rim
	end
	return 700 * (1 - d / 900) ^ 1.4
end

local REGIONS: { Region } = {
	{
		id = "meadows",
		seed = Vector2.new(72, -264),
		height = function(x, z)
			return 230 + 90 * fbm(x, z, 300) -- the ring mountains, used only for blending
		end,
	},
	{
		id = "solarian",
		seed = Vector2.new(72, -2264),
		height = function(x, z)
			return 220 + 330 * ridge(x, z, 650) + 60 * fbm(x, z, 200)
		end,
	},
	{
		id = "sylvana",
		seed = Vector2.new(-1342, -1678),
		height = function(x, z)
			return 45 + 55 * fbm(x, z, 420)
		end,
	},
	{
		id = "draconic",
		seed = Vector2.new(1486, -1678),
		height = function(x, z)
			return math.max(55 + 45 * fbm(x, z, 380), volcano(x, z))
		end,
	},
	{
		id = "cyber",
		seed = Vector2.new(2072, -264),
		height = function(x, z)
			return 28 + 6 * fbm(x, z, 300)
		end,
	},
	{
		id = "noctis",
		seed = Vector2.new(-1928, -264),
		height = function(x, z)
			return 70 + 100 * fbm(x, z, 520) + 60 * ridge(x, z, 260)
		end,
	},
	{
		id = "astral",
		seed = Vector2.new(1486, 1150),
		height = function(x, z)
			return 20 + 45 * fbm(x, z, 350) - 360 * math.max(0, ridge(x, z, 330) - 0.75) -- rifts
		end,
	},
	{
		id = "harbour",
		seed = Vector2.new(-1342, 1150),
		height = function(x, z)
			return 18 + 30 * fbm(x, z, 400)
		end,
	},
	{
		id = "sea",
		seed = Vector2.new(72, 1736),
		height = function(x, z)
			return -60 + 15 * fbm(x, z, 300)
		end,
	},
}
local MEADOWS = REGIONS[1].seed

-- Landmark sites: flat at `h` inside `inner`, blending out to `outer`.
local PADS = {
	{ at = Vector2.new(-677, -1512), inner = 110, outer = 260, h = 2 }, -- Book Tower clearing
	{ at = Vector2.new(72, -2750), inner = 200, outer = 700, h = 620 }, -- Solarian Citadel summit
	{ at = Vector2.new(-1950, -2150), inner = 260, outer = 600, h = 60 }, -- World Tree hollow
	{ at = Vector2.new(2500, -264), inner = 500, outer = 800, h = 28 }, -- cyber city
	{ at = Vector2.new(-2450, -264), inner = 180, outer = 500, h = 220 }, -- Noctis castle hill
	{ at = Vector2.new(-2300, 2350), inner = 300, outer = 600, h = 12 }, -- harbour town
	{ at = Vector2.new(2250, 2000), inner = 120, outer = 300, h = -70 }, -- the great rift
}

-- Height and owning region of a column.
local function column(x: number, z: number): (number, number)
	local p = Vector2.new(x, z)
	local dMin, own = math.huge, 1
	local dist = table.create(#REGIONS, 0)
	for i, r in REGIONS do
		local d = (p - r.seed).Magnitude
		dist[i] = d
		local wobble = d + 40 * noise(x / 80, z / 80, i) -- ragged material edges
		if wobble < dMin then
			dMin, own = wobble, i
		end
	end
	local near = math.huge
	for _, d in dist do
		near = math.min(near, d)
	end
	local sum, h = 0, 0
	for i, r in REGIONS do
		local w = math.exp(-(dist[i] - near) / 70)
		if w > 0.01 then
			sum += w
			h += w * r.height(x, z)
		end
	end
	h /= sum
	h = h + (-60 - h) * smooth((z - 2600) / 700) -- southern coast
	local edge = math.max(math.abs(x), -z)
	if edge > 3700 then
		h = math.max(h, 600 * smooth((edge - 3700) / 350)) -- mountains close the north, east and west edges
	end
	for _, pad in PADS do
		local t = smooth(((p - pad.at).Magnitude - pad.inner) / (pad.outer - pad.inner))
		h = pad.h + (h - pad.h) * t
	end
	return h, own
end

local M = Enum.Material
local function topMaterial(id: string, h: number, slope: number, x: number, z: number): Enum.Material
	local n = noise(x / 60, z / 60, 9.1)
	if id == "solarian" then
		return if slope > 0.9 then M.Rock elseif h > 260 then M.Snow else M.Grass
	elseif id == "sylvana" then
		return if slope > 0.9 then M.Rock elseif n > 0.25 then M.Grass elseif n < -0.3 then M.Mud else M.LeafyGrass
	elseif id == "draconic" then
		local lava = (ridge(x, z, 210) > 0.93 and h < 90) or (h > 380 and h < 470 and volcano(x, z) > 380)
		return if lava then M.CrackedLava elseif slope > 0.9 then M.Basalt elseif n > 0.2 then M.Ground else M.Basalt
	elseif id == "cyber" then
		return if slope > 0.9 or n > 0.3 then M.Concrete else M.Asphalt
	elseif id == "noctis" then
		return if slope > 0.8 then M.Slate elseif n > 0.15 then M.Mud else M.Ground
	elseif id == "astral" then
		return if h < 0 then M.Glacier elseif slope > 0.9 then M.Rock else M.Salt
	elseif id == "harbour" then
		return if h < SEA + 8 then M.Sand elseif slope > 0.9 then M.Rock else M.Grass
	elseif id == "sea" then
		return M.Sand
	end
	return if slope > 0.9 then M.Rock else M.Grass
end

local terrain = workspace.Terrain
local N = CHUNK // RES

local function buildChunk(cx: number, cz: number): string
	local x0, z0 = -HALF + cx * CHUNK, -HALF + cz * CHUNK
	-- Regions are convex: a chunk whose four corners are all meadows is all meadows.
	local allMeadows = true
	for _, c in
		{
			Vector2.new(x0, z0),
			Vector2.new(x0 + CHUNK, z0),
			Vector2.new(x0, z0 + CHUNK),
			Vector2.new(x0 + CHUNK, z0 + CHUNK),
		}
	do
		local nearest, best = math.huge, ""
		for _, r in REGIONS do
			local d = (c - r.seed).Magnitude
			if d < nearest then
				nearest, best = d, r.id
			end
		end
		if best ~= "meadows" then
			allMeadows = false
		end
	end
	if allMeadows then
		return "skip"
	end

	-- Heights on a grid with a one-column border for slopes.
	local hs: { { number } } = {}
	local owners: { { number } } = {}
	local maxH, needOld = SEA, false
	for i = 0, N + 1 do
		hs[i] = {}
		owners[i] = {}
		for k = 0, N + 1 do
			local h, own = column(x0 + (i - 1) * RES + 2, z0 + (k - 1) * RES + 2)
			hs[i][k], owners[i][k] = h, own
			if i >= 1 and i <= N and k >= 1 and k <= N then
				maxH = math.max(maxH, h)
			end
		end
	end
	-- Mode per column: 0 keep old (meadows), 1 merge (band), 2 overwrite.
	local mode: { { number } } = {}
	for i = 1, N do
		mode[i] = {}
		for k = 1, N do
			local x, z = x0 + (i - 1) * RES + 2, z0 + (k - 1) * RES + 2
			local m = 2
			-- the nearest seed without the wobble decides keep or merge
			local p = Vector2.new(x, z)
			local nearest, ni = math.huge, 1
			for ri, r in REGIONS do
				local d = (p - r.seed).Magnitude
				if d < nearest then
					nearest, ni = d, ri
				end
			end
			if ni == 1 then
				m = 0
			else
				local s = REGIONS[ni].seed
				local e = ((p - MEADOWS).Magnitude ^ 2 - (p - s).Magnitude ^ 2) / (2 * (s - MEADOWS).Magnitude)
				if e < BAND then
					m = 1
				end
			end
			if m < 2 then
				needOld = true
			end
			mode[i][k] = m
		end
	end
	local inOld = math.abs(x0 + CHUNK / 2) < OLD_EXTENT + CHUNK and math.abs(z0 + CHUNK / 2) < OLD_EXTENT + CHUNK
	local top = maxH + 8
	if needOld or inOld then
		top = math.max(top, OLD_TOP)
	end
	local yHi = math.max(math.ceil(top / RES) * RES, SEA + 8)
	local region = Region3.new(Vector3.new(x0, Y_LO, z0), Vector3.new(x0 + CHUNK, yHi, z0 + CHUNK))
	local ny = (yHi - Y_LO) // RES
	local oldMat, oldOcc
	if needOld then
		oldMat, oldOcc = terrain:ReadVoxels(region, RES)
	end

	local mats, occs = {}, {}
	for i = 1, N do
		local mi, oi = table.create(ny), table.create(ny)
		mats[i], occs[i] = mi, oi
		for j = 1, ny do
			mi[j], oi[j] = table.create(N), table.create(N)
		end
		for k = 1, N do
			local m = mode[i][k]
			if m == 0 then
				for j = 1, ny do
					mi[j][k], oi[j][k] = oldMat[i][j][k], oldOcc[i][j][k]
				end
				continue
			end
			local x, z = x0 + (i - 1) * RES + 2, z0 + (k - 1) * RES + 2
			local h = hs[i][k]
			local slope = math.max(math.abs(hs[i + 1][k] - hs[i - 1][k]), math.abs(hs[i][k + 1] - hs[i][k - 1]))
				/ (2 * RES)
			local id = REGIONS[owners[i][k]].id
			local topMat = topMaterial(id, h, slope, x, z)
			local deep = if id == "draconic"
				then M.Basalt
				elseif id == "sea" or id == "harbour" then M.Sandstone
				else M.Rock
			for j = 1, ny do
				local vy = Y_LO + (j - 1) * RES
				local o = math.clamp((h - vy) / RES, 0, 1)
				local mat = M.Air
				if o > 0 then
					mat = if h - (vy + RES) > 8 then deep else topMat
				elseif vy + 2 < SEA and h < SEA then
					mat, o = M.Water, 1
				end
				if m == 1 and oldOcc[i][j][k] > o and oldMat[i][j][k] ~= M.Air then
					mat, o = oldMat[i][j][k], oldOcc[i][j][k]
				end
				mi[j][k], oi[j][k] = mat, o
			end
		end
	end
	terrain:WriteVoxels(region, RES, mats, occs)
	return ("ok y %d..%d"):format(Y_LO, yHi)
end

return function(firstRow: number, lastRow: number, firstCol: number?, lastCol: number?): string
	local log = {}
	local started = os.clock()
	for cz = firstRow, lastRow do
		local written = 0
		for cx = firstCol or 0, lastCol or (HALF * 2 // CHUNK - 1) do
			if buildChunk(cx, cz) ~= "skip" then
				written += 1
			end
			task.wait()
		end
		table.insert(log, ("row %d: %d chunks"):format(cz, written))
	end
	return table.concat(log, "\n") .. ("\n%.1f s"):format(os.clock() - started)
end
