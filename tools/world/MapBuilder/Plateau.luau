--!strict
-- The sandstone plateau's parts (#238), placed by src/shared/PlateauLayout into Workspace.Map.SandstonePlateau,
-- cleared each run. Grey blockout: shapes and places only. Read off the built terrain, so run after WorldTerrain.
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("Plateau")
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
	-- what phones drop far away (Quality/FarCull hides a model whose parts are all small)
	local function folder(name: string, tag: string): Folder
		local f = Instance.new("Folder")
		f.Name, f.Parent = name, area
		f:AddTag(tag)
		return f
	end
	local plants, small = folder("Palms", "FarCullPlants"), folder("Small", "FarCull")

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
							local slot = if m == Enum.Material.Sand
								then FLOOR_SLOT
								elseif m == Enum.Material.Sandstone or m == Enum.Material.Limestone then CLIFF_SLOT
								else nil
							if slot then
								ids[i][j][k], dirty = slot, true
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
	cairn.Name, cairn.Parent = "Cairn", small
	holder = cairn
	local top = ground(2630, 420) - 0.5
	for i, size in
		{ Vector3.new(6, 2.6, 5), Vector3.new(4.4, 2.2, 4), Vector3.new(3, 2, 3.2), Vector3.new(1.8, 2.4, 1.6) }
	do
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
	local bone = Color3.fromRGB(215, 205, 190)
	local bole = stand("Trunk", t.X, t.Y, Vector3.new(3.5, 32, 3.5), 0.3, 0.07)
	bole.Color = bone
	for i, limb in { { 9, 15, 0.9 }, { 4, 12, -1.1 } } do
		local from = bole.CFrame * CFrame.new(0, limb[1], 0) * CFrame.Angles(0, i * 2.4, limb[3])
		box("Branch", Vector3.new(1.6, limb[2], 1.6), from * CFrame.new(0, limb[2] / 2, 0), bone)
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
		slot("DatePalm", x, z, i, plants)
		local trunk = stand("PalmTrunk", x, z, Vector3.new(2.2, spot[3], 2.2), i, 0.08 * (i % 3 - 1))
		box(
			"PalmCrown",
			Vector3.new(15, 2, 15),
			CFrame.new(trunk.CFrame:PointToWorldSpace(Vector3.new(0, spot[3] / 2, 0))) * CFrame.Angles(0, i * 0.9, 0)
		)
	end
	for i, spot in { { 74, 14 }, { 62, 38 }, { -14, 78 } } do
		local x, z = o.X + spot[1], o.Y + spot[2]
		slot("ClothShade", x, z, i * 1.3, small)
		local top = ground(x, z) + 9 + i
		box(
			"Shade",
			Vector3.new(18 - i * 2, 0.6, 13),
			CFrame.new(x, top, z) * CFrame.Angles(0.12, i * 1.3, 0.05),
			Color3.fromRGB(196, 170, 130)
		)
		stand("ShadePost", x - 6, z, Vector3.new(0.8, 12, 0.8), 0)
		stand("ShadePost", x + 6, z + 3, Vector3.new(0.8, 12, 0.8), 0)
	end

	local ruin = Instance.new("Model")
	ruin.Name, ruin.Parent = "Cistern", small
	holder = ruin
	local c = at.BrokenCistern
	for i, height in { 9, 7, 10, 3, 2, 8 } do
		local angle = i * math.pi / 4
		stand("Cistern", c.X + 16 * math.cos(angle), c.Y + 16 * math.sin(angle), Vector3.new(4, height, 13), -angle)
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

	return `{count} grey parts; moved to ServerStorage.PlateauArchive: {table.concat(gone, ", ")}`
end
