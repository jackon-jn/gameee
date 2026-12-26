--!strict
-- The sandstone plateau's parts (#238), placed by src/shared/PlateauLayout into Workspace.Map.SandstonePlateau,
-- cleared each run. Blockout: shapes and places, with a few flat colours where they carry the view. Read off the built terrain, so run after WorldTerrain.
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("Plateau")
-- what keeps each walk from being bare sand: kind, x, z, size. Uneven on purpose; "road" is the old road's stones
local MARKS: { { any } } = {
	{ "shrub", 2168, 390, 1.1 },
	{ "boulder", 2222, 424, 0.8 },
	{ "rib", 2262, 358, 1 },
	{ "shrub", 2318, 374, 0.9 },
	{ "boulder", 2370, 282, 1.3 },
	{ "shrub", 2402, 320, 0.8 },
	{ "rib", 2462, 214, 0.8 },
	{ "shrub", 2506, 236, 1.2 },
	{ "boulder", 2518, 164, 1 },
	{ "shrub", 2556, 156, 0.7 },
	{ "boulder", 2638, 214, 0.7 },
	{ "shrub", 2634, 162, 1.2 },
	{ "shrub", 2718, 180, 0.9 },
	{ "rib", 2722, 94, 1.1 },
	{ "shrub", 2794, 90, 1 },
	{ "boulder", 2800, 18, 0.9 },
	{ "shrub", 2840, -16, 1.3 },
	-- the south pass
	{ "road", 2449, 291, 1 },
	{ "road", 2467, 304, 0.8 },
	{ "shrub", 2450, 334, 1 },
	{ "road", 2496, 320, 1.1 },
	{ "road", 2511, 335, 0.7 },
	{ "shrub", 2528, 376, 1.2 },
	{ "road", 2547, 357, 1 },
	{ "road", 2581, 381, 0.9 },
	{ "road", 2597, 388, 1.2 },
	{ "boulder", 2592, 424, 1.1 },
	{ "road", 2660, 410, 0.8 },
	{ "shrub", 2688, 448, 0.9 },
	{ "road", 2712, 408, 1 },
	{ "shrub", 2746, 398, 1.1 },
	{ "boulder", 2750, 338, 1.4 },
	{ "rib", 2796, 300, 1 },
	{ "shrub", 2778, 222, 0.8 },
	{ "boulder", 2842, 188, 1 },
	{ "shrub", 2834, 122, 1.2 },
	{ "boulder", 2884, 102, 0.7 },
	-- on to the cistern
	{ "shrub", 2746, 496, 1 },
	{ "boulder", 2820, 504, 1.2 },
	{ "shrub", 2822, 574, 0.8 },
}

