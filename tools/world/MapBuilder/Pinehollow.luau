--!strict
-- Grey model of Pinehollow, the elf village (docs/spec/PHASE1.md): tree houses on living trunks round one mother tree,
-- tall pointed moss roofs, hanging lanterns and rope bridges, so the outline alone reads at 300 studs. Parts only, for
-- the review gate. Run MapBuilder("Pinehollow"); it rebuilds Workspace.Map.Pinehollow.Grey and touches nothing else.
return function(Kit: any): string
	local W = Kit.shared("WorldLayout")
	local centre: Vector2 = W.POI.villagePinehollow
	local folder = Kit.folder(Kit.area("Pinehollow", "jackon-jn"), "Grey")
	Kit.clear(folder)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -900, 0), params)
		return if hit then hit.Position.Y else 0
	end
	local base = ground(centre.X, centre.Y)

	local count = 0
	local function paint(part: BasePart, color: Color3): BasePart
		part.Material = Enum.Material.SmoothPlastic
		part.MaterialVariant = ""
		part.Color = color
		count += 1
		return part
	end
	local BARK, WOOD = Color3.fromRGB(92, 88, 84), Color3.fromRGB(128, 122, 114)
	local ROOF, LEAF = Color3.fromRGB(150, 150, 150), Color3.fromRGB(172, 176, 170)
	local AMBER = Color3.fromRGB(226, 160, 60) -- the one colour: lanterns, so their rhythm can be judged

	local function column(at: Vector3, height: number, width: number, color: Color3, collide: boolean?): BasePart
		return paint(Kit.column(folder, "Piece", at, height, width, "HStone", collide), color)
	end
	local function box(size: Vector3, cf: CFrame, color: Color3, collide: boolean?): BasePart
		return paint(Kit.part(folder, "Piece", size, cf, "HStone", collide), color)
	end
	local function ball(at: Vector3, width: number, color: Color3)
		paint(Kit.ball(folder, "Canopy", at, width, "HStone", false), color)
	end
	local function lantern(hangFrom: Vector3, drop: number)
		box(Vector3.new(0.3, drop, 0.3), CFrame.new(hangFrom - Vector3.new(0, drop / 2, 0)), BARK, false)
		local glass =
			box(Vector3.new(1.8, 2.6, 1.8), CFrame.new(hangFrom - Vector3.new(0, drop + 1.3, 0)), AMBER, false)
		glass.Material = Enum.Material.Neon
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
		{ 82, 66, 112, 12, 38, 19 },
		{ 150, 84, 86, 9, 33, 15 },
		{ 214, 72, 104, 11, 42, 18 },
		{ 300, 90, 96, 10, 36, 16 },
	}
	local decks: { { at: Vector3, radius: number } } = {}

	local function tree(x: number, z: number, height: number, width: number, deckUp: number, houseWidth: number)
		local foot = Vector3.new(x, ground(x, z), z)
		column(foot - Vector3.yAxis * 4, height + 4, width, BARK)
		for i = 0, 3 do -- roots
			local a = math.rad(i * 90 + 30)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local from, to = foot + out * (width * 1.3), foot + out * (width * 0.3) + Vector3.yAxis * 12
			box(Vector3.new(width * 0.3, width * 0.3, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), BARK)
		end
		local deck = Vector3.new(x, base + deckUp, z)
		local radius = houseWidth / 2 + 5
		column(deck - Vector3.yAxis, 1, radius * 2, WOOD)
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
		table.insert(decks, { at = deck, radius = radius })
	end

	for _, spec in TREES do
		local a = math.rad(spec[1])
		tree(centre.X + math.cos(a) * spec[2], centre.Y + math.sin(a) * spec[2], spec[3], spec[4], spec[5], spec[6])
	end

	-- The mother tree: twice the height of the rest, with a wide gallery and a spiral stair to it.
	local MOTHER_DECK, MOTHER_WIDTH = 34, 24
	local heart = Vector3.new(centre.X, base, centre.Y)
	column(heart - Vector3.yAxis * 4, 184, MOTHER_WIDTH, BARK)
	for _, c in
		{ { 0, 190, 0, 92 }, { 44, 170, 18, 66 }, { -46, 166, -10, 70 }, { 8, 160, -48, 58 }, { -6, 214, 6, 56 } }
	do
		ball(heart + Vector3.new(c[1], c[2], c[3]), c[4], LEAF)
	end
	local gallery = heart + Vector3.yAxis * MOTHER_DECK
	column(gallery - Vector3.yAxis, 1, 52, WOOD)
	roof(gallery + Vector3.yAxis * 46, 56, 34, Vector3.zero)
	local STEPS, RADIUS = 56, 31
	for i = 1, STEPS do
		local a = math.rad(i * 360 / STEPS)
		local at = heart + Vector3.new(math.cos(a) * RADIUS, i * MOTHER_DECK / STEPS - 0.5, math.sin(a) * RADIUS)
		box(
			Vector3.new(11, 1, 4.6),
			CFrame.lookAt(at, Vector3.new(heart.X, at.Y, heart.Z)) * CFrame.Angles(0, math.rad(90), 0),
			WOOD
		)
	end
	table.insert(decks, { at = gallery, radius = 26 })

	-- Sagging rope bridges from each house deck to the next, and from two of them to the mother tree.
	local function bridge(a: { at: Vector3, radius: number }, b: { at: Vector3, radius: number })
		local flat = (b.at - a.at) * Vector3.new(1, 0, 1)
		local from, to = a.at + flat.Unit * (a.radius - 0.5), b.at - flat.Unit * (b.radius - 0.5)
		local n = math.ceil((to - from).Magnitude / 3)
		local sag = (to - from).Magnitude * 0.05
		local function point(t: number): Vector3
			return from:Lerp(to, t) - Vector3.yAxis * (sag * 4 * t * (1 - t))
		end
		local side = flat.Unit:Cross(Vector3.yAxis)
		for i = 1, n do
			local p, q = point((i - 1) / n), point(i / n)
			local cf = CFrame.lookAt((p + q) / 2, q)
			local length = (q - p).Magnitude + 0.2
			box(Vector3.new(6, 0.6, length), cf - Vector3.yAxis * 0.3, WOOD)
			for _, s in { -3, 3 } do
				box(Vector3.new(0.35, 0.35, length), cf + side * s + Vector3.yAxis * 3.2, BARK, false)
				if i % 3 == 0 then
					box(Vector3.new(0.35, 3.4, 0.35), CFrame.new(q + side * s + Vector3.yAxis * 1.6), BARK, false)
				end
			end
		end
		lantern(point(0.5) - Vector3.yAxis * 0.5, 2)
	end
	for i = 1, #TREES - 1 do
		bridge(decks[i], decks[i + 1])
	end
	bridge(decks[1], decks[#decks])
	bridge(decks[4], decks[#decks])

	-- Two leaning trunks make the gate where the road from the capital comes in.
	local toRoad = Vector2.new(300, 800).Unit
	local gate = centre + toRoad * 128
	local across = Vector3.new(-toRoad.Y, 0, toRoad.X)
	local foot = Vector3.new(gate.X, ground(gate.X, gate.Y), gate.Y)
	for _, s in { -1, 1 } do
		local from, to = foot + across * (s * 13), foot + across * (s * 2) + Vector3.yAxis * 34
		box(Vector3.new(4, 4, (to - from).Magnitude + 3), CFrame.lookAt((from + to) / 2, to), BARK)
		lantern(from:Lerp(to, 0.7), 4)
	end

	return `{count} parts, mother tree to y {math.round(base + 242)}`
end
