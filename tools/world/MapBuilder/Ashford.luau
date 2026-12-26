--!strict
-- Ashford, the dwarf village (docs/spec/PHASE1.md): low, thick stone houses banked into the ground, flat slate slabs
-- weighted with stones and fat chimneys round one great forge, so the outline alone reads at 300 studs. Matte stone,
-- turf and slate with copper trim; what glows is a flame, a window or a lantern, and only the forge fires glow by day.
-- Parts only: each *Slot model waits for its mesh. Run MapBuilder("Ashford"); it rebuilds Workspace.Map.Ashford.Grey
-- and touches nothing else.
local P = require(script.Parent.HubParts)

return function(Kit: any): string
	local V: any = Kit.shared("Villages").villageAshford
	local Glow: any = Kit.shared("GlowConfig")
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

	-- A finish is a look from aev_materials and the tones its pieces take in turn, so no two neighbours match.
	type Finish = { look: string, tones: { Color3 }, plain: boolean? } -- plain: no texture variant, so it stays light
	local rgb = Color3.fromRGB
	local STONE: Finish =
		{ look = "HStone", plain = true, tones = { rgb(198, 186, 168), rgb(186, 174, 158), rgb(210, 198, 178) } }
	local DARK: Finish =
		{ look = "DarkStone", plain = true, tones = { rgb(142, 134, 126), rgb(130, 124, 120), rgb(154, 144, 134) } }
	local ROCK: Finish = { look = "HRock", plain = true, tones = { rgb(174, 170, 152), rgb(160, 158, 144) } }
	local TURF: Finish = { look = "Moss", plain = true, tones = { rgb(120, 138, 76), rgb(108, 128, 70) } }
	local SLATE: Finish =
		{ look = "DarkStone", plain = true, tones = { rgb(124, 132, 146), rgb(112, 120, 136), rgb(136, 142, 154) } }
	local TIMBER: Finish = { look = "Timber", plain = true, tones = { rgb(190, 158, 128), rgb(172, 142, 116) } }
	local COPPER: Finish =
		{ look = "Iron", plain = true, tones = { rgb(184, 112, 66), rgb(166, 100, 60), rgb(200, 122, 68) } }
	local IRON: Finish = { look = "Iron", tones = { rgb(74, 72, 74) } }
	local CLOTH: Finish = { look = "Cloth", tones = { rgb(158, 84, 44) } }
	local COAL: Finish = { look = "Basalt", tones = { rgb(46, 43, 44), rgb(58, 54, 54) } }
	local PANE: Finish = { look = "Glass", tones = { Glow.DAY_GLASS.color } }
	local EMBER: Finish = { look = "Glow", tones = { Glow.FLAME } }

	local into: Instance = folder -- the slot model being built
	local count = 0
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

	-- A box by its size and the position of its centre in a building's own frame (front is -Z, y from the ground).
	local function box(
		frame: CFrame,
		size: Vector3,
		at: Vector3,
		finish: Finish,
		turn: CFrame?,
		collide: boolean?
	): BasePart
		local cf = frame * CFrame.new(at) * (turn or CFrame.identity)
		return paint(Kit.part(into, "Piece", size, cf, finish.look, collide), finish)
	end
	-- Trim and props: no collision, no shadow, hidden from far away.
	local function trim(frame: CFrame, size: Vector3, at: Vector3, finish: Finish, turn: CFrame?): BasePart
		return Kit.small(folder, box(frame, size, at, finish, turn, false))
	end
	-- An upright round, or a lying one along the frame's X.
	local function round(frame: CFrame, at: Vector3, length: number, across: number, finish: Finish, lying: boolean?)
		local turn = if lying then CFrame.identity else CFrame.Angles(0, 0, math.pi / 2)
		local part = trim(frame, Vector3.new(length, across, across), at, finish, turn) :: Part
		part.Shape = Enum.PartType.Cylinder
	end
	-- A slope banked against a wall, high on the side that `yaw` turns the wedge's +Z to.
	local function bank(frame: CFrame, size: Vector3, at: Vector3, yaw: number, finish: Finish)
		local cf = frame * CFrame.new(at) * CFrame.Angles(0, yaw, 0)
		paint(Kit.wedge(into, "Bank", size, cf, finish.look), finish)
	end
	-- A leaded pane in a wall whose face is at `z`: dark by day, lit at night, under a copper head.
	local function window(frame: CFrame, x: number, y: number, z: number, w: number, h: number)
		P.night(box(frame, Vector3.new(w, h, 0.3), Vector3.new(x, y, z - 0.1), PANE, nil, false), Glow.NIGHT_WINDOW)
		box(frame, Vector3.new(w + 1.3, 0.9, 1), Vector3.new(x, y + h / 2 + 0.4, z - 0.3), COPPER, nil, false)
		trim(frame, Vector3.new(w + 0.9, 0.6, 1), Vector3.new(x, y - h / 2 - 0.3, z - 0.3), DARK)
	end
	-- The mouth of a chimney: embers between two cheeks under the cap, black by day.
	local function mouth(frame: CFrame, top: Vector3, across: number, high: number)
		local middle = top - Vector3.yAxis * high / 2
		P.night(box(frame, Vector3.new(across - 2, high, across - 2), middle, COAL, nil, false), Glow.FLAME)
		for _, s in { -1, 1 } do
			box(frame, Vector3.new(1.1, high, across), middle + Vector3.new(s * (across / 2 - 0.55), 0, 0), DARK)
		end
	end
	local function lantern(frame: CFrame, at: Vector3, size: number, range: number?) -- a range: a real light
		local glass = box(frame, Vector3.new(size, size * 1.4, size), at, PANE, nil, false)
		P.night(glass, Glow.NIGHT_LAMP)
		if range then
			Kit.light(glass, P.WARM, range, 1.1)
		end
		trim(frame, Vector3.new(size + 0.5, 0.4, size + 0.5), at + Vector3.yAxis * (size * 0.7 + 0.2), COPPER)
	end

	-- What lies about a smith's yard, `at` its middle on the ground.
	local PROPS: { [string]: (CFrame, Vector3) -> () } = {
		logs = function(frame, at)
			for k, o in { { -1, 0.7 }, { 0.5, 0.65 }, { -0.3, 1.9 } } do
				round(frame, at + Vector3.new(o[1] * 0.3, o[2], o[1]), 4.6 - k * 0.4, 1.4, TIMBER, true)
			end
		end,
		barrel = function(frame, at)
			round(frame, at + Vector3.new(0, 1.6, 0), 3.2, 2.3, TIMBER)
			round(frame, at + Vector3.new(0, 2.3, 0), 0.4, 2.5, COPPER)
		end,
		coal = function(frame, at)
			for k, size in { 2.4, 1.7, 1.3 } do
				local place = at + Vector3.new((k - 1.6) * 1.3, size * 0.3, k * 0.35 - 0.6)
				trim(frame, Vector3.new(size * 1.3, size, size), place, COAL, CFrame.Angles(0.5, k * 1.9, 0.4))
			end
		end,
		ingots = function(frame, at)
			trim(frame, Vector3.new(3.4, 0.5, 2.2), at + Vector3.new(0, 0.25, 0), TIMBER)
			for k, o in { { -0.8, 0.85 }, { 0.8, 0.85 }, { 0.1, 1.5 } } do
				local turn = CFrame.Angles(0, (k - 2) * 0.09, 0)
				trim(frame, Vector3.new(1.3, 0.6, 2), at + Vector3.new(o[1], o[2], 0), COPPER, turn)
			end
		end,
	}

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
	-- per house: the windows of the front {x, y, width, height}, the side its door lantern hangs on, the yard {what, x}
	local FRONTS: { any } = {
		{ { { -7.7, 5.5, 2.6, 2.2 }, { 7.4, 4.8, 3.4, 2.4 } }, -1, { { "logs", -8.4 }, { "barrel", 9.6 } } },
		{ { { -3.6, 13.6, 2.6, 3.4 }, { 3.9, 12.9, 2.2, 2.8 }, { 6, 4.9, 1.4, 2.6 } }, -1, { { "barrel", -6.4 } } },
		{ { { 7.1, 5, 2.2, 2.2 }, { -7.4, 5.4, 3.2, 1.8 } }, 1, { { "ingots", -7.6 }, { "barrel", 9 } } },
		{ { { -6.6, 5.8, 1.8, 3 }, { 6.9, 7.4, 1.5, 1.8 } }, 1, { { "coal", -7 } } },
		{ { { 6.3, 4.8, 1.9, 2.2 } }, 1, { { "ingots", -6.2 }, { "logs", 7.4 } } },
		{ { { -7, 4.7, 2.6, 2.2 }, { 7, 6, 1.7, 1.8 } }, -1, { { "coal", 7 }, { "barrel", -8 } } },
	}
	for i, spot in V.homes :: { Vector2 } do
		local w, d, h, yaw, side, stack, second = table.unpack(HOUSES[i])
		local windows, lampSide, yard = table.unpack(FRONTS[i])
		local door = Vector3.new(spot.X, ground(spot.X, spot.Y), spot.Y)
		local across = sideOf * math.sign((spot - centre):Dot(sideOf))
		local frame = CFrame.lookAt(door, door - Vector3.new(across.X, 0, across.Y))
			* CFrame.Angles(0, math.rad(yaw), 0)
		into = Kit.slot(folder, "AshfordHouse", frame)
		local mid = 2.5 + d / 2 -- the front wall stands 2.5 studs behind the home spot
		box(frame, Vector3.new(w, h + 3, d), Vector3.new(0, h / 2 - 1.5, mid), STONE)
		-- earth or rock heaped up both sides and the back: the house looks sunk into the ground
		local rise = h * (if i == 5 then 1 else 0.65)
		local heap = if i % 3 == 0 then ROCK else TURF
		for _, s in { -1, 1 } do
			local at = Vector3.new(s * (w / 2 + 2), rise / 2, mid)
			bank(frame, Vector3.new(d, rise, 4), at, -s * math.pi / 2, heap)
			-- a corner block and a footing, thicker than the wall
			box(frame, Vector3.new(2.4, 2.3, 1.2), Vector3.new(s * (w / 2 - 1), h - 1.6, 2.4), DARK, nil, false)
			local foot = w / 2 - 4.2
			trim(frame, Vector3.new(foot, 1.5, 0.9), Vector3.new(s * (4.4 + foot / 2), 0.6, 2.3), DARK)
		end
		bank(frame, Vector3.new(w, rise, 5), Vector3.new(0, rise / 2, 2.5 + d + 2.5), math.pi, heap)
		-- a plank door under copper straps, dark jambs, a lintel with a copper edge and keystone
		box(frame, Vector3.new(4.4, 7.2, 0.6), Vector3.new(0, 3.6, 2.2), TIMBER)
		for _, y in { 1.5, 5.4 } do
			trim(frame, Vector3.new(4.4, 0.7, 0.2), Vector3.new(0, y, 1.85), COPPER)
		end
		for _, s in { -1, 1 } do
			trim(frame, Vector3.new(2.2, 7.4, 2), Vector3.new(s * 3.3, 3.7, 1.7), DARK)
		end
		box(frame, Vector3.new(10.4, 2.2, 2.6), Vector3.new(0, 8.4, 1.5), DARK)
		box(frame, Vector3.new(10.7, 0.5, 2.9), Vector3.new(0, 7.5, 1.5), COPPER, nil, false)
		box(frame, Vector3.new(1.7, 2.5, 0.5), Vector3.new(0, 8.5, 0.1), COPPER, nil, false)
		trim(frame, Vector3.new(6.4, 0.4, 3), Vector3.new(0.3, 0.05, -0.2), SLATE, CFrame.Angles(0, 0.06, 0))
		for _, o in windows do
			window(frame, o[1], o[2], 2.5, o[3], o[4])
		end
		lantern(frame, Vector3.new(lampSide * 4.9, 6.1, 0.8), 1)
		for _, o in yard do
			PROPS[o[1]](frame, Vector3.new(o[2], 0, 0.6))
		end
		if i == 5 then
			box(frame, Vector3.new(4, 3, 2.4), Vector3.new(3 - w / 2, 1.5, 1.3), DARK)
			P.night(
				box(frame, Vector3.new(2.4, 0.5, 1.4), Vector3.new(3 - w / 2, 3.1, 1.2), COAL, nil, false),
				Glow.FLAME
			)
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
		local high = 2 + i % 2 * 0.4
		local flue = Vector3.new(side * (w / 2 - 3), h + (stack - high) / 2, mid + d / 4)
		box(frame, Vector3.new(5.5, stack - high, 5.5), flue, DARK)
		mouth(frame, flue + Vector3.yAxis * (stack + high) / 2, 5.5, high)
		trim(frame, Vector3.new(6, 0.6, 6), flue + Vector3.yAxis * (stack / 2 - high - 0.4), COPPER)
		box(frame, Vector3.new(7.5, 1.6, 7.5), flue + Vector3.yAxis * ((stack + high) / 2 + 0.8), SLATE)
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
		box(forge, Vector3.new(6, 2.2, 6), Vector3.new(s * 12.5, 0.9, -9), STONE)
		bank(forge, Vector3.new(13, 9, 3), Vector3.new(s * 16, 4.5, 5), -s * math.pi / 2, ROCK)
		box(forge, Vector3.new(3, 8, 0.3), Vector3.new(s * 12.5, 11, -11.7), CLOTH, nil, false) -- banners
		trim(forge, Vector3.new(3.8, 0.5, 0.6), Vector3.new(s * 12.5, 15.1, -11.8), COPPER)
	end
	box(forge, Vector3.new(34, 2.2, 25), Vector3.new(0, 18.1, -0.5), COPPER)
	for k, x in { -9.4, -3.6, 2.9, 9 } do
		trim(forge, Vector3.new(1.3, 1.5, 21 - k % 2), Vector3.new(x, 16.3, -2.4), TIMBER) -- rafters
	end
	box(forge, Vector3.new(24, 1.8, 17), Vector3.new(0, 20.1, 1), SLATE, CFrame.Angles(0, 0.08, 0))
	for _, o in { { -13, -8 }, { 12, -9 }, { -14, 6 } } do
		box(forge, Vector3.new(4, 2.6, 3.4), Vector3.new(o[1], 20.4, o[2]), ROCK, CFrame.Angles(0, o[1] / 9, 0))
	end
	-- the hearth burns day and night, under a copper hood
	box(forge, Vector3.new(16, 6, 5), Vector3.new(0, 3, 3), DARK)
	box(forge, Vector3.new(16.6, 0.8, 5.4), Vector3.new(0, 6.2, 3), SLATE, nil, false)
	local coals = box(forge, Vector3.new(9, 0.5, 2.8), Vector3.new(-0.6, 6.8, 2.6), EMBER, nil, false)
	P.fire(coals, 9)
	Kit.light(coals, Glow.FLAME, 34, 1.8)
	for k, x in { -4.6, 1.5, 4.4 } do
		trim(
			forge,
			Vector3.new(2.2, 1.2, 1.8),
			Vector3.new(x, 6.9, 3.6 - k * 0.7),
			COAL,
			CFrame.Angles(0.3, k * 2, 0.2)
		)
	end
	box(forge, Vector3.new(13, 1, 5.6), Vector3.new(0, 11.6, 2.8), COPPER, nil, false)
	box(forge, Vector3.new(10, 5, 4), Vector3.new(0, 14.4, 3.6), DARK, nil, false)
	-- a wide stepped stack in dark stone up to 102, and a shorter second one
	box(forge, Vector3.new(19, 22, 15), Vector3.new(0, 30, 6), DARK)
	box(forge, Vector3.new(14.5, 32, 12), Vector3.new(0, 57, 6), DARK)
	box(forge, Vector3.new(10.5, 29, 9), Vector3.new(0, 87.5, 6), DARK)
	for _, step in { { 21, 41 }, { 16.5, 73 }, { 14, 103.5 } } do
		box(forge, Vector3.new(step[1], 3, step[1] - 2), Vector3.new(0, step[2], 6), SLATE)
		box(forge, Vector3.new(step[1] + 0.5, 0.8, step[1] - 1.5), Vector3.new(0, step[2] - 0.6, 6), COPPER, nil, false)
	end
	box(forge, Vector3.new(7.5, 43, 7.5), Vector3.new(-12.5, 39.5, 6), DARK)
	mouth(forge, Vector3.new(-12.5, 64, 6), 7.5, 3)
	box(forge, Vector3.new(10, 2.4, 10), Vector3.new(-12.5, 65, 6), SLATE)
	-- vents in the stack: the fire inside shows after dark
	for _, o in { { -5.2, 30, -1.5, 7 }, { 5.6, 31.5, -1.5, 5 }, { 0.6, 84, 1.5, 8 } } do
		local vent = box(forge, Vector3.new(1.2, o[4], 0.3), Vector3.new(o[1], o[2], o[3] - 0.05), COAL, nil, false)
		P.night(vent, Glow.FLAME)
	end
	box(forge, Vector3.new(9, 28, 0.4), Vector3.new(0, 56, -0.3), CLOTH, nil, false) -- the great banner
	box(forge, Vector3.new(10.4, 0.9, 0.9), Vector3.new(0, 70.2, -0.5), COPPER, nil, false)
	box(forge, Vector3.new(9, 1.6, 0.2), Vector3.new(0, 43.6, -0.55), COPPER, nil, false)
	box(forge, Vector3.new(5.6, 2.8, 0.2), Vector3.new(0, 62, -0.55), COPPER, nil, false) -- its hammer
	box(forge, Vector3.new(1.3, 9, 0.2), Vector3.new(0, 56.4, -0.55), COPPER, nil, false)
	-- the fire on top, up to 111, between four stubs of stone
	local fire = box(forge, Vector3.new(8.5, 3, 7), Vector3.new(0, 106, 6), EMBER, nil, false)
	Kit.light(fire, Glow.FLAME, 60, 3)
	P.fire(fire, 20)
	P.sparks(fire)
	box(forge, Vector3.new(4.6, 4.6, 3), Vector3.new(0.8, 107.7, 6.4), EMBER, CFrame.Angles(0, 0.3, math.pi / 4), false)
	box(forge, Vector3.new(3, 3, 2.6), Vector3.new(-2.4, 107.2, 5.2), EMBER, CFrame.Angles(0, -0.5, 0.9), false)
	for _, s in { -1, 1 } do
		box(forge, Vector3.new(2.6, 3.4 + s * 0.4, 2.6), Vector3.new(s * 5.4, 106.6, 1.6), DARK, nil, false)
		box(forge, Vector3.new(2.4, 3.6, 2.4), Vector3.new(s * 5.4, 106.6, 10.4), DARK, nil, false)
	end
	-- the floor of the smithy: anvil, bellows, quenching trough, tools on the wall
	trim(forge, Vector3.new(1.8, 2.4, 1.8), Vector3.new(-6, 1.2, -6), TIMBER)
	trim(forge, Vector3.new(5, 1.4, 2.2), Vector3.new(-6, 3.1, -6), IRON)
	trim(forge, Vector3.new(1.6, 0.8, 1.2), Vector3.new(-9, 3.3, -6), IRON)
	trim(forge, Vector3.new(0.4, 0.4, 3), Vector3.new(-5.4, 4, -5.7), TIMBER, CFrame.Angles(0, 0.7, 0))
	trim(forge, Vector3.new(1.5, 0.9, 0.9), Vector3.new(-6.3, 4.1, -6.8), IRON, CFrame.Angles(0, 0.7, 0))
	box(forge, Vector3.new(2.8, 2.4, 5.6), Vector3.new(8.3, 1.2, -3.4), TIMBER)
	trim(forge, Vector3.new(2, 0.2, 4.8), Vector3.new(8.3, 2.35, -3.4), PANE)
	trim(forge, Vector3.new(3, 0.4, 0.5), Vector3.new(8.3, 1.7, -5.2), COPPER)
	for k, z in { -1.8, 0.4, 2.6 } do
		trim(forge, Vector3.new(0.3, 3.6 - k * 0.4, 0.4), Vector3.new(-9.8, 7.6 + k % 2 * 0.3, z), TIMBER)
		trim(forge, Vector3.new(0.5, 0.9, 1.5 - k * 0.15), Vector3.new(-9.7, 9.5 - k * 0.2, z), IRON)
	end
	PROPS.coal(forge, Vector3.new(-6.6, 0.2, -0.6))
	PROPS.ingots(forge, Vector3.new(-17.2, 0, -9.6))
	PROPS.logs(forge, Vector3.new(-18.6, 0, -4.6))
	PROPS.barrel(forge, Vector3.new(16.8, 0, -11.4))

	-- A low thick wall across the road from the capital, with a heavy stone gate over it.
	into = folder
	local at = centre + road * 122
	local mouthAt = Vector3.new(at.X, ground(at.X, at.Y), at.Y)
	local gate = CFrame.lookAt(mouthAt, mouthAt + Vector3.new(road.X, 0, road.Y)) -- front faces out, down the road
	for _, s in { -1, 1 } do
		box(gate, Vector3.new(7, 15, 8), Vector3.new(s * 14, 6, 0), DARK)
		box(gate, Vector3.new(8.2, 2.4, 9.2), Vector3.new(s * 14, 0.8, 0), STONE)
		box(gate, Vector3.new(3, 7, 0.3), Vector3.new(s * 14, 8, -4.2), CLOTH, nil, false)
		trim(gate, Vector3.new(3.8, 0.5, 0.6), Vector3.new(s * 14, 11.7, -4.3), COPPER)
		lantern(gate, Vector3.new(s * 9.4, 11.8, -2.6 - s * 0.4), 1.3, 28)
		for k, height in { 6.5, 5, 5.8 } do
			local size = Vector3.new(14.5, height + 2, 5 - k * 0.4)
			local place = Vector3.new(s * (10.5 + k * 14), height / 2 - 1, k * k * 0.8)
			local turn = CFrame.Angles(0, -s * k * 0.07, 0)
			box(gate, size, place, STONE, turn)
			box(gate, Vector3.new(15, 0.9, size.Z + 0.8), place + Vector3.yAxis * (size.Y / 2 + 0.3), SLATE, turn)
		end
	end
	box(gate, Vector3.new(39, 3, 9.5), Vector3.new(0, 15, 0), SLATE)
	box(gate, Vector3.new(39.4, 0.7, 9.9), Vector3.new(0, 13.9, 0), COPPER, nil, false)
	box(gate, Vector3.new(9, 3, 6), Vector3.new(3, 18, 0), ROCK, CFrame.Angles(0, 0.15, 0.04))
	trim(gate, Vector3.new(3.6, 1.6, 0.4), Vector3.new(0, 15.6, -4.9), COPPER) -- a hammer over the way in
	trim(gate, Vector3.new(0.8, 3, 0.3), Vector3.new(0, 14.9, -4.85), COPPER)

	-- Two squat lamps in the gaps between the houses.
	for _, o in { { 52, 14 }, { 89, -16.5 } } do
		local spot = centre + road * o[1] + sideOf * o[2]
		local foot = CFrame.new(spot.X, ground(spot.X, spot.Y), spot.Y) * CFrame.Angles(0, o[1], 0)
		box(foot, Vector3.new(2, 4.6, 2), Vector3.new(0, 2, 0), DARK)
		box(foot, Vector3.new(2.8, 0.8, 2.8), Vector3.new(0, 4.6, 0), STONE, nil, false)
		lantern(foot, Vector3.new(0, 6.2, 0), 1.5, 30)
	end

	-- Kit.furnish names its pieces by a grey: 150 paving, 128 stall counters (solid) and benches, 90 posts, 205 the board
	Kit.furnish(V, ground, function(size, cf, grey, collide)
		if grey == 128 and collide then
			-- a slab on two copper posts over the smith's counter, wares on top; the keeper stands behind at +Z
			for _, s in { -1, 1 } do
				trim(cf, Vector3.new(0.5, 7.4, 0.5), Vector3.new(s * 3.7, 2.2, 2), COPPER)
			end
			box(cf, Vector3.new(9, 0.7, 6), Vector3.new(0, 6.1, 1.6), SLATE, CFrame.Angles(0.12, 0, 0.02), false)
			for k, x in { -2.4, -0.4, 1.9 } do
				local place = Vector3.new(x, 2.2, (k - 2) * 0.3)
				trim(
					cf,
					Vector3.new(1.5 - k * 0.2, 0.7, 1.1),
					place,
					if k == 2 then IRON else COPPER,
					CFrame.Angles(0, k, 0)
				)
			end
			return box(cf, size, Vector3.zero, STONE)
		end
		local finish = if grey == 128 then TIMBER elseif grey == 90 then TIMBER elseif grey == 205 then TIMBER else DARK
		return box(cf, size, Vector3.zero, finish, nil, collide)
	end, rgb(122, 114, 105)) -- dwarf stone

	return `{count} parts, forge chimney to y {math.round(floor.Y + 111)}`
end