return function(Kit: any): string
	local P = Kit.shared("PlateauLayout")
	local area = Kit.area("SandstonePlateau", "jackon-jn")
	area:ClearAllChildren()

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -800, 0), params)
		assert(hit, `Plateau: no terrain at {x}, {z}; run WorldTerrain first`)
		return hit.Position.Y
	end

	-- a place that waits for a mesh (docs/spec/MESH_PLACEHOLDERS.md): a `<name>Slot` model with the MeshSlot attribute
	local holder: Instance = area
	local function slot(name: string, x: number, z: number, look: number, parent: Instance?)
		local model = Instance.new("Model")
		model.Name = name .. "Slot"
		model:SetAttribute("MeshSlot", name)
		model.WorldPivot = CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, look, 0)
		model.Parent = parent or area
		holder = model
	end
	-- the only things phones drop far away (Quality/FarCull): the dry shrubs, which mark the way from close up
	local shrubs = Instance.new("Folder")
	shrubs.Name, shrubs.Parent = "Shrubs", area
	shrubs:AddTag("FarCull")

	local count = 0
	local function box(name: string, size: Vector3, cf: CFrame, color: Color3?): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Anchored = name, size, cf, true
		p.Color = color or Color3.fromRGB(150, 150, 150)
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = holder
		count += 1
		return p
	end
	-- a block standing on the ground at (x, z), sunk 2 studs
	local function stand(name: string, x: number, z: number, size: Vector3, yaw: number, lean: number?): Part
		local y = ground(x, z) + size.Y / 2 - 2
		return box(name, size, CFrame.new(x, y, z) * CFrame.Angles(0, yaw, lean or 0))
	end

	-- what stood here before goes to ServerStorage, never destroyed; only what jackon-jn owns (safe to run twice)
	local ServerStorage = game:GetService("ServerStorage")
	local archive = ServerStorage:FindFirstChild("PlateauArchive") or Instance.new("Folder")
	archive.Name, archive.Parent = "PlateauArchive", ServerStorage
	local tally: { [string]: number } = {}
	local function retire(what: string, instance: Instance)
		local owner: any, up: Instance? = nil, instance
		while up and owner == nil do
			owner, up = up:GetAttribute("Owner"), up.Parent
		end
		local key = `{what} ({owner or "no owner"})`
		tally[key] = (tally[key] or 0) + 1
		if owner == "jackon-jn" then
			instance.Parent = archive
		end
	end
	local map = workspace:FindFirstChild("Map")
	local world = map and map:FindFirstChild("OpenWorld")
	for _, name in { "FoliageClusters", "RoadsideProps" } do
		local root = world and world:FindFirstChild(name)
		for _, d in if root then root:GetDescendants() else {} do
			if d:IsA("Model") and d.Parent and d.Parent.Parent == root then
				local p = d:GetPivot().Position
				if P.weight(p.X, p.Z) > 0.5 then
					retire(name, d)
				end
			end
		end
	end
	-- the cliffs drop far out into the low-weight fringe too: retire whatever the ground left in the air there
	for _, name in { "FoliageClusters", "RoadsideProps", "KitDress" } do
		local root = world and world:FindFirstChild(name)
		for _, d in if root then root:GetDescendants() else {} do
			if d:IsA("Model") and d:IsDescendantOf(root :: Instance) and not d:FindFirstChildWhichIsA("Model") then
				local cf, size = d:GetBoundingBox()
				if P.weight(cf.X, cf.Z) > 0 and cf.Y - size.Y / 2 - ground(cf.X, cf.Z) > 8 then
					retire(name, d)
				end
			end
		end
	end
	-- the small places WorldPoi set on the old ground stand on the new one: each piece onto the lowest ground under it
	local pois = world and world:FindFirstChild("MicroPois")
	for _, poi in if pois and world:GetAttribute("Owner") == "jackon-jn" then pois:GetChildren() else {} do
		local at = poi:GetPivot().Position
		if P.weight(at.X, at.Z) > 0 then
			for _, m in poi:GetChildren() do
				if m:IsA("Model") then
					local cf, size = m:GetBoundingBox()
					local low = math.huge
					for _, o in
						{ Vector2.zero, Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) }
					do
						local corner = cf * Vector3.new(o.X * size.X * 0.45, 0, o.Y * size.Z * 0.45)
						low = math.min(low, ground(corner.X, corner.Z))
					end
					local off = low - (cf.Y - size.Y / 2)
					if math.abs(off) > 2 then
						m:PivotTo(m:GetPivot() + Vector3.new(0, off, 0))
					end
				end
			end
		end
	end
	for _, d in if world then world:GetDescendants() else {} do
		if d.Name:match("^Seal_cyber_") then
			retire("seal wall", d)
		elseif d.Name:match("^RiftSilhouette") then
			retire("rift", d)
		end
	end
	local tease = map and map:FindFirstChild("Week2_CyberInfiltration")
	if tease then
		retire("cyber tease and spire", tease)
	end
	local gone = {}
	for key, n in tally do
		table.insert(gone, `{key} x{n}`)
	end
	table.sort(gone)

	-- the road from Ashford to the river bed, painted over the grass
	local from, to = P.ROAD_FROM, Vector2.new(P.WADI[1].X, P.WADI[1].Z)
	for s = 0, (to - from).Magnitude, 6 do
		local p = from:Lerp(to, s / (to - from).Magnitude)
		local y = ground(p.X, p.Y)
		local box3 = Region3.new(Vector3.new(p.X - 6, y - 8, p.Y - 6), Vector3.new(p.X + 6, y + 4, p.Y + 6))
		for _, material in { Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground } do
			workspace.Terrain:ReplaceMaterial(box3:ExpandToGrid(4), 4, material, Enum.Material.Sand)
		end
	end

	-- Gold sandstone in two custom terrain slots, so no beach or realm that uses Sand or Sandstone changes. Floor
	-- (Sand) and wall (Sandstone, Limestone) are repainted, and sand drifts against the foot of the walls. A painted
	-- voxel reads back as Grass, so a second run finds nothing left to paint.
	local terrain = workspace.Terrain
	local FLOOR_SLOT, CLIFF_SLOT = 23, 24
	terrain:SetMaterialSlot(FLOOR_SLOT, Enum.Material.Sand, "", Color3.fromRGB(216, 182, 112))
	terrain:SetMaterialSlot(CLIFF_SLOT, Enum.Material.Sandstone, "", Color3.fromRGB(180, 132, 78))
	-- the oasis: a green bank round the pool and a pale bed under its shallow edge
	-- 23, 24, 26, 27 are the plateau's; 25 is the arrival hill's (VisualDirection.ARRIVAL_GRASS_SLOT).
	local BANK_SLOT, SHALLOW_SLOT = 27, 26
	terrain:SetMaterialSlot(BANK_SLOT, Enum.Material.Grass, "", Color3.fromRGB(96, 138, 58))
	terrain:SetMaterialSlot(SHALLOW_SLOT, Enum.Material.Sand, "", Color3.fromRGB(236, 224, 184))
	local H = (require :: any)(script.Parent.WorldHeight)(Kit)
	local cache: { [number]: number } = {}
	local function height(x: number, z: number): number
		local i, k = x // 8, z // 8
		local key = i * 100000 + k
		if not cache[key] then
			cache[key] = H.sample(i * 8, k * 8)
		end
		return cache[key]
	end
	-- studs of drift: 4 right under a wall, 2 a step further out, none on the river bed or by the pool
	local function drift(x: number, z: number, h: number): number
		if P.onBed(x, z) or P.pool(x, z) < 1.4 then
			return 0
		end
		for _, band in { { 8, 4 }, { 16, 2 } } do
			local d = band[1]
			if math.max(height(x + d, z), height(x - d, z), height(x, z + d), height(x, z - d)) - h >= 14 then
				return band[2]
			end
		end
		return 0
	end
	local painted, CHUNK = 0, 128
	for x0 = 1920, 3520 - CHUNK, CHUNK do
		for z0 = -1536, 1408 - CHUNK, CHUNK do
			local lo, hi, inside = math.huge, -math.huge, false
			for x = x0, x0 + CHUNK, 16 do
				for z = z0, z0 + CHUNK, 16 do
					local h = height(x, z)
					lo, hi = math.min(lo, h), math.max(hi, h)
					inside = inside or P.weight(x, z) > 0.5
				end
			end
			if not inside then
				continue
			end
			local region = Region3.new(Vector3.new(x0, lo - 40, z0), Vector3.new(x0 + CHUNK, hi + 16, z0 + CHUNK))
				:ExpandToGrid(4)
			local min = region.CFrame.Position - region.Size / 2
			local channels =
				terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidMaterialIndex", "SolidOccupancy" })
			local mats, ids, occ = channels.SolidMaterial, channels.SolidMaterialIndex, channels.SolidOccupancy
			local dirty = false
			for i = 1, #mats do
				for k = 1, #mats[1][1] do
					local x, z = min.X + (i - 0.5) * 4, min.Z + (k - 0.5) * 4
					if P.weight(x, z) <= 0.5 then
						continue
					end
					local top = 0
					for j = 1, #mats[1] do
						if occ[i][j][k] > 0 then
							top = j
							local m = mats[i][j][k]
							local paint = if m == Enum.Material.Sand
								then FLOOR_SLOT
								elseif m == Enum.Material.Sandstone or m == Enum.Material.Limestone then CLIFF_SLOT
								else nil
							if paint == FLOOR_SLOT then
								local pool = P.pool(x, z)
								paint = if pool >= 1 and pool < 1.45
									then BANK_SLOT
									elseif pool >= 0.7 and pool < 1 then SHALLOW_SLOT
									else paint
							end
							if paint then
								ids[i][j][k], dirty = paint, true
								painted += 1
							end
						end
					end
					local h = height(x, z)
					local add = if top > 0 then drift(x, z, h) else 0
					if add > 0 then
						for j = top, #mats[1] do
							-- 2: WorldTerrain's LIFT, so the drift starts where the floor's top is
							local fill = math.clamp((h + add - 2 - (min.Y + (j - 1) * 4)) / 4, 0, 1)
							if fill > occ[i][j][k] then
								occ[i][j][k], ids[i][j][k], dirty = fill, FLOOR_SLOT, true
							end
						end
					end
				end
			end
			if dirty then
				terrain:WriteVoxelChannels(region, 4, { SolidMaterialIndex = ids, SolidOccupancy = occ })
			end
			task.wait()
		end
	end

	local at: { [string]: Vector2 } = {}
	for _, landmark in P.LANDMARKS do
		at[landmark.id] = landmark.at
	end

	local g = at.GateStones
	stand("GateStone", g.X, g.Y - 24, Vector3.new(10, 34, 9), 0.4, 0.06)
	stand("GateStone", g.X + 8, g.Y + 26, Vector3.new(14, 22, 11), -0.7, -0.09)
	stand("GateStone", g.X + 22, g.Y + 33, Vector3.new(7, 11, 8), 0.2)

	-- the arch spans the river bed: two legs on the banks and a slab across, lower at one end
	local a = at.LeaningArch
	local across = Vector3.new(0.55, 0, 0.83) -- square to that leg of the river bed
	slot("SandstoneArch", a.X, a.Y, math.atan2(-across.X, -across.Z))
	local mid = Vector3.new(a.X, ground(a.X, a.Y), a.Y)
	local one, two = mid + across * 34, mid - across * 34
	stand("ArchLeg", one.X, one.Z, Vector3.new(16, 58, 16), 0.3, 0.1)
	stand("ArchLeg", two.X, two.Z, Vector3.new(20, 46, 18), -0.2, -0.14)
	box("ArchSpan", Vector3.new(13, 12, 84), CFrame.lookAt(mid, mid + across) + Vector3.new(0, 50, 0))

	local n = at.Needle
	slot("SandstoneNeedle", n.X, n.Y, 0)
	-- the mark seen from Ashford, far past the streaming radius
	local needle = holder :: Model
	needle.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	needle:AddTag("Skyline")
	local y = ground(n.X, n.Y)
	for i, size in { Vector3.new(44, 61, 42), Vector3.new(30, 59, 28), Vector3.new(18, 55, 18) } do
		box(
			"Needle",
			size,
			CFrame.new(n.X + i * 2, y + (i - 1) * 52 + size.Y / 2 - 3, n.Y) * CFrame.Angles(0, i * 0.7, 0.04)
		)
	end

	-- a drum flush with the mesa top, so the far copy of the needle does not float
	local drum =
		box("NeedleDrum", Vector3.new(60, 130, 130), CFrame.new(n.X, y - 31, n.Y) * CFrame.Angles(0, 0, math.pi / 2))
	drum.Shape = Enum.PartType.Cylinder

	-- walls of rock that break the open ground at the mouth and the south pass and frame the way to the oasis: each
	-- stands beside the line of sight, its long side along it
	local function toOasis(x: number, z: number): number
		return math.atan2(P.OASIS.X - x, P.OASIS.Y - z)
	end
	local function fin(x: number, z: number, height_: number)
		slot("SandstoneFin", x, z, toOasis(x, z))
		local yaw = toOasis(x, z)
		stand("Fin", x, z, Vector3.new(12, height_, 46), yaw, 0.07)
		stand("Fin", x + 8, z + 6, Vector3.new(9, height_ * 0.55, 26), yaw + 0.25, -0.1)
	end
	fin(2256, 214, 76)
	fin(2783, 343, 84)
	fin(2668, 280, 52)
	fin(2748, 466, 46) -- stands up out of the bare sand above the south pass
	-- one leg still stands, the span lies from its top to the ground
	local foot = Vector2.new(2338, 300)
	slot("SandstoneFallenArch", foot.X, foot.Y, toOasis(foot.X, foot.Y))
	local leg = stand("ArchLeg", foot.X, foot.Y, Vector3.new(15, 48, 17), 0.5, -0.08)
	local upper = leg.Position + Vector3.new(0, 22, 0)
	local lower = Vector3.new(foot.X + 46, ground(foot.X + 46, foot.Y + 30) + 2, foot.Y + 30)
	box("FallenSpan", Vector3.new(11, 10, (upper - lower).Magnitude), CFrame.lookAt((upper + lower) / 2, upper))

	-- between the arch and the oasis: a cairn on the way to the south pass and boulders beside the river bed
	local cairn = Instance.new("Model")
	cairn.Name, cairn.Parent = "Cairn", area
	holder = cairn
	local top = ground(2630, 420) - 0.5
	for i, size in { Vector3.new(14, 8, 12), Vector3.new(11, 7, 9), Vector3.new(7.5, 6.5, 8), Vector3.new(4.5, 7.5, 4) } do
		box("CairnStone", size, CFrame.new(2630, top + size.Y / 2, 420) * CFrame.Angles(0, i * 0.8, 0.05 * (i % 2)))
		top += size.Y
	end
	holder = area
	stand("Boulder", 2590, 224, Vector3.new(15, 13, 12), 0.5, 0.2)
	stand("Boulder", 2603, 232, Vector3.new(9, 8, 10), -0.4, -0.15)
	stand("Boulder", 2578, 236, Vector3.new(6, 5, 6), 1.1)

	-- a bare tree on the bank, seen from the arch and from the oasis
	local t = at.DeadTree
	slot("DeadTree", t.X, t.Y, 0)
	local dark = Color3.fromRGB(72, 52, 38)
	local bole = stand("Trunk", t.X, t.Y, Vector3.new(7, 32, 7), 0.3, 0.07)
	bole.Color = dark
	for i, limb in { { 9, 15, 0.9 }, { 4, 12, -1.1 } } do
		local joint = bole.CFrame * CFrame.new(0, limb[1], 0) * CFrame.Angles(0, i * 2.4, limb[3])
		box("Branch", Vector3.new(3, limb[2], 3), joint * CFrame.new(0, limb[2] / 2, 0), dark)
	end
	holder = area
	local o = P.OASIS
	box(
		"SealStone",
		Vector3.new(6, 13, 4),
		CFrame.new(o.X + 66, ground(o.X + 66, o.Y - 12) + 5, o.Y - 12),
		Color3.fromRGB(90, 90, 100)
	)
	-- palms (trunk and crown) in two clumps and a single one, unlike heights
	for i, spot in P.PALMS do
		local x, z = o.X + spot[1], o.Y + spot[2]
		slot("DatePalm", x, z, i)
		local trunk = stand("PalmTrunk", x, z, Vector3.new(2.2, spot[3], 2.2), i, 0.08 * (i % 3 - 1))
		trunk.Color = Color3.fromRGB(128, 88, 52)
		box(
			"PalmCrown",
			Vector3.new(15, 2, 15),
			CFrame.new(trunk.CFrame:PointToWorldSpace(Vector3.new(0, spot[3] / 2, 0))) * CFrame.Angles(0, i * 0.9, 0),
			Color3.fromRGB(70, 130, 52)
		)
	end
	for i, spot in { { 74, 14 }, { 62, 38 }, { -14, 78 } } do
		local x, z = o.X + spot[1], o.Y + spot[2]
		slot("ClothShade", x, z, i * 1.3)
		local roof = ground(x, z) + 9 + i
		box(
			"Shade",
			Vector3.new(18 - i * 2, 0.6, 13),
			CFrame.new(x, roof, z) * CFrame.Angles(0.12, i * 1.3, 0.05),
			Color3.fromRGB(196, 170, 130)
		)
		stand("ShadePost", x - 6, z, Vector3.new(0.8, 12, 0.8), 0)
		stand("ShadePost", x + 6, z + 3, Vector3.new(0.8, 12, 0.8), 0)
	end

	-- reed clumps on the green bank: how far round, how tall
	for _, clump in
		{ { 0.2, 5 }, { 0.5, 3.5 }, { 1.4, 6 }, { 2.2, 4 }, { 2.4, 5.5 }, { 3.5, 4.5 }, { 4.3, 6.5 }, { 5.4, 4 } }
	do
		local dir = Vector2.new(math.cos(clump[1]), math.sin(clump[1]))
		local d = 20
		while P.pool(o.X + dir.X * d, o.Y + dir.Y * d) < 1.12 do
			d += 2
		end
		for i = -1, 1 do
			local x, z = o.X + dir.X * (d + i), o.Y + dir.Y * (d + i) + i * 2.5
			local reed = stand("Reed", x, z, Vector3.new(1, clump[2] + 2 - math.abs(i), 1), i, i * 0.15)
			reed.Color = Color3.fromRGB(118, 150, 60)
		end
	end

	local olive, rock = Color3.fromRGB(122, 112, 66), Color3.fromRGB(146, 104, 68)
	for i, mark in MARKS do
		local kind, x, z, s = mark[1] :: string, mark[2] :: number, mark[3] :: number, mark[4] :: number
		if kind == "shrub" then
			holder = shrubs
			for j = 0, 1 do
				local size = Vector3.new(6 * s, (5 - j) * s, 1.6 * s)
				stand("Shrub", x + j, z - j, size, i + j * 1.7, 0.2 - j * 0.4).Color = olive
			end
			holder = area
		elseif kind == "boulder" then
			stand("Boulder", x, z, Vector3.new(8, 7, 6.5) * s, i, 0.18).Color = rock
			stand("Boulder", x + 5 * s, z + 3 * s, Vector3.new(4, 4.5, 4.5) * s, i * 2, -0.2).Color = rock
		elseif kind == "rib" then
			local yaw = toOasis(x, z)
			for j = 0, 2 do
				local back = (j - 1) * 7 * s
				local size = Vector3.new(2.5, 13 - j * 3, 5) * s
				stand("Rib", x + back * math.sin(yaw), z + back * math.cos(yaw), size, yaw, 0.12).Color = rock
			end
		else
			stand("RoadStone", x, z, Vector3.new(5 * s, 4.5, 3.5 * s), i * 0.6, 0.06).Color =
				Color3.fromRGB(168, 156, 136)
		end
	end

	-- a standing stone of the old road: the mark between the south pass and the oasis, which the ground hides there
	stand("RoadMarker", 2806, 248, Vector3.new(6, 24, 5), 0.4, 0.05).Color = rock

	local ruin = Instance.new("Model")
	ruin.Name, ruin.Parent = "Cistern", area
	holder = ruin
	local c = at.BrokenCistern
	for i, tall in { 9, 7, 10, 3, 2, 8 } do
		local angle = i * math.pi / 4
		stand("Cistern", c.X + 16 * math.cos(angle), c.Y + 16 * math.sin(angle), Vector3.new(4, tall, 13), -angle)
	end
	holder = area
	local salt = at.SaltPan
	stand("SaltPan", salt.X, salt.Y, Vector3.new(64, 3, 46), 0.5).Color = Color3.fromRGB(235, 232, 225)
	local east = at.EastLookout
	-- aside, so the view east over the sea stays open
	stand("LookoutStone", east.X + 6, east.Y + 22, Vector3.new(5, 24, 5), 0.3, 0.12)
	-- working chests (SeaTreasure) and the page on the cistern (Readables)
	for _, chest in P.CHESTS do
		local model = Instance.new("Model")
		model.Name = chest.id
		model.Parent = area
		holder = model
		local base = CFrame.new(chest.at.X, ground(chest.at.X, chest.at.Y), chest.at.Y)
		local wood = Color3.fromRGB(130, 95, 60)
		local body = box("Body", Vector3.new(4, 2.4, 2.6), base * CFrame.new(0, 1.2, 0), wood)
		box("Lid", Vector3.new(4, 0.9, 2.6), base * CFrame.new(0, 2.85, 0), wood):SetAttribute(
			"Hinge",
			Vector3.new(0, 0.45, 1.3)
		)
		model.PrimaryPart = body
		local prompt = Instance.new("ProximityPrompt")
		prompt.KeyboardKeyCode = Enum.KeyCode.T
		prompt.ActionText = "Open"
		prompt.ObjectText = "Chest"
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = body
		Kit.tag(model, "SeaChest", { ChestId = chest.id })
	end
	holder = area
	local rim = stand("CisternRim", c.X - 19, c.Y, Vector3.new(3, 5, 6), 0)
	Kit.tag(rim, "Readable", { Page = "PlateauCistern" })
	local mark = stand("GateMark", g.X + 6, g.Y + 7, Vector3.new(3, 6, 2), 0.9)
	Kit.tag(mark, "Readable", { Page = "PlateauGate" })

	return `{count} blockout parts; moved to ServerStorage.PlateauArchive: {table.concat(gone, ", ")}`
end
