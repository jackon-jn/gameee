--!strict
-- Grey model of Riverbend, the beastfolk fishing village (docs/spec/PHASE1.md): stilt houses under overturned-boat
-- roofs, plank walks, jetties, pulled-up boats, drying nets, hide tents, one tall mast and a boat lookout, so the
-- outline alone reads at 300 studs. For the review gate. Run MapBuilder("Riverbend"); it rebuilds Workspace.Map.Riverbend.Grey and digs a
-- shallow terrain pond south of the village, under the plank walk, jetties and boats; it touches nothing else.
-- Run it again after a terrain rebuild, which removes the pond.
return function(Kit: any): string
	local V: any = Kit.shared("Villages").villageRiverbend
	local centre: Vector2 = V.centre
	local folder = Kit.folder(Kit.area("Riverbend", "jackon-jn"), "Grey")
	Kit.clear(folder)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	-- shortcut: the pond takes its water level from the village centre; a slope there needs a level shelf first.
	local POND, RADIUS, DEPTH = Vector2.new(0, 122), 80, 4
	-- The standing height at an offset from the village centre (x east, z south): the water's surface over the pond.
	local level: number? = nil
	local function ground(x: number, z: number): Vector3
		local wx, wz = centre.X + x, centre.Y + z
		local hit = workspace:Raycast(Vector3.new(wx, 600, wz), Vector3.new(0, -900, 0), params)
		local y = if hit then hit.Position.Y else 0
		if level and (Vector2.new(x, z) - POND).Magnitude < RADIUS then
			y = level
		end
		return Vector3.new(wx, y, wz)
	end
	local water = ground(0, 0).Y
	level = water
	local function fill(mid: Vector2, radius: number, bottom: number, height: number, material: Enum.Material)
		local at = Vector3.new(mid.X, water + bottom + height / 2, mid.Y)
		workspace.Terrain:FillCylinder(CFrame.new(at), height, radius, material)
	end
	fill(centre + POND, RADIUS, -DEPTH, DEPTH + 4, Enum.Material.Air)
	fill(centre + POND, RADIUS, -DEPTH - 4, 4, Enum.Material.Sand)
	fill(centre + POND, RADIUS, -DEPTH, DEPTH, Enum.Material.Water)
	-- bays round the south half, so the shore is no drawn circle (the north half runs under the houses)
	for k = 0, 8 do
		local a = math.rad(k * 22.5 + (k * 37) % 13)
		local mid = centre + POND + Vector2.new(math.cos(a), math.sin(a)) * (RADIUS - 6 + (k * 29) % 11)
		local size = 10 + (k * 7) % 12
		fill(mid, size, -DEPTH, DEPTH + 4, Enum.Material.Air)
		fill(mid, size, -DEPTH - 4, 4, Enum.Material.Sand)
		fill(mid, size, -DEPTH, DEPTH, Enum.Material.Water)
	end

	-- Water `radius` round a world point with its top at `surface`, on a sand bed.
	local function dig(mid: Vector2, radius: number, surface: number)
		fill(mid, radius, surface - water - 4, 8, Enum.Material.Air)
		fill(mid, radius, surface - water - 8, 4, Enum.Material.Sand)
		fill(mid, radius, surface - water - 4, 4, Enum.Material.Water)
	end

	-- One channel along the house line joins the six deck pools and runs into the pond at house 3: offsets x, z, half
	-- width. It keeps off the doors, stalls, meeting place, work and guard spots.
	local CHANNEL = {
		{ -81, -53, 6 },
		{ -83, -28, 4 },
		{ -80, -6, 5 },
		{ -80, 18, 4 },
		{ -76, 42, 6 },
		{ -52, 60, 4 },
		{ -28, 66, 6 },
		{ -2, 62, 7 },
		{ 24, 60, 4 },
		{ 48, 52, 5 },
		{ 69, 44, 6 },
		{ 80, 28, 4 },
		{ 97, -4, 5 },
		{ 96, -40, 4 },
		{ 77, -73, 6 },
	}
	local reaches: { { any } } = {} -- heights are read before anything is dug
	for i = 1, #CHANNEL - 1 do
		local a, b = CHANNEL[i], CHANNEL[i + 1]
		local from, to = Vector2.new(a[1], a[2]), Vector2.new(b[1], b[2])
		local steps = math.ceil((to - from).Magnitude / 4)
		for n = 0, steps do
			local p = from:Lerp(to, n / steps)
			local surface = math.min(water, ground(p.X, p.Y).Y)
			table.insert(reaches, { centre + p :: any, a[3] + (b[3] - a[3]) * n / steps, surface })
		end
	end
	for _, r in reaches do
		dig(r[1], r[2], r[3])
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
	local DARK, WOOD = Color3.fromRGB(92, 88, 84), Color3.fromRGB(128, 122, 114)
	local TAR, HIDE = Color3.fromRGB(110, 110, 112), Color3.fromRGB(168, 164, 156)
	local TEAL = Color3.fromRGB(52, 140, 132) -- the one colour: doors, sails and banners

	local function box(size: Vector3, cf: CFrame, color: Color3, collide: boolean?): BasePart
		return paint(Kit.part(into, "Piece", size, cf, "HStone", collide), color)
	end
	local function column(at: Vector3, height: number, width: number, color: Color3, collide: boolean?): BasePart
		return paint(Kit.column(into, "Piece", at, height, width, "HStone", collide), color)
	end
	local function small(part: BasePart)
		Kit.small(folder, part)
	end
	local function beam(a: Vector3, b: Vector3, thick: number, color: Color3, collide: boolean?): BasePart
		return box(Vector3.new(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, collide)
	end
	-- A walkable plank from a to b; both points are on its top face.
	local function plank(a: Vector3, b: Vector3, width: number)
		box(Vector3.new(width, 0.6, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.3, 0), WOOD)
	end
	-- A boat hull, keel up: three shrinking layers, each pointed at both ends. `cf` is the middle of the gunwale, the
	-- keel runs along its Z. Turned over (roll pi) it is a boat on the beach.
	local function hull(cf: CFrame, length: number, width: number, height: number, collide: boolean?)
		local t = height / 3
		for i, scale in { 1, 0.8, 0.5 } do
			local w, mid, tip = width * scale, length * (0.56 - i * 0.04), length * (0.24 - i * 0.02)
			local y = (i - 0.5) * t
			box(Vector3.new(w, t, mid), cf * CFrame.new(0, y, 0), TAR, collide)
			for _, yaw in { 0, math.pi } do
				for _, s in { -1, 1 } do
					local half = cf * CFrame.Angles(0, yaw, 0) * CFrame.new(s * w / 4, y, -(mid + tip) / 2)
					local size = Vector3.new(t, w / 2, tip)
					local at = half * CFrame.Angles(0, 0, -s * math.pi / 2)
					paint(Kit.wedge(into, "Piece", size, at, "HStone", collide), TAR)
				end
			end
		end
		box(Vector3.new(0.8, 0.8, length * 0.8), cf * CFrame.new(0, height + 0.2, 0), DARK, collide)
	end

	-- one per Villages home: heading out from the door spot (deg), deck height, deck depth, width, roof sideways (1)
	-- then: the ramp's run per stud of rise, and how far to the side it meets the deck. Houses 1 and 4 are the big ones.
	local HOUSES = {
		{ 245, 5, 23, 20, 0, 1.8, -8 },
		{ 135, 6, 16, 14, 1, 2.4, 5 },
		{ 80, 4, 19, 16, 0, 2, 0 },
		{ 14, 5.5, 22, 19, 0, 1.8, 8 },
		{ 6, 4.5, 17, 15, 1, 1.9, -6 },
		{ 318, 7, 15, 13, 0, 2.2, 3 },
	}
	local pools: { { any } } = {}
	for i, h in HOUSES do
		local door: Vector2 = V.homes[i] - centre
		local foot = ground(door.X, door.Y)
		local a, up, depth, width = math.rad(h[1]), h[2] * 1.2, h[3] * 1.3, h[4] * 1.3
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local run = up * h[6] -- at most about 29 degrees
		-- local frame at the door spot, at deck height: -Z runs out from the ramp foot
		local frame = CFrame.lookAt(foot, foot + out) + Vector3.yAxis * up
		-- water under the deck that shows past its edges, short of the door spot so the walk in stays dry
		local under = foot + out * (run + depth / 2)
		local reach = math.min(math.max(width, depth) / 2 + 5, run + depth / 2 - 5)
		local mid2 = Vector2.new(under.X, under.Z)
		local surface = math.min(water, foot.Y) -- never a block of water standing above its ground
		dig(mid2, reach, surface)
		table.insert(pools, { under :: any, frame.RightVector * (width / 2 + 3), surface })
		into = Kit.slot(folder, "RiverbendHouse", CFrame.lookAt(foot, foot + out))
		plank(foot, frame * Vector3.new(h[7], 0, -run), 5)
		box(Vector3.new(width, 1, depth), frame * CFrame.new(0, -0.5, -run - depth / 2), WOOD)
		for _, x in { -width / 2 + 1, width / 2 - 1 } do
			for _, d in { 1, depth / 2, depth - 1 } do
				local top = frame * Vector3.new(x, -1, -run - d)
				column(Vector3.new(top.X, foot.Y - 4, top.Z), top.Y - foot.Y + 4, 1.2, DARK) -- down to the bed
			end
		end
		local wall, long, short = 10 + i % 3 + (if h[4] >= 19 then 5 else 0), depth - 6, width - 4
		local mid = -run - 5 - long / 2 -- a porch 5 deep in front of the door
		box(Vector3.new(short, wall, long), frame * CFrame.new(0, wall / 2, mid), WOOD)
		box(Vector3.new(3.6, 6, 0.4), frame * CFrame.new((i % 3 - 1) * 1.5, 3, -run - 4.8), TEAL, false)
		local sideways = h[5] == 1
		local roof = frame * CFrame.new(0, wall, mid) * CFrame.Angles(0, if sideways then math.pi / 2 else 0, 0)
		local ridge, beamWidth = if sideways then short else long, if sideways then long else short
		local house = into
		into = Kit.slot(house, "RiverbendRoof", roof)
		hull(roof, ridge + 8, beamWidth + 3.5, 4 + i % 2)
		into = house
	end

	into = folder
	-- Stalls: the keeper stands on the spot, a boat awning hangs behind.
	for i, spot in V.stalls do
		local at = ground(spot.X - centre.X, spot.Y - centre.Y)
		local cf = CFrame.lookAt(at, Vector3.new(V.meeting.X, at.Y, V.meeting.Y))
		for _, x in { -4.5, 4.5 } do
			box(Vector3.new(0.8, 9 + i, 0.8), cf * CFrame.new(x, (9 + i) / 2, 3), DARK)
		end
		hull(cf * CFrame.new(0, 9 + i, 1) * CFrame.Angles(0, math.pi / 2, 0), 11 + i, 6, 2.4, false)
	end

	-- Plank crossings over the channel where people walk: x, z, width, along (deg from east). The first is the road's.
	for _, c in
		{
			{ -81, -19, 12, 0 },
			{ -80, 16, 6, 0 },
			{ 80, 28, 5, 32 },
			{ 97, -18, 8, 0 },
		}
	do
		local way = Vector2.new(math.cos(math.rad(c[4])), math.sin(math.rad(c[4]))) * 11
		plank(
			ground(c[1] - way.X, c[2] - way.Y) + Vector3.yAxis * 0.3,
			ground(c[1] + way.X, c[2] + way.Y) + Vector3.yAxis * 0.3,
			c[3]
		)
	end

	-- Plank walk across the pond's north half, with three jetties running out. The landing keeps the work spot at
	-- (-30, 82) out of the water.
	plank(ground(-30, 76) + Vector3.yAxis * 0.3, ground(-30, 90) + Vector3.yAxis * 0.3, 9)
	local walk = { { -74, 68 }, { -36, 88 }, { 8, 92 }, { 42, 90 }, { 74, 68 } }
	for i = 1, #walk - 1 do
		plank(
			ground(walk[i][1], walk[i][2]) + Vector3.yAxis * 0.3,
			ground(walk[i + 1][1], walk[i + 1][2]) + Vector3.yAxis * 0.3,
			6
		)
	end
	for _, j in { { -36, 88, 34 }, { 8, 92, 46 }, { 42, 90, 24 } } do
		local from = ground(j[1], j[2]) + Vector3.yAxis * 0.3
		local start = from + Vector3.new(0, 2.5, 6)
		plank(from, start, 7)
		plank(start, start + Vector3.new(0, 0, j[3]), 7)
		for d = 0, j[3], 8 do
			for _, x in { -3.8, 3.8 } do
				small(column(Vector3.new(start.X + x, from.Y - 4, start.Z + d), 8 + d % 3, 1.1, DARK))
			end
		end
	end

	-- Boats pulled up: x, z, heading (deg), length
	for _, b in
		{
			{ -68, 100, 20, 17 },
			{ -16, 116, -35, 13 },
			{ 26, 112, 12, 20 },
			{ -52, 150, -55, 15 },
			{ -108, 74, 70, 12 },
		}
	do
		-- keel up on land, afloat and right side up on the pond
		local afloat = (Vector2.new(b[1], b[2]) - POND).Magnitude < RADIUS
		local at = ground(b[1], b[2]) + Vector3.yAxis * (if afloat then -0.6 else 1.8)
		hull(
			CFrame.new(at)
				* CFrame.Angles(0, math.rad(b[3]), 0)
				* CFrame.Angles(0, 0, if afloat then 0.05 else math.pi + 0.15),
			b[4] * 1.4,
			b[4] * 1.4 * 0.36,
			3.4
		)
	end

	-- The big boat under sail out on the pond: from far it says boats and water.
	local moored = CFrame.new(ground(-10, 156) - Vector3.yAxis) * CFrame.Angles(0, math.rad(70), 0)
	hull(moored, 34, 11, 5, false)
	column(moored * Vector3.new(0, 4, -3), 38, 1.4, DARK, false)
	beam(moored * Vector3.new(0, 40, -3), moored * Vector3.new(0, 24, 13), 0.8, DARK, false)
	for k = 0, 3 do -- a slanted sail in four cloths, wider toward the foot
		local drop = 7 + k * 6
		box(Vector3.new(0.4, drop, 3.8), moored * CFrame.new(0, 40 - k * 4 - drop / 2, -0.9 + k * 3.9), TEAL, false)
	end

	-- The waterwheel, standing in the pond.
	local axle = ground(58, 96) + Vector3.yAxis * 11
	into = Kit.slot(folder, "Waterwheel", CFrame.new(axle - Vector3.yAxis * 11))
	for k = 0, 7 do
		local arm = CFrame.new(axle) * CFrame.Angles(0, 0, math.rad(k * 45))
		box(Vector3.new(1, 13, 1), arm * CFrame.new(0, 6.5, 0), DARK, false)
		box(Vector3.new(10, 1, 6), arm * CFrame.new(0, 12.5, 0), WOOD, false)
	end
	for _, z in { -4.5, 4.5 } do
		box(Vector3.new(2, 14, 1.5), CFrame.new(axle + Vector3.new(0, -7, z)), DARK)
	end
	into = folder

	-- Drying nets: x, z, heading (deg), width
	for _, n in
		{ { -94, 54, 25, 12 }, { -32, 75, -10, 9 }, { 32, 75, 15, 11 }, { 94, 52, -30, 14 }, { -44, -62, 40, 10 } }
	do
		local cf = CFrame.new(ground(n[1], n[2])) * CFrame.Angles(0, math.rad(n[3]), 0)
		local half = n[4] / 2
		for _, x in { -half, half } do
			beam(cf * Vector3.new(x, -1, 0), cf * Vector3.new(x * 0.9, 11, 0), 0.8, DARK)
		end
		beam(cf * Vector3.new(-half - 1, 10, 0), cf * Vector3.new(half + 1, 10, 0), 0.6, DARK)
		for x = -half + 1.5, half - 1.5, 2 do
			small(beam(cf * Vector3.new(x, 10, 0), cf * Vector3.new(x, 2 + x % 3, 1.5), 0.2, HIDE, false))
		end
		for y = 4, 8, 2 do
			local z = (10 - y) * 0.18
			small(beam(cf * Vector3.new(-half, y, z), cf * Vector3.new(half, y, z), 0.2, HIDE, false))
		end
	end

	-- Round hide tents with their poles sticking out of the top: x, z, width
	for i, tent in { { -102, -66, 15 }, { 2, -80, 12 }, { 108, -46, 17 } } do
		local at = ground(tent[1], tent[2])
		local width = tent[3]
		for k = 0, 4 do
			column(at + Vector3.yAxis * (k * width * 0.16), width * 0.16, width * (1 - k * 0.18), HIDE)
		end
		for k = 0, 2 do
			local a = math.rad(k * 120 + i * 40)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			beam(
				at + out * 2 + Vector3.yAxis * width * 0.6,
				at - out * 2.5 + Vector3.yAxis * width * 1.15,
				0.5,
				DARK,
				false
			)
		end
	end

	-- The landmark: a ship's mast with two teal sails, rope stays and a small boat lashed to its head.
	local base = ground(-34, 16)
	local function high(x: number, y: number): Vector3
		return base + Vector3.new(x, y, 0)
	end
	into = Kit.slot(folder, "RiverbendMast", CFrame.new(base))
	column(high(0, -2), 98, 3.5, DARK)
	for _, sail in { { 88, 52, 32 }, { 52, 40, 20 } } do -- yard height, yard length, drop
		beam(high(-sail[2] / 2, sail[1]), high(sail[2] / 2, sail[1]), 1.4, DARK, false)
		box(
			Vector3.new(sail[2] - 5, sail[3], 0.6),
			CFrame.new(high(0, sail[1] - sail[3] / 2) + Vector3.zAxis * 2.2),
			TEAL,
			false
		)
	end
	for _, s in { -1, 1 } do
		small(beam(high(0, 92), base + Vector3.new(s * 14, 0, -16), 0.3, DARK, false))
	end
	hull(CFrame.new(high(0, 96)) * CFrame.Angles(0, math.rad(90), math.pi), 22, 6, 3, false)
	into = folder

	-- The second tall shape: two hulls stood on end back to back on stilts, a teal pennant above. A lookout.
	local post = ground(32, -94)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			beam(post + Vector3.new(x * 9, -2, z * 9), post + Vector3.new(x * 3.5, 36, z * 3.5), 1.4, DARK)
		end
	end
	box(Vector3.new(11, 1, 11), CFrame.new(post + Vector3.new(0, 36, 0)), WOOD)
	for _, turn in { 0, math.pi } do
		hull(
			CFrame.new(post + Vector3.new(0, 53, 0)) * CFrame.Angles(0, turn, 0) * CFrame.Angles(math.pi / 2, 0, 0),
			34,
			13,
			5,
			false
		)
	end
	column(post + Vector3.new(0, 68, 0), 16, 0.8, DARK, false)
	box(Vector3.new(12, 6, 0.4), CFrame.new(post + Vector3.new(6.4, 81, 0)), TEAL, false)

	-- Two banner poles where the road from the southern seal circle comes in from the west; the road itself stays open.
	for _, z in { -36, -2 } do
		local at = ground(-122, z)
		column(at, 20, 1.2, DARK)
		box(Vector3.new(0.4, 9, 4), CFrame.new(at + Vector3.new(0, 14, if z < -20 then -2.6 else 2.6)), TEAL, false)
	end

	Kit.furnish(V, function(x, z)
		return ground(x - centre.X, z - centre.Y).Y
	end, function(size, cf, grey, collide)
		return box(size, cf, Color3.fromRGB(grey, grey, grey), collide)
	end, Color3.fromRGB(118, 100, 80)) -- river gravel

	-- read the water back: under each deck's middle, and beside it where it shows
	local wet = RaycastParams.new()
	wet.FilterType = Enum.RaycastFilterType.Include
	wet.FilterDescendantsInstances = { workspace.Terrain }
	local under, beside = 0, 0
	local function isWater(at: Vector3, surface: number): boolean
		local hit = workspace:Raycast(Vector3.new(at.X, surface + 3, at.Z), Vector3.new(0, -12, 0), wet)
		return hit ~= nil and hit.Material == Enum.Material.Water
	end
	for _, pool in pools do
		local mid, side, surface = table.unpack(pool)
		under += if isWater(mid, surface) then 1 else 0
		beside += if isWater(mid + side, surface) or isWater(mid - side, surface) then 1 else 0
	end

	-- the open water too: at the wheel, off each jetty head and across the pond, then along the channel
	local open = { { 58, 96 }, { -36, 130 }, { 8, 146 }, { 42, 122 }, { -46, 122 }, { 0, 108 }, { 46, 140 } }
	local ponded, flowing = 0, 0
	for _, p in open do
		ponded += if isWater(Vector3.new(centre.X + p[1], 0, centre.Y + p[2]), water) then 1 else 0
	end
	for _, r in reaches do
		flowing += if isWater(Vector3.new(r[1].X, 0, r[1].Y), r[3]) then 1 else 0
	end

	return `{count} parts, mast to y {math.round(base.Y + 99)}, water under {under}/{#pools} decks, beside {beside}, `
		.. `pond {ponded}/{#open}, channel {flowing}/{#reaches}`
end
