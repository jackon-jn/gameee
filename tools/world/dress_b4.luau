--!strict
-- B4 dressing, from the Fable Gate 2 finding (bare ground at the arena, the Castle Gate and the pass approaches; the
-- forge pavilion alone on its apron). Paints the missing stretch of cobble road through the Castle Gate (top voxels
-- only, as roads.luau does) and clears foliage off it, then places kit pieces from ServerStorage.GameeeKit: a working
-- yard on the forge apron, rocks and rubble along the inside and outside of the Giant's Rest arena wall, at the
-- curtain wall bases beside the gate and beside each pass road up to its seal, with grass tufts between.
-- Every piece sits on the ground plane under its footprint, lowered to the lowest ground sample and a little sunk;
-- rocks and grass lean with that plane (up to 35 degrees), props stay level. A spot is skipped (and counted in the
-- report) when it is wet, steeper than that, too bumpy, off the pass floor, would sink more than 60% of the piece,
-- comes within ROAD_GAP of a cobble or pavement road, within KEEP of a tagged interactable, or touches a solid or
-- visible part. The forge apron is all cobble, so its yard spots are picked by hand, clear of the paths (west road to
-- the anvil, the NE and south exits) and of the stepping stones round the pavilion.
-- Pieces go in a DressingB4 folder per area, rebuilt on every run. Run through Studio MCP execute_luau in Edit:
-- require(ServerStorage.WorldTools.dress_b4:Clone()) returns the report.

local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")

local KIT = SS:WaitForChild("GameeeKit")
local map = (workspace :: any).Map
local terrain = workspace.Terrain
local M = Enum.Material

local ROAD_GAP = 4 -- studs between a solid piece and the road surface (1 for grass tufts)
local KEEP = 8 -- studs between any piece and a tagged interactable
local KEEP_TAGS = {
	"Waystone",
	"FrontierSeal",
	"ForgeAnvil",
	"RuneDoor",
	"PhotoSpot",
	"FogShrine",
	"FogBridge",
	"StarShard",
	"StarLanding",
	"MarketStall",
	"TrainingDummy",
	"FinestPlinth",
	"HiddenRune",
	"ElementSource",
	"GiantHead",
	"GiantHand",
	"GiantEye",
	"BigBell",
	"Updraft",
	"Bouncy",
	"LightningRod",
	"WeatherCentre",
}
local ROCKS = { "RockCluster_A", "Rubble_A", "RockCluster_B" }
local TUFTS = { "GrassTuft_A", "GrassTuft_B" }

-- The NE road ends at the castle door (roads.luau ROUTES) and the NE pass starts past the gate (passes.luau): this
-- joins them through the gate.
local GATE_LINE = {
	Vector2.new(417.6, -858.6),
	Vector2.new(425, -868),
	Vector2.new(452, -889),
	Vector2.new(463.6, -891.9),
}
local GATE_HALF = 6

-- passes.luau PASSES: points and seal arc length.
local PASSES: { [string]: { points: { Vector2 }, seal: number } } = {
	N = { points = { Vector2.new(72, -860), Vector2.new(72, -1250), Vector2.new(72, -1500) }, seal = 390 },
	NW = { points = { Vector2.new(-200, -840), Vector2.new(-635, -971), Vector2.new(-860, -1110) }, seal = 454 },
	NE = { points = { Vector2.new(452, -889), Vector2.new(779, -971), Vector2.new(1000, -1120) }, seal = 337 },
	E = { points = { Vector2.new(400, -60), Vector2.new(1060, -130), Vector2.new(1420, -160) }, seal = 663 },
	W = { points = { Vector2.new(-440, 0), Vector2.new(-930, -100), Vector2.new(-1250, -140) }, seal = 500 },
	SE = { points = { Vector2.new(400, 150), Vector2.new(780, 440), Vector2.new(980, 600) }, seal = 478 },
	SW = { points = { Vector2.new(-300, 120), Vector2.new(-635, 443), Vector2.new(-860, 640) }, seal = 465 },
}

type Opts = { folder: Instance, embed: number, tol: number, tilt: boolean?, onRoad: boolean?, anchor: number? }

local skipped: { [string]: number } = {}
local area = ""
local rng = Random.new(42)

local function skip(m: Model, why: string): nil
	m:Destroy()
	skipped[area .. " " .. why] = (skipped[area .. " " .. why] or 0) + 1
	return nil
