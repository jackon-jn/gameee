--!strict
-- Riverbend, the beastfolk fishing village (docs/spec/PHASE1.md): driftwood stilt houses under long low roofs of reed
-- and hide with crossed poles, plank walks, jetties, painted boats, drying nets and fish, one tall mast and a boat
-- lookout, so the outline alone reads at 300 studs. At night lamps line the walks and the windows are lit. Parts only:
-- each *Slot model waits for its mesh. Run MapBuilder("Riverbend"); it rebuilds Workspace.Map.Riverbend.Grey and digs
-- the shallow terrain pond south of the village and the two arms of water that carry it round under the houses, with a
-- sand shore; it touches nothing else. Run it again after a terrain rebuild, which removes the water.
local P = require(script.Parent.HubParts)

type Dig = { at: Vector2, radius: number, surface: number }
type Pool = { mid: Vector3, side: Vector3, surface: number }

return function(Kit: any): string
	local V: any = Kit.shared("Villages").villageRiverbend
	local Glow: any = Kit.shared("GlowConfig")
	local centre: Vector2 = V.centre
	local folder = Kit.folder(Kit.area("Riverbend", "jackon-jn"), "Grey")
	Kit.clear(folder)

	-- Water counts as ground here, so a second run reads the surface of the water it dug and not its bed.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	-- shortcut: the pond takes its water level from the village centre; a slope there needs a level shelf first.
	local POND, RADIUS, DEPTH, BANK = Vector2.new(0, 122), 80, 4, 5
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

	-- Every round of water, collected first (heights are read before anything is dug) and dug in one go below.
	local digs: { Dig } = { { at = centre + POND, radius = RADIUS, surface = water } }
	-- bays round the south half, so the shore is no drawn circle (the north half runs under the houses)
	for k = 0, 8 do
		local a = math.rad(k * 22.5 + (k * 37) % 13)
		local mid = centre + POND + Vector2.new(math.cos(a), math.sin(a)) * (RADIUS - 6 + (k * 29) % 11)
		table.insert(digs, { at = mid, radius = 10 + (k * 7) % 12, surface = water })
	end
	-- Two arms of the pond along the house lines, each ending in a thin tip: offsets x, z, half width. They keep off
	-- the doors, stalls, meeting place, work and guard spots.
	local ARMS = {
		{
			{ -58, 58, 11 },
			{ -76, 42, 11 },
			{ -83, 16, 9 },
			{ -85, -6, 10 },
			{ -86, -28, 11 },
			{ -81, -53, 12 },
			{ -84, -80, 6 },
			{ -79, -96, 3 },
		},
		{
			{ 52, 56, 10 },
			{ 69, 44, 12 },
			{ 81, 28, 9 },
			{ 97, -4, 11 },
			{ 95, -22, 9 },
			{ 91, -44, 9 },
			{ 77, -73, 11 },
			{ 84, -92, 5 },
			{ 88, -104, 3 },
		},
	}
	local reaches: { Dig } = {}
	for _, arm in ARMS do
		for i = 1, #arm - 1 do
			local a, b = arm[i], arm[i + 1]
			local from, to = Vector2.new(a[1], a[2]), Vector2.new(b[1], b[2])
			local steps = math.ceil((to - from).Magnitude / 4)
			for n = 0, steps do
				local p = from:Lerp(to, n / steps)
				local reach: Dig = {
					at = centre + p,
					radius = a[3] + (b[3] - a[3]) * n / steps,
					surface = math.min(water, ground(p.X, p.Y).Y),
				}
				table.insert(reaches, reach)
				table.insert(digs, reach)
			end
		end
	end

	-- A finish is a look from aev_materials and the tones its pieces take in turn, so no two neighbours match.
	type Finish = { look: string, tones: { Color3 } }
	local rgb = Color3.fromRGB
	local DRIFT: Finish =
		{ look = "WoodPlanks", tones = { rgb(216, 190, 150), rgb(200, 174, 136), rgb(228, 204, 164) } }
	local WALL: Finish = { look = "WoodPlanks", tones = { rgb(202, 162, 116), rgb(186, 146, 104), rgb(214, 176, 130) } }
	local POLE: Finish = { look = "Wood", tones = { rgb(152, 118, 86), rgb(136, 104, 76), rgb(166, 132, 98) } }
	local TAR: Finish = { look = "DarkTimber", tones = { rgb(98, 80, 66) } }
	local REED: Finish = { look = "Thatch", tones = { rgb(222, 190, 116), rgb(206, 174, 104), rgb(234, 204, 132) } }
	local HIDE: Finish = { look = "CreamCanvas", tones = { rgb(184, 134, 92), rgb(168, 120, 82), rgb(198, 150, 106) } }
	local ROPE: Finish = { look = "CreamCanvas", tones = { rgb(196, 176, 136) } }
	local TEAL: Finish = { look = "Cloth", tones = { rgb(52, 140, 132), rgb(46, 126, 120), rgb(62, 150, 141) } }
	local FISH: Finish = { look = "Cloth", tones = { rgb(158, 172, 178), rgb(186, 160, 134), rgb(138, 154, 164) } }
	local STEM: Finish = { look = "Leaf", tones = { rgb(140, 164, 78), rgb(166, 174, 92), rgb(118, 146, 70) } }
	local STONE: Finish = { look = "HRock", tones = { rgb(176, 164, 140) } }
	local PANE: Finish = { look = "Glass", tones = { Glow.DAY_GLASS.color } }
	local PAINTS: { Finish } = {
		{ look = "WoodPlanks", tones = { rgb(178, 82, 58) } },
		{ look = "WoodPlanks", tones = { rgb(214, 164, 76) } },
		{ look = "WoodPlanks", tones = { rgb(76, 122, 150) } },
		{ look = "WoodPlanks", tones = { rgb(226, 214, 188) } },
	}

	local into: Instance = folder -- the slot model being built
	local count = 0
	local function paint(part: BasePart, finish: Finish): BasePart
		Kit.apply(part, finish.look)
		part.MaterialVariant = "" -- the painted textures are dark, and these tones have to stay light at noon
		part.CanTouch = false
		part.Color = finish.tones[1 + (count * 5) % #finish.tones]
		count += 1
		return part
	end
	local function box(size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.part(into, "Piece", size, cf, finish.look, collide), finish)
	end
	local function wedge(size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.wedge(into, "Piece", size, cf, finish.look, collide), finish)
	end
	local function small(part: BasePart)
		Kit.small(folder, part)
	end
	local function beam(a: Vector3, b: Vector3, thick: number, finish: Finish, collide: boolean?): BasePart
		return box(Vector3.new(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), finish, collide)
	end
	-- An upright square post standing on `at`.
	local function post(at: Vector3, height: number, thick: number, finish: Finish, collide: boolean?): BasePart
		return box(Vector3.new(thick, height, thick), CFrame.new(at + Vector3.yAxis * height / 2), finish, collide)
	end
	-- A walkable plank from a to b, both on its top face, between two dark edge boards unless `plain`.
	local function plank(a: Vector3, b: Vector3, width: number, plain: boolean?)
		local cf, long = CFrame.lookAt((a + b) / 2, b), (b - a).Magnitude
		box(Vector3.new(width, 0.6, long), cf * CFrame.new(0, -0.3, 0), DRIFT)
		if plain then
			return
		end
		for _, s in { -1, 1 } do
			small(box(Vector3.new(0.5, 0.9, long - 0.2), cf * CFrame.new(s * (width / 2 + 0.2), -0.35, 0), TAR, false))
		end
	end
	-- Glass that NightGlow lights: dark by day.
	local function pane(size: Vector3, cf: CFrame, color: Color3): BasePart
		local part = box(size, cf, PANE, false)
		P.night(part, color)
		return part
	end
	-- A lamp hanging at `at`; with a range it is one of the few that light the ground and the water.
	local function lantern(at: Vector3, range: number?)
		local glass = pane(Vector3.new(1.1, 1.5, 1.1), CFrame.new(at), Glow.NIGHT_LAMP)
		if range then
			Kit.light(glass, Glow.NIGHT_LAMP, range, 1.4)
		end
		small(box(Vector3.new(1.6, 0.4, 1.6), CFrame.new(at + Vector3.yAxis * 0.9), TAR, false))
	end
	local function lampPost(at: Vector3, range: number?)
		post(at - Vector3.yAxis * 4, 11.5, 0.7, POLE)
		lantern(at + Vector3.yAxis * 8.2, range)
	end
	-- A boat hull, keel up and pointed at both ends: a painted strake over a narrower tarred bottom. `cf` is the middle
	-- of the gunwale, the keel runs along its Z. Turned over (roll pi) it is a boat; `open` shows its inside.
	local function hull(
		cf: CFrame,
		length: number,
		width: number,
		height: number,
		strake: Finish,
		open: boolean,
		collide: boolean?
	)
		local t = height / 2
		for i, scale in { 1, 0.66 } do
			local finish = if i == 1 then strake else TAR
			local w, mid, tip = width * scale, length * (0.54 - i * 0.04), length * (0.28 - i * 0.03)
			local y = (i - 0.5) * t
			box(Vector3.new(w, t, mid), cf * CFrame.new(0, y, 0), finish, collide)
			for _, yaw in { 0, math.pi } do
				for _, s in { -1, 1 } do
					local half = cf * CFrame.Angles(0, yaw, 0) * CFrame.new(s * w / 4, y, -(mid + tip) / 2)
					wedge(Vector3.new(t, w / 2, tip), half * CFrame.Angles(0, 0, -s * math.pi / 2), finish, collide)
				end
			end
		end
		if open then
			box(Vector3.new(width * 0.72, 0.1, length * 0.62), cf * CFrame.new(0, -0.05, 0), TAR, false)
			for _, e in { -1, 1 } do
				small(
					box(Vector3.new(width * 0.9, 0.35, 1.1), cf * CFrame.new(0, -0.25, e * length * 0.13), DRIFT, false)
				)
				-- the stem rises past the gunwale at both ends
				local stem = cf * CFrame.new(0, -0.1 * height, e * length * 0.485) * CFrame.Angles(e * 0.3, 0, 0)
				box(Vector3.new(0.7, height * 1.5, 0.9), stem, strake, false)
			end
		end
	end
	-- Two poles crossed over a ridge: `cf` is the ridge there, X across it.
	local function crossed(cf: CFrame, size: number)
		for _, s in { -1, 1 } do
			local foot, head =
				Vector3.new(s * size, -size * 0.45, s * 0.35), Vector3.new(-s * size * 0.85, size * 1.25, s * 0.35)
			beam(cf * foot, cf * head, 0.7, POLE, false)
		end
	end
	-- A long low roof: `cf` is the middle of the wall top with the ridge along Z. The ends run out past the walls and
	-- sweep up like a boat's, with crossed poles over them.
	local PITCH, SWEEP, EAVE, TIP = math.atan(0.6), 0.24, 3.6, 9
	local function roof(cf: CFrame, long: number, wide: number, finish: Finish)
		local ridge, across = wide / 2 * math.tan(PITCH), (wide / 2 + EAVE) / math.cos(PITCH)
		local top = cf * CFrame.new(0, ridge, 0)
		local function cover(at: CFrame, length: number)
			for _, s in { -1, 1 } do
				box(
					Vector3.new(across, 1, length),
					at * CFrame.Angles(0, 0, -s * PITCH) * CFrame.new(s * across / 2, 0.5, 0),
					finish
				)
			end
			box(Vector3.new(1.9, 1, length + 0.3), at * CFrame.new(0, 1, 0), TAR, false)
		end
		cover(top, long - 2)
		for _, e in { -1, 1 } do
			wedge(
				Vector3.new(long, ridge, wide / 2),
				cf * CFrame.new(e * wide / 4, ridge / 2, 0) * CFrame.Angles(0, -e * math.pi / 2, 0),
				WALL
			)
			-- each end laps 2 studs under the middle, which closes the gap that the sweep opens at the eaves
			local joint = top * CFrame.new(0, 0, e * (long / 2 - 1)) * CFrame.Angles(-e * SWEEP, 0, 0)
			cover(joint * CFrame.new(0, 0, e * (TIP / 2 - 1)), TIP + 2)
			crossed(joint * CFrame.new(0, 1, e * (TIP - 1.6)), 4)
		end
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
	local pools: { Pool } = {}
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
		local surface = math.min(water, foot.Y) -- never a block of water standing above its ground
		table.insert(digs, {
			at = Vector2.new(under.X, under.Z),
			radius = math.min(math.max(width, depth) / 2 + 5, run + depth / 2 - 5),
			surface = surface,
		})
		table.insert(pools, { mid = under, side = frame.RightVector * (width / 2 + 3), surface = surface })

		into = Kit.slot(folder, "RiverbendHouse", CFrame.lookAt(foot, foot + out))
		plank(foot, frame * Vector3.new(h[7], 0, -run), 5, true)
		box(Vector3.new(width, 1, depth), frame * CFrame.new(0, -0.5, -run - depth / 2), DRIFT)
		for _, s in { -1, 1 } do
			local x = s * (width / 2 - 1)
			for k, d in { 1, depth / 2, depth - 1 } do
				-- the stilts run past the deck: the front pair to the eaves, the others up to the rail
				local top = frame * Vector3.new(x, if k == 1 then 7 else 3.2, -run - d)
				post(Vector3.new(top.X, foot.Y - 4, top.Z), top.Y - foot.Y + 4, 1.2, POLE)
			end
			beam(frame * Vector3.new(x, 2.9, -run - 1), frame * Vector3.new(x, 2.9, -run - depth + 1), 0.5, POLE)
		end

		local sideways = h[5] == 1
		local deep, wide = depth - (if sideways then 9 else 7), width - (if sideways then 3 else 7)
		local wall = 9 + i % 2 + (if h[4] >= 19 then 2 else 0)
		local front = -run - 5 -- a porch 5 deep in front of the door
		local mid = front - deep / 2
		box(Vector3.new(wide, wall, deep), frame * CFrame.new(0, wall / 2, mid), WALL)
		for _, x in { -wide / 2, wide / 2 } do
			for _, z in { front, front - deep } do
				box(Vector3.new(1, wall, 1), frame * CFrame.new(x, wall / 2, z), POLE, false)
			end
			pane(Vector3.new(0.3, 2.6, 4), frame * CFrame.new(x, 4.6, mid), Glow.NIGHT_WINDOW)
		end
		local doorX = (i % 3 - 1) * 1.5
		box(Vector3.new(3.6, 6, 0.4), frame * CFrame.new(doorX, 3, front + 0.2), TEAL, false)
		box(Vector3.new(5, 0.7, 0.8), frame * CFrame.new(doorX, 6.4, front + 0.3), POLE, false)
		local lit = (if doorX > 0 then -1 else 1) * (wide / 2 - 2.2)
		pane(Vector3.new(2.4, 2.6, 0.3), frame * CFrame.new(lit, 4.6, front), Glow.NIGHT_WINDOW)
		pane(Vector3.new(4, 2.6, 0.3), frame * CFrame.new(0, 4.6, front - deep), Glow.NIGHT_WINDOW)
		lantern(frame * Vector3.new(-lit, 6.6, front + 2.4))

		local onWall = frame * CFrame.new(0, wall, mid) * CFrame.Angles(0, if sideways then math.pi / 2 else 0, 0)
		local house = into
		into = Kit.slot(house, "RiverbendRoof", onWall)
		roof(
			onWall,
			if sideways then wide else deep,
			if sideways then deep else wide,
			if i % 2 == 1 then REED else HIDE
		)
		into = house
	end
	into = folder

	-- Sand first for every round, then the water, so no bank fills a neighbour's water.
	local function fill(d: Dig, radius: number, bottom: number, height: number, material: Enum.Material)
		local at = Vector3.new(d.at.X, d.surface + bottom + height / 2, d.at.Y)
		workspace.Terrain:FillCylinder(CFrame.new(at), height, radius, material)
	end
	for _, d in digs do
		fill(d, d.radius + BANK, -DEPTH - 4, DEPTH + 4, Enum.Material.Sand)
	end
	for _, d in digs do
		fill(d, d.radius, -DEPTH, DEPTH + 4, Enum.Material.Air)
	end
	for _, d in digs do
		fill(d, d.radius, -DEPTH, DEPTH, Enum.Material.Water)
	end

	-- Stalls: the keeper stands on the spot under a hide awning with a teal hem.
	for i, spot in V.stalls do
		local at = ground(spot.X - centre.X, spot.Y - centre.Y)
		local cf = CFrame.lookAt(at, Vector3.new(V.meeting.X, at.Y, V.meeting.Y))
		local tall, long = 9 + i, 11 + i
		for _, x in { -4.5, 4.5 } do
			box(Vector3.new(0.8, tall, 0.8), cf * CFrame.new(x, tall / 2, 3), POLE)
			beam(cf * Vector3.new(x, tall - 4, 3), cf * Vector3.new(x, tall - 1.4, -2.4), 0.5, POLE, false)
		end
		box(Vector3.new(long, 0.4, 7.4), cf * CFrame.new(0, tall - 0.4, 0.6) * CFrame.Angles(0.2, 0, 0), HIDE, false)
		box(Vector3.new(long, 1.5, 0.3), cf * CFrame.new(0, tall - 1.9, -3), TEAL, false)
	end

	-- Plank crossings over the arms where people walk: x, z, width, along (deg from east). The first is the road's.
	for _, c in
		{
			{ -81, -19, 12, 0 },
			{ -80, 16, 6, 0 },
			{ 80, 28, 5, 32 },
			{ 97, -18, 8, 0 },
		}
	do
		local way = Vector2.new(math.cos(math.rad(c[4])), math.sin(math.rad(c[4]))) * 17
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
		local a = ground(walk[i][1], walk[i][2]) + Vector3.yAxis * 0.3
		local b = ground(walk[i + 1][1], walk[i + 1][2]) + Vector3.yAxis * 0.3
		plank(a, b, 6)
		local cf = CFrame.lookAt(a, b)
		for _, x in { -3.6, 3.6 } do
			small(post(cf * Vector3.new(x, -4, -(b - a).Magnitude / 2), 5.6, 1, POLE, false))
		end
	end
	for _, j in { { -36, 88, 34 }, { 8, 92, 46 }, { 42, 90, 24 } } do
		local from = ground(j[1], j[2]) + Vector3.yAxis * 0.3
		local start = from + Vector3.new(0, 2.5, 6)
		plank(from, start, 7, true)
		plank(start, start + Vector3.new(0, 0, j[3]), 7)
		for d = 0, j[3], 11 do
			for _, x in { -3.8, 3.8 } do
				small(post(Vector3.new(start.X + x, from.Y - 4, start.Z + d), 8 + d % 3, 1.1, POLE))
			end
		end
		lampPost(start + Vector3.new(-3.4, 0, j[3] - 0.6), 34)
	end
	-- the other lamps: two where the road crosses, one on the landing, one on the walk, one at the east crossing
	lampPost(ground(-62, -34), 30)
	lampPost(ground(-98, -11.5))
	lampPost(ground(-25, 78), 30)
	lampPost(ground(33, 86.8))
	lampPost(ground(68, 18), 30)

	-- Boats: x, z, heading (deg), length. Upside down on land, afloat and right side up on the pond.
	for i, b in
		{
			{ -68, 100, 20, 17 },
			{ -16, 116, -35, 13 },
			{ 26, 112, 12, 20 },
			{ -52, 150, -55, 15 },
			{ -108, 74, 70, 12 },
		}
	do
		local afloat = (Vector2.new(b[1], b[2]) - POND).Magnitude < RADIUS
		local at = ground(b[1], b[2]) + Vector3.yAxis * (if afloat then 1 else 0)
		local roll = if afloat then math.pi + 0.05 else 0.12
		local cf = CFrame.new(at) * CFrame.Angles(0, math.rad(b[3]), 0) * CFrame.Angles(0, 0, roll)
		hull(cf, b[4] * 1.4, b[4] * 1.4 * 0.36, 3.4, PAINTS[1 + i % #PAINTS], afloat)
	end

	-- The big boat under sail out on the pond: from far it says boats and water.
	local moored = CFrame.new(ground(-10, 156)) * CFrame.Angles(0, math.rad(70), 0)
	hull(moored * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.pi), 34, 11, 5, PAINTS[1], true, false)
	post(moored * Vector3.new(0, 1, -3), 40, 1.1, POLE, false)
	beam(moored * Vector3.new(0, 40, -3), moored * Vector3.new(0, 24, 13), 0.8, POLE, false)
	for k = 0, 3 do -- a slanted sail in four cloths, wider toward the foot
		local drop = 7 + k * 6
		box(Vector3.new(0.4, drop, 3.8), moored * CFrame.new(0, 40 - k * 4 - drop / 2, -0.9 + k * 3.9), TEAL, false)
	end

	-- The waterwheel, standing in the pond.
	local axle = ground(58, 96) + Vector3.yAxis * 11
	into = Kit.slot(folder, "Waterwheel", CFrame.new(axle - Vector3.yAxis * 11))
	for k = 0, 7 do
		local arm = CFrame.new(axle) * CFrame.Angles(0, 0, math.rad(k * 45))
		box(Vector3.new(1, 13, 1), arm * CFrame.new(0, 6.5, 0), POLE, false)
		box(Vector3.new(9.6, 0.8, 5), arm * CFrame.new(0, 11.9, 0), DRIFT, false)
		box(Vector3.new(0.6, 3, 6), arm * CFrame.new(0, 13, 0), WALL, false)
	end
	box(Vector3.new(1.8, 1.8, 11), CFrame.new(axle), TAR, false)
	for _, z in { -4.5, 4.5 } do
		for _, x in { -5, 5 } do
			beam(axle + Vector3.new(x, -15, z), axle + Vector3.new(0, 0.6, z), 1.4, POLE)
		end
	end
	into = folder

	-- Drying racks, nets and fish in turn: x, z, heading (deg), width
	for i, n in
		{ { -94, 54, 25, 12 }, { -32, 75, -10, 9 }, { 32, 75, 15, 11 }, { 94, 52, -30, 14 }, { -44, -62, 40, 10 } }
	do
		local cf = CFrame.new(ground(n[1], n[2])) * CFrame.Angles(0, math.rad(n[3]), 0)
		local half = n[4] / 2
		for _, x in { -half, half } do
			beam(cf * Vector3.new(x, -1, 0), cf * Vector3.new(x * 0.9, 11, 0), 0.8, POLE)
		end
		beam(cf * Vector3.new(-half - 1, 10, 0), cf * Vector3.new(half + 1, 10, 0), 0.6, POLE)
		if i % 2 == 0 then
			for x = -half + 1.2, half - 1.2, 2.1 do
				small(
					box(Vector3.new(0.35, 2.8, 1), cf * CFrame.new(x, 8.2, 0) * CFrame.Angles(0, x, 0.06), FISH, false)
				)
			end
			continue
		end
		for x = -half + 1.5, half - 1.5, 2.6 do
			small(beam(cf * Vector3.new(x, 10, 0), cf * Vector3.new(x, 2 + x % 3, 1.5), 0.2, ROPE, false))
		end
		for y = 4, 8, 2 do
			local z = (10 - y) * 0.18
			small(beam(cf * Vector3.new(-half, y, z), cf * Vector3.new(half, y, z), 0.2, ROPE, false))
		end
	end

	-- Hide tents, two sides leaning on a ridge pole with crossed poles at both ends: x, z, width
	for i, tent in { { -102, -66, 15 }, { 2, -80, 12 }, { 113, -50, 17 } } do
		local cf = CFrame.new(ground(tent[1], tent[2])) * CFrame.Angles(0, math.rad(i * 65), 0)
		local width, tall = tent[3], tent[3] * 0.62
		for _, s in { -1, 1 } do
			local lean = CFrame.new(s * width / 4, tall / 2, 0) * CFrame.Angles(0, 0, s * math.atan2(width / 2, tall))
			box(Vector3.new(0.5, math.sqrt(tall ^ 2 + (width / 2) ^ 2) + 0.6, width), cf * lean, HIDE)
			local gable = CFrame.new(s * width / 4, tall / 2, 0) * CFrame.Angles(0, -s * math.pi / 2, 0)
			wedge(Vector3.new(width - 2.4, tall, width / 2), cf * gable, HIDE)
			crossed(cf * CFrame.new(0, tall, s * (width / 2 - 0.5)), 2.6)
		end
		box(Vector3.new(2.8, 4.6, 0.3), cf * CFrame.new(0, 2.3, width / 2 - 1.1), TEAL, false)
	end

	-- The landmark: a ship's mast with two teal sails, rope stays and a small boat lashed to its head.
	local base = ground(-34, 16)
	local function high(x: number, y: number, z: number?): Vector3
		return base + Vector3.new(x, y, z or 0)
	end
	into = Kit.slot(folder, "RiverbendMast", CFrame.new(base))
	paint(Kit.column(into, "Piece", high(0, -2), 98, 3.5, POLE.look, true), POLE)
	for _, sail in { { 88, 52, 32 }, { 52, 40, 20 } } do -- yard height, yard length, drop
		local yard, across, drop = sail[1], sail[2], sail[3]
		beam(high(-across / 2, yard), high(across / 2, yard), 1.4, POLE, false)
		beam(high(-across / 2 + 2, yard - drop, 1.8), high(across / 2 - 2, yard - drop, 1.8), 0.9, POLE, false)
		local cloth = (across - 5) / 4
		for k = 0, 3 do -- four cloths, the inner two pushed out by the wind
			local x = (k - 1.5) * cloth
			local belly = CFrame.new(high(x, yard - drop / 2, 3 - math.abs(x) * 0.07))
			box(Vector3.new(cloth + 0.2, drop, 0.5), belly * CFrame.Angles(0, x * 0.011, 0), TEAL, false)
		end
	end
	for _, y in { 9, 33, 54, 90 } do -- rope lashings
		box(Vector3.new(4.1, 1.6, 4.1), CFrame.new(high(0, y)) * CFrame.Angles(0, y, 0), ROPE, false)
	end
	for _, s in { -1, 1 } do
		beam(high(s * 6, -1), high(s * 0.6, 11), 1.3, POLE)
		beam(high(0, -1, s * 6), high(0, 11, s * 0.6), 1.3, POLE)
		small(beam(high(0, 92), high(s * 14, 0, -16), 0.3, ROPE, false))
		small(beam(high(0, 92), high(s * 16, 0, 12), 0.3, ROPE, false))
		lantern(high(s * 25, 85.6))
	end
	hull(CFrame.new(high(0, 99)) * CFrame.Angles(0, math.rad(90), math.pi), 22, 6, 3, PAINTS[1], false, false)
	into = folder

	-- The second tall shape: two hulls stood on end back to back on stilts, a teal pennant above. A lookout.
	local watch = ground(32, -94)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			beam(watch + Vector3.new(x * 9, -2, z * 9), watch + Vector3.new(x * 3.5, 36, z * 3.5), 1.4, POLE)
		end
		beam(watch + Vector3.new(-6.6, 14, x * 6.6), watch + Vector3.new(4.8, 27, x * 4.8), 0.8, POLE, false)
		beam(watch + Vector3.new(x * 6.6, 14, 6.6), watch + Vector3.new(x * 4.8, 27, -4.8), 0.8, POLE, false)
	end
	box(Vector3.new(11, 1, 11), CFrame.new(watch + Vector3.new(0, 36, 0)), DRIFT)
	pane(Vector3.new(2.4, 4, 10.4), CFrame.new(watch + Vector3.new(0, 43, 0)), Glow.NIGHT_WINDOW)
	for _, turn in { 0, math.pi } do
		hull(
			CFrame.new(watch + Vector3.new(0, 53, 0)) * CFrame.Angles(0, turn, 0) * CFrame.Angles(math.pi / 2, 0, 0),
			34,
			13,
			5,
			PAINTS[2],
			false,
			false
		)
	end
	post(watch + Vector3.new(0, 68, 0), 16, 0.8, POLE, false)
	box(Vector3.new(12, 6, 0.4), CFrame.new(watch + Vector3.new(6.4, 81, 0)), TEAL, false)

	-- Two banner poles where the road from the southern seal circle comes in from the west; the road itself stays open.
	for _, z in { -36, -2 } do
		local at = ground(-122, z)
		local side = if z < -20 then -1 else 1
		post(at, 20, 1.2, POLE)
		beam(at + Vector3.new(0, 18.8, -side), at + Vector3.new(0, 18.8, side * 5.4), 0.6, POLE, false)
		box(Vector3.new(0.4, 9, 4), CFrame.new(at + Vector3.new(0, 14, side * 2.9)), TEAL, false)
	end

	-- Reeds where the water ends: each starts in the water at x, z and walks along its heading (deg) to the shore.
	for i, r in
		{
			{ 0, 122, 8 },
			{ 0, 122, 58 },
			{ 0, 122, 101 },
			{ 0, 122, 128 },
			{ 0, 122, 160 },
			{ -76, 42, 165 },
			{ -85, 2, 200 },
			{ -86, -36, 170 },
			{ -84, -80, 20 },
			{ 69, 44, 60 },
			{ 95, -30, 190 },
			{ 86, -56, 20 },
			{ 84, -92, 180 },
		}
	do
		local way = Vector2.new(math.cos(math.rad(r[3])), math.sin(math.rad(r[3])))
		local p = centre + Vector2.new(r[1], r[2])
		local function wet(): boolean
			for _, d in digs do
				if (p - d.at).Magnitude < d.radius then
					return true
				end
			end
			return false
		end
		while wet() do
			p += way
		end
		local cf = CFrame.new(p.X, water, p.Y) * CFrame.Angles(0, i * 2.4, 0)
		small(box(Vector3.new(5, 2.6, 2.4), cf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0.15, 0, 0.1), STEM, false))
		for k = -1, 1, 2 do
			local lean = CFrame.Angles(k * 0.12, 0, -k * 0.16)
			small(
				box(Vector3.new(0.5, 7 + (i + k) % 3, 0.5), cf * CFrame.new(k * 1.7, 2.6, k * 0.5) * lean, STEM, false)
			)
		end
	end

	-- Kit.furnish names its pieces by a grey: 150 paving, 128 stall counters (solid) and benches, 90 posts, 205 the board
	Kit.furnish(V, function(x: number, z: number)
		return ground(x - centre.X, z - centre.Y).Y
	end, function(size: Vector3, cf: CFrame, grey: number, collide: boolean?)
		if grey == 128 and collide then
			for _, x in { -2.2, 0, 2.2 } do -- the catch laid out on the counter
				small(
					box(Vector3.new(0.9, 0.5, 1.9), cf * CFrame.new(x, 1.75, 0) * CFrame.Angles(0, x, 0), FISH, false)
				)
			end
		end
		return box(size, cf, if grey == 150 then STONE elseif grey == 90 then POLE else DRIFT, collide)
	end, rgb(176, 164, 140)) -- river gravel

	-- read the water back: under each deck's middle, and beside it where it shows
	local under, beside = 0, 0
	local function isWater(at: Vector3, surface: number): boolean
		local hit = workspace:Raycast(Vector3.new(at.X, surface + 3, at.Z), Vector3.new(0, -12, 0), params)
		return hit ~= nil and hit.Material == Enum.Material.Water
	end
	for _, pool in pools do
		local mid, side, surface = pool.mid, pool.side, pool.surface
		under += if isWater(mid, surface) then 1 else 0
		beside += if isWater(mid + side, surface) or isWater(mid - side, surface) then 1 else 0
	end

	-- the open water too: at the wheel, off each jetty head and across the pond, then along the arms
	local open = { { 58, 96 }, { -36, 130 }, { 8, 146 }, { 42, 122 }, { -46, 122 }, { 0, 108 }, { 46, 140 } }
	local ponded, flowing = 0, 0
	for _, p in open do
		ponded += if isWater(Vector3.new(centre.X + p[1], 0, centre.Y + p[2]), water) then 1 else 0
	end
	for _, r in reaches do
		flowing += if isWater(Vector3.new(r.at.X, 0, r.at.Y), r.surface) then 1 else 0
	end

	return `{count} parts, mast to y {math.round(base.Y + 99)}, water under {under}/{#pools} decks, beside {beside}, `
		.. `pond {ponded}/{#open}, arms {flowing}/{#reaches}`
end
