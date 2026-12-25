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
	local function slot(name: string, x: number, z: number, look: number)
		local model = Instance.new("Model")
		model.Name = name .. "Slot"
		model:SetAttribute("MeshSlot", name)
		model.WorldPivot = CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, look, 0)
		model.Parent = area
		holder = model
	end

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
	for i, size in { Vector3.new(26, 46, 24), Vector3.new(17, 44, 16), Vector3.new(9, 40, 10) } do
		box(
			"Needle",
			size,
			CFrame.new(n.X + i * 2, y + (i - 1) * 40 + size.Y / 2 - 3, n.Y) * CFrame.Angles(0, i * 0.7, 0.04)
		)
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
	for i, spot in { { -58, 24, 34 }, { -66, 6, 26 }, { -48, 44, 21 }, { 30, 62, 30 }, { 46, 56, 18 }, { 18, -68, 27 } } do
		local x, z = o.X + spot[1], o.Y + spot[2]
		slot("DatePalm", x, z, i)
		local trunk = stand("PalmTrunk", x, z, Vector3.new(2.2, spot[3], 2.2), i, 0.08 * (i % 3 - 1))
		box(
			"PalmCrown",
			Vector3.new(15, 2, 15),
			CFrame.new(trunk.CFrame:PointToWorldSpace(Vector3.new(0, spot[3] / 2, 0))) * CFrame.Angles(0, i * 0.9, 0)
		)
	end
	for i, spot in { { 74, 14 }, { 62, 38 }, { -14, 78 } } do
		local x, z = o.X + spot[1], o.Y + spot[2]
		slot("ClothShade", x, z, i * 1.3)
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

	holder = area
	local c = at.BrokenCistern
	for i, height in { 9, 7, 10, 3, 2, 8 } do
		local angle = i * math.pi / 4
		stand("Cistern", c.X + 16 * math.cos(angle), c.Y + 16 * math.sin(angle), Vector3.new(4, height, 13), -angle)
	end
	local salt = at.SaltPan
	stand("SaltPan", salt.X, salt.Y, Vector3.new(64, 3, 46), 0.5).Color = Color3.fromRGB(235, 232, 225)
	local east = at.EastLookout
	stand("LookoutStone", east.X, east.Y, Vector3.new(5, 24, 5), 0.3, 0.12)
	-- working chests (SeaTreasure) and the page on the cistern (Readables)
	for _, chest in P.CHESTS do
		local model = Instance.new("Model")
		model.Name = chest.id
		model.Parent = area
		holder = model
		local base = CFrame.new(chest.at.X, ground(chest.at.X, chest.at.Y), chest.at.Y)
		local wood = Color3.fromRGB(130, 95, 60)
		local body = box("Body", Vector3.new(4, 2.4, 2.6), base * CFrame.new(0, 1.2, 0), wood)
		box("Lid", Vector3.new(4, 0.9, 2.6), base * CFrame.new(0, 2.85, 0), wood):SetAttribute("Hinge", Vector3.new(0, 0.45, 1.3))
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

	return `{count} grey parts`
end