end

local keepBoxes: { { lo: Vector2, hi: Vector2 } } = {}
for _, tag in KEEP_TAGS do
	for _, inst in CS:GetTagged(tag) do
		local cf: CFrame, size: Vector3
		if inst:IsA("BasePart") then
			cf, size = inst.CFrame, inst.Size
		elseif inst:IsA("Model") then
			cf, size = inst:GetBoundingBox()
		else
			continue
		end
		if not inst:IsDescendantOf(workspace) then
			continue
		end
		local lo, hi = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
		for _, c in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1) } do
			local p = cf * (c * size / 2)
			local q = cf * (-c * size / 2)
			lo = lo:Min(Vector2.new(p.X, p.Z)):Min(Vector2.new(q.X, q.Z))
			hi = hi:Max(Vector2.new(p.X, p.Z)):Max(Vector2.new(q.X, q.Z))
		end
		table.insert(keepBoxes, { lo = lo - Vector2.one * KEEP, hi = hi + Vector2.one * KEEP })
	end
end

local groundRp = RaycastParams.new()
groundRp.FilterType = Enum.RaycastFilterType.Include
groundRp.FilterDescendantsInstances = { terrain }
groundRp.IgnoreWater = false

local function ground(x: number, z: number): (number?, Enum.Material?)
	local hit = workspace:Raycast(Vector3.new(x, 700, z), Vector3.new(0, -1400, 0), groundRp)
	if hit then
		return hit.Position.Y, hit.Material
	end
	return nil, nil
end

local function distTo(line: { Vector2 }, p: Vector2): number
	local best = math.huge
	for i = 1, #line - 1 do
		local a, ab = line[i], line[i + 1] - line[i]
		local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
		best = math.min(best, (p - (a + ab * t)).Magnitude)
	end
	return best
end

-- Point and direction at arc length s along a polyline.
local function at(line: { Vector2 }, s: number): (Vector2, Vector2)
	for i = 1, #line - 1 do
		local seg = line[i + 1] - line[i]
		if s <= seg.Magnitude or i == #line - 1 then
			return line[i] + seg.Unit * s, seg.Unit
		end
		s -= seg.Magnitude
	end
	error("line needs two points")
end

-- Yaw that lays the piece's long side along (dx, dz). CFrame.Angles(0, yaw, 0) takes local X to (cos, -sin) and
-- local Z to (sin, cos) in (x, z).
local function along(name: string, d: Vector2): number
	local _, size = (KIT:FindFirstChild(name) :: Model):GetBoundingBox()
	if size.X >= size.Z then
		return math.atan2(-d.Y, d.X)
	end
	return math.atan2(d.X, d.Y)
end

local function blocking(p: BasePart): boolean
	return p.CanCollide or p.Transparency < 1
end

