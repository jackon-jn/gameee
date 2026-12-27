--!strict
-- Pinehollow, the elf village (docs/spec/PHASE1.md): homes in and round living trunks at three heights (huts between
-- the roots, houses on decks, nests on the boughs) under three kinds of roof (a cone of leaf shingles, a ridge swept up
-- at both ends, a cap with moss hanging from it), rope bridges and seed lanterns round one mother tree, so the outline
-- alone reads at 300 studs. The pointed leaf comes back in every door, window and roof. Crowns are broken layers of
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
	local LEAFROOF: Finish = { look = "Moss", plain = true, tones = { rgb(172, 188, 92), rgb(158, 178, 88) } }
	local SHADE: Finish = { look = "LeafDark", plain = true, tones = { rgb(106, 142, 68), rgb(118, 152, 72) } }
	local STONE: Finish = { look = "HRock", plain = true, tones = { rgb(170, 178, 148), rgb(156, 164, 136) } }
	local AMBER: Finish = { look = "Glass", tones = { rgb(150, 104, 50) } } -- lantern glass by day
	local PANE: Finish = { look = "Glass", tones = { rgb(74, 62, 46) } }
	local ROPE: Finish = { look = "Wood", plain = true, tones = { rgb(208, 184, 128), rgb(192, 168, 116) } }
	-- drying herbs: sage, straw, mallow
	local HERB: Finish =
		{ look = "Leaf", plain = true, tones = { rgb(150, 170, 110), rgb(214, 180, 92), rgb(170, 128, 140) } }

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
		Kit.stone(part)
		count += 1
		return part
	end

	local function column(
		name: string,
		at: Vector3,
		height: number,
		width: number,
		finish: Finish,
		collide: boolean?
	): BasePart
		return paint(Kit.column(into, name, at, height, width, finish.look, collide), finish)
	end
	local function box(name: string, size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.part(into, name, size, cf, finish.look, collide), finish)
	end
	local function small(part: BasePart)
		Kit.small(folder, part)
	end
	-- Trim and props: no collision, no shadow, hidden from far away.
	local function trim(name: string, size: Vector3, cf: CFrame, finish: Finish)
		small(box(name, size, cf, finish, false))
	end
	-- A flat board from one point of a frame to another: the sides of a roof.
	local function panel(
		frame: CFrame,
		name: string,
		from: Vector3,
		to: Vector3,
		width: number,
		thick: number,
		finish: Finish
	): BasePart
		local size = Vector3.new(width, thick, (to - from).Magnitude)
		return box(name, size, frame * CFrame.lookAt((from + to) / 2, to), finish, false)
	end
	-- A square beam from one point to another: roots, boughs, posts.
	local function beam(name: string, from: Vector3, to: Vector3, width: number, finish: Finish): BasePart
		return panel(CFrame.identity, name, from, to, width, width, finish)
	end
	-- The village's one shape, a leaf's tip: two slopes that meet in a point, `cf` the middle of their foot.
	local function leafTip(cf: CFrame, name: string, w: number, h: number, thick: number, finish: Finish)
		for _, s in { -1, 1 } do
			local at = cf * CFrame.new(s * w / 4, h / 2, 0) * CFrame.Angles(0, -s * math.pi / 2, 0)
			paint(Kit.wedge(into, name, Vector3.new(thick, h, w / 2), at, finish.look, false), finish).CastShadow =
				false
		end
	end
	-- One mass of leaves of this width: flat layers that slide past each other round the trunk's head. Each layer is a ring
	-- of big leaves that droop from its middle, no two of one length, so the rim is broken and the outline is all points.
	-- `full` is for the big crowns. Only the middle layer casts a shadow.
	local function crown(at: Vector3, width: number, full: boolean)
		local start = rng:NextNumber(0, 6.28)
		local heart = Vector3.new(width * 0.24, width * 0.5, width * 0.24) -- holds the layers together and shuts out the sky
		box("Canopy", heart, CFrame.new(at) * CFrame.Angles(0, start, 0), SHADE, false)
		-- each layer: height of its middle and reach of its longest leaf, as parts of the width
		for k, o in
			if full then { { -0.2, 0.44 }, { 0.02, 0.5 }, { 0.22, 0.33 } } else { { -0.1, 0.5 }, { 0.14, 0.36 } }
		do
			local way = CFrame.Angles(0, start + k * 2.2, 0)
			local middle = CFrame.new(at) * way * CFrame.new(width * 0.06, width * o[1], 0) * CFrame.Angles(0, 0, 0.1)
			local n = if k == 1 or full then 7 else 5
			for i = 1, n do
				local reach = width * o[2] * (0.8 + i * 3 % n / n * 0.24)
				local side = reach * rng:NextNumber(0.72, 0.84) -- a square on its corner: the corner is the leaf's tip
				local droop = CFrame.Angles(0, i / n * 2 * math.pi, 0) * CFrame.Angles(0, 0, -rng:NextNumber(0.16, 0.4))
				local leaf = middle * droop * CFrame.new(reach - side * 0.7, 0, 0) * CFrame.Angles(0, math.pi / 4, 0)
				local look = if i % 3 == 0 then SHADE else LEAF
				box("Canopy", Vector3.new(side, width * 0.045, side), leaf, look, false).CastShadow = k == 2
			end
		end
	end
	-- An amber seed lantern under a leaf, on a cord; at night it glows, and with `range` it lights what is round it.
	local function lantern(hangFrom: Vector3, drop: number, range: number?)
		trim("Cord", Vector3.new(0.3, drop, 0.3), CFrame.new(hangFrom - Vector3.new(0, drop / 2, 0)), BARK)
		local at = CFrame.new(hangFrom - Vector3.new(0, drop + 1.4, 0)) * CFrame.Angles(0, drop * 3, 0)
		local glass = box("SeedLantern", Vector3.new(1.6, 2.2, 1.6), at, AMBER, false)
		P.night(glass, Glow.NIGHT_LAMP)
		trim("LanternFoot", Vector3.new(2, 0.4, 2), at * CFrame.new(0, -1.2, 0), BARK) -- a seed's husk and its point
		trim("LanternFoot", Vector3.one * 0.9, at * CFrame.new(0, -1.5, 0) * CFrame.Angles(0.8, 0, 0.6), BARK)
		trim("LanternLeaf", Vector3.new(2.7, 0.6, 2), at * CFrame.new(0.2, 1.3, 0) * CFrame.Angles(0, 0.5, 0.16), ROOF)
		if range then
			Kit.light(glass, P.WARM, range, 1.4)
		end
	end
	-- A leaf-shaped window, `cf` on the wall's face looking out.
	local function window(cf: CFrame, w: number, h: number)
		P.night(box("Window", Vector3.new(w, h, 0.8), cf, PANE, false), Glow.NIGHT_WINDOW)
		leafTip(cf * CFrame.new(0, h / 2 - 0.2, -0.1), "WindowLeaf", w + 1.4, w * 0.7, 1.4, BARK)
		trim("WindowSill", Vector3.new(w + 0.8, 0.5, 1.6), cf * CFrame.new(0, -h / 2 - 0.2, 0), BARK)
	end
	-- Bundles hung up to dry in a row from `from` to `to`.
	local function herbs(from: Vector3, to: Vector3, many: number)
		for k = 1, many do
			local at = from:Lerp(to, (k - 0.5) / many)
			local long = 1.5 + k * 7 % 4 * 0.35
			local turn = CFrame.Angles(0, k * 1.3, 0.06)
			trim("DryingHerbs", Vector3.new(0.9, long, 0.7), CFrame.new(at - Vector3.yAxis * long / 2) * turn, HERB)
		end
	end
	-- A hanging basket with leaves over its rim.
	local function basket(hangFrom: Vector3, drop: number)
		trim("Cord", Vector3.new(0.25, drop, 0.25), CFrame.new(hangFrom - Vector3.yAxis * drop / 2), ROPE)
		local at = CFrame.new(hangFrom - Vector3.yAxis * (drop + 0.7)) * CFrame.Angles(0, drop * 2, 0)
		trim("HangingBasket", Vector3.new(2, 1.4, 2), at, WOOD)
		trim(
			"BasketLeaves",
			Vector3.new(2.8, 0.8, 2.5),
			at * CFrame.new(0.1, 0.8, 0) * CFrame.Angles(0.12, 0.6, 0),
			LEAF
		)
	end
	-- What stops a player at a rail or rope: an unseen board from the floor up to the bar at `cf`. A thin solid bar alone
	-- does not hold: a character now and then climbs it like a ladder and falls off the other side. It stops shots too:
	-- `CanQuery` changes nothing on a part that collides.
	local function guard(cf: CFrame, long: number)
		local board =
			Kit.part(into, "RailGuard", Vector3.new(0.35, 3.2, long), cf * CFrame.new(0, -1.4, 0), ROPE.look, true)
		board.Transparency = 1
		board.CastShadow = false
	end
	-- A hand rail: a thin round of wood on twigs that fork up from the floor. `a` and `b` are on the floor it guards.
	local function rail(a: Vector3, b: Vector3)
		local lift, long = Vector3.yAxis * 3, (b - a).Magnitude + 0.3
		local cf = CFrame.lookAt((a + b) / 2 + lift, b + lift)
		small(box("Rail", Vector3.new(0.35, 0.35, long), cf, BARK, false))
		guard(cf, long)
		for _, t in { 0.24, 0.76 } do
			small(beam("RailTwig", a:Lerp(b, 0.5), a:Lerp(b, t) + lift, 0.28, ROPE))
		end
	end
	-- Rails round a round floor, from the edge of one way off it to the edge of the next. `gaps` are the flat directions
	-- of the bridges (8 wide) and the stair; each leaves an opening of 8.8 studs.
	local function ringRail(at: Vector3, radius: number, gaps: { Vector3 })
		local ring = radius - 0.3
		local half = math.asin(4.4 / ring)
		local ways = {}
		for i, gap in gaps do
			ways[i] = math.atan2(gap.Z, gap.X)
		end
		table.sort(ways)
		for i, way in ways do
			local from, to = way + half, (ways[i + 1] or ways[1] + 2 * math.pi) - half
			local n = math.ceil((to - from) * ring / 7)
			local function point(k: number): Vector3
				local a = from + (to - from) * k / n
				return at + Vector3.new(math.cos(a), 0, math.sin(a)) * ring
			end
			for k = 1, n do
				rail(point(k - 1), point(k))
			end
		end
	end
	-- Three kinds of roof. Every `frame` is the middle of the wall's top, front at -Z.
	-- LeafCone: three rings of leaf shingles, flat at the eave and steep at the tip, which leans back.
	local function leafCone(frame: CFrame, across: number, high: number)
		local r, lean, n = across / 2, high * 0.14, 8
		-- foot and head of each ring: radius and height, as parts of the whole
		for ring, o in { { 1, -0.03, 0.62, 0.2 }, { 0.76, 0.14, 0.34, 0.56 }, { 0.44, 0.47, 0.02, 1 } } do
			for k = 1, n do
				local a = (k + ring * 0.5) / n * 2 * math.pi
				local way = Vector3.new(math.cos(a), 0, math.sin(a))
				local from = way * (r * o[1]) + Vector3.new(0, high * o[2] - k % 2 * 0.5, lean * o[2] ^ 2)
				local to = way * (r * o[3]) + Vector3.new(0, high * o[4], lean * o[4] ^ 2)
				local width = math.tan(math.pi / n) * r * (o[1] + o[3]) * 1.12
				panel(frame, "LeafShingle", from, to, width, 0.7, if ring == 2 then LEAFROOF else ROOF).CastShadow = ring
					== 1
			end
		end
		-- a dark heart, so no daylight shows between the shingles
		box("RoofHeart", Vector3.new(r, high * 0.2, r), frame * CFrame.new(0, high * 0.1, 0), SHADE, false)
		box("RoofHeart", Vector3.new(r * 0.6, high * 0.4, r * 0.6), frame * CFrame.new(0, high * 0.32, 0), SHADE, false)
		trim(
			"RoofTip",
			Vector3.new(0.7, 3.4, 0.7),
			frame * CFrame.new(0, high + 0.9, lean) * CFrame.Angles(0.2, 0, 0),
			BARK
		)
	end
	-- Swept: a long roof whose two halves climb to the ends and run out in horns, so the ridge is never straight.
	local function swept(frame: CFrame, w: number, d: number, high: number)
		leafTip(frame, "RoofGable", w - 0.4, high * 0.84, d - 0.4, WOOD)
		for _, e in { -1, 1 } do
			local half = frame * CFrame.Angles(-e * 0.13, 0, 0)
			local long = d / 2 + 3.2
			for _, s in { -1, 1 } do
				for k, o in { { w / 2 + 3, -1.6, w * 0.27, high * 0.42 }, { w * 0.31, high * 0.35, 0, high } } do
					local from, to =
						Vector3.new(s * o[1], o[2], e * long / 2), Vector3.new(s * o[3], o[4], e * long / 2)
					panel(half, "SweptRoof", from, to, long + 0.4 + k * 0.4, 0.9, if k == 1 then ROOF else LEAFROOF)
				end
			end
			local top, tail = Vector3.new(0, high + 0.4, -e * 0.4), Vector3.new(0, high + 0.6, e * (long + 0.6))
			panel(half, "SweptRidge", top, tail, 1.4, 1.2, BARK).CastShadow = false
			local horn = tail + Vector3.new(0, 3.2, e * 2.6)
			panel(half, "RidgeHorn", tail - Vector3.new(0, 0.3, 0), horn, 0.9, 0.9, BARK).CastShadow = false
		end
	end
	-- HangingMoss: a soft cap, with moss that hangs from its rim all round but over the door.
	local function mossCap(frame: CFrame, across: number, high: number)
		for k, o in { { 1, 0.28 }, { 0.76, 0.4 }, { 0.44, 0.5 } } do
			local at = Vector3.new(0, high * ({ 0, 0.3, 0.66 })[k], (k - 1) * 0.8)
			local tilt = CFrame.Angles((k - 1) * 0.09, 0, math.pi / 2 + 0.05)
			local size = Vector3.new(high * o[2], across * o[1], across * o[1])
			local cap = box("MossCap", size, frame * CFrame.new(at) * tilt, if k == 2 then LEAFROOF else ROOF, false);
			(cap :: Part).Shape = Enum.PartType.Cylinder
		end
		for k = 1, 13 do
			local a = (k + 0.5) / 14 * 2 * math.pi - math.pi / 2 -- from one side of the door round to the other
			local long = high * (0.25 + k * 5 % 7 * 0.06) -- a low roof has short moss: it never trails on the ground
			local at = Vector3.new(math.cos(a), 0, math.sin(a)) * (across / 2 - 0.5) - Vector3.yAxis * long / 2
			local strand = Vector3.new(1.8 + k % 3 * 0.6, long, 0.6)
			local cf = frame * CFrame.new(at) * CFrame.Angles(0, -a - math.pi / 2, 0)
			box("HangingMoss", strand, cf, if k % 3 == 0 then LEAFROOF else SHADE, false).CastShadow = false
		end
	end
	local ROOFS: { [string]: (CFrame, number, number, number) -> () } = {
		LeafCone = function(frame, w, _, high)
			leafCone(frame, w + 8, high)
		end,
		Swept = swept,
		HangingMoss = function(frame, w, _, high)
			mossCap(frame, w + 8, high)
		end,
	}

	-- A house: `frame` on its floor, front at -Z. Round without a depth, or square with one.
	type House = { roof: string, w: number, d: number?, h: number, high: number }
	local function house(frame: CFrame, o: House)
		local w, h = o.w, o.h
		local d = o.d or w
		if o.d then
			box("Walls", Vector3.new(w, h, d), frame * CFrame.new(0, h / 2, 0), WOOD)
			box("WallFoot", Vector3.new(w + 0.8, 1.8, d + 0.8), frame * CFrame.new(0, 0.9, 0), BARK, false)
			for _, x in { -1, 1 } do
				for _, z in { -1, 1 } do
					local at = frame * CFrame.new(x * (w / 2 - 0.2), h / 2, z * (d / 2 - 0.2))
					trim("CornerPost", Vector3.new(1.3, h, 1.3), at * CFrame.Angles(0, 0, x * 0.03), BARK)
				end
			end
		else
			column("Walls", frame.Position, h, w, WOOD)
			column("WallFoot", frame.Position, 1.8, w + 0.9, BARK, false)
		end
		-- the door: planks under a pointed leaf
		local face = frame * CFrame.new(0, 0, -d / 2)
		local tall = math.min(7, h - 1.4)
		box("HouseDoor", Vector3.new(tall * 0.57, tall, 1), face * CFrame.new(0, tall / 2, 0), BARK, false)
		leafTip(face * CFrame.new(0, tall - 0.3, -0.5), "DoorLeaf", tall * 0.95, 2.4, 2, ROOF)
		-- a window on each side and one behind, none at the same height
		for k, angle in { -98, 74, 172 } do
			local a = math.rad(if o.d then ({ -90, 90, 180 })[k] else angle)
			local reach = if o.d and k < 3 then w / 2 else d / 2
			local at = CFrame.Angles(0, a, 0) * CFrame.new(0, h * 0.42 + k * 0.4, -reach + 0.1)
			window(frame * at, math.min(3.4, w * 0.22) - k * 0.2, math.min(3.6, h * 0.36))
		end
		ROOFS[o.roof](frame * CFrame.new(0, h - 0.4, 0), w, d, o.high)
	end

	-- Trunks: angle (deg), distance, trunk height, trunk width, deck height, deck radius
	local TREES = {
		{ 20, 78, 92, 10, 30, 13.5 },
		{ 92, 66, 112, 12, 38, 14.5 },
		{ 150, 84, 86, 9, 33, 12.5 },
		{ 214, 72, 104, 11, 42, 14 },
		{ 300, 90, 96, 10, 36, 13 },
	}
	-- The house on each deck. No two that stand side by side share a plan, a height or a roof.
	local HOUSES: { House } = {
		{ roof = "Swept", w = 17, d = 15, h = 10, high = 13 },
		{ roof = "LeafCone", w = 19, h = 13, high = 27 },
		{ roof = "HangingMoss", w = 13, h = 8.5, high = 8 },
		{ roof = "Swept", w = 14, d = 19, h = 12, high = 17 },
		{ roof = "HangingMoss", w = 16, h = 10, high = 10 },
	}
	-- Smaller homes on the same trees: huts between the roots ({angle from the door, distance}) ...
	local HUTS: { [number]: { angle: number, off: number, house: House } } = {
		[1] = { angle = 118, off = 11, house = { roof = "HangingMoss", w = 9, h = 7, high = 5 } },
		[3] = { angle = -112, off = 10, house = { roof = "LeafCone", w = 8, h = 6.5, high = 13 } },
	}
	-- ... and nests on a bough over the deck ({side, height})
	local NESTS: { [number]: { side: number, y: number, house: House } } = {
		[2] = { side = -1, y = 58, house = { roof = "Swept", w = 7.5, d = 8.5, h = 7, high = 7 } },
		[5] = { side = 1, y = 53, house = { roof = "LeafCone", w = 8, h = 7, high = 12 } },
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
		decks[i] = { at = deck, radius = spec[6], gaps = {} }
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
		box("Door", Vector3.new(4, 7, 0.6), cf, WOOD, false)
		leafTip(cf * CFrame.new(0, 3.2, -0.4), "DoorLeaf", 7, 2.8, 2.2, ROOF)
		for _, s in { -1, 1 } do
			trim(
				"DoorPost",
				Vector3.new(0.9, 7.4, 1.2),
				cf * CFrame.new(s * 2.4, 0, -0.2) * CFrame.Angles(0, 0, s * 0.03),
				BARK
			)
		end
		P.night(
			box("DoorPane", Vector3.new(1.3, 1.7, 0.3), cf * CFrame.new(0, 1.4, -0.3), PANE, false),
			Glow.NIGHT_WINDOW
		)
		return math.atan2(way.Z, way.X)
	end
	-- Ridges in the bark, each a different length, and none over the door.
	local function ridges(foot: Vector3, width: number, height: number, doorway: number, angles: { number })
		for k, angle in angles do
			local a = doorway + math.rad(angle)
			local length = height * (0.5 + k * 0.13 % 0.4)
			local at = foot + Vector3.new(math.cos(a), 0, math.sin(a)) * (width * 0.47) + Vector3.yAxis * length / 2
			local cf = CFrame.lookAt(at, Vector3.new(foot.X, at.Y, foot.Z))
			box("BarkRidge", Vector3.new(width * (0.2 + k % 2 * 0.08), length, width * 0.16), cf, BARK, false)
		end
	end

	for i, spec in TREES do
		local height, width = spec[3], spec[4]
		local x, z = spots[i].X, spots[i].Y
		local foot = Vector3.new(x, ground(x, z), z)
		into = Kit.slot(folder, "PinehollowTreeHouse", CFrame.new(foot))
		into:SetAttribute("Roof", HOUSES[i].roof)
		column("Trunk", foot - Vector3.yAxis * 4, height + 4, width, BARK)
		local doorway = door(foot, width, V.homes[i])
		for k = 0, 3 do -- roots, clear of the door and never in anyone's way
			local a = doorway + math.rad(45 + k * 90)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local knee = foot + out * (width * 0.88) + Vector3.yAxis * (3 + k % 2)
			small(beam("Root", foot + out * (width * 1.3) - Vector3.yAxis, knee, width * 0.24, BARK))
			small(
				beam("Root", knee - Vector3.yAxis, foot + out * (width * 0.3) + Vector3.yAxis * 13, width * 0.32, BARK)
			)
		end
		ridges(foot, width, height, doorway, { 78, 170, 262 })
		local deck, radius = decks[i].at, decks[i].radius
		column("Deck", deck - Vector3.yAxis, 1, radius * 2, WOOD)
		ringRail(deck, radius, decks[i].gaps)
		local outward = Vector3.new(x - centre.X, 0, z - centre.Y).Unit
		local across = outward:Cross(Vector3.yAxis)
		local front = CFrame.lookAt(deck + outward * 2, deck)
		house(front, HOUSES[i])
		for _, s in { -1, 1 } do -- lamps under the eaves, on both sides of the door
			local d = HOUSES[i].d or HOUSES[i].w * 0.8
			lantern(front * Vector3.new(s * 4.2, HOUSES[i].h - 0.6, -d / 2 - 1.4), 1.2 + s * 0.3)
		end
		local hut, nest = HUTS[i], NESTS[i]
		if hut then
			local a = doorway + math.rad(hut.angle)
			local way = Vector3.new(math.cos(a), 0, math.sin(a))
			local at = foot + way * hut.off
			at = Vector3.new(at.X, ground(at.X, at.Z) - 0.4, at.Z)
			house(CFrame.lookAt(at, at + way), hut.house)
		end
		if nest then
			local at = foot + across * (nest.side * 15) + Vector3.yAxis * nest.y
			local cf = CFrame.lookAt(at, at - outward)
			box("NestFloor", Vector3.new(13.5, 1, 12), cf * CFrame.new(nest.side * 1.25, -0.5, -1), WOOD, false)
			beam("NestBough", foot + Vector3.yAxis * (nest.y - 14), at - Vector3.yAxis * 1.5, 3, BARK)
			house(cf, nest.house)
			-- its ladder is rolled up at the floor's front edge: nobody can climb here, so nothing may look like a way up
			local edge = cf * CFrame.new(-nest.side * 2.5, 0, -7.1)
			for _, s in { -1, 1 } do
				trim("VineLadder", Vector3.new(0.35, 2.4, 0.35), edge * CFrame.new(s, -1.1, 0), ROPE)
			end
			trim("VineRung", Vector3.new(2.6, 0.35, 0.5), edge * CFrame.new(0, -1.5, 0), WOOD)
			for k, finish in { WOOD, ROPE } do
				local roll = edge * CFrame.new(0, -2.7, 0) * CFrame.Angles(k * math.pi / 4, 0, 0)
				trim("VineRoll", Vector3.new(2.9 - k * 0.3, 1.1, 1.1), roll, finish)
			end
		end
		local top = foot + Vector3.yAxis * height
		local fork = top - Vector3.yAxis * width * 2.4
		local left, right = Vector3.new(width * 1.6, -width, width), Vector3.new(-width * 1.5, -width * 0.6, -width)
		crown(top, width * 4.6, true)
		crown(top + left, width * 3, false)
		crown(top + right, width * 3.2, false)
		beam("Bough", fork, top + left, width * 0.36, BARK)
		beam("Bough", fork + Vector3.yAxis * width * 0.5, top + right, width * 0.42, BARK)
		for _, side in { -1, 1 } do
			lantern(deck + across * side * (radius - 0.5) - Vector3.yAxis, 3 + side)
			basket(
				deck + (across * side * 0.6 - outward * 0.75) * (radius - 0.8) - Vector3.yAxis,
				2.6 + (i + side) % 3 * 0.8
			)
		end
	end

	into = Kit.slot(folder, "PinehollowMotherTree", CFrame.new(heart))
	into:SetAttribute("Roof", "LeafCone")
	column("Trunk", heart - Vector3.yAxis * 4, 184, MOTHER_WIDTH, BARK)
	local doorway = door(heart, MOTHER_WIDTH, V.homes[6])
	ridges(heart, MOTHER_WIDTH, 176, doorway, { 34, 83, 141, 188, 247, 316 })
	for k, angle in { 52, 112, 170, 236, 301 } do -- roots, inside the stair
		local a = doorway + math.rad(angle)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		beam(
			"Root",
			heart + out * (21 + k % 3) - Vector3.yAxis,
			heart + out * 8 + Vector3.yAxis * (15 + k % 2 * 5),
			5,
			BARK
		)
	end
	for k, c in
		{ { 0, 190, 0, 92 }, { 44, 170, 18, 66 }, { -46, 166, -10, 70 }, { 8, 160, -48, 58 }, { -6, 214, 6, 56 } }
	do
		local at = heart + Vector3.new(c[1], c[2], c[3])
		crown(at, c[4], true)
		if k > 1 and k < 5 then
			beam("Bough", heart + Vector3.yAxis * (118 + k * 5), at, 8 - k * 0.8, BARK)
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
		lantern(gallery + Vector3.new(math.cos(a), 0, math.sin(a)) * (GALLERY - 0.4), 1.5 + k % 3)
	end
	column("Deck", gallery - Vector3.yAxis, 1, GALLERY * 2, WOOD)
	-- two skirts of leaf shingles round the trunk: one great cone the tree grows through
	leafCone(CFrame.new(gallery + Vector3.yAxis * 45), 58, 46)
	-- The stair ends at 300 degrees, so that its high steps pass under no bridge.
	local STEPS, RADIUS, TOP = 56, 31, math.rad(300)
	local function step(i: number, radius: number): Vector3
		local a = TOP + i / STEPS * 2 * math.pi
		return heart + Vector3.new(math.cos(a) * radius, i * MOTHER_DECK / STEPS, math.sin(a) * radius)
	end
	for i = 1, STEPS do
		local at = step(i, RADIUS) - Vector3.yAxis * 0.5
		local cf = CFrame.lookAt(at, Vector3.new(heart.X, at.Y, heart.Z)) * CFrame.Angles(0, math.rad(90), 0)
		box("Step", Vector3.new(11, 1, 4.6), cf, WOOD)
	end
	for i = 2, STEPS, 2 do
		rail(step(i - 2, RADIUS + 5.2), step(i, RADIUS + 5.2))
		if i <= STEPS - 6 then -- open at the top, where the stair steps onto the gallery
			rail(step(i - 2, RADIUS - 5.2), step(i, RADIUS - 5.2))
		end
	end
	local landing = TOP - math.pi / STEPS -- half a step back, so the opening ends with the top step
	table.insert(decks[6].gaps, Vector3.new(math.cos(landing), 0, math.sin(landing)))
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
			box("BridgePlanks", Vector3.new(8, 0.6, (q - p).Magnitude + 0.2), cf - Vector3.yAxis * 0.3, WOOD)
			for _, s in { -3.8, 3.8 } do
				for _, y in { 1.3, 3.1 } do
					local size = Vector3.new(0.35, 0.35, (q - p).Magnitude + 0.2)
					small(box("BridgeRope", size, cf + side * s + Vector3.yAxis * y, ROPE, false))
				end
				guard(cf + side * s + Vector3.yAxis * 3.1, (q - p).Magnitude + 0.2)
				if i % 2 == 0 and i < n then
					small(
						box(
							"BridgePost",
							Vector3.new(0.45, 3.6, 0.45),
							CFrame.new(q + side * s + Vector3.yAxis * 1.6),
							BARK,
							false
						)
					)
				end
			end
		end
		lantern(point(0.5) - Vector3.yAxis * 0.5, 2)
		lantern(point(0.24) + side * 4.1 + Vector3.yAxis * 1.6, 1.8)
		lantern(point(0.79) - side * 4.1 + Vector3.yAxis * 1.6, 2.6)
	end
	into = folder

	-- Two leaning trunks make the gate where the road from the capital comes in: they cross under a leaf and herbs dry
	-- on the branch between them.
	local toRoad = Vector2.new(300, 800).Unit
	local gate = centre + toRoad * 128
	local across = Vector3.new(-toRoad.Y, 0, toRoad.X)
	local foot = Vector3.new(gate.X, ground(gate.X, gate.Y), gate.Y)
	for _, s in { -1, 1 } do
		local from, to = foot + across * (s * 20), foot + across * (s * -2) + Vector3.yAxis * (35 + s * 3)
		box("GateTrunk", Vector3.new(4.4, 4.4, (to - from).Magnitude + 3), CFrame.lookAt((from + to) / 2, to), BARK)
		local knee = from:Lerp(to, 0.45)
		beam("GateBranch", knee, knee + across * (s * 7) + Vector3.yAxis * 12, 1.8, BARK)
		small(beam("Root", from + across * (s * 5) - Vector3.yAxis, from + Vector3.yAxis * 6, 2.2, BARK))
		lantern(from:Lerp(to, 0.7), 7 + s * 1.5, if s == 1 then 44 else nil)
		for k, size in { 6, 4.4, 3.4 } do -- the last leaves of an old tree
			local at = knee + across * (s * (5 + k * 1.1)) + Vector3.new(0, 9.6 + k * 1.4, (k - 2) * 1.4)
			local turn = CFrame.Angles(0.3 * k, k * 1.9, 0.25)
			box("GateLeaves", Vector3.new(size, size * 0.45, size * 0.9), CFrame.new(at) * turn, LEAF, false).CastShadow =
				false
		end
	end
	local facing = CFrame.lookAt(foot, foot + Vector3.new(toRoad.X, 0, toRoad.Y))
	leafTip(facing * CFrame.new(0, 29, 0), "GateLeaf", 17, 13, 5, ROOF)
	leafTip(facing * CFrame.new(0, 27.4, -0.4), "GateLeafEdge", 12, 9, 6, LEAFROOF)
	beam("GateRail", facing * Vector3.new(-9.5, 20.5, 0), facing * Vector3.new(9.5, 21.5, 0), 0.9, BARK)
	herbs(facing * Vector3.new(-5, 20.4, 0), facing * Vector3.new(4.4, 21, 0), 5)

	-- Racks of drying herbs, each between two crooked posts and under a strip of bark.
	for k, o in { { -48, -25, 0.6 }, { 57, 12, 1.9 }, { 53, -64, -0.5 } } do
		local x, z = centre.X + o[1], centre.Y + o[2]
		local rack = CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, o[3], 0)
		for _, s in { -1, 1 } do
			local tip = rack * Vector3.new(s * 3.4, 6.8 + s * 0.3, 0)
			small(beam("RackPost", rack * Vector3.new(s * 3.9, -0.6, 0.3), tip, 0.7, BARK))
		end
		for n, y in { 6.4, 4 } do
			local from, to = rack * Vector3.new(-4.2, y - 0.3, 0), rack * Vector3.new(4.2, y + 0.2, 0)
			small(beam("RackPole", from, to, 0.4, ROPE))
			herbs(from:Lerp(to, 0.12), from:Lerp(to, 0.88), if n == 1 then 5 else 3 + k % 2)
		end
		trim("RackRoof", Vector3.new(9.4, 0.5, 2.8), rack * CFrame.new(0, 7.2, 0) * CFrame.Angles(0.2, 0, 0.05), ROOF)
	end
	-- Bird houses on three trunks, and a stair of tree mushrooms up a fourth.
	local function onTrunk(i: number, angle: number, y: number): CFrame -- on the bark, looking out
		local way = CFrame.Angles(0, math.rad(angle), 0) * Vector3.zAxis
		local at = Vector3.new(spots[i].X, ground(spots[i].X, spots[i].Y) + y, spots[i].Y) + way * (TREES[i][4] / 2)
		return CFrame.lookAt(at, at + way)
	end
	for k, o in { { 1, 230, 15 }, { 2, 200, 19 }, { 5, -30, 14 } } do
		local cf = onTrunk(o[1], o[2], o[3]) * CFrame.new(0, 0, -1)
		trim("BirdHouse", Vector3.new(2.2, 2.6, 2), cf, WOOD)
		leafTip(cf * CFrame.new(0, 1.2, 0), "BirdHouseRoof", 3.4, 2 + k % 2 * 0.6, 2.8, ROOF)
		trim("BirdHouseHole", Vector3.new(0.7, 0.8, 0.2), cf * CFrame.new(0, 0.2, -1), PANE)
	end
	for k = 1, 5 do
		local cf = onTrunk(4, 20 + k * 24, 6 + k * 3.2) * CFrame.new(0, 0, -0.6) * CFrame.Angles(0, 0, math.pi / 2)
		local cap = box("TreeMushroom", Vector3.new(0.8, 4.4 - k * 0.3, 4.4 - k * 0.3), cf, HERB, false) :: Part
		cap.Shape = Enum.PartType.Cylinder
		small(cap)
	end
	-- Somebody marks how tall a child has grown on the post of this door: a dozen marks, one a year, a finger apart.
	do
		local x, z = spots[1].X, spots[1].Y
		local foot1 = Vector3.new(x, ground(x, z), z)
		local home: Vector2 = V.homes[1]
		local way = Vector3.new(home.X - x, 0, home.Y - z).Unit
		local at = foot1 + way * (TREES[1][4] / 2 + 0.75)
		local post = CFrame.lookAt(at, at + way) * CFrame.new(2.4, 0, 0)
		for k = 1, 12 do
			local mark = post * CFrame.new(k % 2 * 0.06, 2.1 + k * 0.21, -0.12)
			trim("HeightMark", Vector3.new(0.5 + k % 3 * 0.1, 0.09, 0.2), mark, if k == 12 then LEAFROOF else WOOD)
		end
	end

	-- Crooked posts along the paths: low amber lanterns from the gate to every door. Three of them and
	-- the gate's throw real light, each more than 60 studs from the next; the others only glow.
	for k, spot in
		{
			{ 55, 91 },
			{ 8, 61 },
			{ 50, 8 },
			{ -36, 42 },
			{ -36, -15 },
			{ 27, -50 },
			{ 17, -96 },
			{ 18, 8 },
			{ -12, -36 },
		}
	do
		local x, z = centre.X + spot[1], centre.Y + spot[2]
		local at = Vector3.new(x, ground(x, z), z)
		local lean = CFrame.Angles(0, k * 2.3, 0)
		local bend, tip = at + lean * Vector3.new(0.9, 8.2, 0), at + lean * Vector3.new(3.4, 9.6 + k % 3 * 0.5, 0)
		small(beam("LampPost", at - Vector3.yAxis, bend, 0.8, BARK))
		small(beam("LampPost", bend - Vector3.yAxis * 0.2, tip, 0.6, BARK))
		trim("LampPostStone", Vector3.new(2, 1.2, 1.7), CFrame.new(at) * lean, STONE)
		lantern(tip, 0.8 + k % 2 * 0.5, if k == 2 or k == 3 or k == 5 then 48 else nil)
	end

	-- Kit.furnish names its pieces by a grey: 128 stall counters (solid) and benches, 90 posts, 205 the board
	Kit.furnish(V, ground, function(size: Vector3, cf: CFrame, grey: number, collide: boolean)
		if grey == 128 and collide then
			-- a moss roof on two boughs over the counter, bowls on it; the keeper stands behind at +Z
			for _, s in { -1, 1 } do
				local from, to = cf * Vector3.new(s * 4, -1.5, 1.6), cf * Vector3.new(s * 3.2, 6, 1.4 - s * 0.3)
				small(beam("StallPost", from, to, 0.6, BARK))
			end
			local cover = CFrame.Angles(0.14, 0, math.pi / 2 + 0.05)
			local leaf = box("StallRoof", Vector3.new(0.9, 9.5, 9.5), cf * CFrame.new(0, 6.3, 1.6) * cover, ROOF, false);
			(leaf :: Part).Shape = Enum.PartType.Cylinder
			herbs(cf * Vector3.new(-3.6, 6.05, -1), cf * Vector3.new(3.6, 6.45, -1), 4)
			for k, x in { -2.2, 0.3, 2.3 } do
				local bowl = CFrame.new(x, 1.9, (k - 2) * 0.35) * CFrame.Angles(0, k, 0)
				trim("Bowl", Vector3.new(1.5, 0.8, 1.3), cf * bowl, if k == 2 then BARK else ROOF)
			end
			return box("StallCounter", size, cf, WOOD, collide)
		elseif grey == 128 then -- a work bench: a slab of wood across a root, a bowl left on it
			trim(
				"BenchTop",
				Vector3.new(5.8, 0.6, 2.6),
				cf * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0.05, 0.03),
				WOOD
			)
			trim("Bowl", Vector3.new(1.4, 0.8, 1.3), cf * CFrame.new(1.2, 2, 0.1) * CFrame.Angles(0, 0.7, 0), HERB)
			return box("Bench", Vector3.new(4.4, 3, 1.6), cf, BARK, false)
		elseif grey == 205 then
			leafTip(cf * CFrame.new(0, 1.5, 0), "BoardLeaf", 7.4, 2, 1.4, ROOF)
		end
		return box(if grey == 90 then "BoardPost" else "Board", size, cf, if grey == 90 then BARK else WOOD, collide)
	end)

	return `{Kit.tally(folder)}, mother tree to y {math.round(base + 242)}`
end
