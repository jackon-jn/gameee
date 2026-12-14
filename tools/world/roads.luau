--!strict
-- Lays the cobbled connector roads from the Library Plaza to the seven frontier passes. It samples a walk grid
-- (8-stud cells: surface height, water, parts in the way), finds each road with A* through the waypoints in ROUTES
-- (cost grows with the square of the grade, so roads take the gentle line and walk round buildings), pulls the path
-- straight where the ground stays gentle, rounds the corners, then paints the top terrain voxels within HALF_ROAD of
-- the line Cobblestone (material only: the ground keeps its shape) and moves Foliage and GroundCover off the road to
-- ServerStorage.MapArchive.Roads. Load it as a ModuleScript (ServerStorage.WorldTools.Roads) and call it from
-- Studio MCP execute_luau in Edit: grid(state, seconds) until it returns true, then route, paint and clear (state, name).
-- state is a table the caller keeps between calls (in _G of the command bar): it holds the grid and the road lines.

local CELL = 8
local X0, Z0, NX, NZ = -560, -960, 145, 153 -- x -560..600, z -960..264
local HALF_ROAD = 5.5
local MAX_GRADE = 0.65 -- steeper ground between two cells is a wall to the planner
local PULL_GRADE = 0.3 -- straightening may not make the road steeper than this
local MAX_STEP = 2 -- height change allowed onto or off a part
local GRADE_COST, NEAR_COST = 6, 6
local RES, TILE = 4, 128

local function v(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- Waypoints: a plaza or bridge exit, the waystones on the guided path (the road passes beside each), the pass start
-- from passes.luau (the castle door for NE).
local ROUTES: { [string]: { Vector2 } } = {
	N = { v(0, -206), v(72, -860) },
	NW = { v(0, -206), v(-215, -462), v(-200, -840) },
	NE = { v(0, -206), v(215, -372), v(196, -640), v(370, -798), v(425, -868) },
	E = { v(322, -28), v(400, -60) },
	SE = { v(322, 84), v(400, 150) },
	W = { v(-140, 10), v(-440, 0) },
	SW = { v(-140, 80), v(-300, 120) },
}

type Grid = { h: { number }, blocked: { boolean }, near: { boolean }, part: { boolean }, row: number }
type State = { grid: Grid?, lines: { [string]: { Vector2 } } }

local Roads = {}

local function skipFolders(): { Instance }
	local list: { Instance } = {}
	for _, d in workspace:WaitForChild("Map"):GetDescendants() do
		if d:IsA("Folder") and (d.Name == "Foliage" or d.Name == "GroundCover") then
			table.insert(list, d)
		end
	end
	return list
end

local function centre(idx: number): Vector2
	local i, k = (idx - 1) % NX + 1, (idx - 1) // NX + 1
	return v(X0 + (i - 0.5) * CELL, Z0 + (k - 0.5) * CELL)
end

local function cellAt(p: Vector2): number?
	local i, k = math.floor((p.X - X0) / CELL) + 1, math.floor((p.Y - Z0) / CELL) + 1
	if i < 1 or i > NX or k < 1 or k > NZ then
		return nil
	end
	return (k - 1) * NX + i
end

function Roads.grid(state: State, seconds: number): (boolean, string)
	local g: Grid = state.grid or { h = {}, blocked = {}, near = {}, part = {}, row = 1 }
	state.grid = g
	local skip = skipFolders()
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = skip
	rp.RespectCanCollide = true
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { workspace.Terrain, table.unpack(skip) }
	op.RespectCanCollide = true
	local started = os.clock()
	while g.row <= NZ and os.clock() - started < seconds do
		local k = g.row
		for i = 1, NX do
			local idx = (k - 1) * NX + i
			local x, z = X0 + (i - 0.5) * CELL, Z0 + (k - 0.5) * CELL
			local hit = workspace:Raycast(Vector3.new(x, 700, z), Vector3.new(0, -800, 0), rp)
			if not hit or hit.Material == Enum.Material.Water then
				g.h[idx], g.blocked[idx], g.near[idx], g.part[idx] =
					if hit then hit.Position.Y else -100, true, true, false
			else
				local y = hit.Position.Y
				local blocked = #workspace:GetPartBoundsInBox(
						CFrame.new(x, y + 5.25, z),
						Vector3.new(9, 7.5, 9),
						op
					) > 0
				g.h[idx], g.blocked[idx], g.part[idx] = y, blocked, hit.Instance ~= workspace.Terrain
				g.near[idx] = blocked
					or #workspace:GetPartBoundsInBox(CFrame.new(x, y + 5.25, z), Vector3.new(18, 7.5, 18), op) > 0
			end
		end
		g.row += 1
		task.wait()
	end
	return g.row > NZ, ("grid rows %d of %d, %.1f s"):format(g.row - 1, NZ, os.clock() - started)
end

