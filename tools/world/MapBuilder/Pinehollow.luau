--!strict
-- Grey model of Pinehollow, the elf village (docs/spec/PHASE1.md): tree houses on living trunks round one mother tree,
-- tall pointed moss roofs, hanging lanterns and rope bridges, so the outline alone reads at 300 studs. Parts only, for
-- the review gate. Run MapBuilder("Pinehollow"); it rebuilds Workspace.Map.Pinehollow.Grey and touches nothing else.
return function(Kit: any): string
	local V: any = Kit.shared("Villages").villagePinehollow
	local centre: Vector2 = V.centre
	local folder = Kit.folder(Kit.area("Pinehollow", "jackon-jn"), "Grey")
	Kit.clear(folder)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -900, 0), params)
		return if hit then hit.Position.Y else 0
	end
	local base = ground(centre.X, centre.Y)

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
	local BARK, WOOD = Color3.fromRGB(92, 88, 84), Color3.fromRGB(128, 122, 114)
	local ROOF, LEAF = Color3.fromRGB(150, 150, 150), Color3.fromRGB(172, 176, 170)
	local AMBER = Color3.fromRGB(226, 160, 60) -- the one colour: lanterns, so their rhythm can be judged

	local function column(at: Vector3, height: number, width: number, color: Color3, collide: boolean?): BasePart
		return paint(Kit.column(into, "Piece", at, height, width, "HStone", collide), color)
	end
	local function box(size: Vector3, cf: CFrame, color: Color3, collide: boolean?): BasePart
		return paint(Kit.part(into, "Piece", size, cf, "HStone", collide), color)
	end
	local function ball(at: Vector3, width: number, color: Color3)
		paint(Kit.ball(into, "Canopy", at, width, "HStone", false), color)
	end
	local function small(part: BasePart)
		Kit.small(folder, part)
	end
	local function lantern(hangFrom: Vector3, drop: number)
		small(box(Vector3.new(0.3, drop, 0.3), CFrame.new(hangFrom - Vector3.new(0, drop / 2, 0)), BARK, false))
		local glass =
			box(Vector3.new(1.8, 2.6, 1.8), CFrame.new(hangFrom - Vector3.new(0, drop + 1.3, 0)), AMBER, false)
		glass.Material = Enum.Material.Neon
	end
	-- A solid hand rail: `a` and `b` are on the floor it guards.
	local function rail(a: Vector3, b: Vector3)
		local lift = Vector3.yAxis * 2.4
		local size = Vector3.new(0.35, 1.6, (b - a).Magnitude + 0.3)
		small(box(size, CFrame.lookAt((a + b) / 2 + lift, b + lift), BARK))
	end
	-- Rails round a round floor, open towards `gaps` (flat directions) so that bridges and the stair get through.
	local function ringRail(at: Vector3, radius: number, gaps: { Vector3 })
		local n = math.ceil(radius * 2 * math.pi / 7)
		for i = 1, n do
			local function point(k: number): Vector3
				local a = k / n * 2 * math.pi
				return at + Vector3.new(math.cos(a), 0, math.sin(a)) * (radius - 0.3)
			end
			local mid = (point(i - 0.5) - at).Unit
			local open = false
			for _, gap in gaps do
				open = open or mid:Dot(gap) > math.cos(math.asin(math.min(1, 5 / radius)) + math.pi / n)
			end
			if not open then
				rail(point(i - 1), point(i))
			end
		end
	end
	-- A tall roof that narrows and leans as it rises, ending in a point.
	local function roof(at: Vector3, width: number, height: number, lean: Vector3)
		local tiers = 8
		for i = 0, tiers - 1 do
			local t = i / tiers
			local w = width * (1 - t) ^ 1.6 + 0.8
			column(at + Vector3.new(0, height * t, 0) + lean * t ^ 2, height / tiers, w, ROOF, false)
		end
	end

	-- angle (deg), distance, trunk height, trunk width, deck height, house width
	local TREES = {
		{ 20, 78, 92, 10, 30, 17 },
		{ 92, 66, 112, 12, 38, 19 },
		{ 150, 84, 86, 9, 33, 15 },
		{ 214, 72, 104, 11, 42, 18 },
		{ 300, 90, 96, 10, 36, 16 },
	}
	-- The mother tree stands north of the waystone's square: twice the rest, a wide gallery and a spiral stair to it.
	local MOTHER_DECK, MOTHER_WIDTH, GALLERY = 34, 24, 26
	local north = centre + Vector2.new(-6, -62)
	local heart = Vector3.new(north.X, base, north.Y)

	-- Floors: 1 to 5 the house trees, 6 the mother gallery. `gaps` are the ways off each.
	local decks: { { at: Vector3, radius: number, gaps: { Vector3 } } } = {}
	local spots: { Vector2 } = {}
	for i, spec in TREES do
		local a = math.rad(spec[1])
		spots[i] = centre + Vector2.new(math.cos(a), math.sin(a)) * spec[2]
		local deck = Vector3.new(spots[i].X, base + spec[5], spots[i].Y)
		decks[i] = { at = deck, radius = spec[6] / 2 + 5, gaps = {} }
	end
	decks[6] = { at = heart + Vector3.yAxis * MOTHER_DECK, radius = GALLERY, gaps = {} }
	local LINKS = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 1, 6 }, { 4, 6 }, { 5, 6 } }
	for _, link in LINKS do
		local a, b = decks[link[1]], decks[link[2]]
		local way = ((b.at - a.at) * Vector3.new(1, 0, 1)).Unit
		table.insert(a.gaps, way)
		table.insert(b.gaps, -way)
	end

	-- The door at the foot of a trunk, facing the home spot of whoever lives there.
	local function door(foot: Vector3, width: number, home: Vector2): number
		local way = Vector3.new(home.X - foot.X, 0, home.Y - foot.Z).Unit
		local at = foot + way * (width / 2) + Vector3.yAxis * 3.5
		small(box(Vector3.new(4, 7, 0.6), CFrame.lookAt(at, at + way), WOOD, false))
		return math.atan2(way.Z, way.X)
	end

	for i, spec in TREES do
		local height, width, houseWidth = spec[3], spec[4], spec[6]
		local x, z = spots[i].X, spots[i].Y
		local foot = Vector3.new(x, ground(x, z), z)
		into = Kit.slot(folder, "PinehollowTreeHouse", CFrame.new(foot))
		column(foot - Vector3.yAxis * 4, height + 4, width, BARK)
		local doorway = door(foot, width, V.homes[i])
		for k = 0, 3 do -- roots, clear of the door and never in anyone's way
			local a = doorway + math.rad(45 + k * 90)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local from, to = foot + out * (width * 1.3), foot + out * (width * 0.3) + Vector3.yAxis * 12
			local size = Vector3.new(width * 0.3, width * 0.3, (to - from).Magnitude)
			small(box(size, CFrame.lookAt((from + to) / 2, to), BARK, false))
		end
		local deck, radius = decks[i].at, decks[i].radius
		column(deck - Vector3.yAxis, 1, radius * 2, WOOD)
		ringRail(deck, radius, decks[i].gaps)
		local outward = Vector3.new(x - centre.X, 0, z - centre.Y).Unit
		local house = deck + outward * 2
		column(house, 11, houseWidth, WOOD)
		box(
			Vector3.new(4, 7, 1),
			CFrame.lookAt(house - outward * (houseWidth / 2) + Vector3.yAxis * 3.5, deck),
			BARK,
			false
		)
		roof(house + Vector3.yAxis * 10.5, houseWidth + 7, houseWidth * 1.5, outward * 5)
		local top = foot + Vector3.yAxis * height
		ball(top, width * 4.6, LEAF)
		ball(top + Vector3.new(width * 1.6, -width, width), width * 3, LEAF)
		ball(top + Vector3.new(-width * 1.5, -width * 0.6, -width), width * 3.2, LEAF)
		for _, side in { -1, 1 } do
			local across = outward:Cross(Vector3.yAxis) * side
			lantern(deck + across * (radius - 0.5) - Vector3.yAxis, 3 + side)
		end
	end

	into = Kit.slot(folder, "PinehollowMotherTree", CFrame.new(heart))
	column(heart - Vector3.yAxis * 4, 184, MOTHER_WIDTH, BARK)
	door(heart, MOTHER_WIDTH, V.homes[6])
	for _, c in
		{ { 0, 190, 0, 92 }, { 44, 170, 18, 66 }, { -46, 166, -10, 70 }, { 8, 160, -48, 58 }, { -6, 214, 6, 56 } }
	do
		ball(heart + Vector3.new(c[1], c[2], c[3]), c[4], LEAF)
	end
	local gallery = decks[6].at
	column(gallery - Vector3.yAxis, 1, GALLERY * 2, WOOD)
	roof(gallery + Vector3.yAxis * 46, 56, 34, Vector3.zero)
	-- The stair ends at 300 degrees, so that its high steps pass under no bridge.
	local STEPS, RADIUS, TOP = 56, 31, math.rad(300)
	local function step(i: number, radius: number): Vector3
		local a = TOP + i / STEPS * 2 * math.pi
		return heart + Vector3.new(math.cos(a) * radius, i * MOTHER_DECK / STEPS, math.sin(a) * radius)
	end
	for i = 1, STEPS do
		local at = step(i, RADIUS) - Vector3.yAxis * 0.5
		local cf = CFrame.lookAt(at, Vector3.new(heart.X, at.Y, heart.Z)) * CFrame.Angles(0, math.rad(90), 0)
		box(Vector3.new(11, 1, 4.6), cf, WOOD)
	end
	for i = 2, STEPS, 2 do
		rail(step(i - 2, RADIUS + 5.2), step(i, RADIUS + 5.2))
		if i <= STEPS - 6 then -- open at the top, where the stair steps onto the gallery
			rail(step(i - 2, RADIUS - 5.2), step(i, RADIUS - 5.2))
		end
	end
	table.insert(decks[6].gaps, Vector3.new(math.cos(TOP), 0, math.sin(TOP)))
	ringRail(gallery, GALLERY, decks[6].gaps)

	-- Sagging rope bridges between the floors.
	for _, link in LINKS do
		local a, b = decks[link[1]], decks[link[2]]
		local flat = (b.at - a.at) * Vector3.new(1, 0, 1)
		local from, to = a.at + flat.Unit * (a.radius - 0.5), b.at - flat.Unit * (b.radius - 0.5)
		local n = math.ceil((to - from).Magnitude / 6)
		local sag = (to - from).Magnitude * 0.05
		local function point(t: number): Vector3
			return from:Lerp(to, t) - Vector3.yAxis * (sag * 4 * t * (1 - t))
		end
		into = Kit.slot(folder, "PinehollowRopeBridge", CFrame.new(point(0.5)))
		local side = flat.Unit:Cross(Vector3.yAxis)
		for i = 1, n do
			local p, q = point((i - 1) / n), point(i / n)
			local cf = CFrame.lookAt((p + q) / 2, q)
			box(Vector3.new(8, 0.6, (q - p).Magnitude + 0.2), cf - Vector3.yAxis * 0.3, WOOD)
			for _, s in { -3.8, 3.8 } do
				rail(p + side * s, q + side * s)
				if i % 2 == 0 and i < n then
					small(
						box(Vector3.new(0.35, 3.4, 0.35), CFrame.new(q + side * s + Vector3.yAxis * 1.6), BARK, false)
					)
				end
			end
		end
		lantern(point(0.5) - Vector3.yAxis * 0.5, 2)
	end
	into = folder

	-- Two leaning trunks make the gate where the road from the capital comes in.
	local toRoad = Vector2.new(300, 800).Unit
	local gate = centre + toRoad * 128
	local across = Vector3.new(-toRoad.Y, 0, toRoad.X)
	local foot = Vector3.new(gate.X, ground(gate.X, gate.Y), gate.Y)
	for _, s in { -1, 1 } do
		local from, to = foot + across * (s * 15), foot + across * (s * 3) + Vector3.yAxis * 34
		box(Vector3.new(4, 4, (to - from).Magnitude + 3), CFrame.lookAt((from + to) / 2, to), BARK)
		lantern(from:Lerp(to, 0.7), 4)
	end

	Kit.furnish(V, ground, function(size, cf, grey, collide)
		return box(size, cf, Color3.fromRGB(grey, grey, grey), collide)
	end, Color3.fromRGB(104, 116, 88)) -- moss stone

	return `{count} parts, mother tree to y {math.round(base + 242)}`
end
