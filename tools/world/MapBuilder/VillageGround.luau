--!strict
-- The ground of the four villages (Edit mode only): a square and a lane to every door painted into the terrain, and low
-- grass mounds in the ring round the houses. Run it after the village builders, every terrain step and WorldGrass "rows"
-- (a village builder repaints its square, a terrain step wipes the mounds) and before WorldGrass "count".
--   VillageGround "build"    -- paints and raises; a second run changes 0 columns and 0 voxels
--   VillageGround "measure"  -- the standing mounds' peaks and steepest slopes, in a later call (a raycast in the same
--                               call as a terrain write still sees the old ground)
--   VillageGround "plan"     -- the tables below, for tools/map/village_check
-- Paint changes materials only, never heights. A mound is skipped when anything stands on its footprint; the ones that
-- stand are kept in the area's "Mounds" attribute, so a row that leaves the table is levelled again.
local RES = 4
local LIFT = 2 -- WorldTerrain's: Roblox draws a full voxel about 2 studs above its top
local SQUARE = 31 -- studs from the Waystone, ragged by up to 5
local LANE = 4.5 -- half a lane's width
local SOFT = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true, [Enum.Material.Ground] = true }

export type Mound = { x: number, z: number, r: number, h: number } -- offset from the village centre, radius, height
type Ground = { stone: Enum.Material, square: Enum.Material, lanes: { { number } }, mounds: { { number } } }

-- Lanes run from a door to the square, the road or another lane, as x, z, x, z ... from the village centre; mounds are
-- x, z, radius, height. `square` differs from `stone` where the road's cobbles suit the Waystone better.
local GROUND: { [string]: Ground } = {
	Ashford = {
		stone = Enum.Material.Slate,
		square = Enum.Material.Slate,
		lanes = {
			{ -9, -36, -17, -31 },
			{ -41, -20, -29, -31 },
			{ -22, -66, -35, -55 },
			{ -54, -49, -47, -55 },
			{ -48, -87, -55, -81 },
			{ -74, -75, -65, -79 },
		},
		mounds = {
			{ 157, 66, 27, 8 },
			{ 99, 138, 21, 6 },
			{ 12, 170, 24, 7 },
			{ -78, 151, 18, 5 },
			{ -145, 88, 15, 4 },
			{ -170, -1, 21, 6 },
			{ -76, -167, 15, 4 },
			{ 21, -169, 24, 7 },
			{ 106, -133, 18, 5 },
		},
	},
	Millbrook = {
		stone = Enum.Material.Cobblestone,
		square = Enum.Material.Cobblestone,
		lanes = {
			{ 36, -70, 45, -59, 45, -51, 65, -31 },
			{ -74, -46, -71, -43, -71, -1 },
			{ -62, 62, -51, 55, -39, 55, -11, 25 },
			{ -52, -72, -51, -69, -59, -61, -59, -55, -71, -44 },
			{ 70, 58, 61, 53, 23, 15 },
			{ 90, -18, 85, -27 },
		},
		mounds = {
			{ 157, 66, 27, 8 },
			{ 99, 138, 21, 6 },
			{ 12, 170, 24, 7 },
			{ -78, 151, 18, 5 },
			{ -145, 88, 15, 4 },
			{ -169, -56, 21, 6 },
			{ -110, -130, 18, 5 },
			{ -26, -168, 15, 4 },
			{ 66, -157, 24, 7 },
			{ 168, -23, 18, 5 },
		},
	},
	Pinehollow = {
		stone = Enum.Material.Mud,
		square = Enum.Material.Cobblestone,
		lanes = {
			{ -4, -46, -3, -27 },
			{ -4, 57, 13, 51 },
			{ -53, -36, -25, -11 },
			{ 66, 24, 61, 25, 55, 19, 41, 19, 27, 7 },
			{ -66, 38, -59, 39, -27, 7 },
			{ 41, -71, 39, -47, 15, -23 },
		},
		mounds = { -- the west and north ones stand on a 20-25 degree slope, so they are lower
			{ 157, 66, 27, 8 },
			{ 104, 145, 21, 6 },
			{ 12, 170, 24, 7 },
			{ -78, 151, 18, 5 },
			{ -145, 88, 15, 4 },
			{ -170, -1, 21, 4 },
			{ -144, -90, 18, 4 },
			{ -76, -152, 15, 3 },
			{ 15, -169, 24, 6 },
			{ 101, -137, 18, 5 },
		},
	},
	Riverbend = {
		stone = Enum.Material.Cobblestone,
		square = Enum.Material.Cobblestone,
		lanes = {
			{ -6, 40, -7, 27 },
			{ 44, 38, 21, 17 },
			{ -56, 22, -53, 21, -53, -3 },
			{ -70, -30, -67, -27, -67, -17 },
			{ 76, -6, 39, 33 },
			{ 56, -54, 21, -17 },
		},
		mounds = {
			{ 157, 66, 27, 8 },
			{ -137, 114, 21, 6 },
			{ -168, 24, 24, 7 },
			{ -166, -72, 18, 5 },
			{ -108, -151, 15, 4 },
			{ -11, -170, 21, 6 },
			{ 84, -160, 18, 5 },
			{ 146, -87, 15, 4 },
			{ 170, 2, 24, 7 },
			{ 134, 122, 18, 5 },
		},
	},
}

