--!strict
-- Grey model of Millbrook, the human farming village (docs/spec/PHASE1.md): a tall windmill, a bakery with a round oven,
-- a two-storey inn, six thatched cottages and fenced wheat, so the outline alone reads at 300 studs. Parts only, for
-- the review gate. Run MapBuilder("Millbrook"); it rebuilds Workspace.Map.Millbrook.Grey and touches nothing else.
return function(Kit: any): string
	local village: any = Kit.shared("Villages").villageMillbrook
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

	local count = 0
	local function paint(part: BasePart, color: Color3): BasePart
		part.Material = Enum.Material.SmoothPlastic
		part.MaterialVariant = ""
		part.Color = color
		part.CanTouch = false
		count += 1
		return part
	end
	local PLASTER, TIMBER = Color3.fromRGB(192, 190, 184), Color3.fromRGB(92, 88, 84)
	local STONE, WOOD = Color3.fromRGB(140, 138, 134), Color3.fromRGB(128, 122, 114)
	local WHEAT: Color3 = village.accent -- the one colour: wheat, thatch and banners

	local function box(size: Vector3, cf: CFrame, color: Color3, collide: boolean?): BasePart
		return paint(Kit.part(into, "Piece", size, cf, "HStone", collide), color)
	end
	local function column(at: Vector3, height: number, width: number, color: Color3, collide: boolean?): BasePart
		return paint(Kit.column(into, "Piece", at, height, width, "HStone", collide), color)
	end
	local function cylinder(size: Vector3, cf: CFrame, color: Color3, collide: boolean?) -- lying: axis is X of `cf`
		(box(size, cf, color, collide) :: Part).Shape = Enum.PartType.Cylinder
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

	-- Thatch gable: two wedges, the ridge running front to back so the steep triangle faces the door.
	local function roof(frame: CFrame, width: number, depth: number, eave: number, rise: number)
		for _, s in { -1, 1 } do
			local cf = frame
				* CFrame.new(s * (width / 4 + 0.75), eave + rise / 2, 0)
				* CFrame.Angles(0, -s * math.pi / 2, 0)
			local size = Vector3.new(depth + 2, rise, width / 2 + 1.5)
			paint(Kit.wedge(into, "Thatch", size, cf, "HStone"), WHEAT)
		end
	end
	local function door(frame: CFrame, depth: number)
		box(Vector3.new(4.4, 7.6, 0.4), frame * CFrame.new(0, 3.8, -depth / 2 - 0.1), TIMBER, false)
	end
	local function house(frame: CFrame, width: number, depth: number, height: number, rise: number)
		box(Vector3.new(width, height + 1, depth), frame * CFrame.new(0, (height - 1) / 2, 0), PLASTER)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local post = CFrame.new(sx * width / 2, height / 2, sz * depth / 2)
				box(Vector3.new(0.9, height, 0.9), frame * post, TIMBER, false)
			end
		end
		box(Vector3.new(width, 0.8, 0.5), frame * CFrame.new(0, height - 0.4, -depth / 2 - 0.1), TIMBER, false)
		door(frame, depth)
		roof(frame, width, depth, height, rise)
	end
	local function chimney(frame: CFrame, x: number, z: number, height: number)
		box(Vector3.new(2.4, height, 2.4), frame * CFrame.new(x, height / 2, z), STONE)
	end

	local function small(part: BasePart)
		Kit.small(folder, part)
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
		house(frame, width, depth, height, rise)
		if side ~= 0 then
			chimney(frame, side * width / 4, depth / 4, height + rise)
		end
	end

	-- The windmill (work spot 1): a tapered tower, a cap and four long sails facing the meeting place.
	local millSpot: Vector2 = village.work[1]
	local mill = behind(millSpot, Vector2.new(0.5, -0.87), 1.5, 28) -- clear of the homes' straight walks
	into = Kit.slot(folder, "MillbrookWindmill", mill)
	for i = 0, 6 do -- bigger than the Vale's windmill in every measure
		column(mill.Position + Vector3.yAxis * (i * 9 - 1), if i == 0 then 10 else 9, 28 - i * 2, PLASTER)
	end
	column(mill.Position + Vector3.yAxis * 62, 1.5, 20, TIMBER)
	door(mill, 28)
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
		box(Vector3.new(8, 34, 0.4), arm * CFrame.new(4.4, 25, -0.6), PLASTER, false)
	end
	into = whole

	-- The bakery (work spot 2), turned south of the capital road, with its domed oven on the far side from the road.
	local bakery = behind(village.work[2], Vector2.new(1, 1), 4, 14)
	into = Kit.slot(folder, "MillbrookBakery", bakery)
	house(bakery, 18, 14, 11, 9)
	chimney(bakery, -5, 3, 24)
	local oven = (bakery * CFrame.new(-13, 0, 0)).Position
	column(oven - Vector3.yAxis, 4, 8, STONE)
	paint(Kit.ball(into, "Oven", oven + Vector3.yAxis * 3, 8, "HStone"), STONE)
	column(oven + Vector3.yAxis * 6, 7, 2, STONE)

	-- The inn (work spot 3): two storeys, door north onto the Pilgrim Road, which runs past its spot.
	local inn = behind(village.work[3], Vector2.new(0, 1), 2, 16)
	into = Kit.slot(folder, "MillbrookInn", inn)
	house(inn, 24, 16, 19, 11)
	box(Vector3.new(25.4, 1, 17.4), inn * CFrame.new(0, 9.5, 0), TIMBER, false)
	for _, x in { -8, -3, 3, 8 } do
		small(box(Vector3.new(2.6, 3.4, 0.4), inn * CFrame.new(x, 14, -8.1), TIMBER, false))
	end
	chimney(inn, 8, 4, 33)
	box(Vector3.new(0.5, 0.5, 5), inn * CFrame.new(7, 9, -10.5), TIMBER, false)
	box(Vector3.new(0.4, 3.4, 3.6), inn * CFrame.new(7, 7, -11), WHEAT, false)

	into = folder
	-- Three wheat fields round the last work spots (offsets x0, z0, x1, z1), each with no rail on its village (east) side.
	local rng = Random.new(1267)
	local function fence(x0: number, z0: number, x1: number, z1: number)
		local a, b = at(x0, z0), at(x1, z1)
		for _, y in { 1.4, 2.8 } do
			local lift = Vector3.yAxis * y
			small(box(Vector3.new(0.4, 0.4, (b - a).Magnitude), CFrame.lookAt((a + b) / 2 + lift, b + lift), WOOD))
		end
		local n = math.ceil((b - a).Magnitude / 8)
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
		for x = x0 + 3, x1 - 3, 6.5 do
			for z = z0 + 3, z1 - 3, 6.5 do
				local p = Vector2.new(x + rng:NextNumber(-1.5, 1.5), z + rng:NextNumber(-1.5, 1.5))
				if (p - spot).Magnitude > 4 then
					local h = rng:NextNumber(2.5, 4)
					local cf = CFrame.new(at(p.X, p.Y) + Vector3.yAxis * h / 2)
					local turn = CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
					local size = Vector3.new(rng:NextNumber(3, 5), h, rng:NextNumber(2, 3.5))
					small(box(size, cf * turn, WHEAT, false))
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

	-- Two banners, a cart and a few hay bales.
	for _, p in { Vector2.new(16, -24), Vector2.new(-18, 18) } do
		local foot = at(p.X, p.Y)
		column(foot, 16, 0.8, TIMBER)
		small(box(Vector3.new(4, 7, 0.3), CFrame.new(foot + Vector3.new(2.3, 12, 0)), WHEAT, false))
	end
	local cart = CFrame.new(at(40, 54)) * CFrame.Angles(0, math.rad(34), 0)
	box(Vector3.new(5, 1.6, 8), cart * CFrame.new(0, 3, 0), WOOD)
	box(Vector3.new(4.4, 1.8, 7), cart * CFrame.new(0, 4.6, 0), WHEAT)
	for _, x in { -3, 3 } do
		cylinder(Vector3.new(0.8, 4.4, 4.4), cart * CFrame.new(x, 2.2, 0.5), TIMBER)
		box(Vector3.new(0.4, 0.4, 6), cart * CFrame.new(x * 0.6, 2.6, -6.5), TIMBER, false)
	end
	for _, b in { { -84, 40, 20, 0 }, { -83, 35, -35, 0 }, { -84, 38, 5, 3.6 }, { 54, 40, 70, 0 } } do
		local cf = CFrame.new(at(b[1], b[2]) + Vector3.yAxis * (2 + b[4])) * CFrame.Angles(0, math.rad(b[3]), 0)
		cylinder(Vector3.new(4.5, 4, 4), cf, WHEAT, false)
	end

	Kit.furnish(village, ground, function(size, cf, grey, collide)
		return box(size, cf, Color3.fromRGB(grey, grey, grey), collide)
	end, Color3.fromRGB(128, 112, 90)) -- farm cobbles

	return `{count} parts, windmill sails to y {math.round(hub.Position.Y + 31)}`
end
