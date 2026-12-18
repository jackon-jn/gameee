--!strict
-- Hub ground: the 280-wide round plaza, rune inlay rings, the four avenues, the Book Tower forecourt and kerbs.
-- Builds Workspace.Map.SpawnHub.Streets (paving tops: plaza 0.5, avenues 0.45 above HubLayout.groundY). Lamps are
-- HubLamps. Plaza and forecourt are flat; the avenues are laid in short slabs that follow the hillside down.
local P = require(script.Parent.HubParts)
local V3 = Vector3.new

local SLAB = 12 -- length of one avenue slab along the road
local SLAB_DEPTH = 3 -- avenue slab thickness: deep enough that its underside never shows above the slope
local GRADE = 0.3 -- steepest avenue slope (16.7 degrees, under the 18 a mount climbs): slabs bridge steeper dips

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local parent = P.section(Kit, "Streets")
	local g0 = HL.groundY(0, 0)

	Kit.disc(parent, "Plaza", Vector2.zero, g0 + HL.PAVE_Y, HL.PLAZA_R * 2, 2.5, "Paving")
	P.ring(Kit, parent, "RuneRing", Vector2.zero, 89, g0 + 0.5, 0.06, 6, 72, "Rune", false)
	P.ring(Kit, parent, "RuneRing", Vector2.zero, 115, g0 + 0.5, 0.06, 6, 96, "Rune", false)
	-- a thin tarnished-gold line down each kerb segment (same as tools/world/matte_stone.luau)
	local inlayWidth = Kit.shared("PBRMaterialRegistry").KERB_INLAY_WIDTH
	local inlays = Kit.folder(parent, "KerbInlay")
	for _, kerb in parent:GetChildren() do
		if kerb.Name == "RuneRing" and kerb:IsA("BasePart") then
			local size = V3(inlayWidth, kerb.Size.Y, kerb.Size.Z)
			Kit.part(inlays, "Inlay", size, kerb.CFrame * CFrame.new(0, 0.02, 0), "InlayGold", false).CastShadow = false
		end
	end
	P.ring(Kit, parent, "GoldRing", Vector2.zero, 136, g0 + 0.5, 0.08, 1.5, 120, "Gold", false)

	-- Terrain voxels sit up to ~1 stud off groundY on a slope, so slabs follow the built terrain (run after WorldTerrain).
	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType = Enum.RaycastFilterType.Include
	terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
	local function terrainY(p: Vector2): number
		local hit = workspace:Raycast(V3(p.X, 2000, p.Y), V3(0, -4000, 0), terrainOnly)
		return if hit then hit.Position.Y else HL.groundY(p.X, p.Y)
	end

	-- One strip from a to b, width wide, its top `top` above the highest terrain around each slab end.
	local function strip(name: string, a: Vector2, b: Vector2, width: number, top: number, look: string): number
		local length = (b - a).Magnitude
		local dir = (b - a).Unit
		local side = Vector2.new(-dir.Y, dir.X) * (width / 2)
		local count = math.max(1, math.ceil(length / SLAB))
		local function at(t: number): Vector3
			local p = a + dir * t
			local y = -math.huge
			for _, along in { -3, 0, 3 } do
				for _, across in { -1, -0.5, 0, 0.5, 1 } do
					y = math.max(y, terrainY(p + dir * along + side * across))
				end
			end
			return V3(p.X, y + top - SLAB_DEPTH / 2, p.Y)
		end
		local joints: { Vector3 } = {}
		for i = 0, count do
			table.insert(joints, at(i * length / count))
		end
		-- lift (never lower) a joint where the ground falls faster than GRADE, walking downhill both ways
		local drop = GRADE * length / count
		for _, pass in { { 2, #joints, 1 }, { #joints - 1, 1, -1 } } do
			for i = pass[1], pass[2], pass[3] do
				local floor = joints[i - pass[3]].Y - drop
				if joints[i].Y < floor then
					joints[i] = V3(joints[i].X, floor, joints[i].Z)
				end
			end
		end
		for i = 1, count do
			local p0, p1 = joints[i], joints[i + 1]
			-- 0.3 longer at each end so the joints between tilted slabs stay closed
			local size = V3(width, SLAB_DEPTH, (p1 - p0).Magnitude + 0.6)
			local cf = CFrame.lookAt((p0 + p1) / 2, p1)
			Kit.part(parent, name, size, cf, look)
		end
		return joints[#joints].Y + SLAB_DEPTH / 2 -- the top at b
	end

	local w = HL.AVENUES
	local lanes = {
		{ name = "AvenueWest", a = Vector2.new(-139, 0), b = Vector2.new(-550, 0), width = w.west.width },
		{ name = "AvenueEast", a = Vector2.new(139, 0), b = Vector2.new(550, 0), width = w.east.width },
		{ name = "AvenueSouth", a = Vector2.new(0, 139), b = Vector2.new(0, 550), width = w.south.width },
	}
	for _, lane in lanes do
		local endTop = strip(lane.name, lane.a, lane.b, lane.width, 0.45, "Cobble")
		local dir = (lane.b - lane.a).Unit
		-- the last slab rides on the slope above it: a cobble ramp (10 studs or longer, never past GRADE) takes the lip
		-- down to the ground beyond
		local run = math.max(10, (endTop - terrainY(lane.b + dir * 10)) / GRADE)
		local far = lane.b + dir * run
		local rise = endTop - terrainY(far)
		if rise > 0.2 then
			local low = V3(far.X, endTop - rise, far.Y)
			local mid = V3((lane.b.X + far.X) / 2, endTop - rise / 2, (lane.b.Y + far.Y) / 2)
			Kit.wedge(
				parent,
				lane.name .. "Ramp",
				V3(lane.width, rise, run + 0.6),
				CFrame.lookAt(mid, mid + (low - mid) * V3(1, 0, 1)),
				"Cobble"
			)
		end
		local off = Vector2.new(-dir.Y, dir.X) * (lane.width / 2 + 0.6)
		for _, s in { -1, 1 } do -- kerbs: 1.2 wide, 0.45 above the road
			strip("Kerb", lane.a + off * s, lane.b + off * s, 1.2, 0.9, "Stone")
		end
	end

	local ne = w.northEast
	strip("RoadNorthEast", ne.from, ne.to, ne.width, 0.45, "Cobble")

	local f = HL.FORECOURT
	local fy = HL.groundY((f.x0 + f.x1) / 2, (f.z0 + f.z1) / 2)
	Kit.box(parent, "Forecourt", V3(f.x0, fy - 0.5, f.z0), V3(f.x1, fy + HL.PAVE_Y, f.z1), "Paving")
	Kit.box(parent, "ForecourtGold", V3(f.x0, fy + 0.5, f.z0), V3(f.x1, fy + 0.58, f.z0 + 1.2), "Gold", false)

	-- Terrain grass blades grow through parts, so the ground under the paving becomes bare Ground (material only,
	-- the surface height is untouched). Regions snap outward to the 4-stud voxel grid: a worn dirt edge at most.
	local terrain = workspace.Terrain
	local function bare(x0: number, z0: number, x1: number, z1: number)
		local region = Region3.new(V3(x0, -20, z0), V3(x1, 80, z1)):ExpandToGrid(4)
		for _, grass in { Enum.Material.Grass, Enum.Material.LeafyGrass } do
			terrain:ReplaceMaterial(region, 4, grass, Enum.Material.Ground)
		end
	end
	for z = -HL.PLAZA_R, HL.PLAZA_R - 4, 4 do -- the round plaza as 4-stud rows
		local inner = math.min(math.abs(z), math.abs(z + 4))
		local half = math.sqrt(HL.PLAZA_R ^ 2 - inner ^ 2)
		bare(-half, z, half, z + 4)
	end
	for _, lane in lanes do
		local half = lane.width / 2 + 1.2
		bare(
			math.min(lane.a.X, lane.b.X) - (if lane.a.X == lane.b.X then half else 0),
			math.min(lane.a.Y, lane.b.Y) - (if lane.a.Y == lane.b.Y then half else 0),
			math.max(lane.a.X, lane.b.X) + (if lane.a.X == lane.b.X then half else 0),
			math.max(lane.a.Y, lane.b.Y) + (if lane.a.Y == lane.b.Y then half else 0)
		)
	end
	-- the diagonal road: squares every 4 studs along it; a square of half side h covers h * sqrt 2 across a 45 degree line
	local neLength = (ne.to - ne.from).Magnitude
	local neHalf = ne.width / 2 / math.sqrt(2) + 1
	for t = 0, neLength, 4 do
		local p = ne.from + (ne.to - ne.from).Unit * t
		bare(p.X - neHalf, p.Y - neHalf, p.X + neHalf, p.Y + neHalf)
	end
	bare(f.x0, f.z0, f.x1, f.z1)

	return `{P.countParts(parent)} parts`
end
