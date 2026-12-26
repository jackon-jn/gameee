--!strict
-- Grey plan of the first walk, for the review gate (docs/spec/PHASE1.md): a new west gate and wall, the clock tower,
-- the stone arch, the lake's bridge, the cart, the signpost and the windmill's place. Ground read by raycast. Run MapBuilder("ArrivalGrey"); it rebuilds Workspace.Map.ArrivalPlan.Grey and touches nothing else.
return function(Kit: any): string
	local H = Kit.shared("HubLayout")
	local folder = Kit.folder(Kit.area("ArrivalPlan", "jackon-jn"), "Grey")
	Kit.clear(folder)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): Vector3
		local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -900, 0), params)
		return Vector3.new(x, if hit then hit.Position.Y else 0, z)
	end

	local into: Instance = folder -- the slot model being built
	local count = 0
	local function paint(part: BasePart, grey: number): BasePart
		part.Material = Enum.Material.SmoothPlastic
		part.MaterialVariant = ""
		part.Color = Color3.fromRGB(grey, grey, grey)
		part.CanTouch = false
		count += 1
		return part
	end
	local function box(name: string, size: Vector3, cf: CFrame, grey: number, collide: boolean?): BasePart
		return paint(Kit.part(into, name, size, cf, "HStone", collide), grey)
	end
	local hill = H.HILL.at

	local function column(name: string, at: Vector3, height: number, width: number, grey: number)
		paint(Kit.column(into, name, at, height, width, "HStone", true), grey)
	end
	-- A far landmark is one model that every client keeps.
	local function landmark(name: string, pivot: Vector3): Model
		local m = Kit.slot(folder, name, CFrame.new(pivot))
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		return m
	end
	-- The great wall on the hub edge and its west gate: two heavy gate towers over a 24 stud opening, then buttressed
	-- curtain wall. The two sides are unlike: turrets at unequal gaps, a tall tower at another distance and height, and
	-- runs stepped towards the hill (-x) or back, with a corner turret at each step.
	local WALL, TOWER, PIECES = 70, 110, 13 -- 13 pieces of 40 studs carry each side out to about 550
	-- -1 is the north side, 1 the south. `step` is a piece's x offset; a turret stands after a piece.
	local SIDES: { [number]: any } = {
		[-1] = { turrets = { [1] = true }, great = 4, height = TOWER - 8, width = 22, step = { [8] = -7, [9] = -7 } },
		[1] = {
			turrets = {},
			great = 9,
			height = TOWER + 30,
			width = 28,
			step = { [3] = -6, [4] = -6, [5] = -6, [12] = 6, [13] = 6 },
		},
	}
	local stands: { { any } } = {} -- the wall's towers, for the far stand-in
	local function tower(at: Vector3, height: number, width: number)
		column("Tower", at, height, width, 140)
		column("TowerCollar", at + Vector3.yAxis * (height - 6), 6, width + 4, 160)
		for i, cap in { 1, 0.7, 0.4 } do -- a stepped cone
			local rise = width * 0.35
			column("TowerRoof", at + Vector3.yAxis * (height + (i - 1) * rise), rise, (width + 2) * cap, 100)
		end
		table.insert(stands, { at, height, width })
	end
	local gate = ground(-552, 0)
	local westGate = landmark("WestGate", gate)
	for _, side in { -1, 1 } do
		into = westGate
		tower(ground(-552, side * 23), TOWER, 22)
		local plan = SIDES[side]
		for i = 1, PIECES do -- one WallSection each
			local dx = plan.step[i] or 0
			local at = ground(-552 + dx, side * (34 + i * 40 - 20))
			into = Kit.slot(folder, "WallSection", CFrame.new(at))
			box("Wall", Vector3.new(8, WALL, 40), CFrame.new(at + Vector3.yAxis * WALL / 2), 132, true)
			local foot = at + Vector3.new(-6, (WALL - 16) / 2, 16)
			box("Buttress", Vector3.new(5, WALL - 16, 6), CFrame.new(foot), 150, true)
			box("Parapet", Vector3.new(11, 3, 40), CFrame.new(at + Vector3.yAxis * (WALL - 5)), 160, false)
			for k = -1, 1 do
				local merlon = at + Vector3.new(0, WALL + 3, k * 13)
				box("Merlon", Vector3.new(9, 6, 6), CFrame.new(merlon), 132, false)
			end
			local after = if i == PIECES then dx else plan.step[i + 1] or 0
			local corner = ground(-552 + (dx + after) / 2, side * (34 + i * 40))
			if i == plan.great then
				tower(corner, plan.height, plan.width)
			elseif i == PIECES then
				tower(corner, WALL + 28, 18)
			elseif after ~= dx or plan.turrets[i] then
				tower(corner, WALL + 16, 14)
			end
		end
	end
	into = westGate
	box("GateArch", Vector3.new(10, 20, 26), CFrame.new(gate + Vector3.yAxis * 36), 140, true)
	box("GateCrown", Vector3.new(12, 6, 30), CFrame.new(gate + Vector3.yAxis * 49), 160, false)
	-- The wall's line and towers, hidden inside them: it is what a far player still sees when the pieces are not sent.
	into = landmark("WallSkyline", gate)
	for _, side in { -1, 1 } do
		local step = SIDES[side].step
		local first = 1
		for i = 1, PIECES do
			if i == PIECES or (step[i] or 0) ~= (step[i + 1] or 0) then -- one box per straight run
				local length = (i - first + 1) * 40
				local at = ground(-552 + (step[i] or 0), side * (34 + (first - 1) * 40 + length / 2))
				local size = Vector3.new(6, WALL - 4, length)
				box("Line", size, CFrame.new(at + Vector3.yAxis * (WALL - 4) / 2), 132, false).CastShadow = false
				first = i + 1
			end
		end
	end
	for _, stand in stands do
		local at, height, width = table.unpack(stand)
		local thick = if math.abs(at.Z) < 30 then 16 else width * 0.65 -- the gate's two cores stay as they were
		local size = Vector3.new(thick, height - 2, thick)
		box("Core", size, CFrame.new(at + Vector3.yAxis * size.Y / 2), 140, false).CastShadow = false
	end

	-- The clock tower behind the wall, south of the avenue: from the hill it stands clear of the Book Tower.
	local clock = ground(-470, 74)
	into = landmark("ClockTower", clock)
	box("ClockTower", Vector3.new(30, 112, 30), CFrame.new(clock + Vector3.yAxis * 56), 150, true)
	Kit.tag(
		box("ClockBelfry", Vector3.new(36, 8, 36), CFrame.new(clock + Vector3.yAxis * 116), 120, false),
		"AmbientLoop",
		{ Loop = "BellTower" }
	)
	column("ClockSpire", clock + Vector3.yAxis * 120, 24, 14, 95)
	box("ClockFace", Vector3.new(0.4, 16, 16), CFrame.new(clock + Vector3.new(-15.2, 92, 0)), 235, false)
	box("ClockFace", Vector3.new(16, 16, 0.4), CFrame.new(clock + Vector3.new(0, 92, -15.2)), 235, false)
	into = folder

	-- Stone arch over the path, the lake's bridge, the market street up to the gate, a fruit cart. The path and the
	-- water are terrain (ArrivalTerrain).
	for _, side in { -1, 1 } do
		column("ArchPier", ground(-815, 3 + side * 13), 18, 5, 150)
	end
	box("Arch", Vector3.new(5, 4, 31), CFrame.new(ground(-815, 3) + Vector3.yAxis * 19), 150, false)
	-- An arched deck of six segments over broad piers, so the hill reads arches and not a plank.
	local water = Vector3.new(-676, H.LAKE.y + 0.5, 6)
	local DECK, RUN = 20, 20 -- deck and ramp width; a ramp's least run
	local SEGMENTS, HALF, END, RISE = 6, 42, 5, 5 -- half span; the deck's height at its ends and how much the middle adds
	local function deck(dx: number): Vector3 -- a point on the deck's top
		return water + Vector3.new(dx, END + RISE * (1 - (dx / HALF) ^ 2), 0)
	end
	into = Kit.slot(folder, "StoneArchBridge", CFrame.lookAt(water, water + Vector3.xAxis))
	local function parapet(a: Vector3, b: Vector3) -- `a` and `b` are on the floor's edge
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, 1.75, 0)
		box("BridgeParapet", Vector3.new(1.2, 3.5, (b - a).Magnitude + 0.3), cf, 160, true).CastShadow = false
	end
	local edge = Vector3.new(0, 0, DECK / 2 - 0.6)
	for i = 1, SEGMENTS do
		local a, b = deck(-HALF + (i - 1) * 2 * HALF / SEGMENTS), deck(-HALF + i * 2 * HALF / SEGMENTS)
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -1, 0)
		box("Bridge", Vector3.new(DECK, 2, (b - a).Magnitude + 0.3), cf, 188, true)
		parapet(a + edge, b + edge)
		parapet(a - edge, b - edge)
	end
	for _, side in { -1, 1 } do -- a ramp up to the deck at each end: its top face runs from the ground to the deck's
		local top = deck(side * HALF)
		-- low ground at the foot lengthens the ramp, so it stays under 25 degrees
		local foot = ground(top.X + side * RUN, water.Z)
		local run = math.max(RUN, (top.Y - foot.Y) / math.tan(math.rad(24)))
		foot = ground(top.X + side * run, water.Z)
		local ramp = CFrame.lookAt((top + foot) / 2, top) * CFrame.new(0, -0.5, 0)
		box("BridgeRamp", Vector3.new(DECK, 1, (top - foot).Magnitude), ramp, 188, true)
		parapet(foot + edge, top + edge)
		parapet(foot - edge, top - edge)
	end
	for _, dx in { -HALF, -HALF / 3, HALF / 3, HALF } do
		local high = deck(dx).Y - 2 - (water.Y - 6)
		local at = Vector3.new(water.X + dx, water.Y - 6 + high / 2, water.Z)
		box("BridgePier", Vector3.new(8, high, DECK + 5), CFrame.new(at), 150, false)
	end
	into = folder
	-- A market street: each stall turned to the road and a little to the hill, on corner posts. South of the road a low
	-- pair and, past them, one tall gabled stall with a pennant.
	local STALLS: { { any } } = { -- x, z, counter width, front height of the awning, its grey, gabled
		{ -640, -13, 9, 9, 190, false },
		{ -610, 21, 13, 10.5, 215, false },
		{ -592, 19, 8, 7.5, 165, false },
		{ -574, 20, 15, 14, 120, true },
		{ -536, -18, 11, 8.5, 205, false },
		{ -512, 17, 9, 10, 180, false },
	}
	for _, stall in STALLS do
		local x, z, width, high, tone, gabled = table.unpack(stall)
		local at = ground(x, z)
		local frame = CFrame.lookAt(at, at + Vector3.new(-0.35, 0, -math.sign(z)))
		box("Stall", Vector3.new(width, 3.5, 3), frame * CFrame.new(0, 1.75, -2), 120, true)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local post = high + (if sz > 0 and not gabled then 2.5 else 0)
				local foot = frame * CFrame.new(sx * width / 2, post / 2, sz * 3.5)
				box("StallPost", Vector3.new(0.8, post, 0.8), foot, 90, false)
			end
		end
		if gabled then
			for _, s in { -1, 1 } do
				local slope = CFrame.new(s * (width / 4 + 0.4), high + 2, 0) * CFrame.Angles(0, 0, -s * 0.48)
				box("StallAwning", Vector3.new(width / 2 + 2, 0.8, 9), frame * slope, tone, false)
			end
			box("StallPost", Vector3.new(0.6, 9, 0.6), frame * CFrame.new(0, high + 7.5, 0), 90, false)
			box("StallPennant", Vector3.new(5, 2.6, 0.3), frame * CFrame.new(2.8, high + 10.5, 0), 215, false)
		else
			local slope = CFrame.new(0, high + 1.25, 0) * CFrame.Angles(-math.atan(2.5 / 7), 0, 0)
			box("StallAwning", Vector3.new(width + 2, 0.8, 9), frame * slope, tone, false)
		end
	end
	local cart = ground(-762, 23)
	box("Cart", Vector3.new(10, 6, 6), CFrame.new(cart + Vector3.yAxis * 3), 120, true)
	for _, a in { { -3, -4 }, { -1.5, -4.6 }, { 0.5, -4.2 } } do -- apples spilt on the path side
		local at = cart + Vector3.new(a[1], 0.6, a[2])
		Kit.small(folder, paint(Kit.ball(folder, "Apple", at, 1.2, "HStone", false), 180))
	end

	-- The signpost on the way down, a traveller by it and a keeper at the first stall. Their words are data elsewhere.
	local post = ground(-880, -30)
	box("SignpostPole", Vector3.new(0.8, 7, 0.8), CFrame.new(post + Vector3.yAxis * 3.5), 90, true).CastShadow = false
	local sign = box("Signpost", Vector3.new(0.4, 2, 6), CFrame.new(post + Vector3.yAxis * 6), 205, false)
	Kit.tag(sign, "Readable", { Page = "HillSignpost" })
	for _, npc in
		{
			{ x = -874, z = -27, label = "Traveller", giver = "hilltraveller" },
			{ x = -640, z = -8, label = "Stallkeeper", giver = "stallkeeper" },
		}
	do
		local at = ground(npc.x, npc.z) + Vector3.yAxis * 2.5
		local anchor = box("NpcAnchor", Vector3.new(2, 5, 2), CFrame.new(at), 180, false)
		anchor.Transparency = 1
		Kit.tag(anchor, "NPC_Anchor", { Role = "Townsfolk", Label = npc.label, Giver = npc.giver })
	end

	-- The windmill stands on its hill already; the marker says which way it must face the path.
	local mill = ground(-1043, 8)
	box("WindmillFace", Vector3.new(1, 1, 30), CFrame.new(mill + Vector3.new(20, 40, 0)), 90, false)

	return `{count} parts, path {math.round((-440 - hill.X))} studs`
end
