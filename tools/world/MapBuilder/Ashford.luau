--!strict
-- Grey model of Ashford, the dwarf village (docs/spec/PHASE1.md): low, thick stone houses banked into the ground, flat
-- slate slabs weighted with stones and fat chimneys round one great forge, so the outline alone reads at 300 studs.
-- Parts only, for the review gate. Run MapBuilder("Ashford"); it rebuilds Workspace.Map.Ashford.Grey and touches
-- nothing else.
return function(Kit: any): string
	local V: any = Kit.shared("Villages").villageAshford
	local centre: Vector2 = V.centre
	local folder = Kit.folder(Kit.area("Ashford", "jackon-jn"), "Grey")
	Kit.clear(folder)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -900, 0), params)
		return if hit then hit.Position.Y else 0
	end

	local into: Instance = folder -- the slot model being built
	local count = 0
	local function paint(part: BasePart, color: Color3): BasePart
		part.Material = Enum.Material.SmoothPlastic
		part.MaterialVariant = ""
		part.Color = color
		part.CanTouch = false
		count += 1
		return part
	end
	local STONE, DARK = Color3.fromRGB(132, 130, 126), Color3.fromRGB(94, 93, 92)
	local ROCK, SLATE = Color3.fromRGB(112, 112, 106), Color3.fromRGB(70, 74, 80)
	local COPPER: Color3 = V.accent -- doors and banners only

	-- A box by its size and the position of its centre in a building's own frame (front is -Z, y from the ground).
	local function box(
		frame: CFrame,
		size: Vector3,
		at: Vector3,
		color: Color3,
		turn: CFrame?,
		collide: boolean?
	): BasePart
		local cf = frame * CFrame.new(at) * (turn or CFrame.identity)
		return paint(Kit.part(into, "Piece", size, cf, "HStone", collide), color)
	end
	-- A slope of banked rock, high on the side that `yaw` turns the wedge's +Z to.
	local function bank(frame: CFrame, size: Vector3, at: Vector3, yaw: number)
		local cf = frame * CFrame.new(at) * CFrame.Angles(0, yaw, 0)
		paint(Kit.wedge(into, "Bank", size, cf, "HStone"), ROCK)
	end

	-- Two groups of three along the road from the capital, facing each other across it.
	local road = Vector2.new(-200, -267).Unit
	local sideOf = Vector2.new(-road.Y, road.X) -- one side of the road

	-- width, depth, wall height, twist (deg), chimney side and height, second roof slab
	local HOUSES: { { any } } = {
		{ 22, 18, 10, 4, 1, 14, true },
		{ 15, 16, 19, -18, 1, 9, false }, -- two storeys, turned out of its row
		{ 20, 15, 9.5, 5, -1, 17, false },
		{ 17, 20, 11.5, 16, -1, 11, true }, -- turned out of its row
		{ 24, 16, 9, 3, 1, 12, false }, -- half buried, with its own hearth
		{ 18, 19, 9.5, -5, -1, 15, true },
	}
	for i, spot in V.homes :: { Vector2 } do
		local w, d, h, yaw, side, stack, second = table.unpack(HOUSES[i])
		local door = Vector3.new(spot.X, ground(spot.X, spot.Y), spot.Y)
		local across = sideOf * math.sign((spot - centre):Dot(sideOf))
		local frame = CFrame.lookAt(door, door - Vector3.new(across.X, 0, across.Y))
			* CFrame.Angles(0, math.rad(yaw), 0)
		into = Kit.slot(folder, "AshfordHouse", frame)
		local mid = 2.5 + d / 2 -- the front wall stands 2.5 studs behind the home spot
		box(frame, Vector3.new(w, h + 3, d), Vector3.new(0, h / 2 - 1.5, mid), STONE)
		-- earth and rock heaped up both sides and the back: the house looks sunk into the ground
		local rise = h * (if i == 5 then 1 else 0.65)
		for _, s in { -1, 1 } do
			local at = Vector3.new(s * (w / 2 + 2), rise / 2, mid)
			bank(frame, Vector3.new(d, rise, 4), at, -s * math.pi / 2)
		end
		bank(frame, Vector3.new(w, rise, 5), Vector3.new(0, rise / 2, 2.5 + d + 2.5), math.pi)
		box(frame, Vector3.new(4.4, 7.2, 0.6), Vector3.new(0, 3.6, 2.2), COPPER)
		for _, s in { -1, 1 } do
			Kit.small(folder, box(frame, Vector3.new(2.2, 7.4, 2), Vector3.new(s * 3.3, 3.7, 1.7), DARK, nil, false))
		end
		box(frame, Vector3.new(10.4, 2.2, 2.6), Vector3.new(0, 8.4, 1.5), DARK)
		if i == 2 then
			for _, x in { -4, 4 } do
				box(frame, Vector3.new(2.6, 3.4, 0.4), Vector3.new(x, 13.5, 2.3), DARK, nil, false)
			end
		elseif i == 5 then
			box(frame, Vector3.new(4, 3, 2.4), Vector3.new(3 - w / 2, 1.5, 1.3), DARK)
			box(frame, Vector3.new(2.4, h + 6, 1.2), Vector3.new(w / 2 - 3, (h + 6) / 2 + 3, 1.9), DARK)
		end
		-- flat slate slabs, each a little askew, with stones to hold them down
		local top = h + 0.8
		box(frame, Vector3.new(w + 5, 1.6, d + 4), Vector3.new(0, top, mid), SLATE, CFrame.Angles(0, 0, side * 0.04))
		if second then
			top += 1.5
			local size = Vector3.new(w * 0.65, 1.4, d * 0.75)
			box(frame, size, Vector3.new(-side * w * 0.12, top, mid + 1), SLATE, CFrame.Angles(0, 0.12, -side * 0.05))
		end
		for k, o in { { -0.3, -0.25 }, { 0.05, 0.3 }, { -0.12, 0.05 } } do
			local size = Vector3.new(2.6 + k * 0.4, 1.8, 2.2)
			local at = Vector3.new(side * o[1] * w, top + 1.4, mid + o[2] * d)
			box(frame, size, at, ROCK, CFrame.Angles(0, k * 1.3 + i, 0.1), false)
		end
		local flue = Vector3.new(side * (w / 2 - 3), h + stack / 2, mid + d / 4)
		box(frame, Vector3.new(5.5, stack, 5.5), flue, DARK)
		box(frame, Vector3.new(7.5, 1.6, 7.5), flue + Vector3.yAxis * (stack / 2 + 0.8), SLATE)
	end

	-- The great forge behind the square, its mouth towards the waystone and the road; its chimney is seen from far off.
	local heart = centre - road * 36
	local floor = Vector3.new(heart.X, ground(heart.X, heart.Y), heart.Y)
	local forge = CFrame.lookAt(floor, floor + Vector3.new(road.X, 0, road.Y))
	into = Kit.slot(folder, "AshfordForge", forge)
	box(forge, Vector3.new(30, 17, 5), Vector3.new(0, 8.5, 8), STONE) -- back wall
	for _, s in { -1, 1 } do
		box(forge, Vector3.new(5, 17, 8), Vector3.new(s * 12.5, 8.5, 1.5), STONE) -- side walls
		box(forge, Vector3.new(5, 17, 5), Vector3.new(s * 12.5, 8.5, -9), DARK) -- front piers
		bank(forge, Vector3.new(13, 9, 3), Vector3.new(s * 16, 4.5, 5), -s * math.pi / 2)
		box(forge, Vector3.new(3, 8, 0.3), Vector3.new(s * 12.5, 11, -11.7), COPPER, nil, false) -- banners
	end
	box(forge, Vector3.new(34, 2.2, 25), Vector3.new(0, 18.1, -0.5), COPPER)
	box(forge, Vector3.new(24, 1.8, 17), Vector3.new(0, 20.1, 1), SLATE, CFrame.Angles(0, 0.08, 0))
	for _, o in { { -13, -8 }, { 12, -9 }, { -14, 6 } } do
		box(forge, Vector3.new(4, 2.6, 3.4), Vector3.new(o[1], 20.4, o[2]), ROCK, CFrame.Angles(0, o[1] / 9, 0))
	end
	box(forge, Vector3.new(16, 6, 5), Vector3.new(0, 3, 3), DARK) -- hearth
	-- a wide stepped stack in dark stone up to 102, and a shorter second one
	box(forge, Vector3.new(19, 22, 15), Vector3.new(0, 30, 6), DARK)
	box(forge, Vector3.new(14.5, 32, 12), Vector3.new(0, 57, 6), DARK)
	box(forge, Vector3.new(10.5, 29, 9), Vector3.new(0, 87.5, 6), DARK)
	for _, step in { { 21, 41 }, { 16.5, 73 }, { 14, 103.5 } } do
		box(forge, Vector3.new(step[1], 3, step[1] - 2), Vector3.new(0, step[2], 6), SLATE)
	end
	box(forge, Vector3.new(7.5, 46, 7.5), Vector3.new(-12.5, 41, 6), DARK)
	box(forge, Vector3.new(10, 2.4, 10), Vector3.new(-12.5, 65, 6), SLATE)
	box(forge, Vector3.new(9, 28, 0.4), Vector3.new(0, 56, -0.3), COPPER, nil, false) -- the great banner
	local fire = box(forge, Vector3.new(9, 6, 7), Vector3.new(0, 108, 6), Color3.fromRGB(255, 140, 50), nil, false)
	fire.Material = Enum.Material.Neon -- the forge's fire, the one glow in the village
	Kit.light(fire, Color3.fromRGB(255, 140, 50), 60, 3)
	Kit.small(folder, box(forge, Vector3.new(1.8, 2.4, 1.8), Vector3.new(-6, 1.2, -6), DARK, nil, false)) -- anvil block
	Kit.small(folder, box(forge, Vector3.new(5, 1.4, 2.2), Vector3.new(-6, 3.1, -6), SLATE, nil, false)) -- anvil

	-- A low thick wall across the road from the capital, with a heavy stone gate over it.
	into = folder
	local at = centre + road * 122
	local mouth = Vector3.new(at.X, ground(at.X, at.Y), at.Y)
	local gate = CFrame.lookAt(mouth, mouth + Vector3.new(road.X, 0, road.Y)) -- front faces out, down the road
	for _, s in { -1, 1 } do
		box(gate, Vector3.new(7, 15, 8), Vector3.new(s * 14, 6, 0), DARK)
		box(gate, Vector3.new(3, 7, 0.3), Vector3.new(s * 14, 8, -4.2), COPPER)
		for k, height in { 6.5, 5, 5.8 } do
			local size = Vector3.new(14.5, height + 2, 5 - k * 0.4)
			local place = Vector3.new(s * (10.5 + k * 14), height / 2 - 1, k * k * 0.8)
			box(gate, size, place, STONE, CFrame.Angles(0, -s * k * 0.07, 0))
		end
	end
	box(gate, Vector3.new(39, 3, 9.5), Vector3.new(0, 15, 0), SLATE)
	box(gate, Vector3.new(9, 3, 6), Vector3.new(3, 18, 0), ROCK, CFrame.Angles(0, 0.15, 0.04))

	Kit.furnish(V, ground, function(size, cf, grey, collide)
		return paint(Kit.part(folder, "Piece", size, cf, "HStone", collide), Color3.fromRGB(grey, grey, grey))
	end, Color3.fromRGB(112, 104, 96)) -- dwarf stone

	return `{count} parts, forge chimney to y {math.round(floor.Y + 111)}`
end