-- The free cell nearest to p, so a waypoint beside a stone still lands on open ground.
local function free(g: Grid, p: Vector2): number
	local best, bestD = nil, math.huge
	for di = -4, 4 do
		for dk = -4, 4 do
			local idx = cellAt(p + v(di, dk) * CELL)
			if idx and not g.blocked[idx] then
				local d = (centre(idx) - p).Magnitude
				if d < bestD then
					best, bestD = idx, d
				end
			end
		end
	end
	assert(best, ("no free cell near (%d, %d)"):format(p.X, p.Y))
	return best
end

local function stepOk(g: Grid, a: number, b: number, grade: number): boolean
	local d = (centre(a) - centre(b)).Magnitude
	local limit = if g.part[a] or g.part[b] then MAX_STEP else grade * d
	return math.abs(g.h[a] - g.h[b]) <= limit
end

local function astar(g: Grid, s: number, t: number): { number }?
	local hi, hf = {}, {}
	local function push(idx: number, f: number)
		local n = #hi + 1
		hi[n], hf[n] = idx, f
		while n > 1 and hf[n // 2] > hf[n] do
			local p = n // 2
			hi[p], hi[n], hf[p], hf[n] = hi[n], hi[p], hf[n], hf[p]
			n = p
		end
	end
	local function pop(): number
		local top, n = hi[1], #hi
		hi[1], hf[1] = hi[n], hf[n]
		hi[n], hf[n] = nil, nil
		n -= 1
		local i = 1
		while true do
			local l, r, m = 2 * i, 2 * i + 1, i
			if l <= n and hf[l] < hf[m] then
				m = l
			end
			if r <= n and hf[r] < hf[m] then
				m = r
			end
			if m == i then
				break
			end
			hi[i], hi[m], hf[i], hf[m] = hi[m], hi[i], hf[m], hf[i]
			i = m
		end
		return top
	end
	local goal = centre(t)
	local cost, came, closed = { [s] = 0 }, {}, {}
	push(s, (centre(s) - goal).Magnitude)
	while #hi > 0 do
		local cur = pop()
		if cur == t then
			local path = { t }
			while came[path[1]] do
				table.insert(path, 1, came[path[1]])
			end
			return path
		end
		if closed[cur] then
			continue
		end
		closed[cur] = true
		local ci, ck = (cur - 1) % NX + 1, (cur - 1) // NX + 1
		for di = -1, 1 do
			for dk = -1, 1 do
				local ni, nk = ci + di, ck + dk
				if (di == 0 and dk == 0) or ni < 1 or ni > NX or nk < 1 or nk > NZ then
					continue
				end
				local n = (nk - 1) * NX + ni
				-- a diagonal step may not cut the corner of a blocked cell
				if
					closed[n]
					or g.blocked[n]
					or (di ~= 0 and dk ~= 0 and (g.blocked[cur + di] or g.blocked[cur + dk * NX]))
					or not stepOk(g, cur, n, MAX_GRADE)
				then
					continue
				end
				local d = if di ~= 0 and dk ~= 0 then CELL * math.sqrt(2) else CELL
				local grade = math.abs(g.h[n] - g.h[cur]) / d
				local c = cost[cur] + d * (1 + GRADE_COST * grade * grade) + (if g.near[n] then NEAR_COST else 0)
				if c < (cost[n] or math.huge) then
					cost[n], came[n] = c, cur
					push(n, c + (centre(n) - goal).Magnitude)
				end
			end
		end
	end
	return nil
end

-- True when the straight line from cell a to cell b crosses only open, gentle ground away from parts.
local function clearLine(g: Grid, a: number, b: number): boolean
	local pa, pb = centre(a), centre(b)
	local steps = math.ceil((pb - pa).Magnitude / 2)
	local prev = a
	for s = 1, steps do
		local idx = cellAt(pa:Lerp(pb, s / steps))
		if not idx then
			return false
		end
		if idx ~= prev then
			if g.blocked[idx] or (g.near[idx] and idx ~= b) or not stepOk(g, prev, idx, PULL_GRADE) then
				return false
			end
			prev = idx
		end
	end
	return true
end

local function pull(g: Grid, cells: { number }): { Vector2 }
	local out, a = { centre(cells[1]) }, 1
	while a < #cells do
		local b = a + 1
		for j = #cells, a + 2, -1 do
			if clearLine(g, cells[a], cells[j]) then
				b = j
				break
			end
		end
		table.insert(out, centre(cells[b]))
		a = b
	end
	return out
end

local function chaikin(p: { Vector2 }): { Vector2 }
	if #p < 3 then
		return p
	end
	local out = { p[1] }
	for i = 1, #p - 1 do
		table.insert(out, p[i]:Lerp(p[i + 1], 0.25))
		table.insert(out, p[i]:Lerp(p[i + 1], 0.75))
	end
	table.insert(out, p[#p])
	return out
end

local function distTo(line: { Vector2 }, p: Vector2): number
	local best = math.huge
	for i = 1, #line - 1 do
		local a, ab = line[i], line[i + 1] - line[i]
		local t = if ab.Magnitude > 0 then math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
		best = math.min(best, (p - (a + ab * t)).Magnitude)
	end
	return best
end

function Roads.route(state: State, name: string): string
	local g: Grid = assert(state.grid, "build the grid first")
	assert(g.row > NZ, "finish the grid first")
	local wps = assert(ROUTES[name], "unknown route " .. name)
	local line: { Vector2 } = {}
	for w = 1, #wps - 1 do
		local cells = astar(g, free(g, wps[w]), free(g, wps[w + 1]))
		if not cells then
			return ("%s: no path from waypoint %d to %d"):format(name, w, w + 1)
		end
		for j, p in pull(g, cells) do
			if w == 1 or j > 1 then
				table.insert(line, p)
			end
		end
	end
	line = chaikin(chaikin(line))
	state.lines[name] = line
	-- report: length, steepest 8-stud stretch, samples on blocked or near cells
	local len, steep, blocked, near = 0, 0, 0, 0
	local prevH: number? = nil
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local seg = (b - a).Magnitude
		for s = 0, seg - 0.01, 8 do
			local idx = cellAt(a:Lerp(b, s / seg))
			if idx then
				if prevH then
					steep = math.max(steep, math.abs(g.h[idx] - prevH) / 8)
				end
				prevH = g.h[idx]
				blocked += if g.blocked[idx] then 1 else 0
				near += if g.near[idx] then 1 else 0
			end
		end
		len += seg
	end
	return ("%s: %d points, %.0f studs, steepest %.2f, blocked samples %d, near samples %d"):format(
		name,
		#line,
		len,
		steep,
		blocked,
		near
	)
end

-- Paints the road surface Cobblestone. Only the top two voxel layers change; Pavement and water are left alone.
function Roads.paint(state: State, name: string): string
	local g: Grid = assert(state.grid, "build the grid first")
	local line: { Vector2 } = assert(state.lines[name], "route it first")
	local mn, mx = v(math.huge, math.huge), v(-math.huge, -math.huge)
	local lo, hi = math.huge, -math.huge
	for _, p in line do
		mn, mx = mn:Min(p), mx:Max(p)
		local idx = cellAt(p)
		if idx then
			lo, hi = math.min(lo, g.h[idx]), math.max(hi, g.h[idx])
		end
	end
	local yLo, yHi = math.floor((lo - 24) / RES) * RES, math.ceil((hi + 24) / RES) * RES
	local ny = (yHi - yLo) // RES
	local terrain = workspace.Terrain
	local M = Enum.Material
	local columns = 0
	for x = math.floor((mn.X - HALF_ROAD) / TILE) * TILE, mx.X + HALF_ROAD, TILE do
		for z = math.floor((mn.Y - HALF_ROAD) / TILE) * TILE, mx.Y + HALF_ROAD, TILE do
			if distTo(line, v(x + TILE / 2, z + TILE / 2)) > HALF_ROAD + TILE * 0.71 then
				continue
			end
			local region = Region3.new(Vector3.new(x, yLo, z), Vector3.new(x + TILE, yHi, z + TILE))
			local mats, occs = terrain:ReadVoxels(region, RES)
			local changed = 0
			for i = 1, TILE // RES do
				for k = 1, TILE // RES do
					if distTo(line, v(x + (i - 1) * RES + 2, z + (k - 1) * RES + 2)) > HALF_ROAD then
						continue
					end
					for j = ny, 1, -1 do
						local mat = mats[i][j][k]
						if mat == M.Water then
							break
						elseif mat ~= M.Air then
							local top = yLo + (j - 1) * RES + occs[i][j][k] * RES
							for jj = j, math.max(1, j - 2), -1 do
								local m2 = mats[i][jj][k]
								if
									m2 ~= M.Air
									and m2 ~= M.Water
									and m2 ~= M.Pavement
									and top - (yLo + jj * RES) <= 4
								then
									mats[i][jj][k] = M.Cobblestone
								end
							end
							changed += 1
							break
						end
					end
				end
			end
			if changed > 0 then
				terrain:WriteVoxels(region, RES, mats, occs)
				columns += changed
			end
			task.wait()
		end
	end
	return ("%s: painted %d columns"):format(name, columns)
end

-- Moves foliage and ground cover whose pivot is on the road into ServerStorage.MapArchive.Roads.
function Roads.clear(state: State, name: string): string
	local line: { Vector2 } = assert(state.lines[name], "route it first")
	local archive = game:GetService("ServerStorage"):FindFirstChild("MapArchive") :: Instance
	local dest = archive:FindFirstChild("Roads")
	if not dest then
		local folder = Instance.new("Folder")
		folder.Name = "Roads"
		folder.Parent = archive
		dest = folder
	end
	local moved = 0
	for _, folder in skipFolders() do
		for _, d in folder:GetDescendants() do
			local pos = if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
			if pos and d.Parent and d.Parent:IsA("Folder") and distTo(line, v(pos.X, pos.Z)) <= HALF_ROAD + 1 then
				d:SetAttribute("ArchivedFrom", d.Parent:GetFullName())
				d:SetAttribute("ArchivedFor", "road " .. name)
				d.Parent = dest
				moved += 1
			end
		end
	end
	return ("%s: archived %d foliage items"):format(name, moved)
end

return Roads
