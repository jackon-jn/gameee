--!strict
-- Pinehollow, the elf village (docs/spec/PHASE1.md): tree houses on living trunks round one mother tree, tall pointed
-- moss roofs, rope bridges and amber lanterns, so the outline alone reads at 300 studs. Crowns are broken layers of
-- leaf pads in several greens; at night the lanterns light the paths and the ground under the trees. Parts only: each
-- *Slot model waits for its mesh. Run MapBuilder("Pinehollow"); it rebuilds Workspace.Map.Pinehollow.Grey and touches
-- nothing else.
local P = require(script.Parent.HubParts)

return function(Kit: any): string
	local V: any = Kit.shared("Villages").villagePinehollow
	local Glow: any = Kit.shared("GlowConfig")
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

	-- A finish is a look from aev_materials and the tones its pieces take in turn, so no two neighbours match.
	type Finish = { look: string, tones: { Color3 }, plain: boolean? } -- plain: no texture variant, so it stays light
	local rgb = Color3.fromRGB
	local BARK: Finish =
		{ look = "Bark", plain = true, tones = { rgb(168, 142, 108), rgb(150, 128, 98), rgb(186, 158, 118) } }
	local WOOD: Finish =
		{ look = "Wood", plain = true, tones = { rgb(202, 168, 122), rgb(186, 154, 114), rgb(214, 182, 136) } }
	local ROOF: Finish =
		{ look = "Moss", plain = true, tones = { rgb(138, 166, 82), rgb(122, 152, 74), rgb(156, 176, 86) } }
	local LEAF: Finish = {
		look = "Leaf",
		plain = true,
		tones = { rgb(148, 184, 84), rgb(172, 196, 90), rgb(126, 170, 78), rgb(212, 172, 70) },
	}
	local SHADE: Finish = { look = "LeafDark", plain = true, tones = { rgb(106, 142, 68), rgb(118, 152, 72) } }
	local STONE: Finish = { look = "HRock", plain = true, tones = { rgb(170, 178, 148), rgb(156, 164, 136) } }
	local AMBER: Finish = { look = "Glass", tones = { rgb(150, 104, 50) } } -- lantern glass by day
	local PANE: Finish = { look = "Glass", tones = { rgb(74, 62, 46) } }

	local into: Instance = folder -- the slot model being built
	local count = 0
	local rng = Random.new(415)
	local function paint(part: BasePart, finish: Finish): BasePart
		Kit.apply(part, finish.look)
		part.CanTouch = false
		if finish.plain then
			part.MaterialVariant = ""
		end
		part.Color = finish.tones[1 + (count * 5) % #finish.tones]
		count += 1
		return part
	end

	local function column(at: Vector3, height: number, width: number, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.column(into, "Piece", at, height, width, finish.look, collide), finish)
	end
	local function box(size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.part(into, "Piece", size, cf, finish.look, collide), finish)
	end
	local function small(part: BasePart)
		Kit.small(folder, part)
	end
	-- A square beam from one point to another: roots, boughs, posts.
	local function beam(from: Vector3, to: Vector3, width: number, finish: Finish): BasePart
		local size = Vector3.new(width, width, (to - from).Magnitude)
		return box(size, CFrame.lookAt((from + to) / 2, to), finish, false)
	end
	-- One mass of leaves inside a ball of this width: a dark heart, thin pads that lean out of it at different heights
	-- and round clumps of uneven size over them. `full` is for the big crowns. Only the heart and one pad cast a shadow.
	local function crown(at: Vector3, width: number, full: boolean)
		paint(Kit.ball(into, "Canopy", at - Vector3.yAxis * width * 0.06, width * 0.62, SHADE.look, false), SHADE)
		local start = rng:NextNumber(0, 6.28)
		for k, level in if full then { -0.25, -0.06, 0.17 } else { -0.2, 0.06 } do
			local across = width * rng:NextNumber(0.6, 0.74)
			local slide = CFrame.Angles(0, start + k * 2.2, 0) * CFrame.new(width * 0.13, width * level, 0)
			local tilt = CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, math.pi / 2 - rng:NextNumber(0.05, 0.3))
			local size = Vector3.new(width * rng:NextNumber(0.08, 0.12), across, across)
			local pad = box(size, CFrame.new(at) * slide * tilt, LEAF, false) :: Part
			pad.Shape = Enum.PartType.Cylinder
			pad.CastShadow = k == 2
		end
		for k = 1, if full then 3 else 2 do
			local across = width * rng:NextNumber(0.34, 0.52)
			local turn = CFrame.Angles(0, start + 1 + k * 2.4, rng:NextNumber(0, 0.9))
			local clump = CFrame.new(at) * turn * Vector3.new((width - across) / 2, 0, 0)
			paint(Kit.ball(into, "Canopy", clump, across, LEAF.look, false), LEAF).CastShadow = false
		end
	end
	-- An amber lantern on a cord; at night it glows, and with `range` it also lights what is round it.
	local function lantern(hangFrom: Vector3, drop: number, range: number?)
		small(box(Vector3.new(0.3, drop, 0.3), CFrame.new(hangFrom - Vector3.new(0, drop / 2, 0)), BARK, false))
		local at = hangFrom - Vector3.new(0, drop + 1.3, 0)
		local glass = box(Vector3.new(1.8, 2.6, 1.8), CFrame.new(at), AMBER, false)
		P.night(glass, Glow.NIGHT_LAMP)
		if range then
			Kit.light(glass, P.WARM, range, 1.4)
		end
	end
	-- A pane in a round wall with a wooden head over it, `cf` on the wall's face looking out.
	local function window(cf: CFrame, w: number, h: number)
		P.night(box(Vector3.new(w, h, 0.8), cf, PANE, false), Glow.NIGHT_WINDOW)
		box(Vector3.new(w + 1.2, 0.8, 1.6), cf * CFrame.new(0, h / 2 + 0.3, 0), BARK, false)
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
		local cf = CFrame.lookAt(at, at + way)
		box(Vector3.new(4, 7, 0.6), cf, WOOD, false)
		box(Vector3.new(5.8, 1.2, 2), cf * CFrame.new(0, 4, 0) * CFrame.Angles(0, 0, 0.06), ROOF, false)
		P.night(box(Vector3.new(1.3, 1.7, 0.3), cf * CFrame.new(0, 1.4, -0.3), PANE, false), Glow.NIGHT_WINDOW)
		return math.atan2(way.Z, way.X)
	end
	-- Ridges in the bark, each a different length, and none over the door.
	local function ridges(foot: Vector3, width: number, height: number, doorway: number, angles: { number })
		for k, angle in angles do
			local a = doorway + math.rad(angle)
			local length = height * (0.5 + k * 0.13 % 0.4)
			local at = foot + Vector3.new(math.cos(a), 0, math.sin(a)) * (width * 0.47) + Vector3.yAxis * length / 2
			local cf = CFrame.lookAt(at, Vector3.new(foot.X, at.Y, foot.Z))
			box(Vector3.new(width * (0.2 + k % 2 * 0.08), length, width * 0.16), cf, BARK, false)
		end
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
			small(beam(from, to, width * 0.3, BARK))
		end
		ridges(foot, width, height, doorway, { 78, 170, 262 })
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
		for k, angle in { 52, -44 - i * 4, 138 + i * 3 } do
			local way = CFrame.Angles(0, math.rad(angle), 0) * -outward
			local at = house + way * (houseWidth / 2 - 0.1) + Vector3.yAxis * (5.6 + k * 0.5)
			window(CFrame.lookAt(at, at + way), 3.4 - k * 0.3, 3.6)
		end
		for k, angle in { 14, -96 } do -- lamps under the eaves
			local way = CFrame.Angles(0, math.rad(angle), 0) * -outward
			lantern(house + way * (houseWidth / 2 + 1.6) + Vector3.yAxis * 11, 1.4 + k * 0.5)
		end
		roof(house + Vector3.yAxis * 10.5, houseWidth + 7, houseWidth * 1.5, outward * 5)
		local top = foot + Vector3.yAxis * height
		local fork = top - Vector3.yAxis * width * 2.4
		local left, right = Vector3.new(width * 1.6, -width, width), Vector3.new(-width * 1.5, -width * 0.6, -width)
		crown(top, width * 4.6, true)
		crown(top + left, width * 3, false)
		crown(top + right, width * 3.2, false)
		beam(fork, top + left, width * 0.36, BARK)
		beam(fork + Vector3.yAxis * width * 0.5, top + right, width * 0.42, BARK)
		for _, side in { -1, 1 } do
			local across = outward:Cross(Vector3.yAxis) * side
			lantern(deck + across * (radius - 0.5) - Vector3.yAxis, 3 + side)
		end
	end

	into = Kit.slot(folder, "PinehollowMotherTree", CFrame.new(heart))
	column(heart - Vector3.yAxis * 4, 184, MOTHER_WIDTH, BARK)
	local doorway = door(heart, MOTHER_WIDTH, V.homes[6])
	ridges(heart, MOTHER_WIDTH, 176, doorway, { 34, 83, 141, 188, 247, 316 })
	for k, angle in { 52, 112, 170, 236, 301 } do -- roots, inside the stair
		local a = doorway + math.rad(angle)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		beam(heart + out * (21 + k % 3) - Vector3.yAxis, heart + out * 8 + Vector3.yAxis * (15 + k % 2 * 5), 5, BARK)
	end
	for k, c in
		{ { 0, 190, 0, 92 }, { 44, 170, 18, 66 }, { -46, 166, -10, 70 }, { 8, 160, -48, 58 }, { -6, 214, 6, 56 } }
	do
		local at = heart + Vector3.new(c[1], c[2], c[3])
		crown(at, c[4], true)
		if k > 1 and k < 5 then
			beam(heart + Vector3.yAxis * (118 + k * 5), at, 8 - k * 0.8, BARK)
		end
	end
	for k = 1, 7 do -- windows winding up the mother trunk
		local a = k * 2.4
		local way = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = heart + way * (MOTHER_WIDTH / 2 + 0.2) + Vector3.yAxis * (44 + k * 11)
		window(CFrame.lookAt(at, at + way), 3.2, 4.2)
	end
	local gallery = decks[6].at
	for k = 1, 8 do
		local a = k / 8 * 2 * math.pi + 0.2
		lantern(gallery + Vector3.new(math.cos(a), 0, math.sin(a)) * (GALLERY + 0.6), 1.5 + k % 3)
	end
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
		lantern(point(0.24) + side * 4.1 + Vector3.yAxis * 1.6, 1.8)
		lantern(point(0.79) - side * 4.1 + Vector3.yAxis * 1.6, 2.6)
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
		lantern(from:Lerp(to, 0.7), 7 + s * 1.5, 40)
	end

	-- Crooked posts along the paths: low amber lanterns that light the ground from the gate to every door.
	for k, spot in
		{
			{ 55, 91 },
			{ 22, 72 },
			{ 50, 8 },
			{ -36, 42 },
			{ -36, -15 },
			{ 27, -50 },
			{ 17, -96 },
			{ 9, 12 },
			{ -12, -36 },
		}
	do
		local x, z = centre.X + spot[1], centre.Y + spot[2]
		local at = Vector3.new(x, ground(x, z), z)
		local lean = CFrame.Angles(0, k * 2.3, 0)
		local bend, tip = at + lean * Vector3.new(0.9, 8.2, 0), at + lean * Vector3.new(3.4, 9.6 + k % 3 * 0.5, 0)
		small(beam(at - Vector3.yAxis, bend, 0.8, BARK))
		small(beam(bend - Vector3.yAxis * 0.2, tip, 0.6, BARK))
		small(box(Vector3.new(2, 1.2, 1.7), CFrame.new(at) * lean, STONE, false))
		lantern(tip, 0.8 + k % 2 * 0.5, if k == 1 or k == 3 or k == 5 or k == 8 then 44 else nil)
	end

	-- Kit.furnish names its pieces by a grey: 150 paving, 128 stall counters (solid) and benches, 90 posts, 205 the board
	Kit.furnish(V, ground, function(size, cf, grey, collide)
		if grey == 128 and collide then
			-- a moss roof on two boughs over the counter, bowls on it; the keeper stands behind at +Z
			for _, s in { -1, 1 } do
				small(beam(cf * Vector3.new(s * 4, -1.5, 1.6), cf * Vector3.new(s * 3.2, 6, 1.4 - s * 0.3), 0.6, BARK))
			end
			local cover = CFrame.Angles(0.14, 0, math.pi / 2 + 0.05)
			local leaf = box(Vector3.new(0.9, 9.5, 9.5), cf * CFrame.new(0, 6.3, 1.6) * cover, ROOF, false) :: Part
			leaf.Shape = Enum.PartType.Cylinder
			for k, x in { -2.2, 0.3, 2.3 } do
				local bowl = CFrame.new(x, 1.9, (k - 2) * 0.35) * CFrame.Angles(0, k, 0)
				small(box(Vector3.new(1.5, 0.8, 1.3), cf * bowl, if k == 2 then BARK else ROOF, false))
			end
		end
		local finish = if grey == 90 then BARK elseif grey == 150 then STONE else WOOD
		return box(size, cf, finish, collide)
	end, rgb(112, 122, 94)) -- moss stone

	return `{count} parts, mother tree to y {math.round(base + 242)}`
end