-- Studs from (x, z) to a lane.
local function off(lane: { number }, x: number, z: number): number
	local best = math.huge
	for i = 1, #lane - 3, 2 do
		local ax, az, bx, bz = lane[i], lane[i + 1], lane[i + 2], lane[i + 3]
		local dx, dz = bx - ax, bz - az
		local t = math.clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
		best = math.min(best, math.sqrt((x - ax - dx * t) ^ 2 + (z - az - dz * t) ^ 2))
	end
	return best
end

-- What the ground at an offset from the centre is paved with, if anything.
local function paving(ground: Ground, x: number, z: number): Enum.Material?
	if math.sqrt(x * x + z * z) <= SQUARE + 5 * math.noise(x / 9, z / 9, 0.5) then
		return ground.square
	end
	for _, lane in ground.lanes do
		if off(lane, x, z) <= LANE + math.noise(x / 7, z / 7, 2.3) then
			return ground.stone
		end
	end
	return nil
end

local function moundsOf(rows: { { number } }): { Mound }
	local list = {}
	for _, row in rows do
		table.insert(list, { x = row[1], z = row[2], r = row[3], h = row[4] })
	end
	return list
end

return function(Kit: any, mode: string): any
	if mode == "plan" then
		return { ground = GROUND, paving = paving, half = LANE }
	end
	assert(mode == "build" or mode == "measure", 'VillageGround mode is "build", "measure" or "plan"')
	local H = require(script.Parent.WorldHeight)(Kit)
	local villages = Kit.shared("Villages")
	local terrain = workspace.Terrain

	local function box(x0: number, z0: number, x1: number, z1: number, y0: number, y1: number): (Region3, Vector3)
		local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)):ExpandToGrid(RES)
		return region, region.CFrame.Position - region.Size / 2
	end

	-- Paints the village's paved columns; dry ground only, so a pond's shore keeps its bed.
	local function pave(ground: Ground, centre: Vector2): number
		local reach = SQUARE + 5
		for _, lane in ground.lanes do
			for _, n in lane do
				reach = math.max(reach, math.abs(n) + LANE + 1)
			end
		end
		local y = H.sample(centre.X, centre.Y)
		local region, min = box(centre.X - reach, centre.Y - reach, centre.X + reach, centre.Y + reach, y - 32, y + 32)
		local channels = terrain:ReadVoxelChannels(region, RES, { "SolidMaterial", "LiquidOccupancy" })
		local mats, liquid = channels.SolidMaterial, channels.LiquidOccupancy
		local columns = 0
		for i = 1, #mats do
			for k = 1, #mats[1][1] do
				local x, z = min.X + (i - 0.5) * RES, min.Z + (k - 0.5) * RES
				local want = paving(ground, x - centre.X, z - centre.Y)
				if not want then
					continue
				end
				local found: { [Enum.Material]: boolean } = {}
				local wet = false
				for j = 1, #mats[1] do
					local m = mats[i][j][k]
					wet = wet or liquid[i][j][k] > 0
					-- the road's cobbles run through every square; only a square of another stone takes them over
					if SOFT[m] or (m == Enum.Material.Cobblestone and want == ground.square and want ~= m) then
						found[m] = true
					end
				end
				if next(found) and not wet then
					local column = box(x - 1, z - 1, x + 1, z + 1, min.Y, min.Y + region.Size.Y)
					for m in found do
						terrain:ReplaceMaterial(column, RES, m, want)
					end
					columns += 1
				end
			end
		end
		return columns
	end

	-- Sets the ground of a footprint to WorldTerrain's own height plus a cosine bell `h` high (0 levels it again).
	-- Returns the voxels that differed; `write` false only counts them.
	local function shape(centre: Vector2, m: Mound, h: number, write: boolean): number
		local cx, cz = centre.X + m.x, centre.Y + m.z
		local lo, hi = math.huge, -math.huge
		for a = 0, 7 do
			local y = H.sample(cx + m.r * math.cos(a * math.pi / 4), cz + m.r * math.sin(a * math.pi / 4))
			lo, hi = math.min(lo, y), math.max(hi, y)
		end
		local region, min = box(cx - m.r, cz - m.r, cx + m.r, cz + m.r, lo - 12, hi + 24)
		local channels = terrain:ReadVoxelChannels(region, RES, { "SolidMaterialIndex", "SolidOccupancy" })
		local ids, occ = channels.SolidMaterialIndex, channels.SolidOccupancy
		local top = #occ[1]
		local changed = 0
		for i = 1, #occ do
			for k = 1, #occ[1][1] do
				local x, z = min.X + (i - 0.5) * RES, min.Z + (k - 0.5) * RES
				local d = math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
				if d >= m.r then
					continue
				end
				local base = H.sample(x, z)
				local want = base + h * (math.cos(math.pi * d / m.r) + 1) / 2
				local surface = 1
				for j = 1, top do
					if occ[i][j][k] > 0 then
						surface = j
					end
				end
				local grass, air = ids[i][surface][k], ids[i][top][k]
				for j = 1, top do
					local yb = min.Y + (j - 1) * RES
					if yb + RES <= base - LIFT then
						continue -- under the old ground
					end
					local fill = math.clamp((want - LIFT - yb) / RES, 0, 1)
					if math.abs(fill - occ[i][j][k]) > 0.02 then
						occ[i][j][k], ids[i][j][k] = fill, if fill > 0 then grass else air
						changed += 1
					end
				end
			end
		end
		if write and changed > 0 then
			terrain:WriteVoxelChannels(region, RES, { SolidMaterialIndex = ids, SolidOccupancy = occ })
			-- a dirt patch belongs on flat ground (WorldGrass)
			terrain:ReplaceMaterial(region, RES, Enum.Material.Ground, Enum.Material.Grass)
		end
		return changed
	end

	-- What stands on a footprint: parts, and small unseen markers (a big unseen box is a zone).
	local function standing(centre: Vector2, m: Mound): { string }
		local names = {}
		local cx, cz = centre.X + m.x, centre.Y + m.z
		local y = H.sample(cx, cz)
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { terrain }
		params.MaxParts = 200
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(cx, y, cz), Vector3.new(2 * m.r, 40, 2 * m.r), params) do
			local half = part.Size / 2
			if part.Transparency >= 1 and not part.CanCollide and math.max(half.X, half.Y, half.Z) > 10 then
				continue
			end
			local at = part.CFrame:PointToObjectSpace(Vector3.new(cx, part.Position.Y, cz))
			local near = Vector3.new(
				math.clamp(at.X, -half.X, half.X),
				math.clamp(at.Y, -half.Y, half.Y),
				math.clamp(at.Z, -half.Z, half.Z)
			)
			if (at - near).Magnitude < m.r then
				table.insert(names, part.Name)
			end
		end
		return names
	end

	-- Peak over WorldHeight and steepest slope, off a 2-stud grid of rays.
	local function measure(centre: Vector2, m: Mound): (number, number)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { terrain }
		local peak, steep = 0, 0
		local last: { [number]: number } = {}
		for x = centre.X + m.x - m.r, centre.X + m.x + m.r, 2 do
			local before: number?
			for z = centre.Y + m.z - m.r, centre.Y + m.z + m.r, 2 do
				local base = H.sample(x, z)
				local hit = workspace:Raycast(Vector3.new(x, base + 60, z), Vector3.new(0, -120, 0), params)
				local y = if hit then hit.Position.Y else base
				peak = math.max(peak, y - base)
				if before then
					steep = math.max(steep, math.abs(y - before) / 2)
				end
				if last[z] then
					steep = math.max(steep, math.abs(y - last[z]) / 2)
				end
				before, last[z] = y, y
			end
		end
		return peak, math.deg(math.atan(steep))
	end

	local notes = {}
	for name, ground in GROUND do
		local centre: Vector2 = villages["village" .. name].centre
		local area = Kit.area(name, "jackon-jn")
		local kept: { { number } } = game:GetService("HttpService"):JSONDecode(area:GetAttribute("Mounds") or "[]")
		if mode == "measure" then
			local list = {}
			for _, m in moundsOf(kept) do
				local peak, steep = measure(centre, m)
				table.insert(list, string.format("%.1f/%.0f", peak, steep))
			end
			table.insert(notes, `{name} {#kept} mounds, studs high/degrees {table.concat(list, " ")}`)
			continue
		end
		local built, skipped, voxels = {}, {}, 0
		for i, m in moundsOf(ground.mounds) do
			local open = shape(centre, m, m.h, false) == 0 or #standing(centre, m) == 0
			if open then
				voxels += shape(centre, m, m.h, true)
				table.insert(built, ground.mounds[i])
			else
				local names = standing(centre, m)
				table.insert(
					skipped,
					`({m.x}, {m.z}) {#names} parts: {table.concat(names, " ", 1, math.min(3, #names))}`
				)
			end
		end
		for _, m in moundsOf(kept) do
			local stays = false
			for _, row in built do
				stays = stays or row[1] == m.x and row[2] == m.z and row[3] == m.r
			end
			if not stays then
				voxels += shape(centre, m, 0, true)
			end
		end
		area:SetAttribute("Mounds", game:GetService("HttpService"):JSONEncode(built))
		local columns = pave(ground, centre)
		table.insert(
			notes,
			`{name} {columns} columns paved, {#built} of {#ground.mounds} mounds, {voxels} voxels moved`
				.. (if #skipped > 0 then `, skipped {table.concat(skipped, "; ")}` else "")
		)
	end
	return table.concat(notes, " | ")
end
