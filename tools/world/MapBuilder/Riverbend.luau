--!strict
-- Riverbend, the beastfolk fishing village (docs/spec/PHASE1.md): stilt houses of three kinds (long and low with a side
-- roof, two floors under a steep roof, a hut under an upturned boat), plank walks, jetties, painted boats, drying nets
-- and fish, one tall mast and a boat lookout, so the outline alone reads at 300 studs. Each kind has its trade on the
-- deck: net menders under the long roofs, fish curers in the tall houses, paddle makers under the boats. At night lamps
-- line the walks, every deck has its own and the windows are lit. Parts only: each *Slot model waits for its mesh. Run
-- MapBuilder("Riverbend"); it rebuilds Workspace.Map.Riverbend.Grey and digs the terrain pond south of the village: a
-- spring in the rocks feeds the west arm, the water goes round under the houses, deepens to a dark middle and leaves by
-- the east arm under a rock shelf. It touches nothing else. Run it again after a terrain rebuild, which removes the water.
local P = require(script.Parent.HubParts)

type Dig = { at: Vector2, radius: number, surface: number, depth: number, bank: number, shore: Enum.Material }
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

	-- Every round of water, collected first (heights are read before anything is dug) and dug in one go below. The shore
	-- material reaches `bank` studs past the water, so grass, sand, mud and rock take turns along the rim.
	local M = Enum.Material
	local digs: { Dig } = {}
	local function dig(
		x: number,
		z: number,
		radius: number,
		surface: number,
		depth: number,
		bank: number,
		shore: Enum.Material
	): Dig
		local round: Dig = {
			at = centre + Vector2.new(x, z),
			radius = radius,
			surface = surface,
			depth = depth,
			bank = bank,
			shore = shore,
		}
		table.insert(digs, round)
		return round
	end
	dig(POND.X, POND.Y, RADIUS, water, DEPTH, 1, M.Grass)
	-- the middle drops in two steps to a dark bed; the ground under the village is only 20 studs thick
	dig(-8, 158, 42, water, 9, 2, M.Mud)
	dig(-12, 166, 28, water, 14, 2, M.Slate)
	-- bays round the south half, so the shore is no drawn circle (the north half runs under the houses)
	local BAYS: { { bank: number, shore: Enum.Material } } = {
		{ bank = 9, shore = M.Sand },
		{ bank = 1, shore = M.Grass },
		{ bank = 4, shore = M.Rock },
		{ bank = 1, shore = M.Grass },
		{ bank = 7, shore = M.Mud },
	}
	for k = 0, 8 do
		local a = math.rad(k * 22.5 + (k * 37) % 13)
		local mid = POND + Vector2.new(math.cos(a), math.sin(a)) * (RADIUS - 6 + (k * 29) % 11)
		local bay = BAYS[1 + k % #BAYS]
		dig(mid.X, mid.Y, 10 + (k * 7) % 12, water, DEPTH, bay.bank, bay.shore)
	end
	-- Two arms along the house lines: the stream comes in down the west one from a spring in the rocks, and leaves by the
	-- east one under a rock shelf. Offsets x, z, half width; they keep off the doors, stalls, meeting place, work and
	-- guard spots.
	local ARMS = {
		{
			{ -58, 58, 11 },
			{ -76, 42, 11 },
			{ -83, 16, 9 },
			{ -85, -6, 10 },
			{ -86, -28, 11 },
			{ -81, -53, 12 },
			{ -84, -80, 6 },
			{ -79, -97, 6 },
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
			{ 90, -118, 4 },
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
				local side = BAYS[1 + (#reaches // 5) % #BAYS]
				local radius = a[3] + (b[3] - a[3]) * n / steps
				local surface = math.min(water, ground(p.X, p.Y).Y)
				table.insert(reaches, dig(p.X, p.Y, radius, surface, DEPTH, math.min(side.bank, 3), side.shore))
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
	local CREAM: Finish = { look = "CreamCanvas", tones = { rgb(234, 224, 198) } }
	local FISH: Finish = { look = "Cloth", tones = { rgb(158, 172, 178), rgb(186, 160, 134), rgb(138, 154, 164) } }
	local STEM: Finish = { look = "Cloth", tones = { rgb(128, 150, 74), rgb(160, 164, 88), rgb(104, 132, 66) } }
	-- by day panes are the capital's blue grey and lamps its pale horn (CapitalStreet): GlowConfig's dark glass read as black
	-- holes in Play; NightGlow keeps whatever the day look is
	local PANE: Finish = { look = "Glass", tones = { rgb(62, 74, 92) } }
	local LAMP: Finish = { look = "Glass", tones = { rgb(214, 194, 158) } }
	local FOAM: Finish = { look = "Cloth", tones = { rgb(232, 243, 244) } }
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
	local function box(size: Vector3, cf: CFrame, finish: Finish, collide: boolean?, name: string?): BasePart
		return paint(Kit.part(into, name or "Board", size, cf, finish.look, collide), finish)
	end
	local function wedge(size: Vector3, cf: CFrame, finish: Finish, collide: boolean?, name: string?): BasePart
		return paint(Kit.wedge(into, name or "Gable", size, cf, finish.look, collide), finish)
	end
	local function small(part: BasePart)
		Kit.small(folder, part)
	end
	local function beam(a: Vector3, b: Vector3, thick: number, finish: Finish, collide: boolean?): BasePart
		return box(Vector3.new(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), finish, collide, "Pole")
	end
	-- An upright square post standing on `at`.
	local function post(at: Vector3, height: number, thick: number, finish: Finish, collide: boolean?): BasePart
		return box(
			Vector3.new(thick, height, thick),
			CFrame.new(at + Vector3.yAxis * height / 2),
			finish,
			collide,
			"Post"
		)
	end
	-- A walkable plank from a to b, both on its top face, between two dark edge boards unless `plain`.
	local function plank(a: Vector3, b: Vector3, width: number, plain: boolean?)
		local cf, long = CFrame.lookAt((a + b) / 2, b), (b - a).Magnitude
		box(Vector3.new(width, 0.6, long), cf * CFrame.new(0, -0.3, 0), DRIFT, nil, "Plank")
		if plain then
			return
		end
		for _, s in { -1, 1 } do
			local edge = cf * CFrame.new(s * (width / 2 + 0.2), -0.35, 0)
			small(box(Vector3.new(0.5, 0.9, long - 0.2), edge, TAR, false, "PlankEdge"))
		end
		-- cross boards, no two as long or as straight as the next: the walk looks crooked and stays level underfoot
		for n = 0, (long - 4) // 8 do
			local k = n * 3 % 5 - 2
			local slat = CFrame.new(k * 0.25, 0.04 + n * 0.02, n * 8 + 3 - long / 2) * CFrame.Angles(0, k * 0.07, 0)
			small(box(Vector3.new(width + 1.7 + k % 2, 0.3, 2.3 + k * 0.3), cf * slat, DRIFT, false, "PlankSlat"))
		end
	end
	-- Glass that NightGlow lights.
	local function pane(size: Vector3, cf: CFrame, color: Color3, finish: Finish?): BasePart
		local part = box(size, cf, finish or PANE, false, "Glass")
		P.night(part, color)
		return part
	end
	-- A lamp hanging at `at`; with a range it is one of the few that light the ground and the water.
	local function lantern(at: Vector3, range: number?, scale: number?)
		local k = scale or 1
		local glass = pane(Vector3.new(1.1, 1.5, 1.1) * k, CFrame.new(at), Glow.NIGHT_LAMP, LAMP)
		if range then
			Kit.light(glass, Glow.NIGHT_LAMP, range, 1.4)
		end
		small(box(Vector3.new(1.6, 0.4, 1.6) * k, CFrame.new(at + Vector3.yAxis * 0.9 * k), TAR, false, "LampCap"))
	end
	local function lampPost(at: Vector3, range: number?)
		post(at - Vector3.yAxis * 4, 11.5, 0.7, POLE)
		lantern(at + Vector3.yAxis * 8.2, range)
	end
	-- A boat hull, keel up and pointed at both ends: a painted strake over a narrower tarred bottom. `cf` is the middle
	-- of the gunwale, the keel runs along its Z. Turned over (roll pi) it is a boat; `open` shows its inside. `bottom` is
	-- for a hull that shows its bottom as a face.
	local function hull(
		cf: CFrame,
		length: number,
		width: number,
		height: number,
		strake: Finish,
		open: boolean,
		collide: boolean?,
		bottom: Finish?
	)
		local t = height / 2
		for i, scale in { 1, 0.66 } do
			local finish = if i == 1 then strake else bottom or TAR
			local w, mid, tip = width * scale, length * (0.54 - i * 0.04), length * (0.28 - i * 0.03)
			local y = (i - 0.5) * t
			box(Vector3.new(w, t, mid), cf * CFrame.new(0, y, 0), finish, collide, "Hull")
			for _, yaw in { 0, math.pi } do
				for _, s in { -1, 1 } do
					local half = cf * CFrame.Angles(0, yaw, 0) * CFrame.new(s * w / 4, y, -(mid + tip) / 2)
					wedge(
						Vector3.new(t, w / 2, tip),
						half * CFrame.Angles(0, 0, -s * math.pi / 2),
						finish,
						collide,
						"Hull"
					)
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
	-- A round tub, coil or bundle standing on `cf`: two crossed boxes, a quarter of a cylinder's triangles.
	local function drum(name: string, cf: CFrame, height: number, across: number, finish: Finish)
		for _, size in { Vector3.new(across, height, across * 0.72), Vector3.new(across * 0.72, height - 0.1, across) } do
			small(box(size, cf * CFrame.new(0, height / 2, 0), finish, false, name))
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
	-- A gable roof: `cf` is the middle of the wall top with the ridge along Z. The `swept` ends run `tip` studs past the
	-- walls and turn up like a boat's, with crossed poles over them; the other ends stop just past the gable.
	type Roof = { pitch: number, eave: number, tip: number, swept: { number }, finish: Finish }
	local SWEEP = 0.24
	local function roof(cf: CFrame, long: number, wide: number, r: Roof)
		local ridge, across = wide / 2 * math.tan(r.pitch), (wide / 2 + r.eave) / math.cos(r.pitch)
		local top = cf * CFrame.new(0, ridge, 0)
		local function cover(at: CFrame, length: number)
			for _, s in { -1, 1 } do
				box(
					Vector3.new(across, 1, length),
					at * CFrame.Angles(0, 0, -s * r.pitch) * CFrame.new(s * across / 2, 0.5, 0),
					r.finish,
					nil,
					"Roof"
				)
			end
			box(Vector3.new(1.9, 1, length + 0.3), at * CFrame.new(0, 1, 0), TAR, false, "RoofRidge")
		end
		local from, to = -long / 2 - 1.5, long / 2 + 1.5
		for _, e in r.swept do
			-- each end laps 2 studs under the middle, which closes the gap that the sweep opens at the eaves
			local joint = top * CFrame.new(0, 0, e * (long / 2 - 1)) * CFrame.Angles(-e * SWEEP, 0, 0)
			cover(joint * CFrame.new(0, 0, e * (r.tip / 2 - 1)), r.tip + 2)
			crossed(joint * CFrame.new(0, 1, e * (r.tip - 1.6)), 3 + wide / 14)
			if e < 0 then
				from += 2.5
			else
				to -= 2.5
			end
		end
		cover(top * CFrame.new(0, 0, (from + to) / 2), to - from)
		for _, e in { -1, 1 } do
			wedge(
				Vector3.new(long, ridge, wide / 2),
				cf * CFrame.new(e * wide / 4, ridge / 2, 0) * CFrame.Angles(0, -e * math.pi / 2, 0),
				WALL
			)
		end
	end

	-- Three kinds of house, told apart by outline: Long is low and wide with a side roof on posts at one end, Tall has an
	-- upper floor that juts out under a steep roof, Boat is a hut with an open porch under an upturned boat.
	-- One per Villages home: `turn` is the heading out from the door spot (deg), `up` the deck's height, `slope` the
	-- ramp's run per stud of rise (at most about 29 degrees), `ramp` how far to the side it meets the deck, `shift` how
	-- far the deck is moved to the side, `side` the end with the side roof or the back corner with the lamp.
	type House = {
		kind: string,
		turn: number,
		up: number,
		width: number,
		depth: number,
		slope: number,
		ramp: number,
		shift: number,
		side: number,
		finish: Finish,
	}
	-- stylua: ignore
	local HOUSES: { House } = {
		{ kind = "Long", turn = 245, up = 6, width = 32, depth = 23, slope = 1.8, ramp = -8, shift = 1, side = -1, finish = REED },
		{ kind = "Tall", turn = 135, up = 7.2, width = 18, depth = 21, slope = 2.4, ramp = 5, shift = 0, side = -1, finish = HIDE },
		{ kind = "Boat", turn = 80, up = 4.8, width = 17, depth = 23, slope = 2, ramp = 0, shift = 0, side = 1, finish = PAINTS[3] },
		{ kind = "Long", turn = 14, up = 6.6, width = 29, depth = 22, slope = 1.8, ramp = 8, shift = 2.5, side = 1, finish = HIDE },
		{ kind = "Boat", turn = 6, up = 5.4, width = 16, depth = 21, slope = 1.9, ramp = -4, shift = 0, side = -1, finish = PAINTS[1] },
		{ kind = "Tall", turn = 318, up = 8.4, width = 17, depth = 19.5, slope = 2.2, ramp = 3, shift = 0, side = 1, finish = REED },
	}
	local pools: { Pool } = {}
	for i, h in HOUSES do
		local door: Vector2 = V.homes[i] - centre
		local foot = ground(door.X, door.Y)
		local up, width, depth, side = h.up, h.width, h.depth, h.side
		local out = Vector3.new(math.cos(math.rad(h.turn)), 0, math.sin(math.rad(h.turn)))
		local run = up * h.slope
		-- local frame at the door spot, at deck height: -Z runs out from the ramp foot; `deck` is the deck's front edge
		local frame = CFrame.lookAt(foot, foot + out) + Vector3.yAxis * up
		local deck = frame * CFrame.new(h.shift, 0, -run)
		-- water under the deck that shows past its edges, short of the door spot so the walk in stays dry
		local under = deck * Vector3.new(0, -up, -depth / 2)
		local surface = math.min(water, foot.Y) -- never a block of water standing above its ground
		local reach = (if h.kind == "Long" then depth else math.max(width, depth)) / 2 + 5
		local rounds: { number } = if h.kind == "Long" then { -6, 6 } else { 0 }
		for _, s in rounds do
			local mid = under + frame.RightVector * s
			local radius = math.min(reach, run + depth / 2 - 5)
			dig(mid.X - centre.X, mid.Z - centre.Y, radius, surface, DEPTH, 2, M.Mud)
		end
		table.insert(pools, { mid = under, side = frame.RightVector * (width / 2 + 3), surface = surface })

		local house = Kit.slot(folder, "RiverbendHouse" .. h.kind, CFrame.lookAt(foot, foot + out))
		house:SetAttribute("Roof", h.kind)
		into = house
		plank(foot, frame * Vector3.new(h.ramp, 0, -run), 5, true)
		box(Vector3.new(width, 1, depth), deck * CFrame.new(0, -0.5, -depth / 2), DRIFT, nil, "Deck")
		-- `top` is over the deck; the stilts stand in the water
		local function stilt(x: number, z: number, top: number)
			local head = deck * Vector3.new(x, top, z)
			post(Vector3.new(head.X, foot.Y - 4, head.Z), head.Y - foot.Y + 4, 1.2, POLE)
		end
		for _, s in { -1, 1 } do
			local x = s * (width / 2 - 1)
			local lamp = s == side and h.kind ~= "Long"
			stilt(x, -1, 4.4)
			stilt(x, 1 - depth, if lamp then 8 else 4.4)
			if lamp then
				lantern(deck * Vector3.new(x, 9.2, 1 - depth), nil, 1.7)
			end
			if h.kind == "Long" then
				stilt(0, if s < 0 then -1 else 1 - depth, -1)
			else
				stilt(x, -depth / 2, 3.2)
			end
			beam(deck * Vector3.new(x, 2.9, -1), deck * Vector3.new(x, 2.9, 1 - depth), 0.5, POLE)
		end
		-- a painted prow with an animal's head looks out from one front corner of every deck
		local neck = deck * CFrame.new(-side * (width / 2 - 1), 4, -0.6) * CFrame.Angles(0.26, 0, 0)
		local coat = PAINTS[1 + i % #PAINTS]
		box(Vector3.new(1, 5.4, 1.3), neck * CFrame.new(0, 2.4, 0), coat, false, "ProwNeck")
		local head = neck * CFrame.new(0, 5.2, 0.7) * CFrame.Angles(-0.1, math.pi, 0)
		small(wedge(Vector3.new(1.5, 1.5, 3 + i % 3 * 0.5), head, coat, false, "ProwHead"))
		small(box(Vector3.new(1.7, 0.4, 0.4), head * CFrame.new(0, 0.1, 0.5), CREAM, false, "ProwEyes"))
		small(wedge(Vector3.new(0.4, 2.2, 1.6), head * CFrame.new(0, 1.1, 1.1), TEAL, false, "ProwCrest"))

		-- a lit window in the wall that faces `turn` (0 is the front)
		local function window(x: number, y: number, z: number, turn: number, wide: number)
			pane(Vector3.new(wide, 3, 0.3), deck * CFrame.new(x, y, z) * CFrame.Angles(0, turn, 0), Glow.NIGHT_WINDOW)
		end
		local function doorway(x: number, z: number)
			box(Vector3.new(3.6, 6, 0.4), deck * CFrame.new(x, 3, z + 0.2), TEAL, false, "Door")
			box(Vector3.new(5, 0.7, 0.8), deck * CFrame.new(x, 6.4, z + 0.3), POLE, false, "DoorLintel")
		end
		local front = -5 -- a porch 5 deep in front of the door
		if h.kind == "Long" then
			local wall, deep, whole = 7.5, depth - 9, width - 3
			local long = whole - 8 -- the last 8 studs are the open bay under the side roof
			local x, mid, back = -side * 4, front - deep / 2, front - deep
			box(Vector3.new(long, wall, deep), deck * CFrame.new(x, wall / 2, mid), WALL, nil, "Walls")
			for _, s in { -1, 1 } do
				for _, z in { front, back } do
					box(Vector3.new(1, wall, 1), deck * CFrame.new(x + s * long / 2, wall / 2, z), POLE, false)
				end
				window(x + s * long * 0.32, 4.4, front, 0, 3.4)
				window(x + s * long * 0.27, 4.4, back, 0, 3.4)
			end
			doorway(x, front)
			window(-side * whole / 2, 4.4, mid, math.pi / 2, 4)

			local onWall = deck * CFrame.new(x, wall, mid) * CFrame.Angles(0, math.pi / 2, 0)
			into = Kit.slot(house, "RiverbendRoofLong", onWall)
			local shape: Roof = { pitch = math.atan(0.55), eave = 3.6, tip = 8, swept = { -side }, finish = h.finish }
			roof(onWall, long, deep, shape)
			-- the side roof falls away from the gable onto two posts
			local near, far =
				Vector3.new(side * (whole / 2 - 8), wall + 0.6, mid), Vector3.new(side * (whole / 2 + 2.5), 5.2, mid)
			local slab = CFrame.lookAt(deck * near:Lerp(far, 0.5), deck * far)
			box(
				Vector3.new(deep + 3, 0.8, (far - near).Magnitude),
				slab,
				if h.finish == REED then HIDE else REED,
				nil,
				"Roof"
			)
			into = house
			for _, z in { front - 0.5, back + 0.5 } do
				box(Vector3.new(0.9, 5.6, 0.9), deck * CFrame.new(side * whole / 2, 2.8, z), POLE)
			end
			beam(
				deck * Vector3.new(side * whole / 2, 5.2, front + 1),
				deck * Vector3.new(side * whole / 2, 5.2, back - 1),
				0.7,
				POLE,
				false
			)
			-- the net menders' bay: a net with its floats between the posts, crab pots and a coil of rope
			local outer = side * whole / 2
			for k = 0, 4 do
				local z = front - 1.5 - k * (deep - 3) / 4
				local hem = Vector3.new(outer + side * 0.7, 0.8 + k % 2 * 0.8, z - 0.8)
				small(beam(deck * Vector3.new(outer, 5, z), deck * hem, 0.2, ROPE, false))
			end
			for y = 2, 3.6, 1.6 do
				local x0 = outer + side * (5 - y) * 0.16
				small(beam(deck * Vector3.new(x0, y, front - 1), deck * Vector3.new(x0, y, back + 1), 0.2, ROPE, false))
			end
			for k = 0, 2 do
				local float = CFrame.new(outer + side * 0.5, 4.9 - k % 2 * 0.4, front - 2.6 - k * 3.9)
				small(box(Vector3.new(1, 1, 1.4), deck * float * CFrame.Angles(k, k, 0), PAINTS[1 + k], false, "Float"))
			end
			for k, p in { { 0, 0 }, { 2.5, 0.3 }, { 1.1, 1.6 } } do
				local pot = CFrame.new(outer - side * 5.4, 0.75 + p[2], back + 1.6 + p[1])
					* CFrame.Angles(0, k * 0.3, 0)
				small(box(Vector3.new(2.3, 1.5, 2), deck * pot, REED, false, "CrabPot"))
				small(box(Vector3.new(2.5, 0.35, 2.2), deck * pot, TAR, false, "CrabPotHoop"))
			end
			drum("RopeCoil", deck * CFrame.new(outer - side * 3.4, 0, front - 1.4), 0.9, 2.4, ROPE)
			-- the lamp hangs under the swept end, out over the water
			lantern(deck * Vector3.new(-side * (whole / 2 + 4), wall + deep * 0.275 - 0.8, mid), nil, 1.7)
		elseif h.kind == "Tall" then
			local wide, deep, low, high = width - 7, depth - 9, 8.5, 8
			local mid, floor = front - deep / 2, low + 0.8
			local x, z = wide / 2 + 1.75, deep / 2 + 1.75 -- the upper floor's half width and half depth
			box(Vector3.new(wide, low, deep), deck * CFrame.new(0, low / 2, mid), WALL, nil, "Walls")
			box(Vector3.new(2 * x + 0.8, 0.8, 2 * z + 0.8), deck * CFrame.new(0, low + 0.4, mid), TAR)
			box(Vector3.new(2 * x, high, 2 * z), deck * CFrame.new(0, floor + high / 2, mid), DRIFT, nil, "Walls")
			for _, s in { -1, 1 } do
				for _, e in { -1, 1 } do
					box(
						Vector3.new(0.9, low, 0.9),
						deck * CFrame.new(s * (x - 0.5), low / 2, mid + e * (z - 0.5)),
						POLE
					)
				end
				window(s * x, floor + 4.2, mid, math.pi / 2, 4)
				window(0, floor + 4.2, mid + s * z, 0, 5)
			end
			doorway(side * 1.6, front)
			window(-side * 2.9, 4.4, front, 0, 2.6)
			window(0, 4.4, front - deep, 0, 4)
			box(Vector3.new(4.4, 3.4, 0.3), deck * CFrame.new(0, floor + 0.7, mid + z + 0.2), TEAL, false)

			-- the fish curers' side: the catch hangs in the shade of the upper floor over a salt tub, reeds dry opposite
			local line = -side * (x - 0.4)
			beam(
				deck * Vector3.new(line, low - 0.9, mid - z),
				deck * Vector3.new(line, low - 0.9, mid + z),
				0.4,
				POLE,
				false
			)
			for k = 0, 4 do
				local fish = CFrame.new(line, low - 2.5 - k % 2 * 0.3, mid + (k - 2) * 2.3)
					* CFrame.Angles(0, k * 0.5, 0.06)
				small(box(Vector3.new(0.4, 2.8 + k % 2 * 0.6, 1.1), deck * fish, FISH, false, "Fish"))
			end
			drum("SaltTub", deck * CFrame.new(-side * (x - 0.6), 0, mid + 1), 2, 2.4, WALL)
			for k = 0, 1 do
				local lean = CFrame.new(side * (x - 0.3), 0, mid - 1.6 + k * 2.6)
					* CFrame.Angles(k * 0.1, 0, side * 0.12)
				drum("ReedBundle", deck * lean, 6 - k * 1.2, 1.4, REED)
			end

			local onWall = deck * CFrame.new(0, floor + high, mid)
			into = Kit.slot(house, "RiverbendRoofTall", onWall)
			roof(
				onWall,
				2 * z,
				2 * x,
				{ pitch = math.atan(1.2), eave = 2, tip = 5, swept = { -1, 1 }, finish = h.finish }
			)
		else
			local wall, wide, deep = 7, width - 7, 10
			local back = 2.5 - depth
			local hut = back + deep -- the hut's front; the porch in front of it is open
			box(Vector3.new(wide, wall, deep), deck * CFrame.new(0, wall / 2, back + deep / 2), WALL, nil, "Walls")
			doorway(side * 1.6, hut)
			window(-side * 2.8, 4.2, hut, 0, 2.4)
			window(0, 4.2, back, 0, 4)
			for _, s in { -1, 1 } do
				window(s * wide / 2, 4.2, back + deep / 2, math.pi / 2, 4)
				box(Vector3.new(0.9, wall, 0.9), deck * CFrame.new(s * 4.2, wall / 2, -2.6), POLE)
			end
			-- the paddle makers' porch: finished paddles on the wall, one on the bench with its paint, floats on a post
			local function paddle(cf: CFrame, blade: Finish)
				small(box(Vector3.new(0.35, 5.4, 0.35), cf, POLE, false, "PaddleShaft"))
				small(box(Vector3.new(0.25, 2.2, 1.2), cf * CFrame.new(0, 3.2, 0), blade, false, "PaddleBlade"))
			end
			for k = 0, 2 do
				local lean = CFrame.new(side * (wide / 2 + 0.7), 3, hut - 0.9 - k * 1.1)
					* CFrame.Angles(0, 0, side * 0.15)
				paddle(deck * lean, PAINTS[1 + (i + k) % #PAINTS])
			end
			local bench = deck * CFrame.new(-side * (width / 2 - 3), 0, hut + 3.4)
			small(box(Vector3.new(1.6, 0.4, 5), bench * CFrame.new(0, 2, 0), DRIFT, false, "PaddleBench"))
			small(box(Vector3.new(1, 1.9, 3.4), bench * CFrame.new(0, 0.95, 0), POLE, false, "PaddleBench"))
			paddle(bench * CFrame.new(0.2, 2.4, 0.4) * CFrame.Angles(math.pi / 2, 0, math.pi / 2), PAINTS[4])
			small(box(Vector3.new(0.7, 0.8, 0.7), bench * CFrame.new(-0.3, 2.6, -1.8), PAINTS[1], false, "PaintPot"))
			for k = 0, 2 do
				local float = CFrame.new(-side * 4.2, 5.8 - k * 1.3, -1.7) * CFrame.Angles(k, k * 0.8, 0)
				small(box(Vector3.new(1.1, 1.1, 1.1), deck * float, PAINTS[1 + (i + k) % 3], false, "Float"))
			end
			local keel = deck * CFrame.new(0, wall, (back - 2.6) / 2 - 1)
			into = Kit.slot(house, "RiverbendRoofBoat", keel)
			hull(keel, depth + 4, width - 2.5, 5.5, h.finish, false)
		end
	end
	into = folder

	-- Shores and beds first for every round, then the water, so no bank fills a neighbour's water.
	local function fill(d: Dig, radius: number, bottom: number, height: number, material: Enum.Material)
		local at = Vector3.new(d.at.X, d.surface + bottom + height / 2, d.at.Y)
		workspace.Terrain:FillCylinder(CFrame.new(at), height, radius, material)
	end
	-- FillCylinder fills every voxel it touches to the brim. So the shore stops at the last full layer, and the layer the
	-- surface runs through gets its share of water here: otherwise both stand up to 4 studs over the land.
	local function settle(d: Dig)
		local floor = d.surface // 4 * 4
		local region = Region3.new(
			Vector3.new((d.at.X - d.radius) // 4 * 4, floor, (d.at.Y - d.radius) // 4 * 4),
			Vector3.new(math.ceil((d.at.X + d.radius) / 4) * 4, floor + 4, math.ceil((d.at.Y + d.radius) / 4) * 4)
		)
		local materials, shares = workspace.Terrain:ReadVoxels(region, 4)
		for x = 1, materials.Size.X do
			for z = 1, materials.Size.Z do
				if materials[x][1][z] == M.Water then
					shares[x][1][z] = (d.surface - floor) / 4
				end
			end
		end
		workspace.Terrain:WriteVoxels(region, 4, materials, shares)
	end
	for _, d in digs do
		fill(d, d.radius + d.bank, -d.depth - 4, d.depth + 4 - d.surface % 4, d.shore)
	end
	for _, d in digs do
		fill(d, math.max(d.radius - 3, 2), -d.depth - 4, 4, if d.depth > DEPTH then M.Slate else M.Mud)
	end
	for _, d in digs do
		fill(d, d.radius, -d.depth, d.depth + 4, M.Air)
	end
	for _, d in digs do
		fill(d, d.radius, -d.depth, d.depth, M.Water)
	end
	for _, d in digs do
		settle(d)
	end

	-- Rocks: offsets x, z, radius and the middle's height over the water. The spring stands at the head of the west arm,
	-- the shelf over the end of the east arm.
	local function rock(x: number, z: number, radius: number, lift: number)
		workspace.Terrain:FillBall(Vector3.new(centre.X + x, water + lift, centre.Y + z), radius, M.Rock)
	end
	for _, r in
		{
			{ -77, -116, 13, 1 },
			{ -92, -109, 8, 0 },
			{ -64, -108, 7, 0 },
			{ -84, -126, 9, 2 },
			{ 92, -121, 12, 2 },
			{ 79, -113, 7, 0 },
			{ 102, -110, 7, 0 },
		}
	do
		rock(r[1], r[2], r[3], r[4])
	end
	-- the way out under the shelf: the arm's last stretch, cut open again
	for n = #reaches - 3, #reaches do
		fill(reaches[n], reaches[n].radius, -DEPTH, DEPTH + 4, M.Air)
		fill(reaches[n], reaches[n].radius, -DEPTH, DEPTH, M.Water)
		settle(reaches[n])
	end
	-- The fall: streaks and foam only, since a sheet of any thickness showed its edges. No glow in either emitter, so both
	-- go dark with the night. It drops in a niche three voxels wide and deep: Studio swells the stones by up to a voxel.
	rock(-77.5, -110, 6, 12)
	local bed = (water // 4 - 1) * 4
	local niche = Vector3.new(centre.X - 77, bed, centre.Y - 103)
	workspace.Terrain:FillBlock(CFrame.new(niche + Vector3.yAxis * 10), Vector3.new(12, 20, 12), M.Air)
	workspace.Terrain:FillBlock(
		CFrame.new(niche + Vector3.yAxis * (water - bed) / 2),
		Vector3.new(12, water - bed, 12),
		M.Water
	)
	local lip = Vector3.new(centre.X - 77.4, water + 11.2, centre.Y - 104.6)
	local foot = lip + Vector3.new(0, -11.7, 3.2)
	local fall = box(Vector3.new(3.4, 0.3, (foot - lip).Magnitude), CFrame.lookAt((lip + foot) / 2, foot), FOAM, false)
	fall.Name = "Fall"
	fall.Transparency = 1 -- only carries the streaks
	local streaks = Instance.new("ParticleEmitter")
	streaks.Name = "Streaks"
	streaks.Texture = "rbxasset://textures/whiteCircle.png"
	streaks.EmissionDirection = Enum.NormalId.Back -- in from the carrier's top edge
	streaks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	streaks.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	streaks.Speed = NumberRange.new(4, 7)
	streaks.Acceleration = (foot - lip).Unit * 40
	streaks.Lifetime = NumberRange.new(0.58, 0.64) -- the drop takes 0.65 s
	streaks.Rate = 25
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Size = NumberSequence.new(0.7, 1.1)
	streaks.Squash = NumberSequence.new(-2) -- a dot drawn out along its motion
	streaks.Transparency = NumberSequence.new(0.35, 0.7)
	streaks.Color = ColorSequence.new(rgb(232, 246, 250))
	streaks.LightEmission = 0.1
	streaks.LightInfluence = 1
	streaks.ZOffset = 0.3
	streaks.Parent = fall
	for i, f in { { -78.8, -100.2, 5.5 }, { -75.6, -100.6, 4 } } do
		local at = centre + Vector2.new(f[1], f[2])
		local foam = paint(Kit.disc(folder, "Foam", at, water + 0.1 * i, f[3], 0.3, FOAM.look, false), FOAM)
		if i == 1 then
			local mist = Instance.new("ParticleEmitter")
			mist.Name = "Mist"
			mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
			mist.EmissionDirection = Enum.NormalId.Right -- up: a disc stands on its side
			mist.Speed = NumberRange.new(0.5, 1.5)
			mist.SpreadAngle = Vector2.new(60, 60)
			mist.Lifetime = NumberRange.new(2, 3.5)
			mist.Rate = 6
			mist.Rotation = NumberRange.new(0, 360)
			mist.RotSpeed = NumberRange.new(-10, 10)
			mist.Size = NumberSequence.new(2, 6)
			mist.Transparency = NumberSequence.new(0.75, 1)
			mist.Color = ColorSequence.new(rgb(232, 246, 250))
			mist.LightInfluence = 1
			mist.Parent = foam
		end
	end

	-- The point where the water ends, going from x, z along a heading (deg).
	local function shore(x: number, z: number, heading: number): Vector2
		local way = Vector2.new(math.cos(math.rad(heading)), math.sin(math.rad(heading)))
		local p = centre + Vector2.new(x, z)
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
		return p - centre
	end
	-- shore stones, half sunk, clear of the walks and spots
	for i, s in
		{
			{ 0, 122, 20 },
			{ 0, 122, 47 },
			{ 0, 122, 66 },
			{ 0, 122, 112 },
			{ 0, 122, 143 },
			{ 0, 122, 172 },
			{ -76, 30, 180 },
			{ -84, -80, 180 },
			{ 89, 12, 0 },
			{ 91, -44, 180 },
		}
	do
		local p = shore(s[1], s[2], s[3])
		rock(p.X, p.Y, 4 + i % 3, -1.5)
	end

	-- Stalls: the keeper stands on the spot under a striped awning with a ragged hem.
	for i, spot in V.stalls do
		local at = ground(spot.X - centre.X, spot.Y - centre.Y)
		local cf = CFrame.lookAt(at, Vector3.new(V.meeting.X, at.Y, V.meeting.Y))
		local tall, long = 9 + i, 11 + i
		for _, x in { -4.5, 4.5 } do
			box(Vector3.new(0.8, tall, 0.8), cf * CFrame.new(x, tall / 2, 3), POLE)
			beam(cf * Vector3.new(x, tall - 4, 3), cf * Vector3.new(x, tall - 1.4, -2.4), 0.5, POLE, false)
		end
		for k = 0, 3 do
			local stripe, x = if (k + i) % 2 == 0 then TEAL else CREAM, (k - 1.5) * long / 4
			local cover = cf * CFrame.new(x, tall - 0.4, 0.6) * CFrame.Angles(-0.2, 0, 0) -- low at the front
			box(Vector3.new(long / 4, 0.4, 7.4), cover, stripe, false, "Awning")
			small(
				box(
					Vector3.new(long / 4 - 0.3, 1.2 + k % 2 * 0.6, 0.3),
					cf * CFrame.new(x, tall - 1.9, -3),
					stripe,
					false,
					"AwningHem"
				)
			)
		end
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
	-- (-30, 82) out of the water. Pieces that overlap lie 0.15 apart in height: no top shares a plane with another,
	-- nor with an edge board, which stands 0.1 over its plank.
	plank(ground(-30, 76) + Vector3.yAxis * 0.15, ground(-30, 90) + Vector3.yAxis * 0.15, 9)
	local walk = { { -74, 68 }, { -36, 88 }, { 8, 92 }, { 42, 90 }, { 74, 68 } }
	for i = 1, #walk - 1 do
		local lift = Vector3.yAxis * (0.3 + i % 2 * 0.15)
		local a = ground(walk[i][1], walk[i][2]) + lift
		local b = ground(walk[i + 1][1], walk[i + 1][2]) + lift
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
				small(post(Vector3.new(start.X + x, from.Y - 10, start.Z + d), 14 + d % 3, 1.1, POLE))
			end
		end
		lampPost(start + Vector3.new(-3.4, 0, j[3] - 0.6), if j[1] == 8 then 34 else nil)
	end
	-- somebody's boots stand at the end of the east jetty beside a lantern that is lit every night
	local last = ground(42, 90) + Vector3.new(1.2, 2.8, 28.6)
	for _, x in { 0, 1.1 } do
		local boot = CFrame.new(last + Vector3.new(x, 0, x * 0.2)) * CFrame.Angles(0, x * 0.2, 0)
		small(box(Vector3.new(0.8, 1.7, 0.9), boot * CFrame.new(0, 0.85, 0), TAR, false, "Boot"))
		small(box(Vector3.new(0.8, 0.6, 0.8), boot * CFrame.new(0, 0.3, 0.8), TAR, false, "BootToe"))
	end
	lantern(last + Vector3.new(-1.7, 0.75, 0.2))
	-- the other lamps: two where the road crosses, one on the landing, one on the walk, one at the east crossing. Four
	-- lamps throw real light, each more than 60 studs from the next; the others only glow.
	lampPost(ground(-62, -34), 30)
	lampPost(ground(-98, -4.5))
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
		box(
			Vector3.new(0.4, drop, 3.8),
			moored * CFrame.new(0, 40 - k * 4 - drop / 2, -0.9 + k * 3.9),
			TEAL,
			false,
			"Sail"
		)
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
			local side = z + x * 0.01 -- the two legs cross at the axle, 0.1 apart so that no faces share a plane
			beam(axle + Vector3.new(x, -15, side), axle + Vector3.new(0, 0.6, side), 1.4, POLE)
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
					box(
						Vector3.new(0.35, 2.8, 1),
						cf * CFrame.new(x, 8.2, 0) * CFrame.Angles(0, x, 0.06),
						FISH,
						false,
						"Fish"
					)
				)
			end
			continue
		end
		for x = -half + 1.5, half - 1.5, 2.6 do
			small(beam(cf * Vector3.new(x, 10, 0), cf * Vector3.new(x, 2 + x % 2, 1.5), 0.2, ROPE, false))
		end
		for y = 4, 8, 2 do
			local z = (10 - y) * 0.18
			small(beam(cf * Vector3.new(-half, y, z), cf * Vector3.new(half, y, z), 0.2, ROPE, false))
		end
	end

	-- Striped tents, two sides leaning on a ridge pole with crossed poles at both ends: x, z, width
	for i, tent in { { -102, -66, 15 }, { 2, -80, 12 }, { 113, -50, 17 } } do
		local cf = CFrame.new(ground(tent[1], tent[2])) * CFrame.Angles(0, math.rad(i * 65), 0)
		local width, tall = tent[3], tent[3] * 0.62
		for _, s in { -1, 1 } do
			local lean = CFrame.new(s * width / 4, tall / 2, 0) * CFrame.Angles(0, 0, s * math.atan2(width / 2, tall))
			local long = math.sqrt(tall ^ 2 + (width / 2) ^ 2) + 0.6
			for k = -1, 1 do
				local stripe = if (k + i) % 2 == 0 then CREAM else TEAL
				box(Vector3.new(0.5, long, width / 3), cf * lean * CFrame.new(0, 0, k * width / 3), stripe, nil, "Tent")
			end
			local gable = CFrame.new(s * width / 4, tall / 2, 0) * CFrame.Angles(0, -s * math.pi / 2, 0)
			wedge(Vector3.new(width - 2.4, tall, width / 2), cf * gable, HIDE, nil, "TentEnd")
			crossed(cf * CFrame.new(0, tall - 1.2, s * (width / 2 - 0.5)), 2.6)
		end
		box(Vector3.new(2.8, 4.6, 0.3), cf * CFrame.new(0, 2.3, width / 2 - 1.1), TEAL, false)
	end

	-- The landmark: a ship's mast with two teal sails, rope stays and a small boat lashed to its head.
	local base = ground(-34, 16)
	local function high(x: number, y: number, z: number?): Vector3
		return base + Vector3.new(x, y, z or 0)
	end
	into = Kit.slot(folder, "RiverbendMast", CFrame.new(base))
	paint(Kit.column(into, "Mast", high(0, -2), 98, 3.5, POLE.look, true), POLE)
	for _, sail in { { 88, 52, 32 }, { 52, 40, 20 } } do -- yard height, yard length, drop
		local yard, across, drop = sail[1], sail[2], sail[3]
		beam(high(-across / 2, yard), high(across / 2, yard), 1.4, POLE, false)
		beam(high(-across / 2 + 2, yard - drop, 1.8), high(across / 2 - 2, yard - drop, 1.8), 0.9, POLE, false)
		local cloth = (across - 5) / 4
		for k = 0, 3 do -- four cloths, the inner two pushed out by the wind
			local x = (k - 1.5) * cloth
			local belly = CFrame.new(high(x, yard - drop / 2, 3 - math.abs(x) * 0.07))
			box(Vector3.new(cloth + 0.2, drop, 0.5), belly * CFrame.Angles(0, x * 0.011, 0), TEAL, false, "Sail")
		end
	end
	for _, y in { 9, 33, 54, 90 } do -- rope lashings
		box(Vector3.new(4.1, 1.6, 4.1), CFrame.new(high(0, y)) * CFrame.Angles(0, y, 0), ROPE, false)
	end
	for _, s in { -1, 1 } do
		beam(high(s * 6, -1), high(s * 0.6, 11), 1.3, POLE)
		beam(high(0, -1, s * 6), high(0, 11, s * 0.6), 1.3, POLE)
		small(beam(high(0, 92), high(s * 18, 0, -7), 0.3, ROPE, false))
		small(beam(high(0, 92), high(s * 16, 0, 12), 0.3, ROPE, false))
		lantern(high(s * 25, 86.3))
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
			false,
			DRIFT
		)
	end
	-- a teal fish on both faces: two squares on their corners, body and tail
	for _, o in { { -0.9, 4 }, { 2.6, 2.2 } } do
		local at = CFrame.new(watch + Vector3.new(o[1], 54, 0)) * CFrame.Angles(0, 0, math.pi / 4)
		small(box(Vector3.new(o[2], o[2], 10.4), at, TEAL, false, "Emblem"))
	end
	post(watch + Vector3.new(0, 68, 0), 16, 0.8, POLE, false)
	box(Vector3.new(12, 6, 0.4), CFrame.new(watch + Vector3.new(6.4, 81, 0)), TEAL, false, "Pennant")

	-- Two banner poles where the road from the southern seal circle comes in from the west; the road itself stays open.
	for _, z in { -36, -2 } do
		local at = ground(-122, z)
		local side = if z < -20 then -1 else 1
		post(at, 20, 1.2, POLE)
		beam(at + Vector3.new(0, 18.8, -side), at + Vector3.new(0, 18.8, side * 5.4), 0.6, POLE, false)
		box(Vector3.new(0.4, 9, 4), CFrame.new(at + Vector3.new(0, 14, side * 2.9)), TEAL, false, "Banner")
	end

	-- Reeds where the water ends: offsets x, z and the heading that leads to the shore.
	for i, r in
		{
			{ 0, 122, 8 },
			{ 0, 122, 34 },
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
			{ 86, -100, 0 },
		}
	do
		local p = centre + shore(r[1], r[2], r[3])
		for k = 0, 2 do
			local size = Vector3.new(0.5, 6 + (i + k * 2) % 4, 2.4)
			local around = CFrame.new(p.X, water, p.Y) * CFrame.Angles(0, i * 2.4 + k * 2.1, 0)
			small(
				wedge(
					size,
					around * CFrame.new(0, size.Y / 2 - 1, -1.3) * CFrame.Angles(-0.2, 0, 0),
					STEM,
					false,
					"Reed"
				)
			)
		end
	end

	-- Kit.furnish names its pieces by a grey: 128 stall counters (solid) and benches, 90 posts, 205 the board
	Kit.furnish(V, function(x: number, z: number)
		return ground(x - centre.X, z - centre.Y).Y
	end, function(size: Vector3, cf: CFrame, grey: number, collide: boolean?)
		if grey == 128 and collide then
			-- a cloth over the bare block
			small(box(Vector3.new(4.6, 2, 2.3), cf * CFrame.new(0, 0.56, 0), TEAL, false, "CounterCloth"))
			for _, x in { -2.2, 0, 2.2 } do -- the catch laid out on the counter
				small(
					box(
						Vector3.new(0.9, 0.5, 1.9),
						cf * CFrame.new(x, 1.75, 0) * CFrame.Angles(0, x, 0),
						FISH,
						false,
						"Fish"
					)
				)
			end
		end
		local name = if grey == 90
			then "BoardPost"
			elseif grey == 205 then "Board"
			elseif collide then "StallCounter"
			else "Bench"
		return box(size, cf, if grey == 90 then POLE else WALL, collide, name)
	end)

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

	return `{Kit.tally(folder)}, mast to y {math.round(base.Y + 99)}, water under {under}/{#pools} decks, beside {beside}, `
		.. `pond {ponded}/{#open}, arms {flowing}/{#reaches}`
end
