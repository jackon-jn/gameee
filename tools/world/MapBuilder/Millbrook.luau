--!strict
-- Millbrook, the human farming village (docs/spec/PHASE1.md): a tall windmill, a bakery with a round oven, a two-storey
-- inn, six thatched cottages and fenced wheat, so the outline alone reads at 300 studs. Lime plaster, dark timber and
-- thatch; the bakery shows a loaf over a striped awning and the inn a hanging tankard. What glows is the oven, a window
-- or a lantern. Parts only: each *Slot model waits for its mesh. Run MapBuilder("Millbrook"); it rebuilds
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
	local STONE: Finish =
		{ look = "HStone", plain = true, tones = { rgb(188, 176, 156), rgb(174, 162, 144), rgb(200, 188, 168) } }
	local WOOD: Finish =
		{ look = "Wood", plain = true, tones = { rgb(204, 166, 122), rgb(188, 150, 110), rgb(216, 180, 136) } }
	local THATCH: Finish =
		{ look = "Thatch", plain = true, tones = { rgb(218, 146, 74), rgb(200, 124, 62), rgb(230, 168, 88) } }
	local WHEAT: Finish =
		{ look = "Hay", plain = true, tones = { rgb(222, 221, 43), rgb(232, 204, 52), rgb(214, 212, 48) } }
	local STEM: Finish = { look = "Hay", plain = true, tones = { rgb(58, 81, 11), rgb(70, 96, 16) } }
	local HAY: Finish = { look = "Hay", plain = true, tones = { rgb(224, 188, 92), rgb(210, 172, 80) } }
	local CLOTH: Finish = { look = "Cloth", tones = { rgb(214, 170, 70) } }
	local CREAM: Finish = { look = "CreamCanvas", tones = { rgb(234, 222, 194), rgb(222, 209, 180) } }
	local BREAD: Finish = { look = "Plaster", tones = { rgb(196, 138, 76), rgb(180, 121, 64), rgb(210, 154, 90) } }
	local IRON: Finish = { look = "Iron", tones = { rgb(78, 74, 72) } }
	local PANE: Finish = { look = "Glass", tones = { Glow.DAY_GLASS.color } }
	local EMBER: Finish = { look = "Glow", tones = { Glow.FLAME } }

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

	local function box(size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.part(into, "Piece", size, cf, finish.look, collide), finish)
	end
	local function column(at: Vector3, height: number, width: number, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.column(into, "Piece", at, height, width, finish.look, collide), finish)
	end
	local function cylinder(size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart -- axis is X of `cf`
		local part = box(size, cf, finish, collide) :: Part
		part.Shape = Enum.PartType.Cylinder
		return part
	end
	-- Trim and props: no collision, no shadow, hidden from far away.
	local function trim(size: Vector3, cf: CFrame, finish: Finish): BasePart
		return Kit.small(folder, box(size, cf, finish, false))
	end
	local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
	local function small(part: BasePart)
		Kit.small(folder, part)
	end

	-- A pane, with a sill and shutters if asked; `cf` is on the wall's face and looks out of it.
	local function window(cf: CFrame, w: number, h: number, shutters: boolean?)
		P.night(box(Vector3.new(w, h, 0.4), cf, PANE, false), Glow.NIGHT_WINDOW)
		if shutters then
			trim(Vector3.new(w + 0.8, 0.4, 0.9), cf * CFrame.new(0, -h / 2 - 0.2, -0.2), TIMBER)
			for _, s in { -1, 1 } do
				local open = CFrame.new(s * (w / 2 + 0.5), 0, -0.25) * CFrame.Angles(0, s * 0.22, 0)
				trim(Vector3.new(0.95, h + 0.2, 0.2), cf * open, WOOD)
			end
		end
	end
	-- A lantern under a short iron arm; it glows at night. `lit` also gives it a real light: six in the village.
	local function lantern(cf: CFrame, lit: boolean?)
		trim(Vector3.new(0.25, 0.25, 1.7), cf * CFrame.new(0, 0.9, -0.7), IRON)
		local glass = box(Vector3.new(0.9, 1.3, 0.9), cf * CFrame.new(0, 0, -1.3), PANE, false)
		P.night(glass, Glow.NIGHT_LAMP)
		if lit then
			Kit.light(glass, P.WARM, 34, 1.2)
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

	-- Thatch gable: two wedges, the ridge running front to back so the steep triangle faces the door, with a thick
	-- lower course on each side of a house and a ridge roll.
	local function roof(frame: CFrame, width: number, depth: number, eave: number, rise: number)
		local half = width / 2 + 1.5
		local pitch = math.atan2(rise, half)
		for _, s in { -1, 1 } do
			local cf = frame * CFrame.new(s * half / 2, eave + rise / 2, 0) * CFrame.Angles(0, -s * math.pi / 2, 0)
			paint(Kit.wedge(into, "Thatch", Vector3.new(depth + 2, rise, half), cf, THATCH.look), THATCH)
			if width > 12 then
				local course = CFrame.new(s * half * 0.84, eave + rise * 0.16, 0) * CFrame.Angles(0, 0, -s * pitch)
				box(Vector3.new(half * 0.42, 0.9, depth + 2.5), frame * course, THATCH, false)
			end
		end
		local top = CFrame.new(0, eave + rise - 0.3, 0) * CFrame.Angles(0, 0, math.pi / 4)
		box(Vector3.new(1.3, 1.3, depth + 2.9), frame * top, THATCH, false)
	end
	local function door(frame: CFrame, depth: number)
		box(Vector3.new(4.4, 7.6, 0.4), frame * CFrame.new(0, 3.8, -depth / 2 - 0.1), WOOD, false)
		box(Vector3.new(5.8, 0.8, 0.9), frame * CFrame.new(0, 7.9, -depth / 2 - 0.2), TIMBER, false)
	end
	-- Plaster under the thatch at the front, with a king post, or a loft window in a steep one.
	local function gable(frame: CFrame, width: number, depth: number, eave: number, rise: number)
		local half, up = (width / 2 + 1.5) * 0.74, rise * 0.74
		local face = frame * CFrame.new(0, eave + 0.2, -depth / 2 - 1.1)
		for _, s in { -1, 1 } do
			local cf = face * CFrame.new(s * half / 2, up / 2, 0) * CFrame.Angles(0, -s * math.pi / 2, 0)
			paint(Kit.wedge(into, "Gable", Vector3.new(0.4, up, half), cf, PLASTER.look, false), PLASTER)
		end
		if rise > 12 then
			window(face * CFrame.new(0, rise * 0.28, -0.2), 1.9, 1.9)
		else
			box(Vector3.new(0.7, up, 0.5), face * CFrame.new(0, up / 2, -0.2), TIMBER, false)
		end
	end
	-- `side` is the side of the door with the lantern; the front window stands on the other, wide fronts have two.
	local function house(
		frame: CFrame,
		width: number,
		depth: number,
		height: number,
		rise: number,
		side: number,
		lit: boolean?
	)
		box(Vector3.new(width, height + 1, depth), frame * CFrame.new(0, (height - 1) / 2, 0), PLASTER)
		box(Vector3.new(width + 0.7, 2.4, depth + 0.7), frame * CFrame.new(0, -0.1, 0), STONE, false)
		gable(frame, width, depth, height, rise)
		for _, s in { -1, 1 } do
			if width >= 17 or s ~= side then
				window(frame * CFrame.new(s * (width / 4 + 1.1), 4.7, -depth / 2 - 0.1), 2.4, 2.8, true)
			end
			local wall = CFrame.new(s * (width / 2 + 0.1), 4.9, s * depth * 0.12)
				* CFrame.Angles(0, -s * math.pi / 2, 0)
			window(frame * wall, 2.6, 2.6)
			local brace = CFrame.new(s * (width / 2 - 1.4), height - 2, -depth / 2 - 0.1) * CFrame.Angles(0, 0, s * 0.8)
			box(Vector3.new(0.6, 3.4, 0.4), frame * brace, TIMBER, false)
		end
		lantern(frame * CFrame.new(side * 3, 7, -depth / 2), lit)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local post = CFrame.new(sx * width / 2, height / 2, sz * depth / 2)
				box(Vector3.new(0.9, height, 0.9), frame * post, TIMBER, false)
			end
		end
		box(Vector3.new(width + 0.9, 0.9, 1.7), frame * CFrame.new(0, height - 0.1, -depth / 2 - 0.7), TIMBER, false)
		door(frame, depth)
		roof(frame, width, depth, height, rise)
	end
	local function chimney(frame: CFrame, x: number, z: number, height: number)
		box(Vector3.new(2.4, height, 2.4), frame * CFrame.new(x, height / 2, z), STONE)
		box(Vector3.new(3.1, 0.8, 3.1), frame * CFrame.new(x, height - 1, z), STONE, false)
	end
	local function barrel(cf: CFrame, height: number, across: number)
		small(cylinder(Vector3.new(height, across, across), cf, WOOD, false))
		small(cylinder(Vector3.new(height * 0.5, across + 0.2, across + 0.2), cf, IRON, false))
	end

	-- Six cottages, in the order of Villages.homes: gap from spot to door wall, width, depth, wall, roof rise, twist
	-- (deg), chimney side (0 = none), and `back` where "away from the meeting place" would put the house on a road.
	local COTTAGES: { { any } } = {
		{ 1.5, 15, 13, 10, 7, 7, 1 },
		{ 1.5, 17, 14, 11, 15, -8, 0 },
		{ 1.5, 14, 12, 9.5, 10, 5, -1 },
		{ 1.5, 15, 13, 10, 13, 0, 1, Vector2.new(1, 1) }, -- turned away from the capital road
		{ 1.5, 18, 15, 12, 8, -6, -1 },
		{ 1.5, 13, 13, 9, 17, 9, 0 },
	}
	for i, c in COTTAGES do
		local spot: Vector2 = village.homes[i]
		local gap, width, depth, height, rise, twist, side = c[1], c[2], c[3], c[4], c[5], c[6], c[7]
		local away: Vector2 = c[8] or (spot - village.meeting).Unit
		local turned = CFrame.Angles(0, math.rad(twist), 0) * Vector3.new(away.X, 0, away.Y)
		local frame = behind(spot, Vector2.new(turned.X, turned.Z), gap, depth)
		into = Kit.slot(folder, "MillbrookCottage", frame)
		house(frame, width, depth, height, rise, if i % 2 == 0 then 1 else -1)
		if side ~= 0 then
			chimney(frame, side * width / 4, depth / 4, height + rise)
		end
	end

	-- The windmill (work spot 1): a tapered tower, a cap and four long sails facing the meeting place.
	local millSpot: Vector2 = village.work[1]
	local mill = behind(millSpot, Vector2.new(0.5, -0.87), 1.5, 28) -- clear of the homes' straight walks
	into = Kit.slot(folder, "MillbrookWindmill", mill)
	for i = 0, 6 do -- bigger than the Vale's windmill in every measure
		local finish = if i == 0 then STONE else PLASTER
		column(mill.Position + Vector3.yAxis * (i * 9 - 1), if i == 0 then 10 else 9, 28 - i * 2, finish)
	end
	column(mill.Position + Vector3.yAxis * 62, 1.5, 20, TIMBER)
	door(mill, 28)
	lantern(mill * CFrame.new(3.4, 7, -13.4), true)
	for _, w in { { 13, 34, 12.9 }, { 22, -20, 11.9 }, { 31, 58, 10.9 }, { 40, 6, 9.9 }, { 49, -52, 8.9 } } do
		window(mill * CFrame.new(0, w[1], 0) * CFrame.Angles(0, math.rad(w[2]), 0) * CFrame.new(0, 0, -w[3]), 2.4, 3.4)
	end
	roof(mill, 18, 19, 63, 13)
	local hub = mill * CFrame.new(0, 66, -14)
	box(Vector3.new(2.5, 2.5, 6), hub * CFrame.new(0, 0, 2), TIMBER, false)
	local sails = Kit.model(into, "Sails")
	sails.WorldPivot = hub * CFrame.Angles(math.pi / 2, 0, 0) -- HubFx turns round the pivot's up axis
	sails.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	Kit.tag(sails, "Hover", { Hover = true, Spin = 360 / 11.5, HoverRange = 600 })
	local whole = into
	into = sails
	for i = 0, 3 do
		local arm = hub * CFrame.Angles(0, 0, math.rad(45 + i * 90))
		box(Vector3.new(1.4, 44, 1.4), arm * CFrame.new(0, 22, -0.6), TIMBER, false)
		box(Vector3.new(8, 34, 0.4), arm * CFrame.new(4.4, 25, -0.6), CREAM, false)
		for _, y in { 15, 33 } do
			box(Vector3.new(8.6, 0.6, 0.7), arm * CFrame.new(4.5, y, -0.7), TIMBER, false)
		end
	end
	into = whole

	-- The bakery (work spot 2), turned south of the capital road, with its domed oven on the far side from the road.
	local bakery = behind(village.work[2], Vector2.new(1, 1), 4, 14)
	into = Kit.slot(folder, "MillbrookBakery", bakery)
	house(bakery, 18, 14, 11, 9, 1, true)
	chimney(bakery, -5, 3, 24)
	for i = -2.5, 2.5 do -- a striped awning over the whole front
		local cf = bakery * CFrame.new(i * 3, 9, -9.4) * CFrame.Angles(-0.3, 0, 0)
		box(Vector3.new(3, 0.3, 5.2), cf, if i % 2 == 0.5 then CLOTH else CREAM, false)
	end
	for _, s in { -1, 1 } do
		trim(Vector3.new(0.5, 8.4, 0.5), bakery * CFrame.new(s * 8.6, 4, -11.6), TIMBER)
	end
	local loaf = bakery * CFrame.new(0, 14, -8.7) -- the sign: a round loaf with three cuts
	cylinder(Vector3.new(0.9, 4.8, 4.8), loaf * CFrame.Angles(0, math.pi / 2, 0), BREAD, false)
	for k = -1, 1 do
		local cut = CFrame.new(k * 1.2, 0, -0.5) * CFrame.Angles(0, 0, 0.5)
		box(Vector3.new(0.4, 3.1 - math.abs(k) * 0.7, 0.2), loaf * cut, CREAM, false)
	end
	trim(Vector3.new(4.6, 2.9, 1.8), bakery * CFrame.new(-5.8, 1.4, -9.4), WOOD)
	trim(Vector3.new(5.4, 0.4, 2.6), bakery * CFrame.new(-5.8, 3, -9.4) * CFrame.Angles(-0.08, 0, 0), WOOD)
	for k, x in { -7.6, -5.7 } do
		local round = CFrame.new(x, 3.7, -9.6 + k * 0.2) * UPRIGHT
		small(cylinder(Vector3.new(1 + k * 0.1, 1.7, 1.7), bakery * round, BREAD, false))
	end
	for k, x in { -4.4, -3.7 } do
		trim(Vector3.new(0.6, 0.6, 2.1), bakery * CFrame.new(x, 3.5, -9.4) * CFrame.Angles(0, k * 0.2 - 0.3, 0), BREAD)
	end
	for k, x in { 5.4, 7.1 } do -- flour
		local sack = CFrame.new(x, 1.3, -8.7 + k * 0.2) * CFrame.Angles(0.12, k * 0.7, 0.06)
		trim(Vector3.new(1.7, 2.8, 1.4), bakery * sack, CREAM)
	end
	local oven = (bakery * CFrame.new(-13, 0, 0)).Position
	column(oven - Vector3.yAxis, 4, 8, STONE)
	paint(Kit.ball(into, "Oven", oven + Vector3.yAxis * 3, 8, STONE.look), STONE)
	column(oven + Vector3.yAxis * 6, 7, 2, STONE)
	local mouth = bakery * CFrame.new(-13, 4, -3.7)
	box(Vector3.new(3.8, 3, 1), mouth, STONE, false)
	box(Vector3.new(4.6, 0.5, 2), mouth * CFrame.new(0, -1.6, -0.6), STONE, false)
	local fire = box(Vector3.new(2.4, 1.7, 0.3), mouth * CFrame.new(0, -0.3, -0.5), EMBER, false)
	Kit.light(fire, Glow.FLAME, 20, 1.2)

	-- The inn (work spot 3): two storeys, door north onto the Pilgrim Road, which runs past its spot.
	local inn = behind(village.work[3], Vector2.new(0, 1), 2, 16)
	into = Kit.slot(folder, "MillbrookInn", inn)
	house(inn, 24, 16, 19, 11, 1, true)
	box(Vector3.new(25.4, 1, 17.4), inn * CFrame.new(0, 9.5, 0), TIMBER, false)
	for _, x in { -8, -3, 3, 8 } do
		window(inn * CFrame.new(x, 14, -8.1), 2.6, 3.4)
	end
	for _, x in { -5.5, 0, 5.5 } do
		box(Vector3.new(0.7, 9, 0.4), inn * CFrame.new(x, 14.4, -8.1), TIMBER, false)
	end
	for _, s in { -1, 1 } do -- its back is seen from the square
		window(inn * CFrame.new(s * 6.4, 13.6 + s * 0.4, 8.1) * CFrame.Angles(0, math.pi, 0), 2.6, 3)
	end
	box(Vector3.new(0.7, 9.4, 0.4), inn * CFrame.new(-1, 14.4, 8.1) * CFrame.Angles(0, 0, 0.42), TIMBER, false)
	chimney(inn, 8, 4, 33)
	box(Vector3.new(0.5, 0.5, 5), inn * CFrame.new(7, 9, -10.5), TIMBER, false)
	local mug = inn * CFrame.new(7, 6.9, -11.2) -- the sign: a tankard with foam and a handle
	cylinder(Vector3.new(3, 2.6, 2.6), mug * UPRIGHT, WOOD, false)
	cylinder(Vector3.new(0.7, 3, 3), mug * CFrame.new(0, 1.6, 0) * UPRIGHT, CREAM, false)
	box(Vector3.new(0.5, 1.8, 1.4), mug * CFrame.new(0, 0, -1.6), WOOD, false)
	box(Vector3.new(9, 0.8, 4.6), inn * CFrame.new(0, 9, -10) * CFrame.Angles(-0.24, 0, 0), THATCH, false)
	for _, s in { -1, 1 } do
		trim(Vector3.new(0.6, 8.6, 0.6), inn * CFrame.new(s * 4, 4.1, -11.8), TIMBER)
	end
	barrel(inn * CFrame.new(-10.6, 1.6, -9.7) * UPRIGHT, 3.2, 2.5)
	barrel(inn * CFrame.new(10.9, 1.5, -9.6) * UPRIGHT, 3, 2.3)
	barrel(inn * CFrame.new(-10.4, 4.3, -9.7) * CFrame.Angles(0, 1.4, 0), 2.6, 2.1)
	trim(Vector3.new(4.6, 0.5, 1.5), inn * CFrame.new(-6.4, 1.8, -9.6), WOOD)
	trim(Vector3.new(3.6, 1.6, 0.8), inn * CFrame.new(-6.4, 0.8, -9.6), TIMBER)

	into = folder
	-- Three wheat fields round the last work spots (offsets x0, z0, x1, z1), each with no rail on its village (east)
	-- side: rows of green stems under a golden head, seen from the hill, with loose ears standing over them close up.
	local rng = Random.new(1267)
	local function fence(x0: number, z0: number, x1: number, z1: number)
		local a, b = at(x0, z0), at(x1, z1)
		for _, y in { 1.4, 2.8 } do
			local lift = Vector3.yAxis * y
			small(box(Vector3.new(0.4, 0.4, (b - a).Magnitude), CFrame.lookAt((a + b) / 2 + lift, b + lift), WOOD))
		end
		local n = math.ceil((b - a).Magnitude / 11)
		for i = 0, n do
			small(box(Vector3.new(0.7, 3.6, 0.7), CFrame.new(a:Lerp(b, i / n) + Vector3.yAxis * 1.6), WOOD, false))
		end
	end
	for i, f in { { -126, 24, -94, 48 }, { -116, 74, -80, 104 }, { -150, -34, -120, -8 } } do
		local x0, z0, x1, z1 = f[1], f[2], f[3], f[4]
		fence(x0, z0, x1, z0)
		fence(x0, z1, x1, z1)
		fence(x0, z0, x0, z1)
		local spot: Vector2 = village.work[3 + i] - centre
		for z = z0 + 2.2, z1 - 1.8, 3 do
			local pieces = math.ceil((x1 - x0 - 5) / 9)
			local long = (x1 - x0 - 5) / pieces
			for k = 1, pieces do
				local x = x0 + 2.5 + (k - 0.5) * long
				if (Vector2.new(x, z) - spot).Magnitude > long / 2 + 2 then
					local a, b = at(x - long / 2, z), at(x + long / 2, z)
					local cf = CFrame.lookAt((a + b) / 2, b)
					local length = (b - a).Magnitude + 0.1
					local h = rng:NextNumber(1.6, 2.3)
					box(Vector3.new(1.1, h, length), cf * CFrame.new(0, h / 2 - 0.2, 0), STEM, false).CastShadow = false
					box(Vector3.new(1.9, 0.9, length), cf * CFrame.new(0, h + 0.2, 0), WHEAT, false).CastShadow = false
					for d = -long / 2 + 0.8, long / 2 - 0.6, 1.8 do
						local tilt = CFrame.Angles(
							rng:NextNumber(-0.25, 0.25),
							rng:NextNumber(0, 3),
							rng:NextNumber(-0.25, 0.25)
						)
						local ear = cf * CFrame.new(rng:NextNumber(-0.5, 0.5), h + rng:NextNumber(0.9, 1.4), d) * tilt
						small(box(Vector3.new(0.5, 1.5, 0.5), ear, WHEAT, false))
					end
				end
			end
		end
	end

	-- The well, just south of the meeting spot so the spot itself stays free.
	local meet: Vector2 = village.meeting - centre
	local well = at(meet.X, meet.Y + 9)
	column(well - Vector3.yAxis, 4, 9, STONE)
	column(well + Vector3.yAxis * 3, 0.2, 7, TIMBER, false)
	for _, x in { -4, 4 } do
		box(Vector3.new(0.8, 9, 0.8), CFrame.new(well + Vector3.new(x, 4.5, 0)), TIMBER)
	end
	roof(CFrame.new(well), 10, 6, 9, 4)
	trim(Vector3.new(0.2, 4.6, 0.2), CFrame.new(well + Vector3.new(0.6, 6.6, 0)), WOOD)
	small(cylinder(Vector3.new(1.4, 1.5, 1.5), CFrame.new(well + Vector3.new(0.6, 3.9, 0)) * UPRIGHT, WOOD, false))

	-- Two banners with a lantern on the pole, a cart and a few hay bales.
	for _, p in { Vector2.new(16, -24), Vector2.new(-18, 18) } do
		local foot = at(p.X, p.Y)
		column(foot, 16, 0.8, TIMBER)
		small(box(Vector3.new(4, 7, 0.3), CFrame.new(foot + Vector3.new(2.3, 12, 0)), CLOTH, false))
		lantern(CFrame.lookAt(foot + Vector3.yAxis * 7.6, at(meet.X, meet.Y) + Vector3.yAxis * 7.6), true)
	end
	local cart = CFrame.new(at(40, 54)) * CFrame.Angles(0, math.rad(34), 0)
	box(Vector3.new(5, 1.6, 8), cart * CFrame.new(0, 3, 0), WOOD)
	box(Vector3.new(4.4, 1.8, 7), cart * CFrame.new(0, 4.6, 0), HAY)
	for _, x in { -3, 3 } do
		cylinder(Vector3.new(0.8, 4.4, 4.4), cart * CFrame.new(x, 2.2, 0.5), TIMBER)
		box(Vector3.new(0.4, 0.4, 6), cart * CFrame.new(x * 0.6, 2.6, -6.5), TIMBER, false)
	end
	for _, b in { { -84, 40, 20, 0 }, { -83, 35, -35, 0 }, { -84, 38, 5, 3.6 }, { 54, 40, 70, 0 } } do
		local cf = CFrame.new(at(b[1], b[2]) + Vector3.yAxis * (2 + b[4])) * CFrame.Angles(0, math.rad(b[3]), 0)
		cylinder(Vector3.new(4.5, 4, 4), cf, HAY, false)
	end

	-- Kit.furnish names its pieces by a grey: 150 paving, 128 stall counters (solid) and benches, 90 posts, 205 the board
	Kit.furnish(village, ground, function(size, cf, grey, collide)
		if grey == 128 and collide then
			-- a striped canvas on two posts over the counter, sacks and loaves on it; the keeper stands behind at +Z
			for _, s in { -1, 1 } do
				trim(Vector3.new(0.5, 7.4, 0.5), cf * CFrame.new(s * 3.7, 2.2, 1.6), TIMBER)
			end
			for i = -1, 1 do
				local cover = CFrame.new(i * 2.9, 6 + i * 0.05, 0.6) * CFrame.Angles(-0.22, 0, 0)
				box(Vector3.new(2.9, 0.3, 5.6), cf * cover, if i == 0 then CREAM else CLOTH, false)
			end
			trim(Vector3.new(1.6, 1.3, 1.3), cf * CFrame.new(-2.3, 2.1, 0) * CFrame.Angles(0, 0.3, 0), CREAM)
			trim(Vector3.new(1.9, 0.9, 1.4), cf * CFrame.new(0.3, 1.9, 0.1) * CFrame.Angles(0, -0.2, 0), HAY)
			small(cylinder(Vector3.new(1, 1.5, 1.5), cf * CFrame.new(2.3, 2, -0.1) * UPRIGHT, BREAD, false))
		end
		local finish = if grey == 90 then TIMBER elseif grey == 150 then STONE else WOOD
		return box(size, cf, finish, collide)
	end, rgb(128, 112, 90)) -- farm cobbles

	return `{count} parts, windmill sails to y {math.round(hub.Position.Y + 31)}`
end
