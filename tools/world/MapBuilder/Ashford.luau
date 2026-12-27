--!strict
-- Ashford, the dwarf village (docs/spec/PHASE1.md): low, thick stone houses banked into the ground under heavy stone
-- gables with a row of ridge stones, big stepped chimneys with embers in them and runes cut into every lintel, round
-- one great forge that repeats the same gable, so the outline alone reads at 300 studs. Matte stone, turf and slate;
-- copper only in small pieces. What glows is a flame, a window or a lantern, and by day only the fires glow.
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
	-- light enough that the great stack does not read black from the shaded side
	local DARK: Finish =
		{ look = "DarkStone", plain = true, tones = { rgb(172, 158, 142), rgb(160, 148, 134), rgb(184, 170, 152) } }
	local ROCK: Finish = { look = "HRock", plain = true, tones = { rgb(174, 170, 152), rgb(160, 158, 144) } }
	local TURF: Finish = { look = "Moss", plain = true, tones = { rgb(120, 138, 76), rgb(108, 128, 70) } }
	local SLATE: Finish =
		{ look = "DarkStone", plain = true, tones = { rgb(144, 146, 152), rgb(132, 136, 144), rgb(156, 158, 162) } }
	local TIMBER: Finish = { look = "Timber", plain = true, tones = { rgb(190, 158, 128), rgb(172, 142, 116) } }
	local COPPER: Finish =
		{ look = "Iron", plain = true, tones = { rgb(184, 112, 66), rgb(166, 100, 60), rgb(200, 122, 68) } }
	local IRON: Finish = { look = "Iron", tones = { rgb(170, 166, 164) } } -- over a dark map
	local CLOTH: Finish = { look = "Cloth", tones = { rgb(158, 84, 44) } }
	local AWNING: Finish = { look = "Cloth", tones = { rgb(212, 124, 60), rgb(198, 108, 52) } }
	local RUST: Finish = { look = "Timber", plain = true, tones = { rgb(156, 80, 50), rgb(144, 72, 46) } }
	local COAL: Finish = { look = "Basalt", tones = { rgb(46, 43, 44), rgb(58, 54, 54) } }
	-- by day panes are the capital's blue grey and lamps its pale horn (CapitalStreet): GlowConfig's dark glass read as black
	-- holes in Play; NightGlow keeps whatever the day look is
	local PANE: Finish = { look = "Glass", tones = { rgb(62, 74, 92) } }
	local LAMP: Finish = { look = "Glass", tones = { rgb(214, 194, 158) } }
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
		Kit.stone(part)
		count += 1
		return part
	end

	-- A box by its size and the position of its centre in a building's own frame (front is -Z, y from the ground).
	local function box(
		frame: CFrame,
		name: string,
		size: Vector3,
		at: Vector3,
		finish: Finish,
		turn: CFrame?,
		collide: boolean?
	): BasePart
		local cf = frame * CFrame.new(at) * (turn or CFrame.identity)
		return paint(Kit.part(into, name, size, cf, finish.look, collide), finish)
	end
	-- Trim and props: no collision, no shadow, hidden from far away.
	local function trim(
		frame: CFrame,
		name: string,
		size: Vector3,
		at: Vector3,
		finish: Finish,
		turn: CFrame?
	): BasePart
		return Kit.small(folder, box(frame, name, size, at, finish, turn, false))
	end
	-- A round lying along the frame's X, or an upright one.
	local function round(
		frame: CFrame,
		name: string,
		at: Vector3,
		length: number,
		across: number,
		finish: Finish,
		upright: boolean?
	)
		local turn = if upright then CFrame.Angles(0, 0, math.pi / 2) else CFrame.identity
		local part = trim(frame, name, Vector3.new(length, across, across), at, finish, turn) :: Part
		part.Shape = Enum.PartType.Cylinder
	end
	-- A slope, high on the side that `yaw` turns the wedge's +Z to.
	local function wedge(
		frame: CFrame,
		name: string,
		size: Vector3,
		at: Vector3,
		yaw: number,
		finish: Finish,
		collide: boolean?
	): BasePart
		local cf = frame * CFrame.new(at) * CFrame.Angles(0, yaw, 0)
		return paint(Kit.wedge(into, name, size, cf, finish.look, collide), finish)
	end
	-- A leaded pane in a wall whose face is at `z`: dark by day, lit at night, deep under a copper head.
	local function window(frame: CFrame, x: number, y: number, z: number, w: number, h: number)
		local pane = box(frame, "Window", Vector3.new(w, h, 0.3), Vector3.new(x, y, z - 0.1), PANE, nil, false)
		P.night(pane, Glow.NIGHT_WINDOW)
		trim(frame, "WindowHead", Vector3.new(w + 1.3, 0.8, 1.3), Vector3.new(x, y + h / 2 + 0.4, z - 0.4), COPPER)
		trim(frame, "WindowSill", Vector3.new(w + 0.9, 0.6, 1), Vector3.new(x, y - h / 2 - 0.3, z - 0.3), DARK)
	end
	-- The mouth of a chimney: a bed of embers between two cheeks under the cap; at night all of it glows.
	local function mouth(frame: CFrame, top: Vector3, across: number, high: number)
		local middle = top - Vector3.yAxis * high / 2
		local throat = Vector3.new(across - 2, high, across - 2)
		local coal = box(frame, "ChimneyThroat", throat, middle, COAL, nil, false)
		P.night(coal, Glow.FLAME)
		P.smoke(coal, across / 5.6)
		local bed = Vector3.new(across - 1.6, 0.6, across - 1.6)
		trim(frame, "ChimneyEmbers", bed, top - Vector3.yAxis * (high - 0.3), EMBER)
		for _, s in { -1, 1 } do
			local at = middle + Vector3.new(s * (across / 2 - 0.55), 0, 0)
			box(frame, "ChimneyCheek", Vector3.new(1.1, high, across), at, DARK)
		end
	end
	-- A copper cage lamp with a heavy stone cap; with a range it is a real light.
	local function lantern(frame: CFrame, at: Vector3, size: number, range: number?)
		local glass = box(frame, "LampGlass", Vector3.new(size, size * 1.4, size), at, LAMP, nil, false)
		P.night(glass, Glow.NIGHT_LAMP)
		if range then
			Kit.light(glass, P.WARM, range, 1.1)
		end
		local cap, bar = at + Vector3.yAxis * (size * 0.7 + 0.3), Vector3.new(size + 0.3, size * 1.4, 0.25)
		trim(frame, "LampCap", Vector3.new(size + 0.9, 0.6, size + 0.9), cap, SLATE)
		trim(frame, "LampBar", bar, at, COPPER, CFrame.Angles(0, math.pi / 4, 0))
	end

	-- Runes cut into stone, two strokes each: {x, y, length, lean}, for a rune one stud wide and 1.6 high.
	local RUNES: { { { number } } } = {
		{ { -0.3, 0, 1.6, 0 }, { 0.15, 0.35, 1, -0.9 } },
		{ { 0, 0, 1.7, 0.5 }, { 0, 0, 1.7, -0.5 } },
		{ { 0.3, 0, 1.6, 0 }, { -0.15, 0, 1.1, 0.8 } },
		{ { -0.25, 0, 1.6, 0.25 }, { 0.25, 0, 1.6, -0.25 } },
		{ { 0, 0, 1.6, 0 }, { 0, 0.1, 1, 1.2 } },
	}
	-- a row of them, `at` the middle of the row on the face of the stone, from rune `first`
	local function runes(frame: CFrame, at: Vector3, many: number, apart: number, scale: number, first: number)
		for k = 1, many do
			local middle = at + Vector3.new((k - (many + 1) / 2) * apart, 0, 0)
			for _, o in RUNES[(first + k) % #RUNES + 1] do
				local stroke = Vector3.new(0.26, o[3], 0.2) * scale
				trim(
					frame,
					"Rune",
					Vector3.new(stroke.X, stroke.Y, 0.2),
					middle + Vector3.new(o[1], o[2], 0) * scale,
					COPPER,
					CFrame.Angles(0, 0, o[4])
				)
			end
		end
	end

	-- The village's one shape: a heavy stone gable of two slab courses a side, a copper gutter under the eaves and a row
	-- of uneven ridge stones. `frame` stands on the ground in the middle of the walls, the ridge along its Z.
	local function gable(frame: CFrame, w: number, d: number, y: number, pitch: number, finish: Finish): number
		local slope = math.rad(pitch)
		local rise, long = w / 2 * math.tan(slope), w / 2 / math.cos(slope) + 2
		for _, s in { -1, 1 } do
			local half = Vector3.new(d, rise, w / 2)
			wedge(frame, "GableWall", half, Vector3.new(s * w / 4, y + rise / 2, 0), -s * math.pi / 2, STONE).CastShadow =
				false
			for k, course in { { 0.72, 0.6, 1.5, 3 }, { 0.27, 1.5, 1.4, 4.2 } } do -- along the slope, up, thick, over the ends
				local t, up = course[1] * long, course[2]
				local at = Vector3.new(
					s * (t * math.cos(slope) + up * math.sin(slope)),
					y + rise - t * math.sin(slope) + up * math.cos(slope),
					0
				)
				local turn = CFrame.Angles(0, s * k * 0.012, -s * slope)
				box(frame, "RoofSlab", Vector3.new(long * 0.58, course[3], d + course[4]), at, finish, turn)
			end
			local eave = Vector3.new(s * (w / 2 + 0.35), y - 0.55, 0)
			box(frame, "EaveLine", Vector3.new(0.9, 1, d + 1), eave, COPPER, nil, false).CastShadow = false
		end
		local stones = math.floor(d / 4.4)
		local each = (d + 3) / stones
		for k = 1, stones do
			local size = Vector3.new(3 + k % 2 * 0.6, 2.2 + (k * 5) % 3 * 0.55, each - 0.7)
			local at = Vector3.new(0, y + rise + 1.9 + size.Y * 0.2, (k - (stones + 1) / 2) * each)
			box(frame, "RidgeStone", size, at, ROCK, CFrame.Angles(0, (k % 3 - 1) * 0.08, 0), false).CastShadow = false
		end
		return rise
	end

	-- Small heaps for a yard, `at` their middle on the ground.
	local PROPS: { [string]: (CFrame, Vector3) -> () } = {
		barrel = function(frame, at)
			round(frame, "Barrel", at + Vector3.new(0, 1.6, 0), 3.2, 2.3, TIMBER, true)
			round(frame, "BarrelBand", at + Vector3.new(0, 2.3, 0), 0.4, 2.5, COPPER, true)
		end,
		coal = function(frame, at)
			for k, size in { 2.4, 1.7, 1.3 } do
				local place = at + Vector3.new((k - 1.6) * 1.3, size * 0.3, k * 0.35 - 0.6)
				trim(frame, "Coal", Vector3.new(size * 1.3, size, size), place, COAL, CFrame.Angles(0.5, k * 1.9, 0.4))
			end
		end,
		ingots = function(frame, at)
			trim(frame, "Pallet", Vector3.new(3.4, 0.5, 2.2), at + Vector3.new(0, 0.25, 0), TIMBER)
			for k, o in { { -0.8, 0.85 }, { 0.8, 0.85 }, { 0.1, 1.5 } } do
				local turn = CFrame.Angles(0, (k - 2) * 0.09, 0)
				trim(frame, "Ingot", Vector3.new(1.3, 0.6, 2), at + Vector3.new(o[1], o[2], 0), COPPER, turn)
			end
		end,
	}
	local function hammer(frame: CFrame, at: Vector3, long: number, lean: number) -- hangs head up
		local turn = CFrame.Angles(0, 0, lean)
		trim(frame, "HammerHandle", Vector3.new(0.35, long, 0.3), at, TIMBER, turn)
		local head = at + turn * Vector3.new(0, long / 2, 0)
		trim(frame, "HammerHead", Vector3.new(long * 0.5, long * 0.24, 0.8), head, IRON, turn)
	end

	-- Two groups of three along the road from the capital, facing each other across it.
	local road = Vector2.new(-200, -267).Unit
	local sideOf = Vector2.new(-road.Y, road.X) -- one side of the road

	-- width, depth, wall height, twist (deg), chimney side and height, roof kind and pitch (deg)
	-- Gable: its end faces the road; Cross: its eaves do; Stepped: stone steps climb both ends; Turf: grass on the slabs
	local HOUSES: { { any } } = {
		{ 22, 18, 10.5, 4, 1, 15, "Cross", 27 },
		{ 15, 16, 16, -18, 1, 12, "Gable", 31 }, -- two storeys, turned out of its row
		{ 20, 15, 9.5, 5, -1, 18, "Stepped", 26 },
		{ 17, 20, 11.5, 16, -1, 13, "Stepped", 30 }, -- turned out of its row
		{ 24, 16, 9, 3, 1, 14, "Turf", 22 }, -- half buried, with its own hearth
		{ 18, 19, 11, -5, -1, 17, "Cross", 24 },
	}
	-- per house: the windows of the front {x, y, width, height}, the side its door lamp stands on, the yard {what, x}
	local FRONTS: { any } = {
		{ { { -7.7, 5.5, 2.6, 2.2 }, { 7.9, 4.8, 3, 2.4 } }, -1, { { "coal", -8.4 }, { "barrel", 9.6 } } },
		{ { { -3.9, 11.6, 2.4, 2.6 }, { 4, 11.2, 2.2, 2.2 } }, -1, { { "barrel", 7 } } },
		{ { { 7.6, 5, 2.2, 2.2 }, { -7.8, 5.4, 2.8, 1.8 } }, 1, { { "ingots", -7.6 } } },
		{ { { -6.9, 5.8, 1.8, 2.4 }, { 7, 6.4, 1.5, 1.8 } }, 1, { { "coal", -7 } } },
		{ { { 7.6, 4.8, 2.2, 2.2 } }, 1, { { "ingots", 8.6 } } },
		{ { { -7.2, 4.7, 2.2, 2.2 }, { 7.3, 6, 1.7, 1.8 } }, -1, { { "coal", 7 }, { "barrel", -8 } } },
	}
	for i, spot in V.homes :: { Vector2 } do
		local w, d, h, yaw, side, stack, kind, pitch = table.unpack(HOUSES[i])
		local windows, lampSide, yard = table.unpack(FRONTS[i])
		local door = Vector3.new(spot.X, ground(spot.X, spot.Y), spot.Y)
		local across = sideOf * math.sign((spot - centre):Dot(sideOf))
		local frame = CFrame.lookAt(door, door - Vector3.new(across.X, 0, across.Y))
			* CFrame.Angles(0, math.rad(yaw), 0)
		into = Kit.slot(folder, "AshfordHouse", frame)
		into:SetAttribute("Roof", kind)
		local mid = 2.5 + d / 2 -- the front wall stands 2.5 studs behind the home spot
		box(frame, "Walls", Vector3.new(w, h + 3, d), Vector3.new(0, h / 2 - 1.5, mid), STONE)
		-- earth or rock heaped up both sides and the back: the house looks sunk into the ground
		local rise = h * (if i == 5 then 1 else 0.6)
		local heap = if i % 3 == 0 then ROCK else TURF
		for _, s in { -1, 1 } do
			local at = Vector3.new(s * (w / 2 + 2), rise / 2, mid)
			wedge(frame, "Bank", Vector3.new(d, rise, 4), at, -s * math.pi / 2, heap)
			-- a corner block and a footing, thicker than the wall
			trim(frame, "CornerStone", Vector3.new(2.4, 2.3, 1.2), Vector3.new(s * (w / 2 - 1), h - 2.2, 2.4), DARK)
			local foot = w / 2 - 5.4
			trim(frame, "Footing", Vector3.new(foot, 1.8, 1), Vector3.new(s * (5.6 + foot / 2), 0.7, 2.3), DARK)
			-- the door frame steps out: a tall rust-red jamb, then a low block that the lamp stands on
			trim(frame, "DoorJamb", Vector3.new(2.2, 7.4, 2), Vector3.new(s * 3.3, 3.7, 1.7), RUST)
			trim(frame, "DoorStepStone", Vector3.new(1.5, 4.6, 2.4), Vector3.new(s * 5.1, 2.3, 1.5), STONE)
		end
		wedge(frame, "Bank", Vector3.new(w, rise, 5), Vector3.new(0, rise / 2, 2.5 + d + 2.5), math.pi, heap)
		-- a plank door under copper straps and one thick lintel with two runes and a keystone
		box(frame, "Door", Vector3.new(4.4, 7.2, 0.6), Vector3.new(0, 3.6, 2.2), TIMBER)
		for _, y in { 1.5, 5.4 } do
			trim(frame, "DoorStrap", Vector3.new(4.4, 0.7, 0.2), Vector3.new(0, y, 1.85), COPPER)
		end
		box(frame, "Lintel", Vector3.new(11, 2.6, 2.6), Vector3.new(0, 8.6, 1.5), DARK)
		runes(frame, Vector3.new(0, 8.6, 0.15), 2, 6.2, 1, i)
		trim(frame, "Keystone", Vector3.new(1.7, 3.1, 0.6), Vector3.new(0, 8.6, 0.1), COPPER)
		trim(
			frame,
			"Doorstep",
			Vector3.new(6.4, 0.4, 3),
			Vector3.new(0.3, 0.05, -0.2),
			SLATE,
			CFrame.Angles(0, 0.06, 0)
		)
		for _, o in windows do
			window(frame, o[1], o[2], 2.5, o[3], o[4])
		end
		if i ~= 5 then -- a warm awning over the wider window; the half-buried house has its hearth there
			local o = windows[1]
			local at = Vector3.new(o[1], o[2] + o[4] / 2 + 0.95, 0.9)
			trim(frame, "Awning", Vector3.new(o[3] + 2.4, 0.3, 3.5), at, AWNING, CFrame.Angles(-0.33, 0, 0))
			trim(frame, "AwningEdge", Vector3.new(o[3] + 2.4, 0.8, 0.2), at - Vector3.new(0, 0.9, 1.6), CLOTH)
		end
		lantern(frame, Vector3.new(lampSide * 5, 5.4, 1.2), 1.1)
		for _, o in yard do
			PROPS[o[1]](frame, Vector3.new(o[2], 0, 0.4))
		end
		-- the roof; a Cross roof is the same gable turned a quarter
		local middle = frame * CFrame.new(0, 0, mid)
		local peak: number
		if kind == "Cross" then
			peak = gable(middle * CFrame.Angles(0, math.pi / 2, 0), d, w, h, pitch, SLATE)
		else
			peak = gable(middle, w, d, h, pitch, if kind == "Turf" then TURF else SLATE)
		end
		if kind == "Stepped" then
			for _, s in { -1, 1 } do
				for k = 0, 2 do
					local size = Vector3.new(w * (1 - k / 3) + 2.6, peak / 3 + 0.8, 2.6 + k % 2 * 0.3)
					local at = Vector3.new(0, h + (k + 0.5) * peak / 3 + 1.4, s * (d / 2 + 1))
					box(middle, "GableStep", size, at, if k == 1 then DARK else STONE)
				end
			end
		end
		if i == 2 then
			-- the barrel hoist: a beam out of the gable with a barrel on its chain, over the door
			box(frame, "HoistBeam", Vector3.new(1.1, 1.1, 8), Vector3.new(0, h + 1.7, -0.7), TIMBER, nil, false)
			trim(
				frame,
				"HoistBrace",
				Vector3.new(0.8, 4.2, 0.8),
				Vector3.new(0, h, 0.9),
				TIMBER,
				CFrame.Angles(-0.8, 0, 0)
			)
			trim(frame, "HoistWheel", Vector3.new(0.7, 1.5, 1.5), Vector3.new(0, h + 0.8, -3.6), IRON)
			trim(frame, "HoistChain", Vector3.new(0.3, 2.4, 0.3), Vector3.new(0, h - 0.9, -3.6), IRON)
			PROPS.barrel(frame, Vector3.new(0, h - 5.2, -3.6))
		elseif i == 5 then
			-- its own hearth beside the door, and the flue up the front
			local x = 3 - w / 2
			box(frame, "Hearth", Vector3.new(4, 3, 2.4), Vector3.new(x, 1.5, 1.3), DARK)
			local coals =
				box(frame, "HearthCoals", Vector3.new(2.4, 0.5, 1.4), Vector3.new(x, 3.1, 1.2), COAL, nil, false)
			P.night(coals, Glow.FLAME)
			box(frame, "HearthFlue", Vector3.new(2.6, h + 3, 1.4), Vector3.new(x, h / 2 + 5, 1.9), DARK)
		end
		-- a chimney in two steps, far too big for the house
		local x, z, top = side * (w / 2 - 3.6), mid + d / 4, h + stack -- its foot stands proud of the wall
		local high = 2 + i % 2 * 0.4
		local waist = h + stack * 0.5
		box(frame, "ChimneyFoot", Vector3.new(7.8, waist - h + 3, 7.4), Vector3.new(x, (waist + h - 3) / 2, z), DARK)
		box(frame, "ChimneyShoulder", Vector3.new(8.8, 1.2, 8.4), Vector3.new(x, waist, z), SLATE, nil, false)
		local shaft = top - high - waist
		box(frame, "ChimneyShaft", Vector3.new(5.6, shaft, 5.6), Vector3.new(x, waist + shaft / 2, z), DARK)
		mouth(frame, Vector3.new(x, top, z), 5.6, high)
		box(frame, "ChimneyCap", Vector3.new(7.6, 1.6, 7.6), Vector3.new(x, top + 0.8, z), SLATE)
	end

	-- The great forge behind the square, its mouth towards the waystone and the road; its chimney is seen from far off.
	local heart = centre - road * 36
	local floor = Vector3.new(heart.X, ground(heart.X, heart.Y), heart.Y)
	local forge = CFrame.lookAt(floor, floor + Vector3.new(road.X, 0, road.Y))
	into = Kit.slot(folder, "AshfordForge", forge)
	box(forge, "BackWall", Vector3.new(30, 19, 5), Vector3.new(0, 9.5, 8), STONE)
	for _, s in { -1, 1 } do -- the piers stand back in the mouth: six people gather round the first work spot before it
		box(forge, "SideWall", Vector3.new(5, 19, 13), Vector3.new(s * 12.5, 9.5, -1), STONE)
		box(forge, "Pier", Vector3.new(4.6, 15.4, 4), Vector3.new(s * 12.5, 7.7, -7.2), DARK)
		box(forge, "PierFoot", Vector3.new(6.4, 2.6, 5), Vector3.new(s * 12.5, 1.1, -7.2), STONE)
		wedge(forge, "Bank", Vector3.new(13, 9, 3), Vector3.new(s * 16.4, 4.5, 4), -s * math.pi / 2, ROCK)
		box(forge, "Banner", Vector3.new(3, 8, 0.3), Vector3.new(s * 12.5, 9.4, -9.4), CLOTH, nil, false)
		trim(forge, "BannerRod", Vector3.new(3.8, 0.5, 0.6), Vector3.new(s * 12.5, 13.5, -9.5), COPPER)
	end
	-- one lintel over the mouth, six runes and a keystone in it, and the village's gable on top
	box(forge, "ForgeLintel", Vector3.new(33, 4.4, 6), Vector3.new(0, 17.2, -10.4), STONE)
	for _, s in { -1, 1 } do
		runes(forge, Vector3.new(s * 9, 17.2, -13.45), 3, 4.4, 1.7, s + 2)
	end
	box(forge, "ForgeKeystone", Vector3.new(3.6, 5.4, 1.2), Vector3.new(0, 17.2, -13.4), DARK, nil, false)
	local peak = gable(forge * CFrame.new(0, 0, -1), 35, 24, 19.2, 24, SLATE)
	box(forge, "ForgeHammerHead", Vector3.new(6, 2.4, 0.6), Vector3.new(0, 17 + peak, -13.2), COPPER, nil, false)
	box(forge, "ForgeHammerHandle", Vector3.new(1.3, 5, 0.5), Vector3.new(0, 14.2 + peak, -13.2), COPPER, nil, false)
	for k, x in { -9.2, -3.6, 2.9, 9 } do
		trim(forge, "Rafter", Vector3.new(1.3, 1.5, 17 - k % 2), Vector3.new(x, 17.6, 0.6), TIMBER)
	end
	-- the hearth burns day and night, under a copper hood that slopes up into the stack
	box(forge, "ForgeHearth", Vector3.new(16, 6, 5), Vector3.new(0, 3, 3), DARK)
	box(forge, "HearthEdge", Vector3.new(16.6, 0.8, 5.4), Vector3.new(0, 6.2, 3), SLATE, nil, false)
	local coals = box(forge, "HearthFire", Vector3.new(9, 0.5, 2.8), Vector3.new(-0.6, 6.8, 2.6), EMBER, nil, false)
	P.fire(coals, 9)
	Kit.light(coals, Glow.FLAME, 34, 1.8)
	for k, x in { -4.6, 1.5, 4.4 } do
		local turn = CFrame.Angles(0.3, k * 2, 0.2)
		trim(forge, "Coal", Vector3.new(2.2, 1.2, 1.8), Vector3.new(x, 6.9, 3.6 - k * 0.7), COAL, turn)
	end
	-- the fire mouth in its front, so the forge glows across the square
	box(forge, "HearthMouth", Vector3.new(6.4, 3, 0.3), Vector3.new(-0.4, 2.7, 0.45), EMBER, nil, false)
	trim(forge, "HearthArch", Vector3.new(8.6, 0.9, 0.9), Vector3.new(-0.4, 4.6, 0.3), COPPER)
	for _, s in { -1, 1 } do
		trim(forge, "HearthArch", Vector3.new(1, 4.2, 0.8), Vector3.new(s * 3.7 - 0.4, 2.1, 0.3), COPPER)
	end
	wedge(forge, "HearthHood", Vector3.new(13, 6, 5), Vector3.new(0, 14.2, 3), 0, COPPER, false)
	-- a wide stepped stack in dark stone up to 102, and a shorter second one
	box(forge, "Stack", Vector3.new(19, 22, 15), Vector3.new(0, 30, 6), DARK)
	box(forge, "Stack", Vector3.new(14.5, 32, 12), Vector3.new(0, 57, 6), DARK)
	box(forge, "Stack", Vector3.new(10.5, 29, 9), Vector3.new(0, 87.5, 6), DARK)
	for _, step in { { 21, 41 }, { 16.5, 73 }, { 14, 103.5 } } do
		box(forge, "StackStep", Vector3.new(step[1], 3, step[1] - 2), Vector3.new(0, step[2], 6), SLATE)
		local band = Vector3.new(step[1] + 0.5, 0.8, step[1] - 1.5)
		box(forge, "StackBand", band, Vector3.new(0, step[2] - 0.6, 6), COPPER, nil, false)
	end
	box(forge, "SideStack", Vector3.new(7.5, 43, 7.5), Vector3.new(-12.5, 39.5, 6), DARK)
	mouth(forge, Vector3.new(-12.5, 64, 6), 7.5, 3)
	box(forge, "ChimneyCap", Vector3.new(10, 2.4, 10), Vector3.new(-12.5, 65, 6), SLATE)
	-- vents in the stack: the fire inside shows after dark
	for _, o in { { -5.2, 33.5, -1.5, 6 }, { 5.6, 34.5, -1.5, 5 }, { 0.6, 84, 1.5, 8 } } do
		local at = Vector3.new(o[1], o[2], o[3] - 0.05)
		P.night(box(forge, "StackVent", Vector3.new(1.2, o[4], 0.3), at, COAL, nil, false), Glow.FLAME)
	end
	box(forge, "GreatBanner", Vector3.new(9, 28, 0.4), Vector3.new(0, 56, -0.3), CLOTH, nil, false)
	box(forge, "BannerRod", Vector3.new(10.4, 0.9, 0.9), Vector3.new(0, 70.2, -0.5), COPPER, nil, false)
	box(forge, "BannerHem", Vector3.new(9, 1.6, 0.2), Vector3.new(0, 43.6, -0.55), COPPER, nil, false)
	box(forge, "BannerHammerHead", Vector3.new(5.6, 2.8, 0.2), Vector3.new(0, 62, -0.55), COPPER, nil, false)
	box(forge, "BannerHammerHandle", Vector3.new(1.3, 9, 0.2), Vector3.new(0, 56.4, -0.55), COPPER, nil, false)
	-- the fire on top, up to 111, between four stubs of stone
	local fire = box(forge, "TopFire", Vector3.new(8.5, 3, 7), Vector3.new(0, 106, 6), EMBER, nil, false)
	Kit.light(fire, Glow.FLAME, 60, 3)
	P.fire(fire, 20)
	P.sparks(fire)
	local lick, small = CFrame.Angles(0, 0.3, math.pi / 4), CFrame.Angles(0, -0.5, 0.9)
	box(forge, "TopFire", Vector3.new(4.6, 4.6, 3), Vector3.new(0.8, 107.7, 6.4), EMBER, lick, false)
	box(forge, "TopFire", Vector3.new(3, 3, 2.6), Vector3.new(-2.4, 107.2, 5.2), EMBER, small, false)
	for _, s in { -1, 1 } do
		box(
			forge,
			"StackHorn",
			Vector3.new(2.6, 3.4 + s * 0.4, 2.6),
			Vector3.new(s * 5.4, 106.6, 1.6),
			DARK,
			nil,
			false
		)
		box(forge, "StackHorn", Vector3.new(2.4, 3.6, 2.4), Vector3.new(s * 5.4, 106.6, 10.4), DARK, nil, false)
	end

	-- The anvil corner on the smithy floor: anvil on its stump, grindstone, quenching trough.
	trim(forge, "AnvilStump", Vector3.new(2.4, 2, 2.4), Vector3.new(-6, 1, -6), TIMBER, CFrame.Angles(0, 0.3, 0))
	trim(forge, "AnvilFoot", Vector3.new(2, 0.8, 1.4), Vector3.new(-6, 2.4, -6), IRON)
	trim(forge, "Anvil", Vector3.new(4, 1.2, 2), Vector3.new(-5.8, 3.4, -6), IRON)
	local horn =
		wedge(forge, "AnvilHorn", Vector3.new(1.6, 0.9, 1.9), Vector3.new(-8.7, 3.4, -6), math.pi / 2, IRON, false)
	Kit.small(folder, horn)
	trim(forge, "HotIron", Vector3.new(2, 0.25, 0.5), Vector3.new(-5.6, 4.1, -6.3), EMBER, CFrame.Angles(0, 0.3, 0))
	hammer(forge * CFrame.new(-4.4, 4.2, -5.4) * CFrame.Angles(math.pi / 2, 0, 0.6), Vector3.zero, 2.4, 0)
	round(forge, "Grindstone", Vector3.new(-8, 2.2, -1.6), 0.8, 3, STONE)
	for _, s in { -1, 1 } do
		trim(forge, "GrindstonePost", Vector3.new(0.7, 2.8, 1), Vector3.new(-8 + s * 0.7, 1.4, -1.6), TIMBER)
	end
	box(forge, "QuenchTrough", Vector3.new(2.8, 2.4, 5.6), Vector3.new(7.7, 1.2, -3.4), TIMBER)
	trim(forge, "TroughWater", Vector3.new(2, 0.2, 4.8), Vector3.new(7.7, 2.35, -3.4), PANE)
	trim(forge, "TroughBand", Vector3.new(3, 0.4, 0.5), Vector3.new(7.7, 1.7, -5.2), COPPER)
	PROPS.barrel(forge, Vector3.new(19.6, 0, -8))

	-- The other sets stand round the forge on the ground they find, `x` and `z` from the forge, front to the square.
	into = folder
	local function stand(x: number, z: number, yaw: number): CFrame
		local p = forge * Vector3.new(x, 0, z)
		return CFrame.new(p.X, ground(p.X, p.Z), p.Z) * forge.Rotation * CFrame.Angles(0, yaw, 0)
	end
	-- a loaded ore cart on the rails from the diggings
	local from, to = stand(22, 5, 0).Position, stand(50, 8, 0).Position
	local track, length = CFrame.lookAt(from, to), (to - from).Magnitude
	for _, s in { -1, 1 } do
		trim(track, "Rail", Vector3.new(0.5, 0.5, length), Vector3.new(s * 1.6, 0.65, -length / 2), IRON)
	end
	for k = 0, 6 do
		local at = Vector3.new(k % 2 * 0.3 - 0.15, 0.2, -1.5 - k * (length - 3) / 6)
		trim(track, "Sleeper", Vector3.new(5.4, 0.5, 1.2), at, TIMBER, CFrame.Angles(0, (k % 3 - 1) * 0.06, 0))
	end
	box(track, "RailStop", Vector3.new(5, 2.6, 1.6), Vector3.new(0, 1.2, 0.6), DARK)
	for _, z in { -8.2, -11.8 } do
		round(track, "CartWheels", Vector3.new(0, 1.7, z), 3.9, 1.6, IRON)
	end
	box(track, "CartBody", Vector3.new(3.4, 1.8, 6), Vector3.new(0, 3, -10), TIMBER)
	for _, s in { -1, 1 } do -- the tub's boards lean out over the wheels
		local lean = CFrame.Angles(0, 0, s * -0.25)
		box(track, "CartSide", Vector3.new(0.5, 2.6, 5.4), Vector3.new(s * 1.95, 3.7, -10), TIMBER, lean)
	end
	for _, z in { -7.4, -12.6 } do
		trim(track, "CartBand", Vector3.new(4.9, 2.7, 0.6), Vector3.new(0, 3.4, z), COPPER)
	end
	for k, o in { { -0.9, -8.6, 2.2 }, { 0.8, -10.3, 2.7 }, { -0.4, -11.8, 1.9 } } do
		local turn = CFrame.Angles(0.5 * k, k * 1.4, 0.4)
		trim(track, "Ore", Vector3.one * o[3], Vector3.new(o[1], 4.9, o[2]), if k == 2 then COPPER else ROCK, turn)
	end
	-- the coal heap in its stone bin
	local bin = stand(27, -7, 0.25)
	box(bin, "CoalBin", Vector3.new(9, 3.8, 1.4), Vector3.new(0, 1.6, 3), DARK)
	for _, s in { -1, 1 } do
		box(bin, "CoalBin", Vector3.new(1.4, 2.8 + s * 0.4, 5.4), Vector3.new(s * 3.8, 1.2, -0.3), DARK)
	end
	local heap = wedge(bin, "CoalHeap", Vector3.new(6.4, 3, 5.6), Vector3.new(0, 1.4, -0.6), 0, COAL, false)
	heap.CastShadow = false
	PROPS.coal(bin, Vector3.new(0.3, 1.6, 0.6))
	PROPS.coal(bin, Vector3.new(-1.2, 0, -3.6))
	trim(
		bin,
		"ShovelHandle",
		Vector3.new(0.3, 4.4, 0.3),
		Vector3.new(4.9, 2.6, -2.4),
		TIMBER,
		CFrame.Angles(0, 0, 0.22)
	)
	trim(bin, "ShovelBlade", Vector3.new(1.3, 1.6, 0.25), Vector3.new(5.4, 0.7, -2.4), IRON, CFrame.Angles(0, 0, 0.22))
	-- the ingot rack: two shelves between stone ends, copper below and iron above
	local rack = stand(-22, -10, -0.35)
	for _, s in { -1, 1 } do
		box(rack, "RackEnd", Vector3.new(1.3, 5 - s * 0.5, 3), Vector3.new(s * 3.9, 2, 0), DARK)
	end
	for k, y in { 1, 3 } do
		box(rack, "RackShelf", Vector3.new(6.8, 0.5, 2.6), Vector3.new(0, y, 0), TIMBER, nil, false).CastShadow = false
		for n, x in { -2.2, -0.6, 1.1, 2.4 } do
			if n + k ~= 6 then -- the upper shelf is short of one
				local size = Vector3.new(1.2, 0.7 + (n + k) % 2 * 0.6, 2.2)
				trim(rack, "Ingot", size, Vector3.new(x, y + 0.25 + size.Y / 2, 0), if k == 1 then COPPER else IRON)
			end
		end
	end
	-- the tool wall: everything hangs in its place but one hammer, and somebody keeps a candle lit under its peg
	local wall = stand(-26, 8, 0)
	box(wall, "ToolWall", Vector3.new(12, 7.4, 1.8), Vector3.new(0, 3, 0), STONE)
	box(wall, "ToolWallFoot", Vector3.new(12.8, 2, 3), Vector3.new(0, 0.6, 0), DARK)
	box(wall, "ToolWallCap", Vector3.new(13.2, 0.9, 3), Vector3.new(0, 7, 0), SLATE, CFrame.Angles(0, 0, 0.015))
	trim(wall, "ToolRail", Vector3.new(11, 0.5, 0.5), Vector3.new(0, 5.7, -1.1), TIMBER)
	hammer(wall, Vector3.new(-4.6, 4.2, -1.2), 2.8, 0.04)
	for _, s in { -1, 1 } do
		trim(
			wall,
			"Tongs",
			Vector3.new(0.22, 2.9, 0.22),
			Vector3.new(-2.6, 4.2, -1.2),
			IRON,
			CFrame.Angles(0, 0, s * 0.16)
		)
	end
	hammer(wall, Vector3.new(-0.8, 4.4, -1.2), 2.2, -0.05)
	local MARK: Finish = { look = "HStone", plain = true, tones = { rgb(228, 220, 204) } } -- stone no soot ever reached
	trim(wall, "MissingHammer", Vector3.new(0.5, 2.4, 0.1), Vector3.new(1.4, 3.6, -0.92), MARK)
	trim(wall, "MissingHammer", Vector3.new(1.7, 0.8, 0.1), Vector3.new(1.4, 4.9, -0.92), MARK)
	trim(wall, "Candle", Vector3.new(0.4, 0.8, 0.4), Vector3.new(1.4, 2, -1.2), MARK)
	P.night(trim(wall, "CandleFlame", Vector3.new(0.2, 0.4, 0.2), Vector3.new(1.4, 2.6, -1.2), LAMP), Glow.FLAME)
	trim(wall, "AxeHandle", Vector3.new(0.35, 3.1, 0.3), Vector3.new(3.4, 4, -1.2), TIMBER)
	trim(wall, "AxeBlade", Vector3.new(1.5, 1.1, 0.3), Vector3.new(3.8, 5, -1.25), IRON)
	hammer(wall, Vector3.new(5, 4.6, -1.2), 1.7, 0.06)

	-- A low thick wall across the road from the capital, with a heavy stone gate over it.
	local at = centre + road * 122
	local mouthAt = Vector3.new(at.X, ground(at.X, at.Y), at.Y)
	local gate = CFrame.lookAt(mouthAt, mouthAt + Vector3.new(road.X, 0, road.Y)) -- front faces out, down the road
	for _, s in { -1, 1 } do
		box(gate, "GatePier", Vector3.new(7, 15, 8), Vector3.new(s * 14, 6, 0), DARK)
		box(gate, "GatePierFoot", Vector3.new(8.2, 2.4, 9.2), Vector3.new(s * 14, 0.8, 0), STONE)
		box(gate, "Banner", Vector3.new(3, 7, 0.3), Vector3.new(s * 14, 8, -4.2), CLOTH, nil, false)
		trim(gate, "BannerRod", Vector3.new(3.8, 0.5, 0.6), Vector3.new(s * 14, 11.7, -4.3), COPPER)
		lantern(gate, Vector3.new(s * 9.4, 11.6, -2.6 - s * 0.4), 1.3, if s == 1 then 40 else nil)
		for k, height in { 6.5, 5, 5.8 } do
			local size = Vector3.new(14.5, height + 2, 5 - k * 0.4)
			local place = Vector3.new(s * (10.5 + k * 14), height / 2 - 1, k * k * 0.8)
			local turn = CFrame.Angles(0, -s * k * 0.07, 0)
			box(gate, "LowWall", size, place, STONE, turn)
			local cap = Vector3.new(15, 0.9, size.Z + 0.8)
			box(gate, "LowWallCap", cap, place + Vector3.yAxis * (size.Y / 2 + 0.3), SLATE, turn)
		end
	end
	box(gate, "GateLintel", Vector3.new(38, 4, 8.6), Vector3.new(0, 15.3, 0), STONE)
	runes(gate, Vector3.new(0, 15.3, -4.35), 6, 4.9, 1.6, 2)
	gable(gate, 36, 7, 17.2, 17, SLATE)
	trim(gate, "GateHammerHead", Vector3.new(4.2, 1.8, 0.5), Vector3.new(0, 20.4, -3.7), COPPER)
	trim(gate, "GateHammerHandle", Vector3.new(1, 2.6, 0.4), Vector3.new(0, 18.8, -3.7), COPPER)

	-- Two rune posts with a caged lamp on top, in the gaps between the houses. Real light comes from
	-- one of them, one gate lamp and the forge, more than 60 studs apart; the other lamps only glow.
	for k, o in { { 52, 14 }, { 89, -16.5 } } do
		local spot = centre + road * o[1] + sideOf * o[2]
		local foot = CFrame.new(spot.X, ground(spot.X, spot.Y), spot.Y) * forge.Rotation * CFrame.Angles(0, k * 0.5, 0)
		box(foot, "RunePostFoot", Vector3.new(3.4, 1.8, 3.4), Vector3.new(0, 0.6, 0), STONE)
		box(foot, "RunePost", Vector3.new(2.3, 6, 2.3), Vector3.new(0, 3.5, 0), DARK)
		runes(foot, Vector3.new(0, 4.2, -1.2), 1, 0, 1.4, k)
		lantern(foot, Vector3.new(0, 7.6, 0), 1.5, if k == 1 then 40 else nil)
	end

	-- Kit.furnish names its pieces by a grey: 128 stall counters (solid) and benches, 90 posts, 205 the board
	Kit.furnish(V, ground, function(size: Vector3, cf: CFrame, grey: number, collide: boolean)
		if grey == 128 and collide then
			-- an awning on two posts over the smith's counter, wares on top; the keeper stands behind at +Z
			for _, s in { -1, 1 } do
				trim(cf, "StallPost", Vector3.new(0.8, 7.4, 0.8), Vector3.new(s * 3.7, 2.2, 2), TIMBER)
			end
			local tilt = CFrame.Angles(0.12, 0, 0.02)
			box(cf, "StallRoof", Vector3.new(9, 0.5, 6), Vector3.new(0, 6, 1.6), AWNING, tilt, false)
			trim(cf, "StallEdge", Vector3.new(8, 1, 0.3), Vector3.new(0, 1.1, -1.1), COPPER)
			for k, x in { -2.4, -0.4, 1.9 } do
				local ware = Vector3.new(1.5 - k * 0.2, 0.7, 1.1)
				local place = Vector3.new(x, 1.8, (k - 2) * 0.3)
				trim(cf, "Ware", ware, place, if k == 2 then IRON else COPPER, CFrame.Angles(0, k, 0))
			end
			return box(cf, "StallCounter", size, Vector3.zero, STONE)
		end
		if grey == 128 then -- a work bench: a stone slab on a darker foot, a tool left on it
			trim(cf, "BenchTop", Vector3.new(5.6, 0.7, 2.6), Vector3.new(0, 1.4, 0), SLATE)
			hammer(cf * CFrame.new(0.8, 2, 0) * CFrame.Angles(math.pi / 2, 0, 0.9), Vector3.zero, 2, 0)
			return box(cf, "Bench", size, Vector3.zero, DARK, nil, false)
		elseif grey == 205 then
			trim(cf, "BoardCap", Vector3.new(7.2, 0.7, 1.6), Vector3.new(0, 2, 0), SLATE)
			trim(cf, "BoardBand", Vector3.new(6.1, 0.5, 0.7), Vector3.new(0, -1.3, 0), COPPER)
			return box(cf, "Board", size, Vector3.zero, TIMBER, nil, false)
		end
		return box(cf, "BoardPost", size, Vector3.zero, TIMBER, nil, collide)
	end)

	return `{Kit.tally(folder)}, forge chimney to y {math.round(floor.Y + 111)}`
end