local function place(name: string, spot: Vector2, yaw: number, o: Opts): Model?
	local m = (KIT:FindFirstChild(name) :: Model):Clone()
	m:PivotTo(CFrame.new(spot.X, 0, spot.Y) * CFrame.Angles(0, yaw, 0))
	local cf, size = m:GetBoundingBox()
	local solid = false
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			solid = true
		end
	end

	-- Ground under a 3x3 grid of the footprint; with o.tilt the piece leans with the plane through those samples
	-- (rocks and grass on a pass grade), so only the bumps off that plane count against o.tol.
	local ys: { number } = {}
	for _, a in { -0.5, 0, 0.5 } do
		for _, b in { -0.5, 0, 0.5 } do
			local p = cf * Vector3.new(a * size.X, 0, b * size.Z)
			local y, mat = ground(p.X, p.Z)
			if not y or mat == M.Water then
				return skip(m, "wet or no ground")
			end
			table.insert(ys, y :: number)
		end
	end
	local mean = 0
	for _, y in ys do
		mean += y / 9
	end
	local gx = if o.tilt then ((ys[7] + ys[8] + ys[9]) - (ys[1] + ys[2] + ys[3])) / 3 / size.X else 0
	local gz = if o.tilt then ((ys[3] + ys[6] + ys[9]) - (ys[1] + ys[4] + ys[7])) / 3 / size.Z else 0
	local lo, hi, i = math.huge, -math.huge, 0
	for _, a in { -0.5, 0, 0.5 } do
		for _, b in { -0.5, 0, 0.5 } do
			i += 1
			local off = ys[i] - (mean + gx * a * size.X + gz * b * size.Z)
			lo, hi = math.min(lo, off), math.max(hi, off)
		end
	end
	local xv = (cf.XVector + Vector3.yAxis * gx).Unit
	local up = (cf.ZVector + Vector3.yAxis * gz).Unit:Cross(xv).Unit
	if up.Y < math.cos(math.rad(35)) then
		return skip(m, "steep")
	end
	if hi - lo > o.tol then
		return skip(m, "rough")
	end
	if o.anchor and math.abs(mean - o.anchor) > 15 then
		return skip(m, "off the floor")
	end
	if hi - lo + o.embed > 0.6 * size.Y then
		return skip(m, "buried")
	end
	-- bottom face on the plane, lowered to the lowest sample and then embed into the ground
	local bottom = Vector3.new(cf.Position.X, mean + lo - o.embed, cf.Position.Z)
	local final = CFrame.fromMatrix(bottom + up * size.Y / 2, xv, up, xv:Cross(up))

	if not o.onRoad then
		local gap = if solid then ROAD_GAP else 1
		for _, a in { -1, -0.5, 0, 0.5, 1 } do
			for _, b in { -1, -0.5, 0, 0.5, 1 } do
				local p = cf * Vector3.new(a * (size.X / 2 + gap), 0, b * (size.Z / 2 + gap))
				local _, mat = ground(p.X, p.Z)
				if mat == M.Cobblestone or mat == M.Pavement then
					return skip(m, "near road")
				end
			end
		end
	end

	local flo, fhi = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, c in { Vector3.new(1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(-1, 0, -1) } do
		local p = cf * (c * size / 2)
		flo, fhi = flo:Min(Vector2.new(p.X, p.Z)), fhi:Max(Vector2.new(p.X, p.Z))
	end
	for _, box in keepBoxes do
		if flo.X < box.hi.X and fhi.X > box.lo.X and flo.Y < box.hi.Y and fhi.Y > box.lo.Y then
			return skip(m, "near interactable")
		end
	end

	m:PivotTo(final * cf:ToObjectSpace(m:GetPivot()))
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { terrain, m }
	local margin = if solid then 1 else 0.3
	for _, p in workspace:GetPartBoundsInBox(final + up * 0.3, size + Vector3.new(2 * margin, -0.6, 2 * margin), op) do
		if blocking(p) then
			return skip(m, "near part")
		end
	end

	m:SetAttribute("KitAsset", name)
	if o.onRoad then
		m:SetAttribute("OnPaving", true) -- qa_scan roadside checks it leaves a lane, not that it is off paving
	end
	m:SetAttribute("Dressing", "B4")
	m.Parent = o.folder
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			for _, p in workspace:GetPartsInPart(d, op) do
				if blocking(p) then
					return skip(m, "touches part")
				end
			end
		end
	end
	return m
end

-- First spot that passes, or nil.
local function placeFirst(name: string, spots: { Vector2 }, yaw: number, o: Opts): Model?
	for _, s in spots do
		local m = place(name, s, yaw, o)
		if m then
			return m
		end
	end
	return nil
end

local function dressingFolder(parent: Instance): Instance
	local old = parent:FindFirstChild("DressingB4")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "DressingB4"
	f.Parent = parent
	return f
end

local function paintGate(): string
	local mn, mx = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	local lo, hi = math.huge, -math.huge
	for _, p in GATE_LINE do
		mn, mx = mn:Min(p), mx:Max(p)
	end
	for s = 0, 60, 4 do
		local p = at(GATE_LINE, s)
		local y = ground(p.X, p.Y)
		if y then
			lo, hi = math.min(lo, y), math.max(hi, y)
		end
	end
	local x0, z0 = math.floor((mn.X - GATE_HALF - 4) / 4) * 4, math.floor((mn.Y - GATE_HALF - 4) / 4) * 4
	local x1, z1 = math.ceil((mx.X + GATE_HALF + 4) / 4) * 4, math.ceil((mx.Y + GATE_HALF + 4) / 4) * 4
	local yLo, yHi = math.floor((lo - 12) / 4) * 4, math.ceil((hi + 12) / 4) * 4
	local region = Region3.new(Vector3.new(x0, yLo, z0), Vector3.new(x1, yHi, z1))
	local mats, occs = terrain:ReadVoxels(region, 4)
	local n = mats.Size
	local columns = 0
	for i = 1, n.X do
		for k = 1, n.Z do
			if distTo(GATE_LINE, Vector2.new(x0 + (i - 1) * 4 + 2, z0 + (k - 1) * 4 + 2)) > GATE_HALF then
				continue
			end
			for j = n.Y, 1, -1 do
				local mat = mats[i][j][k]
				if mat == M.Water then
					break
				elseif mat ~= M.Air then
					local top = yLo + (j - 1) * 4 + occs[i][j][k] * 4
					for jj = j, math.max(1, j - 2), -1 do
						local m2 = mats[i][jj][k]
						if m2 ~= M.Air and m2 ~= M.Water and m2 ~= M.Pavement and top - (yLo + jj * 4) <= 4 then
							mats[i][jj][k] = M.Cobblestone
						end
					end
					columns += 1
					break
				end
			end
		end
	end
	terrain:WriteVoxels(region, 4, mats, occs)
	-- Foliage and ground cover on the new stretch go to ServerStorage.MapArchive.Roads, as roads.luau clear does.
	local archive = SS:FindFirstChild("MapArchive") :: Instance
	local dest = archive:FindFirstChild("Roads") :: Instance
	local moved = 0
	for _, folder in map:GetDescendants() do
		if folder:IsA("Folder") and (folder.Name == "Foliage" or folder.Name == "GroundCover") then
			for _, d in folder:GetDescendants() do
				local pos = if d:IsA("Model")
					then d:GetPivot().Position
					elseif d:IsA("BasePart") then d.Position
					else nil
				if
					pos
					and d.Parent
					and d.Parent:IsA("Folder")
					and distTo(GATE_LINE, Vector2.new(pos.X, pos.Z)) <= GATE_HALF + 1
				then
					d:SetAttribute("ArchivedFrom", d.Parent:GetFullName())
					d:SetAttribute("ArchivedFor", "road CastleGate")
					d.Parent = dest
					moved += 1
				end
			end
		end
	end
	return ("gate road: painted %d columns, archived %d foliage items"):format(columns, moved)
end

local function count(f: Instance): string
	return ("%s: %d pieces"):format(f.Parent and f.Parent.Name or "?", #f:GetChildren())
end

local function dressForge(): string
	area = "Forge"
	local f = dressingFolder(map.SpawnHub.Forge)
	local o: Opts = { folder = f, embed = 0.15, tol = 1.5, onRoad = true }
	local function facing(x: number, z: number): number
		return math.atan2(300 - x, 30 - z) -- front (+Z) toward the pavilion
	end
	place("Crates_A", Vector2.new(323, 18), facing(323, 18), o)
	place("Barrels_A", Vector2.new(324, 6), 0.4, o)
	place("Well_A", Vector2.new(266, 70), 0, o)
	place("Bench_A", Vector2.new(266, 79), math.pi, o) -- facing the well
	place("Cart_A", Vector2.new(256, -34), math.pi / 2, o)
	place("Crates_A", Vector2.new(262, -20), 0.1, o)
	place("Barrels_A", Vector2.new(276, -22), -0.3, o)
	return count(f)
end

local function dressArena(): string
	area = "Arena"
	local arena = map.Wilds.Blockout.Zones.GiantsRestArena
	local f = dressingFolder(arena)
	local walls: { Instance } = {}
	for _, c in arena:GetChildren() do
		if c.Name == "Wall" or c.Name == "WallKits" then
			table.insert(walls, c)
		end
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = walls
	local centre = Vector2.new(85, -430)
	local function wallAt(t: number): number?
		local hit =
			workspace:Raycast(Vector3.new(centre.X, 6, centre.Y), Vector3.new(math.cos(t), 0, math.sin(t)) * 140, rp)
		return if hit then hit.Distance else nil
	end
	local rock: Opts = { folder = f, embed = 0.4, tol = 2, tilt = true }
	local tuft: Opts = { folder = f, embed = 0.1, tol = 0.8, tilt = true }
	for i = 0, 23 do
		local t = i * math.pi / 12
		local r = wallAt(t)
		if not r then
			continue
		end
		local dir = Vector2.new(math.cos(t), math.sin(t))
		local tan = Vector2.new(-dir.Y, dir.X)
		local name = ROCKS[(i // 2) % 3 + 1]
		-- inside on even rays, outside on odd ones; a rock only where the wall runs on both sides (not in an opening)
		if wallAt(t - 0.12) and wallAt(t + 0.12) then
			local sign = if i % 2 == 0 then -1 else 1
			local spots = {}
			for _, d in { 9, 11, 13 } do
				table.insert(spots, centre + dir * (r + sign * d))
			end
			placeFirst(name, spots, along(name, tan), rock)
		end
		for _, frac in { 0.5 + rng:NextNumber() * 0.1, 0.7 + rng:NextNumber() * 0.1 } do
			local p = centre + dir * r * frac + tan * rng:NextNumber(-4, 4)
			place(TUFTS[rng:NextInteger(1, 2)], p, rng:NextNumber(0, 2 * math.pi), tuft)
		end
	end
	return count(f)
end

local function dressGate(): string
	area = "Gate"
	local f = dressingFolder(map.Wilds.Blockout.Zones.CastleGate)
	local L = Vector2.new(440, -880)
	local T = Vector2.new(0.588, 0.809) -- along the curtain wall, through both gate pillars
	local N = Vector2.new(0.809, -0.588) -- out through the gate
	local rock: Opts = { folder = f, embed = 0.4, tol = 2, tilt = true }
	local tuft: Opts = { folder = f, embed = 0.1, tol = 0.8, tilt = true }
	local slots: { { name: string, a: number } } = {
		{ name = "Rubble_A", a = -30 },
		{ name = "RockCluster_A", a = -50 },
		{ name = "Rubble_A", a = 32 },
		{ name = "RockCluster_B", a = 54 },
		{ name = "Rubble_A", a = 78 },
	}
	for _, side in { -1, 1 } do
		for _, slot in slots do
			local name, a = slot.name, slot.a + side * 4
			local spots = {}
			for _, d in { 12, 15, 18, 22, 26, 30, 34 } do
				table.insert(spots, L + T * a + N * (side * d))
			end
			placeFirst(name, spots, along(name, T), rock)
		end
		for _, a in { -20, -40, 22, 42, 64 } do
			local q = L + T * (a - side * 3)
			placeFirst(
				TUFTS[rng:NextInteger(1, 2)],
				{ q + N * side * 8, q + N * side * 10 },
				rng:NextNumber(0, 6.28),
				tuft
			)
		end
	end
	return count(f)
end

local function dressPass(name: string): string
	area = "Pass_" .. name
	local pass = PASSES[name]
	local f = dressingFolder(map.Wilds.Frontier:FindFirstChild("Pass_" .. name) :: Instance)
	local stations = 6
	for n = 0, stations - 1 do
		local p, t = at(pass.points, 40 + (pass.seal - 60) * n / (stations - 1))
		local nrm = Vector2.new(-t.Y, t.X)
		local side = if n % 2 == 0 then 1 else -1
		local anchor = ground(p.X, p.Y)
		local rockName = ROCKS[n % 3 + 1]
		local spots = {}
		for _, d in { 20, 18, 22, 24 } do
			table.insert(spots, p + nrm * side * d)
		end
		placeFirst(
			rockName,
			spots,
			along(rockName, t),
			{ folder = f, embed = 0.4, tol = 2, tilt = true, anchor = anchor }
		)
		for _, ds in { -5, 5 } do
			local q = p + t * ds
			placeFirst(
				TUFTS[rng:NextInteger(1, 2)],
				{ q - nrm * side * 10, q - nrm * side * 12, q - nrm * side * 14 },
				rng:NextNumber(0, 6.28),
				{ folder = f, embed = 0.1, tol = 0.8, tilt = true, anchor = anchor }
			)
		end
	end
	return ("Pass_%s: %d pieces"):format(name, #f:GetChildren())
end

local report = { paintGate() }
table.insert(report, dressForge())
task.wait()
table.insert(report, dressArena())
task.wait()
table.insert(report, dressGate())
for _, name in { "N", "NW", "NE", "E", "W", "SE", "SW" } do
	task.wait()
	table.insert(report, dressPass(name))
end
local reasons = {}
for why, n in skipped do
	table.insert(reasons, ("%s %d"):format(why, n))
end
table.sort(reasons)
table.insert(report, "skipped spots: " .. table.concat(reasons, ", "))
return table.concat(report, "\n")
