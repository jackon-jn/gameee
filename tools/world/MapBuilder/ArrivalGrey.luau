--!strict
-- Grey plan of the first walk, for the review gate (docs/spec/PHASE1.md): the path from the arrival hill to a new west
-- gate, the stone arch, the lake, the cart, the signpost, the windmill's place and the surf slope. Ground read by
-- raycast. Run MapBuilder("ArrivalGrey"); it rebuilds Workspace.Map.ArrivalPlan.Grey and touches nothing else.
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
	-- A flat ribbon that lies on the ground along `points`.
	local function ribbon(name: string, points: { Vector2 }, width: number, grey: number)
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local n = math.ceil((b - a).Magnitude / 12)
			for k = 1, n do
				local p, q = a:Lerp(b, (k - 1) / n), a:Lerp(b, k / n)
				local from, to = ground(p.X, p.Y), ground(q.X, q.Y)
				local size = Vector3.new(width, 0.6, (to - from).Magnitude + 0.6)
				box(name, size, CFrame.lookAt((from + to) / 2, to), grey, false).CastShadow = false
			end
		end
	end

	local hill = H.HILL.at
	-- The path: it bends once on the slope and once below it, and meets the west avenue on its centre line.
	ribbon("Path", {
		hill + Vector2.new(6, 0),
		Vector2.new(-880, -14),
		Vector2.new(-760, 12),
		Vector2.new(-640, 4),
		Vector2.new(-552, 0),
		Vector2.new(-440, 0),
	}, 14, 168)
	-- The long clean surf slope, north of the path: nothing stands on it, it bends into the path and runs through
	-- the gate.
	ribbon("SurfSlope", {
		hill + Vector2.new(0, -20),
		Vector2.new(-860, -72),
		Vector2.new(-700, -56),
		Vector2.new(-600, -20),
		Vector2.new(-560, -4),
	}, 26, 205)

	local function column(name: string, at: Vector3, height: number, width: number, grey: number)
		paint(Kit.column(into, name, at, height, width, "HStone", true), grey)
	end
	-- A far landmark is one model that every client keeps.
	local function landmark(name: string, pivot: Vector3): Model
		local m = Kit.slot(folder, name, CFrame.new(pivot))
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		return m
	end
	-- The great wall on the hub edge and its west gate: two towers and a wall walk over a 24 stud opening.
	local WALL, TOWER, PIECES = 70, 110, 13 -- 13 pieces of 40 studs carry each side out to about 550
	local gate = ground(-552, 0)
	local westGate = landmark("WestGate", gate)
	for _, side in { -1, 1 } do
		into = westGate
		local foot = ground(-552, side * 19)
		column("GateTower", foot, TOWER, 14, 140)
		column("GateRoof", foot + Vector3.yAxis * TOWER, 14, 17, 110)
		for i = 1, PIECES do -- curtain wall running off each tower, one WallSection each, a turret every third
			local at = ground(-552, side * (26 + i * 40 - 20))
			into = Kit.slot(folder, "WallSection", CFrame.new(at))
			box("Wall", Vector3.new(8, WALL, 40), CFrame.new(at + Vector3.yAxis * WALL / 2), 132, true)
			if i % 3 == 0 then
				column("Turret", ground(-552, side * (26 + i * 40)), WALL + 14, 12, 125)
			end
		end
	end
	into = westGate
	box("GateArch", Vector3.new(10, 8, 26), CFrame.new(gate + Vector3.yAxis * 26), 140, true)
	-- The wall's line and towers, hidden inside them: it is what a far player still sees when the pieces are not sent.
	into = landmark("WallSkyline", gate)
	for _, side in { -1, 1 } do
		local at = ground(-552, side * (26 + PIECES * 20))
		local length = PIECES * 40
		local line = Vector3.new(6, WALL - 4, length)
		box("Line", line, CFrame.new(at + Vector3.yAxis * (WALL - 4) / 2), 132, false).CastShadow = false
		local foot = ground(-552, side * 19)
		local core = Vector3.new(8, TOWER - 2, 8)
		box("Core", core, CFrame.new(foot + Vector3.yAxis * (TOWER - 2) / 2), 140, false).CastShadow = false
	end

	-- The clock tower behind the wall, beside the Book Tower as seen from the hill.
	local clock = ground(-470, -92)
	into = landmark("ClockTower", clock)
	box("ClockTower", Vector3.new(30, 112, 30), CFrame.new(clock + Vector3.yAxis * 56), 150, true)
	box("ClockBelfry", Vector3.new(36, 8, 36), CFrame.new(clock + Vector3.yAxis * 116), 120, false)
	column("ClockSpire", clock + Vector3.yAxis * 120, 24, 14, 95)
	box("ClockFace", Vector3.new(0.4, 16, 16), CFrame.new(clock + Vector3.new(-15.2, 92, 0)), 235, false)
	box("ClockFace", Vector3.new(16, 16, 0.4), CFrame.new(clock + Vector3.new(0, 92, 15.2)), 235, false)
	into = folder

	-- Stone arch over the path, the lake with its bridge, the market street up to the gate, a fruit cart.
	for _, side in { -1, 1 } do
		column("ArchPier", ground(-815, 3 + side * 13), 18, 5, 150)
	end
	box("Arch", Vector3.new(5, 4, 31), CFrame.new(ground(-815, 3) + Vector3.yAxis * 19), 150, false)
	-- the lake is flat plates at the path's height: the water itself needs terrain work
	local water = ground(-676, 6) + Vector3.yAxis * 0.5
	for _, pool in { { -694, -34, 62 }, { -676, 14, 74 }, { -690, 62, 50 } } do
		local at = Vector3.new(pool[1], water.Y - 0.5, pool[2])
		paint(Kit.column(folder, "Lake", at, 1, pool[3], "HStone", false), 90)
	end
	local DECK, RUN = 20, 20 -- deck and ramp width; a ramp's run keeps it under 25 degrees
	box("Bridge", Vector3.new(84, 2, DECK), CFrame.new(water + Vector3.new(0, 4, 0)), 188, true)
	local function rail(a: Vector3, b: Vector3) -- `a` and `b` are on the floor's edge
		local lift = Vector3.yAxis * 1.5
		local cf = CFrame.lookAt((a + b) / 2 + lift, b + lift)
		box("BridgeRail", Vector3.new(0.6, 3, (b - a).Magnitude), cf, 160, true)
	end
	for _, side in { -1, 1 } do -- a ramp up to the deck at each end: its top face runs from the ground to the deck's
		local x = -676 + side * 42
		local top = Vector3.new(x, water.Y + 5, water.Z)
		local foot = ground(x + side * RUN, water.Z)
		local ramp = CFrame.lookAt((top + foot) / 2, top) * CFrame.new(0, -0.5, 0)
		box("BridgeRamp", Vector3.new(DECK, 1, (top - foot).Magnitude), ramp, 188, true)
		local edge = Vector3.new(0, 0, side * (DECK / 2 - 0.3))
		rail(Vector3.new(-718, water.Y + 5, water.Z) + edge, Vector3.new(-634, water.Y + 5, water.Z) + edge)
		for _, z in { -1, 1 } do
			local across = Vector3.new(0, 0, z * (DECK / 2 - 0.3))
			rail(foot + across, top + across)
		end
	end
	for _, x in { -30, 0, 30 } do
		box("BridgePier", Vector3.new(5, 5, 16), CFrame.new(water + Vector3.new(x, 1.5, 0)), 160, false)
	end
	for i, stall in { { -628, -17 }, { -610, 21 }, { -590, -16 }, { -574, 20 }, { -536, -18 }, { -512, 17 } } do
		local at = ground(stall[1], stall[2])
		local width = 9 + i % 3 * 2
		box("Stall", Vector3.new(width, 5, 7), CFrame.new(at + Vector3.yAxis * 2.5), 120, true)
		box("StallAwning", Vector3.new(width + 2, 1, 9), CFrame.new(at + Vector3.yAxis * 9), 205, false)
	end
	local cart = ground(-762, 23)
	box("Cart", Vector3.new(10, 6, 6), CFrame.new(cart + Vector3.yAxis * 3), 120, true)
	for _, a in { { -3, -4 }, { -1.5, -4.6 }, { 0.5, -4.2 } } do -- apples spilt on the path side
		local at = cart + Vector3.new(a[1], 0.6, a[2])
		Kit.small(folder, paint(Kit.ball(folder, "Apple", at, 1.2, "HStone", false), 180))
	end

	-- The signpost on the way down, a traveller by it and a keeper at the first stall. Their words are data elsewhere.
	local post = ground(-880, -30)
	box("SignpostPole", Vector3.new(0.8, 7, 0.8), CFrame.new(post + Vector3.yAxis * 3.5), 90, true)
	local sign = box("Signpost", Vector3.new(0.4, 2, 6), CFrame.new(post + Vector3.yAxis * 6), 205, false)
	Kit.tag(sign, "Readable", { Page = "HillSignpost" })
	for _, npc in
		{
			{ x = -874, z = -27, label = "Traveller", giver = "hilltraveller" },
			{ x = -628, z = -11, label = "Stallkeeper", giver = "stallkeeper" },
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
