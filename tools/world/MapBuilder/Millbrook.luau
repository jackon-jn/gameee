--!strict
-- Millbrook, the human farming village (docs/spec/PHASE1.md): a tall windmill with a gallery, a bakery with a round
-- oven and a bread stall, a two-storey inn with a stable yard, six thatched cottages and fenced wheat, so the outline
-- alone reads at 300 studs. The one shape is a steep thatch gable with a thick rolled eave; every cottage has its own
-- plan, height and roof, and its own yard. Lime plaster, warm timber, thatch and wheat yellow. What glows is the oven, a
-- window or a lantern. Parts only: each *Slot model waits for its mesh. Run MapBuilder("Millbrook"); it rebuilds
-- Workspace.Map.Millbrook.Grey and touches nothing else.
local P = require(script.Parent.HubParts)

return function(Kit: any): string
	local village: any = Kit.shared("Villages").villageMillbrook
	local Glow: any = Kit.shared("GlowConfig")
	local centre: Vector2 = village.centre
	local folder = Kit.folder(Kit.area("Millbrook", "jackon-jn"), "Grey")
	Kit.clear(folder)
	local into: Instance = folder -- the slot model being built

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
	local PLASTER: Finish =
		{ look = "Plaster", plain = true, tones = { rgb(246, 234, 208), rgb(240, 222, 190), rgb(250, 241, 222) } }
	local TIMBER: Finish =
		{ look = "Timber", plain = true, tones = { rgb(168, 126, 90), rgb(154, 114, 82), rgb(182, 140, 102) } }
	local SHADE: Finish = { look = "Timber", plain = true, tones = { rgb(104, 76, 54) } } -- the dark line under an eave
	local STONE: Finish =
		{ look = "HStone", plain = true, tones = { rgb(188, 176, 156), rgb(174, 162, 144), rgb(200, 188, 168) } }
	local FOOTING: Finish = { look = "HStone", plain = true, tones = { rgb(150, 138, 120), rgb(140, 128, 112) } }
	local WOOD: Finish =
		{ look = "Wood", plain = true, tones = { rgb(204, 166, 122), rgb(188, 150, 110), rgb(216, 180, 136) } }
	local PAINTED: Finish = { look = "Wood", plain = true, tones = { rgb(214, 178, 82), rgb(204, 168, 74) } } -- wheat yellow
	local THATCH: Finish =
		{ look = "Thatch", plain = true, tones = { rgb(212, 138, 70), rgb(200, 124, 62), rgb(222, 154, 80) } }
	local CUT: Finish = { look = "Thatch", plain = true, tones = { rgb(168, 104, 54), rgb(156, 96, 50) } } -- cut straw ends
	local STRAW: Finish = { look = "Thatch", plain = true, tones = { rgb(228, 178, 104) } } -- the fresh straw of a ridge
	local WHEAT: Finish =
		{ look = "Hay", plain = true, tones = { rgb(214, 190, 96), rgb(204, 178, 84), rgb(222, 200, 112) } }
	local STEM: Finish = { look = "Hay", plain = true, tones = { rgb(138, 156, 72), rgb(126, 144, 64) } }
	local HAY: Finish = { look = "Hay", plain = true, tones = { rgb(210, 174, 88), rgb(196, 160, 78) } }
	local LEAF: Finish = { look = "Hay", plain = true, tones = { rgb(120, 146, 74), rgb(146, 168, 92) } }
	local FLOWER: Finish = { look = "Hay", plain = true, tones = { rgb(232, 206, 118), rgb(222, 128, 96) } }
	local SOIL: Finish = { look = "Timber", plain = true, tones = { rgb(112, 86, 62) } }
	local CLOTH: Finish = { look = "Cloth", tones = { rgb(214, 170, 70) } }
	local CREAM: Finish = { look = "CreamCanvas", tones = { rgb(234, 222, 194), rgb(222, 209, 180) } }
	local BREAD: Finish = { look = "Plaster", tones = { rgb(196, 138, 76), rgb(180, 121, 64), rgb(210, 154, 90) } }
	local IRON: Finish = { look = "Iron", tones = { rgb(170, 164, 160) } } -- over a dark map
	-- by day panes are the capital's blue grey and lamps its pale horn (CapitalStreet): GlowConfig's dark glass read as black
	-- holes in Play; NightGlow keeps whatever the day look is
	local PANE: Finish = { look = "Glass", tones = { rgb(62, 74, 92) } }
	local LAMP: Finish = { look = "Glass", tones = { rgb(214, 194, 158) } }
	local EMBER: Finish = { look = "Glow", tones = { Glow.FLAME } }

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

	local function box(name: string, size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.part(into, name, size, cf, finish.look, collide), finish)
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
	local function wheel(name: string, size: Vector3, cf: CFrame, finish: Finish): BasePart -- a disc round X of `cf`
		local part = box(name, size, cf, finish, false) :: Part
		part.Shape = Enum.PartType.Cylinder
		return part
	end
	-- A slope: high at the end that `cf`'s +Z points to.
	local function slope(name: string, size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.wedge(into, name, size, cf, finish.look, collide), finish)
	end
	-- One corner of a hipped roof over its own rectangle: `sx`, `sz` say which corner, the peak is at the opposite one.
	local function hip(name: string, size: Vector3, cf: CFrame, sx: number, sz: number, finish: Finish)
		local part = Instance.new("CornerWedgePart")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Size = if sx == sz then Vector3.new(size.Z, size.Y, size.X) else size
		-- a corner wedge peaks at its own +X, -Z corner
		part.CFrame = cf * CFrame.Angles(0, if sx == sz then sx * math.pi / 2 elseif sx > 0 then math.pi else 0, 0)
		paint(part, finish)
		part.Parent = into
	end
	-- Trim and props: no collision, no shadow, hidden from far away.
	local function trim(name: string, size: Vector3, cf: CFrame, finish: Finish): BasePart
		return Kit.small(folder, box(name, size, cf, finish, false))
	end
	-- A round of straw, wood or bread along Z of `cf`: two crossed boxes, a quarter of a cylinder's triangles. It throws
	-- no shadow of its own; a `prop` is also hidden from far away.
	local function roll(
		name: string,
		cf: CFrame,
		length: number,
		across: number,
		finish: Finish,
		prop: boolean?
	): BasePart
		local body = box(name, Vector3.new(across, across * 0.72, length), cf, finish, false)
		for _, part in { body, box(name, Vector3.new(across * 0.72, across, length - 0.1), cf, finish, false) } do
			part.CastShadow = false
			if prop then
				Kit.small(folder, part)
			end
		end
		return body
	end
	local UPRIGHT = CFrame.Angles(math.pi / 2, 0, 0) -- stands a roll on its end

	-- A pane on the wall's face `cf`, looking out of it. `shutters` gives it a sill and one wheat-yellow board propped
	-- open over it; with `flowers` it is a front window: two side shutters and a full flower box.
	local function window(cf: CFrame, w: number, h: number, shutters: boolean?, flowers: boolean?)
		P.night(box("Window", Vector3.new(w, h, 0.4), cf, PANE, false), Glow.NIGHT_WINDOW)
		if not shutters then
			return
		end
		local sill = cf * CFrame.new(0, -h / 2 - 0.2, -0.2)
		if flowers then
			trim("FlowerBox", Vector3.new(w + 1.2, 0.8, 1.2), sill * CFrame.new(0, -0.2, -0.4), WOOD)
			for k = 0, 1 do
				local tuft = CFrame.new(k * 1.7 - 1, 0.5, -0.5) * CFrame.Angles(0.3, k * 0.7, 0.4)
				trim("Flowers", Vector3.new(1.6 - k * 0.4, 0.8, 0.9), sill * tuft, if k == 0 then LEAF else FLOWER)
			end
			for _, s in { -1, 1 } do
				local open = CFrame.new(s * (w / 2 + 0.6), 0, -0.25) * CFrame.Angles(0, s * 0.22, 0)
				trim("Shutter", Vector3.new(1.2, h + 0.2, 0.2), cf * open, PAINTED)
			end
		else
			trim("WindowSill", Vector3.new(w + 0.8, 0.4, 0.9), sill, TIMBER)
			local propped = CFrame.new(0, h / 2 + 0.1, -0.2) * CFrame.Angles(0.95, 0, 0) * CFrame.new(0, -h * 0.36, 0)
			trim("Shutter", Vector3.new(w + 0.5, h * 0.72, 0.25), cf * propped, PAINTED)
		end
	end
	-- A lantern under a short iron arm; it glows at night. `lit` also gives it a real light.
	local function lantern(cf: CFrame, lit: boolean?)
		trim("LampArm", Vector3.new(0.25, 0.25, 1.7), cf * CFrame.new(0, 0.95, -0.7), IRON)
		trim("LampCap", Vector3.new(1.3, 0.35, 1.3), cf * CFrame.new(0, 0.75, -1.3), IRON)
		local glass = box("LampGlass", Vector3.new(0.9, 1.3, 0.9), cf * CFrame.new(0, 0, -1.3), LAMP, false)
		P.night(glass, Glow.NIGHT_LAMP)
		if lit then
			Kit.light(glass, P.WARM, 44, 1.4)
		end
	end

	-- A spot from Villages, as studs from the centre, on the ground.
	local function at(x: number, z: number): Vector3
		return Vector3.new(centre.X + x, ground(centre.X + x, centre.Y + z), centre.Y + z)
	end
	-- A building's frame: its door (-Z) is `gap + depth / 2` in front of the middle, `back` behind the spot.
	local function behind(spot: Vector2, back: Vector2, gap: number, depth: number): CFrame
		local c = spot + back.Unit * (gap + depth / 2)
		local mid = Vector3.new(c.X, ground(c.X, c.Y), c.Y)
		return CFrame.lookAt(mid, mid - Vector3.new(back.X, 0, back.Y))
	end

	-- The village's one shape: two thatch slopes with the ridge along Z of `frame`, over walls `width` apart. A thick
	-- rolled eave with a dark line under it, cut straw down both ends and a ridge of fresh straw held by ties.
	local function thatch(frame: CFrame, width: number, length: number, eave: number, rise: number)
		local half = width / 2 + 1.5
		local pitch, long = math.atan2(rise, half), math.sqrt(half * half + rise * rise)
		for _, s in { -1, 1 } do
			local lean = CFrame.Angles(0, 0, -s * pitch)
			local side = frame * CFrame.new(s * half / 2, eave + rise / 2, 0)
			slope("Thatch", Vector3.new(length + 2, rise, half), side * CFrame.Angles(0, -s * math.pi / 2, 0), THATCH)
			if width > 11 then
				local course = CFrame.new(s * half * 0.13, -rise * 0.13, 0) * lean * CFrame.new(0, 0.2, 0)
				box("ThatchCourse", Vector3.new(long * 0.42, 0.9, length + 2.4), side * course, THATCH, false).CastShadow =
					false
			end
			roll("EaveRoll", frame * CFrame.new(s * (half - 0.4), eave + 0.3, 0) * lean, length + 3, 1.9, THATCH)
			local under = CFrame.new(s * (width / 2 + 0.3), eave - 0.5, 0)
			box("EaveShade", Vector3.new(0.7, 0.6, length + 0.8), frame * under, SHADE, false).CastShadow = false
			for _, e in { -1, 1 } do
				local verge = side * CFrame.new(0, 0.12, e * (length / 2 + 1.15 + s * 0.05)) * lean
				box("Verge", Vector3.new(long * 0.97, 1.4, 1.1), verge, CUT, false).CastShadow = false
			end
		end
		local ridge = frame * CFrame.new(0, eave + rise + 0.1, 0)
		roll("RidgeRoll", ridge, length + 2.8, 1.8, STRAW)
		for k = -1, 1, 2 do
			trim("RidgeTie", Vector3.new(2.1, 2, 0.5), ridge * CFrame.new(0, 0, k * length * 0.3), CUT)
		end
	end
	-- Plaster under the thatch at one end, with a king post, or a loft window in a steep one.
	local function gableEnd(frame: CFrame, width: number, length: number, eave: number, rise: number)
		local half, up = (width / 2 + 1.5) * 0.8, rise * 0.8
		local face = frame * CFrame.new(0, eave + 0.2, -length / 2 - 1.1)
		for _, s in { -1, 1 } do
			local cf = face * CFrame.new(s * half / 2, up / 2, 0) * CFrame.Angles(0, -s * math.pi / 2, 0)
			slope("Gable", Vector3.new(0.4, up, half), cf, PLASTER, false).CastShadow = false
		end
		if rise > 11 then
			window(face * CFrame.new(0, rise * 0.28, -0.2), 1.9, 1.9)
		else
			box("KingPost", Vector3.new(0.7, up, 0.5), face * CFrame.new(0, up / 2, -0.2), TIMBER, false)
		end
	end
	local TURN, QUARTER = CFrame.Angles(0, math.pi, 0), CFrame.Angles(0, math.pi / 2, 0)

	-- One roof for each kind of outline; `frame` is the building's, its door at -Z.
	local ROOFS: { [string]: (CFrame, number, number, number, number) -> () } = {}
	function ROOFS.Gable(frame, width, depth, eave, rise) -- its steep end faces the door
		thatch(frame, width, depth, eave, rise)
		gableEnd(frame, width, depth, eave, rise)
		gableEnd(frame * TURN, width, depth, eave, rise)
	end
	function ROOFS.Hooded(frame, width, depth, eave, rise) -- the same with a hipped hood pulled over both ends
		ROOFS.Gable(frame, width, depth, eave, rise)
		local out = 3
		local hood = Vector3.new((width / 2 + 1.5) * 0.44, rise * 0.44, out)
		for _, e in { -1, 1 } do
			local face = frame * CFrame.new(0, eave + rise * 0.56, e * (depth / 2 + 1.2))
			for _, s in { -1, 1 } do
				hip("Hood", hood, face * CFrame.new(s * hood.X / 2, hood.Y / 2 + 0.7, e * out / 2), s, e, THATCH)
			end
			local edge = face * CFrame.new(0, 0.5, e * (out - 0.6)) * QUARTER
			box("HoodEdge", Vector3.new(1.1, 1, hood.X * 2 + 0.8), edge, CUT, false).CastShadow = false
		end
	end
	function ROOFS.Long(frame, width, depth, eave, rise) -- its eaves face the door
		ROOFS.Gable(frame * QUARTER, depth, width, eave, rise)
	end
	function ROOFS.Cross(frame, width, depth, eave, rise) -- the same with a second gable over the door
		ROOFS.Long(frame, width, depth, eave, rise)
		local across = width * 0.5
		local up = (across / 2 + 1.5) * 1.2
		local front = frame * CFrame.new(-width * 0.12, 0, -depth / 4)
		thatch(front, across, depth / 2, eave + 0.6, up)
		gableEnd(front, across, depth / 2, eave + 0.6, up)
	end
	function ROOFS.Dormers(frame, width, depth, eave, rise) -- the same with two small gables in the front slope
		ROOFS.Long(frame, width, depth, eave, rise)
		for _, s in { -1, 1 } do
			local small = frame * CFrame.new(s * width * 0.24, eave + 2, -depth / 2 + 1.6)
			box("DormerWall", Vector3.new(4.6, 4, 5), small, PLASTER, false).CastShadow = false
			window(small * CFrame.new(0, 0.2, -2.6), 2.2, 2.4)
			for _, k in { -1, 1 } do
				local cf = small * CFrame.new(k * 1.6, 3.4, 0.6) * CFrame.Angles(0, -k * math.pi / 2, 0)
				slope("DormerThatch", Vector3.new(7.4, 3.4, 3.2), cf, THATCH, false)
				local verge = CFrame.new(k * 1.6, 3.6, -3.2) * CFrame.Angles(0, 0, -k * 0.82)
				box("DormerVerge", Vector3.new(4.8, 0.9, 0.8), small * verge, CUT, false).CastShadow = false
			end
			roll("DormerRidge", small * CFrame.new(0, 5.2, 0.6), 8, 1, STRAW)
		end
	end
	function ROOFS.Hipped(frame, width, depth, eave, rise) -- slopes on all four sides
		local half = depth / 2 + 1.4
		local ridge = width - depth
		for _, e in { -1, 1 } do
			local side = frame * CFrame.new(0, eave + rise / 2, e * half / 2)
			slope("Thatch", Vector3.new(ridge, rise, half), if e > 0 then side * TURN else side, THATCH, false)
			for _, s in { -1, 1 } do
				hip(
					"Thatch",
					Vector3.new(half, rise, half),
					side * CFrame.new(s * (ridge + half) / 2, 0, 0),
					s,
					e,
					THATCH
				)
			end
			local edge = frame * CFrame.new(0, eave + 0.2, e * (half - 0.3)) * QUARTER
			roll("EaveRoll", edge, width + 3, 1.6, THATCH)
			roll("EaveRoll", frame * CFrame.new(e * (width / 2 + 1.1), eave + 0.3, 0), depth + 3, 1.6, THATCH)
		end
		roll("RidgeRoll", frame * CFrame.new(0, eave + rise, 0) * QUARTER, ridge + 1.6, 1.5, STRAW)
	end

	-- A half-door of planks in a timber frame; a high wall also has a small thatch gable over it.
	local function door(frame: CFrame, depth: number, hood: boolean?)
		local face = frame * CFrame.new(0, 0, -depth / 2)
		box("Door", Vector3.new(4.4, 7.6, 0.4), face * CFrame.new(0, 3.8, -0.1), WOOD, false)
		trim("DoorSplit", Vector3.new(4.4, 0.35, 0.2), face * CFrame.new(0, 4.1, -0.35), SHADE)
		trim("DoorHandle", Vector3.new(0.35, 0.8, 0.3), face * CFrame.new(1.5, 3, -0.45), IRON)
		for _, s in { -1, 1 } do
			trim("DoorPost", Vector3.new(0.7, 7.6, 0.7), face * CFrame.new(s * 2.5, 3.8, -0.2), TIMBER)
			if hood then
				local cf = face * CFrame.new(s * 1.8, 9.5, -1.3) * CFrame.Angles(0, -s * math.pi / 2, 0)
				slope("DoorHood", Vector3.new(2.8, 2.6, 3.6), cf, THATCH, false)
			end
		end
		box("DoorLintel", Vector3.new(6.2, 0.8, 0.9), face * CFrame.new(0, 7.9, -0.2), TIMBER, false)
		trim("Doorstep", Vector3.new(5.6, 0.5, 2), face * CFrame.new(0.2, 0.1, -1), STONE)
	end
	-- `side` is the side of the door with the lantern; the front window stands on the other, wide fronts have two.
	local function house(
		frame: CFrame,
		width: number,
		depth: number,
		height: number,
		rise: number,
		kind: string,
		side: number,
		lit: boolean?
	)
		into:SetAttribute("Roof", kind)
		box("Walls", Vector3.new(width, height + 1, depth), frame * CFrame.new(0, (height - 1) / 2, 0), PLASTER)
		box("Footing", Vector3.new(width + 0.8, 2.4, depth + 0.8), frame * CFrame.new(0, -0.1, 0), FOOTING, false)
		for _, s in { -1, 1 } do
			if width >= 17 or s ~= side then
				local front = frame * CFrame.new(s * (width / 4 + 1.1), 4.7, -depth / 2 - 0.1)
				window(front, 2.4, 2.8, true, s ~= side)
			end
			local wall = CFrame.new(s * (width / 2 + 0.1), 4.9, s * depth * 0.12)
				* CFrame.Angles(0, -s * math.pi / 2, 0)
			window(frame * wall, 2.6, 2.6, true)
			local brace = CFrame.new(s * (width / 2 - 1.4), height - 2, -depth / 2 - 0.1) * CFrame.Angles(0, 0, s * 0.8)
			box("Brace", Vector3.new(0.6, 3.4, 0.4), frame * brace, TIMBER, false)
			for _, e in { -1, 1 } do
				local post = CFrame.new(s * width / 2, height / 2, e * depth / 2)
				box("CornerPost", Vector3.new(0.9, height, 0.9), frame * post, TIMBER, false)
			end
		end
		-- the back: one window off the middle and a rail, so it is no blank wall
		window(frame * CFrame.new(-side * width * 0.16, 5, depth / 2 + 0.1) * TURN, 2.2, 2.4, true)
		trim("BackRail", Vector3.new(width, 0.6, 0.4), frame * CFrame.new(0, 2.9, depth / 2 + 0.1), TIMBER)
		lantern(frame * CFrame.new(side * 3.6, 7, -depth / 2), lit)
		box(
			"EaveBeam",
			Vector3.new(width + 0.9, 0.9, 1.7),
			frame * CFrame.new(0, height - 0.1, -depth / 2 - 0.7),
			TIMBER,
			false
		)
		door(frame, depth, height >= 12)
		ROOFS[kind](frame, width, depth, height, rise)
	end
	-- Oak on a bare wall `width` wide, from `low` up to `high` on its face `cf`: two braces, and a post between them
	-- unless `open` leaves the middle to a window.
	local function oak(cf: CFrame, width: number, low: number, high: number, open: boolean?)
		local up = high - low
		if not open then
			box("WallPost", Vector3.new(0.7, up, 0.4), cf * CFrame.new(0, low + up / 2, 0), TIMBER, false)
		end
		for _, s in { -1, 1 } do
			local out = width / 2 - 1
			local brace = CFrame.new(s * out * 0.76, low + up / 2, 0)
				* CFrame.Angles(0, 0, s * math.atan2(out * 0.4, up))
			box("BackBrace", Vector3.new(0.6, up * 1.02, 0.35), cf * brace, TIMBER, false)
		end
	end
	local function chimney(frame: CFrame, x: number, z: number, height: number)
		local stack = box("Chimney", Vector3.new(2.4, height, 2.4), frame * CFrame.new(x, height / 2, z), STONE)
		P.smoke(stack, 1)
		box("ChimneyCap", Vector3.new(3.1, 0.8, 3.1), frame * CFrame.new(x, height - 1, z), FOOTING, false)
	end

	-- Yard props. `cf` stands on the ground with its front to -Z.
	local function barrel(cf: CFrame, height: number, across: number)
		roll("Barrel", cf, height, across, WOOD, true)
		roll("BarrelBand", cf, height * 0.5, across + 0.2, IRON, true)
	end
	local function sheaf(cf: CFrame, lean: number)
		local stand = cf * CFrame.Angles(lean, 0, lean * 0.6)
		roll("Sheaf", stand * CFrame.new(0, 1.3, 0) * UPRIGHT, 2.6, 1.3, WHEAT, true)
		roll("SheafHead", stand * CFrame.new(0, 3, 0) * UPRIGHT, 1.1, 2, WHEAT, true)
		trim("SheafTie", Vector3.new(1.4, 0.3, 1.4), stand * CFrame.new(0, 1.7, 0), CUT)
	end
	local function sack(cf: CFrame, lean: number)
		trim("Sack", Vector3.new(1.7, 2.4, 1.4), cf * CFrame.new(0, 1.1, 0) * CFrame.Angles(0.1, 0, lean), CREAM)
		trim("SackNeck", Vector3.new(0.8, 0.6, 0.7), cf * CFrame.new(-lean * 2.4, 2.5, 0.2), CREAM)
	end
	local function churn(cf: CFrame)
		roll("MilkChurn", cf * CFrame.new(0, 1.2, 0) * UPRIGHT, 2.4, 1.5, IRON, true)
		trim("ChurnNeck", Vector3.new(0.9, 0.7, 0.9), cf * CFrame.new(0, 2.7, 0), IRON)
		trim("ChurnLid", Vector3.new(1.3, 0.3, 1.3), cf * CFrame.new(0, 3.1, 0), STONE)
	end
	local function chair(cf: CFrame)
		trim("ChairSeat", Vector3.new(1.7, 0.35, 1.7), cf * CFrame.new(0, 1.7, 0), WOOD)
		trim("ChairBack", Vector3.new(1.7, 2.1, 0.3), cf * CFrame.new(0, 2.8, 0.8), WOOD)
		for _, s in { -1, 1 } do
			trim("ChairLegs", Vector3.new(0.3, 1.6, 1.6), cf * CFrame.new(s * 0.65, 0.8, 0), TIMBER)
		end
	end
	-- One yard for each cottage, in the order of Villages.homes; `x` is the outside of the wall away from the lamp.
	local YARDS: { (CFrame, number) -> () } = {
		function(frame, x) -- a cabbage bed
			local bed = frame * CFrame.new(x * 1.45, 0, -0.5)
			trim("GardenBed", Vector3.new(5, 0.8, 8), bed * CFrame.new(0, 0.2, 0), SOIL)
			for k = 0, 5 do
				local cabbage = bed
					* CFrame.new((k % 2 - 0.5) * 2.3, 0.9, (k // 2 - 1) * 2.5)
					* CFrame.Angles(0, k * 0.9, 0)
				trim("Cabbage", Vector3.new(1.3, 1.1, 1.3), cabbage * CFrame.Angles(0.25, 0, 0.2), LEAF)
			end
		end,
		function(frame, x) -- three straw beehives on a bench
			local bench = frame * CFrame.new(x * 1.4, 0, 0) * CFrame.Angles(0, math.rad(12), 0)
			trim("HiveBench", Vector3.new(2.4, 0.5, 8), bench * CFrame.new(0, 1.7, 0), WOOD)
			for _, s in { -1, 1 } do
				trim("HiveBenchLeg", Vector3.new(1.8, 1.5, 0.5), bench * CFrame.new(0, 0.7, s * 3), TIMBER)
			end
			for k = -1, 1 do
				local hive = bench * CFrame.new(0, 1.9, k * 2.6)
				roll("Beehive", hive * CFrame.new(0, 0.7, 0) * UPRIGHT, 1.4, 2.2, HAY, true)
				roll("Beehive", hive * CFrame.new(0, 1.8, 0) * UPRIGHT, 0.9, 1.6, STRAW, true)
				trim(
					"HiveDoor",
					Vector3.new(0.6, 0.5, 0.6),
					hive * CFrame.new(0, 0.4, -0.7) + frame.LookVector * 0.3,
					SHADE
				)
			end
		end,
		function(frame, x) -- split logs and the block they are split on
			for k, o in { { 0, 0 }, { 1.5, 0 }, { 3, 0 }, { 0.75, 1.3 }, { 2.25, 1.3 } } do
				local log = CFrame.new(x * 1.05 + math.sign(x) * o[1], 0.7 + o[2], k % 2 * 0.3)
				roll("Log", frame * log, 5, 1.4, TIMBER, true)
			end
			local block = frame * CFrame.new(x * 1.35, 0, -5.4)
			roll("ChoppingBlock", block * CFrame.new(0, 0.8, 0) * UPRIGHT, 1.6, 2, WOOD, true)
			trim(
				"AxeHandle",
				Vector3.new(0.3, 2.6, 0.3),
				block * CFrame.new(0.6, 2.6, 0) * CFrame.Angles(0, 0, -0.6),
				WOOD
			)
			trim(
				"AxeHead",
				Vector3.new(1, 0.9, 0.3),
				block * CFrame.new(-0.1, 1.8, 0) * CFrame.Angles(0, 0, -0.6),
				IRON
			)
		end,
		function(frame, x) -- a table set for three; two have eaten, and the third chair is always kept free
			local set = frame * CFrame.new(x * 1.75, 0, -2.4) * CFrame.Angles(0, math.rad(-14), 0)
			trim("TableTop", Vector3.new(6.4, 0.4, 3.6), set * CFrame.new(0, 2.9, 0), WOOD)
			trim("TableCloth", Vector3.new(6.7, 0.15, 1.8), set * CFrame.new(0, 3.12, 0), CLOTH)
			for _, s in { -1, 1 } do
				trim("TableLeg", Vector3.new(0.5, 2.8, 2.6), set * CFrame.new(s * 2.4, 1.4, 0), TIMBER)
				chair(set * CFrame.new(s * 4.4, 0, 0) * CFrame.Angles(0, s * (math.pi / 2 + 0.25), 0))
				trim("Plate", Vector3.new(1.1, 0.12, 1.1), set * CFrame.new(s * 2.3, 3.25, 0), CREAM)
				trim("HalfLoaf", Vector3.new(0.7, 0.45, 0.5), set * CFrame.new(s * 2.2, 3.5, 0.1), BREAD)
				trim("Mug", Vector3.new(0.5, 0.7, 0.5), set * CFrame.new(s * 1.9, 3.5, -1.1), WOOD)
			end
			chair(set * CFrame.new(0, 0, 2.1))
			trim("Plate", Vector3.new(1.1, 0.12, 1.1), set * CFrame.new(0, 3.25, 0.9), CREAM)
			trim(
				"WheatEar",
				Vector3.new(0.2, 0.15, 1.3),
				set * CFrame.new(0, 3.4, 0.9) * CFrame.Angles(0, 0.6, 0),
				WHEAT
			)
			trim("Candle", Vector3.new(0.3, 0.8, 0.3), set * CFrame.new(0, 3.5, 0), CREAM)
			P.night(trim("CandleFlame", Vector3.new(0.25, 0.4, 0.25), set * CFrame.new(0, 4.1, 0), LAMP), Glow.FLAME)
		end,
		function(frame, x) -- washing on a line, and the milk churns by the wall
			for _, z in { -6, 6 } do
				trim("LinePost", Vector3.new(0.5, 7, 0.5), frame * CFrame.new(x * 1.6, 3.4, z), TIMBER)
			end
			trim("WashingLine", Vector3.new(0.15, 0.15, 12), frame * CFrame.new(x * 1.6, 6.5, 0), CREAM)
			for k, w in { 2.6, 1.6, 3 } do
				local sheet = CFrame.new(x * 1.6, 5 + k % 2 * 0.4, (k - 2) * 3.4) * CFrame.Angles(0, 0, 0.08)
				trim("Washing", Vector3.new(0.2, 3 - k % 2 * 0.8, w), frame * sheet, if k == 2 then CLOTH else CREAM)
			end
			for k = 0, 2 do
				churn(frame * CFrame.new(x + math.sign(x) * (1.6 + k % 2 * 0.6), 0, -4 + k * 1.9))
			end
		end,
		function(frame, x) -- the reaper's tools and the last sheaves
			for k, lean in { 0.16, -0.12 } do
				local tool = frame * CFrame.new(x + math.sign(x) * 0.9, 3.4, -3.4 + k * 1.8)
				trim("ToolHandle", Vector3.new(0.3, 6.6, 0.3), tool * CFrame.Angles(lean, 0, math.sign(x) * 0.14), WOOD)
				local head = tool * CFrame.new(-math.sign(x) * 0.4, 3.2, 1 * math.sign(lean))
				trim(if k == 1 then "ScytheBlade" else "RakeHead", Vector3.new(0.25, 0.7, 3), head, IRON)
			end
			for k = 0, 2 do
				sheaf(frame * CFrame.new(x + math.sign(x) * (2 + k % 2 * 1.4), 0, 1.4 + k * 1.7), (k - 1) * 0.12)
			end
		end,
	}

	-- Six cottages, in the order of Villages.homes: width, depth, wall, roof rise, twist (deg), roof, chimney side
	-- (0 = none), and `back` where "away from the meeting place" would put the house on a road. The door stands 1.5
	-- studs behind the spot.
	local COTTAGES: { { any } } = {
		{ 15, 13, 10, 9.5, 7, "Gable", 1 },
		{ 17, 14, 11, 13.5, -8, "Hooded", 0 },
		{ 14, 12, 9.5, 8, 5, "Long", -1 },
		{ 15, 13, 11, 12.5, 0, "Hooded", 1, Vector2.new(1, 1) }, -- turned away from the capital road
		{ 18, 15, 13, 10, -6, "Cross", -1 },
		{ 13, 13, 13, 11.4, 9, "Gable", 0 }, -- narrow, with a loft
	}
	for i, c in COTTAGES do
		local spot: Vector2 = village.homes[i]
		local width, depth, height, rise, twist, kind, side = table.unpack(c)
		local away: Vector2 = c[8] or (spot - village.meeting).Unit
		local turned = CFrame.Angles(0, math.rad(twist), 0) * Vector3.new(away.X, 0, away.Y)
		local frame = behind(spot, Vector2.new(turned.X, turned.Z), 1.5, depth)
		into = Kit.slot(folder, "MillbrookCottage", frame)
		local lamp = if i % 2 == 0 then 1 else -1
		house(frame, width, depth, height, rise, kind, lamp)
		if side ~= 0 then
			chimney(frame, side * width / 4, depth / 4, height + rise + 1.5)
		end
		YARDS[i](frame, -lamp * width / 2)
	end

	-- The windmill (work spot 1): a tapered tower with a gallery, a cap and four long sails facing the meeting place.
	local millSpot: Vector2 = village.work[1]
	local mill = behind(millSpot, Vector2.new(0.5, -0.87), 3.8, 28) -- clear of the homes' straight walks
	into = Kit.slot(folder, "MillbrookWindmill", mill)
	for i = 0, 5 do -- bigger than the Vale's windmill in every measure
		local finish = if i == 0 then STONE else PLASTER
		column("Tower", mill.Position + Vector3.yAxis * (i * 10.5 - 1), 10.5, 28 - i * 2.4, finish)
	end
	box("CapFloor", Vector3.new(19, 1.4, 20), mill * CFrame.new(0, 62.6, 0), TIMBER, false)
	for k = 0, 7 do -- the miller's gallery: eight decks round the tower on braces, below the reach of the sails
		local deck = mill * CFrame.Angles(0, math.rad(22.5 + k * 45), 0) * CFrame.new(0, 15.6 + k % 2 * 0.1, -14.6)
		box("Gallery", Vector3.new(13.6, 0.8, 4.6), deck, WOOD, false)
		box("GalleryRail", Vector3.new(13.6, 0.5, 0.5), deck * CFrame.new(0, 3, -2), TIMBER, false).CastShadow = false
		trim("GalleryPost", Vector3.new(0.7, 3.8, 0.7), deck * CFrame.new(-6.2, 1.6, -2), TIMBER)
		local brace = deck * CFrame.new(0, -2.6, -0.3) * CFrame.Angles(0.75, 0, 0)
		box("GalleryBrace", Vector3.new(0.8, 6.2, 0.8), brace, TIMBER, false).CastShadow = false
	end
	door(mill, 28.4)
	lantern(mill * CFrame.new(3.8, 7, -13.4), true)
	for _, w in { { 24, -20, 11.5 }, { 35, 58, 10.3 }, { 46, 6, 9.1 }, { 57, -52, 7.9 } } do
		local cf = mill * CFrame.new(0, w[1], 0) * CFrame.Angles(0, math.rad(w[2]), 0) * CFrame.new(0, 0, -w[3])
		window(cf, 2.4, 3.4, true)
	end
	ROOFS.Gable(mill, 18, 19, 63, 13)
	-- a worn millstone against the wall and the day's flour
	local stone = mill * CFrame.new(-8.6, 2.6, -12.4) * CFrame.Angles(0, math.rad(118), 0) * CFrame.Angles(0, 0, 0.24)
	wheel("Millstone", Vector3.new(1.1, 5.4, 5.4), stone, FOOTING)
	trim("MillstoneEye", Vector3.new(1.3, 1, 1), stone, SHADE)
	for k = 0, 2 do
		sack(mill * CFrame.new(7.4 + k * 1.6, 0, -13.6 + k * k * 0.9) * CFrame.Angles(0, k * 0.8, 0), (k - 1) * 0.1)
	end
	local hub = mill * CFrame.new(0, 66, -14)
	box("SailAxle", Vector3.new(2.5, 2.5, 6), hub * CFrame.new(0, 0, 2), TIMBER, false)
	local sails = Kit.model(into, "Sails")
	sails.WorldPivot = hub * CFrame.Angles(math.pi / 2, 0, 0) -- HubFx turns round the pivot's up axis
	sails.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	Kit.tag(sails, "Hover", { Hover = true, Spin = 360 / 11.5, HoverRange = 600 })
	local whole = into
	into = sails
	for i = 0, 3 do
		local arm = hub * CFrame.Angles(0, 0, math.rad(45 + i * 90))
		box("SailArm", Vector3.new(1.4, 44, 1.4), arm * CFrame.new(0, 22, -0.6), TIMBER, false)
		box("SailCanvas", Vector3.new(8, 34, 0.4), arm * CFrame.new(4.4, 25, -0.6), CREAM, false)
		for _, y in { 9, 20, 31, 41 } do
			box("SailBar", Vector3.new(8.6, 0.6, 0.7), arm * CFrame.new(4.5, y, -0.7), TIMBER, false)
		end
	end
	into = whole

	-- The bakery (work spot 2), turned south of the capital road, with its domed oven on the far side from the road.
	local bakery = behind(village.work[2], Vector2.new(1, 1), 4, 14)
	into = Kit.slot(folder, "MillbrookBakery", bakery)
	house(bakery, 18, 14, 11, 10.5, "Gable", 1)
	chimney(bakery, -5, 3, 25)
	local side = bakery * CFrame.new(-9.1, 0, 0) * QUARTER -- the wall over the oven, seen from the square
	oak(side, 14, 1, 10.6)
	for i = -2.5, 2.5 do -- a striped awning over the whole front, with a cut edge
		local cf = bakery * CFrame.new(i * 3, 9.1, -9) * CFrame.Angles(-0.3, 0, 0)
		local stripe = if i % 2 == 0.5 then CLOTH else CREAM
		box("Awning", Vector3.new(3, 0.3, 4.4), cf, stripe, false)
		trim("AwningEdge", Vector3.new(2.6, 1, 0.25), cf * CFrame.new(0, -0.5, -2.1), stripe)
	end
	for _, s in { -1, 1 } do
		trim("AwningPost", Vector3.new(0.5, 8.4, 0.5), bakery * CFrame.new(s * 8.6, 4, -10.8), TIMBER)
	end
	local loaf = bakery * CFrame.new(0, 14.4, -8.9) -- the sign: a round loaf with three cuts
	wheel("LoafSign", Vector3.new(0.9, 4.8, 4.8), loaf * QUARTER, BREAD)
	for k = -1, 1 do
		local cut = CFrame.new(k * 1.2, 0, -0.5) * CFrame.Angles(0, 0, 0.5)
		box("LoafCut", Vector3.new(0.4, 3.1 - math.abs(k) * 0.7, 0.2), loaf * cut, CREAM, false)
	end
	-- the bread stall under the awning: three steps of loaves, a basket of long ones and flour
	local stall = bakery * CFrame.new(-5.8, 0, -9.3)
	for k = 0, 2 do
		local step = stall * CFrame.new(0, 0, (k - 1) * 0.9)
		trim("BreadStep", Vector3.new(4.8, 2.6 + k * 0.8, 0.95), step * CFrame.new(0, 1.3 + k * 0.4, 0), WOOD)
		for x = -1, 1 do
			local bread = step * CFrame.new(x * 1.5 + k * 0.15, 3 + k * 0.8, 0) * CFrame.Angles(0, x * 0.2, 0)
			local long = (x + k) % 3 == 0
			trim("Bread", if long then Vector3.new(1.4, 0.6, 0.7) else Vector3.new(1, 0.75, 1), bread, BREAD)
		end
	end
	trim("StallCloth", Vector3.new(4.9, 0.9, 0.15), stall * CFrame.new(0, 2.1, -1.45), CLOTH)
	local basket = bakery * CFrame.new(6.9, 0, -9.6)
	roll("BreadBasket", basket * CFrame.new(0, 0.9, 0) * UPRIGHT, 1.8, 1.8, WOOD, true)
	for k = -1, 1 do
		local long = CFrame.new(k * 0.4, 2, k % 2 * 0.3) * CFrame.Angles(k * 0.12, 0, -k * 0.16)
		trim("LongBread", Vector3.new(0.5, 2.8, 0.5), basket * long, BREAD)
	end
	sack(bakery * CFrame.new(5.2, 0, -8.4), 0.08)
	local oven = (bakery * CFrame.new(-13, 0, 0)).Position
	column("OvenBase", oven - Vector3.yAxis, 4, 8, STONE)
	column("OvenDome", oven + Vector3.yAxis * 3, 3, 7, STONE)
	box("OvenShoulder", Vector3.new(5, 1.4, 5), bakery * CFrame.new(-13, 6.5, 0) * CFrame.Angles(0, 0.5, 0), STONE)
	box("OvenFlue", Vector3.new(1.8, 7, 1.8), bakery * CFrame.new(-13, 9.4, 0.6), STONE)
	trim("OvenFlueCap", Vector3.new(2.5, 0.6, 2.5), bakery * CFrame.new(-13, 12.7, 0.6), FOOTING)
	local mouth = bakery * CFrame.new(-13, 4, -3.7)
	box("OvenMouth", Vector3.new(3.8, 3, 1), mouth, STONE, false)
	box("OvenShelf", Vector3.new(4.6, 0.5, 2), mouth * CFrame.new(0, -1.6, -0.6), STONE, false)
	local fire = box("OvenFire", Vector3.new(2.4, 1.7, 0.3), mouth * CFrame.new(0, -0.3, -0.5), EMBER, false)
	Kit.light(fire, Glow.FLAME, 20, 1.2)
	local peel = bakery * CFrame.new(-9.9, 3.4, -4.2) * CFrame.Angles(0.16, 0, 0.1) -- the long baker's shovel
	trim("PeelHandle", Vector3.new(0.3, 6.4, 0.3), peel, WOOD)
	trim("PeelBlade", Vector3.new(1.5, 1.9, 0.2), peel * CFrame.new(0, 3.8, 0), WOOD)

	-- The inn (work spot 3): two storeys, door north onto the Pilgrim Road, which runs past its spot.
	local inn = behind(village.work[3], Vector2.new(0, 1), 3.8, 16)
	into = Kit.slot(folder, "MillbrookInn", inn)
	house(inn, 24, 16, 19, 11, "Dormers", 1, true)
	box("FloorBeam", Vector3.new(25.4, 1, 17.4), inn * CFrame.new(0, 9.5, 0), TIMBER, false)
	for _, x in { -8, -3, 3, 8 } do
		window(inn * CFrame.new(x, 14, -8.1), 2.6, 3.4, true)
	end
	for _, x in { -5.5, 0, 5.5 } do
		box("WallPost", Vector3.new(0.7, 9, 0.4), inn * CFrame.new(x, 14.4, -8.1), TIMBER, false)
	end
	for _, s in { -1, 1 } do -- its back is seen from the square
		window(inn * CFrame.new(s * 6.4, 13.6 + s * 0.4, 8.1) * TURN, 2.6, 3, true)
	end
	oak(inn * CFrame.new(0, 0, 8.1) * TURN, 10, 10, 18.8)
	-- and so is its east wall, above the stalls: oak on both floors and a flower window under the gable
	local east = inn * CFrame.new(12.1, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	oak(east, 16, 1.2, 9)
	oak(east, 16, 10, 18.8, true)
	window(east * CFrame.new(0, 14.2, 0), 2.8, 3.4, true, true)
	chimney(inn, 8, 4, 33)
	box("SignArm", Vector3.new(0.5, 0.5, 5), inn * CFrame.new(7, 9, -10.5), TIMBER, false)
	local mug = inn * CFrame.new(7, 6.9, -11.2) -- the sign: a tankard with foam and a handle
	roll("TankardSign", mug * UPRIGHT, 3, 2.7, WOOD)
	roll("TankardFoam", mug * CFrame.new(0, 1.6, 0) * UPRIGHT, 0.8, 3.1, CREAM)
	box("TankardHandle", Vector3.new(0.5, 1.8, 1.4), mug * CFrame.new(0, 0, -1.6), WOOD, false)
	box("Porch", Vector3.new(9, 0.8, 4.6), inn * CFrame.new(0, 9, -10) * CFrame.Angles(-0.24, 0, 0), THATCH, false)
	roll("PorchRoll", inn * CFrame.new(0, 8.5, -12.1) * QUARTER, 9.6, 1.3, THATCH)
	for _, s in { -1, 1 } do
		trim("PorchPost", Vector3.new(0.6, 8.6, 0.6), inn * CFrame.new(s * 4, 4.1, -11.8), TIMBER)
	end
	barrel(inn * CFrame.new(-10.6, 1.6, -9.7) * UPRIGHT, 3.2, 2.5)
	barrel(inn * CFrame.new(10.9, 1.5, -9.6) * UPRIGHT, 3, 2.3)
	barrel(inn * CFrame.new(-10.4, 4.3, -9.7), 2.6, 2.1)
	trim("InnBench", Vector3.new(4.6, 0.5, 1.5), inn * CFrame.new(-6.4, 1.8, -9.6), WOOD)
	trim("InnBenchLeg", Vector3.new(3.6, 1.6, 0.8), inn * CFrame.new(-6.4, 0.8, -9.6), TIMBER)

	into = folder
	local function fence(x0: number, z0: number, x1: number, z1: number)
		local a, b = at(x0, z0), at(x1, z1)
		for _, y in { 1.4, 2.8 } do
			local lift = Vector3.yAxis * y
			local size = Vector3.new(0.4, 0.4, (b - a).Magnitude)
			Kit.small(folder, box("FenceRail", size, CFrame.lookAt((a + b) / 2 + lift, b + lift), WOOD))
		end
		local n = math.ceil((b - a).Magnitude / 14)
		for i = 0, n do
			local size = Vector3.new(0.7, 3.6, 0.7) * (if i == n then 0.9 else 1) -- two fences share a corner post
			trim("FencePost", size, CFrame.new(a:Lerp(b, i / n) + Vector3.yAxis * 1.6), WOOD)
		end
	end

	-- The inn's stable yard, on its west side: a hipped stable with two half-doors, a trough, a hay heap and a fence
	-- whose gate stands open to the road.
	local stable = CFrame.new(at(-65, 44))
	into = Kit.model(folder, "InnStable")
	into:SetAttribute("Roof", "Hipped")
	box("Walls", Vector3.new(16, 9, 10), stable * CFrame.new(0, 3.5, 0), WOOD)
	box("Footing", Vector3.new(16.8, 2, 10.8), stable, FOOTING, false)
	box("EaveShade", Vector3.new(16.6, 0.7, 10.6), stable * CFrame.new(0, 7.8, 0), SHADE, false).CastShadow = false
	for _, x in { -4, 4 } do
		local bay = stable * CFrame.new(x, 0, -5.1)
		trim("StallDark", Vector3.new(5, 6.4, 0.3), bay * CFrame.new(0, 3.9, 0), SHADE)
		trim("HalfDoor", Vector3.new(4.8, 3.3, 0.5), bay * CFrame.new(0, 2.4, -0.2), PAINTED)
		for _, s in { -1, 1 } do
			local brace = CFrame.new(0, 2.4, -0.5) * CFrame.Angles(0, 0, s * 0.98)
			trim("HalfDoorBrace", Vector3.new(0.5, 5, 0.2), bay * brace, TIMBER)
		end
	end
	for _, x in { -7.8, 0, 7.8 } do
		box("StablePost", Vector3.new(1, 8, 1), stable * CFrame.new(x, 4, -5), TIMBER, false).CastShadow = false
	end
	ROOFS.Hipped(stable, 16, 10, 8, 4.5)
	trim("Horseshoe", Vector3.new(1.3, 1.5, 0.3), stable * CFrame.new(0, 6.6, -5.7), IRON)
	trim("Trough", Vector3.new(5, 1.7, 2), CFrame.new(at(-59.5, 35)) * CFrame.new(0, 0.8, 0), WOOD)
	local water =
		trim("TroughWater", Vector3.new(4.4, 0.2, 1.4), CFrame.new(at(-59.5, 35)) * CFrame.new(0, 1.65, 0), PLASTER)
	water.Color = rgb(150, 178, 186)
	local heap = CFrame.new(at(-71.5, 36.4)) * CFrame.Angles(0, 0.4, 0)
	trim("HayHeap", Vector3.new(4.6, 1.8, 3.6), heap * CFrame.new(0, 0.8, 0), HAY)
	trim("HayHeap", Vector3.new(2.8, 1.4, 2.4), heap * CFrame.new(0.3, 2.2, 0) * CFrame.Angles(0, 0.7, 0), HAY)
	trim("ForkHandle", Vector3.new(0.3, 5.6, 0.3), heap * CFrame.new(-0.8, 4.4, 0) * CFrame.Angles(0.2, 0, 0.3), WOOD)
	fence(-74, 40, -74, 30)
	fence(-74, 30, -69, 30)
	fence(-61, 30, -56, 30)
	local gate = CFrame.lookAt(at(-69, 30), at(-72.4, 23.4)) -- hung on its west post, wide open
	for _, y in { 0.9, 2, 3.1 } do
		trim("GateBar", Vector3.new(0.35, 0.4, 7), gate * CFrame.new(0, y, -3.7), PAINTED)
	end
	trim("GateBrace", Vector3.new(0.3, 0.4, 7.2), gate * CFrame.new(0, 2, -3.7) * CFrame.Angles(0.32, 0, 0), PAINTED)

	into = folder
	-- Three wheat fields round the last work spots (offsets x0, z0, x1, z1), each with no rail on its village (east)
	-- side: rows of green stems under a golden head, seen from the hill, with loose ears standing over them close up.
	local rng = Random.new(1267)
	for i, f in { { -126, 24, -94, 48 }, { -116, 74, -80, 104 }, { -150, -34, -120, -8 } } do
		local x0, z0, x1, z1 = f[1], f[2], f[3], f[4]
		fence(x0, z0, x1, z0)
		fence(x0, z1, x1, z1)
		fence(x0, z0, x0, z1)
		local spot: Vector2 = village.work[3 + i] - centre
		for z = z0 + 2.4, z1 - 1.8, 4 do
			local pieces = math.ceil((x1 - x0 - 5) / 9)
			local long = (x1 - x0 - 5) / pieces
			for k = 1, pieces do
				local x = x0 + 2.5 + (k - 0.5) * long
				if (Vector2.new(x, z) - spot).Magnitude > long / 2 + 2 then
					local a, b = at(x - long / 2, z), at(x + long / 2, z)
					local cf = CFrame.lookAt((a + b) / 2, b)
					local length = (b - a).Magnitude + 0.1
					local h = rng:NextNumber(1.6, 2.3)
					box("WheatStems", Vector3.new(2, h, length), cf * CFrame.new(0, h / 2 - 0.2, 0), STEM, false).CastShadow =
						false
					box("WheatHeads", Vector3.new(3.1, 1, length), cf * CFrame.new(0, h + 0.2, 0), WHEAT, false).CastShadow =
						false
					for d = -long / 2 + 1.4, long / 2 - 0.6, 4.4 do
						local tilt = CFrame.Angles(
							rng:NextNumber(-0.25, 0.25),
							rng:NextNumber(0, 3),
							rng:NextNumber(-0.25, 0.25)
						)
						local ear = cf * CFrame.new(rng:NextNumber(-0.5, 0.5), h + rng:NextNumber(1, 1.6), d) * tilt
						Kit.small(folder, slope("WheatEar", Vector3.new(0.8, 1.8, 0.9), ear, WHEAT, false))
					end
				end
			end
		end
	end
	-- a scarecrow in the first field, in someone's old coat, and sheaves where the reaping has begun
	local crow = CFrame.new(at(-101, 39.6)) * CFrame.Angles(0, math.rad(-24), 0.05)
	box("ScarecrowPole", Vector3.new(0.6, 9, 0.6), crow * CFrame.new(0, 4, 0), TIMBER, false)
	box(
		"ScarecrowArms",
		Vector3.new(7.4, 0.5, 0.5),
		crow * CFrame.new(0, 6.6, 0) * CFrame.Angles(0, 0, 0.07),
		TIMBER,
		false
	)
	trim("ScarecrowCoat", Vector3.new(2.6, 3.4, 1.3), crow * CFrame.new(0, 5.6, 0), CLOTH)
	for _, s in { -1, 1 } do
		trim(
			"ScarecrowSleeve",
			Vector3.new(2.2, 1.3, 1),
			crow * CFrame.new(s * 2.3, 6.5, 0) * CFrame.Angles(0, 0, 0.07),
			CLOTH
		)
		trim("ScarecrowStraw", Vector3.new(1, 0.7, 0.7), crow * CFrame.new(s * 3.7, 6.5 + s * 0.26, 0), STRAW)
	end
	trim("ScarecrowHead", Vector3.new(1.6, 1.6, 1.5), crow * CFrame.new(0, 8.3, 0) * CFrame.Angles(0, 0, 0.12), CREAM)
	trim("ScarecrowBrim", Vector3.new(3.4, 0.35, 3.2), crow * CFrame.new(0, 9.1, 0) * CFrame.Angles(0, 0, 0.12), STRAW)
	trim("ScarecrowHat", Vector3.new(1.7, 1.2, 1.6), crow * CFrame.new(-0.1, 9.8, 0) * CFrame.Angles(0, 0, 0.2), STRAW)
	for k, s in { { -90.5, 43 }, { -88, 45.6 }, { -116.6, -12 }, { -114.4, -9.6 }, { -76, 86 } } do
		sheaf(CFrame.new(at(s[1], s[2])) * CFrame.Angles(0, k * 1.3, 0), k % 3 * 0.08 - 0.08)
	end

	-- The well, just south of the meeting spot so the spot itself stays free.
	local meet: Vector2 = village.meeting - centre
	local well = at(meet.X, meet.Y + 9.6)
	column("Well", well - Vector3.yAxis, 4, 9, STONE)
	roll("WellMouth", CFrame.new(well + Vector3.yAxis * 3.05) * UPRIGHT, 0.4, 7, SHADE)
	for _, x in { -4, 4 } do
		box("WellPost", Vector3.new(0.8, 9, 0.8), CFrame.new(well + Vector3.new(x, 4.5, 0)), TIMBER)
	end
	thatch(CFrame.new(well), 10, 6, 9, 6.4)
	trim("WellRope", Vector3.new(0.2, 4.6, 0.2), CFrame.new(well + Vector3.new(0.6, 6.6, 0)), WOOD)
	roll("WellBucket", CFrame.new(well + Vector3.new(0.6, 3.9, 0)) * UPRIGHT, 1.4, 1.5, WOOD, true)

	-- Two banners with a lantern on the pole, a cart and a few hay bales.
	for _, p in { Vector2.new(16, -24), Vector2.new(-18, 18) } do
		local foot = at(p.X, p.Y)
		box("BannerPole", Vector3.new(0.7, 17, 0.7), CFrame.new(foot + Vector3.yAxis * 7.5), TIMBER)
		trim("Banner", Vector3.new(4, 7, 0.3), CFrame.new(foot + Vector3.new(2.3, 12, 0)), CLOTH)
		trim("BannerStripe", Vector3.new(1.2, 7.1, 0.4), CFrame.new(foot + Vector3.new(2.3, 12, 0)), CREAM)
		lantern(CFrame.lookAt(foot + Vector3.yAxis * 7.6, at(meet.X, meet.Y) + Vector3.yAxis * 7.6))
	end
	local cart = CFrame.new(at(40, 54)) * CFrame.Angles(0, math.rad(34), 0)
	box("CartBed", Vector3.new(5, 1.6, 8), cart * CFrame.new(0, 3, 0), WOOD)
	box("CartHay", Vector3.new(4.4, 1.8, 7), cart * CFrame.new(0, 4.6, 0), HAY)
	trim("CartHay", Vector3.new(3, 1.2, 4.6), cart * CFrame.new(0.2, 5.9, 0.4) * CFrame.Angles(0, 0.2, 0), HAY)
	for _, x in { -2.8, 2.8 } do
		wheel("CartWheel", Vector3.new(0.8, 4.4, 4.4), cart * CFrame.new(x, 2.2, 0.5), TIMBER)
		box("CartShaft", Vector3.new(0.4, 0.4, 6), cart * CFrame.new(x * 0.6, 2.6, -6.5), TIMBER, false)
	end
	for _, b in { { -84, 40, 20, 0 }, { -83, 35, -35, 0 }, { -84, 38, 5, 3.6 }, { 54, 40, 70, 0 } } do
		local cf = CFrame.new(at(b[1], b[2]) + Vector3.yAxis * (2 + b[4])) * CFrame.Angles(0, math.rad(b[3]), 0)
		roll("HayBale", cf, 4.5, 4.2, HAY).CastShadow = true
		trim("BaleTie", Vector3.new(4.4, 3.2, 0.5), cf, CUT)
	end

	-- Kit.furnish names its pieces by a grey: 128 stall counters (solid) and benches, 90 posts, 205 the board
	Kit.furnish(village, ground, function(size: Vector3, cf: CFrame, grey: number, collide: boolean)
		if grey == 128 and collide then
			-- a striped canvas on two posts over the counter, sacks and loaves on it; the keeper stands behind at +Z
			for _, s in { -1, 1 } do
				trim("StallPost", Vector3.new(0.5, 7.4, 0.5), cf * CFrame.new(s * 3.7, 2.2, 1.6), TIMBER)
			end
			for i = -1, 1 do
				local cover = cf * CFrame.new(i * 2.9, 6 + i * 0.05, 0.6) * CFrame.Angles(-0.22, 0, 0)
				local stripe = if i == 0 then CREAM else CLOTH
				box("StallAwning", Vector3.new(2.9, 0.3, 5.6), cover, stripe, false)
				trim("StallAwningEdge", Vector3.new(2.5, 0.9, 0.25), cover * CFrame.new(0, -0.45, -2.7), stripe)
			end
			trim("StallTop", Vector3.new(7.6, 0.35, 2.6), cf * CFrame.new(0, 1.6, 0), TIMBER)
			trim(
				"FlourBag",
				Vector3.new(1.6, 1.3, 1.3),
				cf * CFrame.new(-2.3, 2.3, 0) * CFrame.Angles(0, 0.3, 0),
				CREAM
			)
			trim(
				"HayBundle",
				Vector3.new(1.9, 0.9, 1.4),
				cf * CFrame.new(0.3, 2.1, 0.1) * CFrame.Angles(0, -0.2, 0),
				HAY
			)
			roll("Bread", cf * CFrame.new(2.3, 2.2, -0.1) * UPRIGHT, 1, 1.5, BREAD, true)
			return box("StallCounter", size, cf, WOOD)
		end
		if grey == 128 then -- a work bench: a board on a trestle with a basket on it
			trim("BenchTop", Vector3.new(5.6, 0.5, 2.6), cf * CFrame.new(0, 1.5, 0), WOOD)
			trim("Basket", Vector3.new(1.4, 1, 1.4), cf * CFrame.new(1.4, 2.2, 0) * CFrame.Angles(0, 0.5, 0), HAY)
			return box("Bench", size, cf, TIMBER, false)
		elseif grey == 205 then
			trim("BoardCap", Vector3.new(7.2, 0.7, 1.6), cf * CFrame.new(0, 2, 0), THATCH)
			return box("Board", size, cf, WOOD, false)
		end
		return box("BoardPost", size, cf, TIMBER, collide)
	end)

	return `{Kit.tally(folder)}, windmill sails to y {math.round(hub.Position.Y + 31)}`
end
